'use strict';
const {FieldValue, FieldPath} = require('firebase-admin/firestore');

const segment = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);

// This module runs with Admin credentials only. Clients cannot choose the actor.
async function requestDeletion(db, {uid, authTime}, input, now = Date.now()) {
  if (!segment(uid)) throw new Error('unauthenticated');
  if (!Number.isFinite(authTime) || now / 1000 - authTime > 300 || authTime > now / 1000 + 30) {
    throw new Error('recent-login-required');
  }
  const kind = input?.kind;
  if (!['account', 'user'].includes(kind)) throw new Error('invalid-kind');
  if (kind === 'account' && !segment(input.accountId)) throw new Error('invalid-account');
  const jobId = kind === 'user' ? `user_${uid}` : `account_${input.accountId}`;
  const job = db.doc(`_deletion_jobs/${jobId}`);
  await db.runTransaction(async tx => {
    const existing = await tx.get(job);
    if (existing.exists) {
      if (existing.data().uid !== uid) throw new Error('permission-denied');
      return;
    }
    if (kind === 'account') {
      const account = await tx.get(db.doc(`accounts/${input.accountId}`));
      if (!account.exists || account.data().ownerUid !== uid) throw new Error('permission-denied');
    }
    tx.create(job, {
      uid, kind, accountId: kind === 'account' ? input.accountId : null,
      status: 'pending', attempts: 0, createdAt: FieldValue.serverTimestamp(),
    });
    // These tombstones are server-only and survive deletion of the root docs.
    tx.set(db.doc(kind === 'user' ? `_deletion_users/${uid}` : `_deletion_accounts/${input.accountId}`),
      {jobId, createdAt: FieldValue.serverTimestamp()});
  });
  return jobId;
}

async function eachQuery(query, callback) {
  // Mutating/removing matches is safe because every page is read afresh.
  while (true) {
    const page = await query.limit(100).get();
    if (page.empty) return;
    for (const doc of page.docs) await callback(doc);
  }
}

async function removeAccountLinks(db, accountId) {
  await eachQuery(db.collection('account_invites').where('accountId', '==', accountId), d => d.ref.delete());
  // Include profiles with a stale clientIds entry but no accountIds entry.
  // Paginate by document ID, since both maps and arrays need repair.
  for (const collection of ['users', 'client_links']) {
    let cursor;
    while (true) {
      let query = db.collection(collection).orderBy(FieldPath.documentId()).limit(100);
      if (cursor) query = query.startAfter(cursor);
      const page = await query.get();
      if (page.empty) break;
      for (const doc of page.docs) {
        await db.runTransaction(async tx => {
          const current = await tx.get(doc.ref);
          if (!current.exists) return;
          const data = current.data();
          const ids = Array.isArray(data.accountIds) ? data.accountIds : [];
          const clients = data.clientIds || {};
          if (!ids.includes(accountId) && !(accountId in clients) && data.activeAccountId !== accountId) return;
          const nextClients = {...clients};
          delete nextClients[accountId];
          tx.update(doc.ref, {
            accountIds: ids.filter(id => id !== accountId), clientIds: nextClients,
            ...(data.activeAccountId === accountId ? {activeAccountId: FieldValue.delete()} : {}),
          });
        });
      }
      cursor = page.docs.at(-1);
    }
  }
}

async function eraseAccount(db, receipts, accountId, ownerUid, jobId) {
  const root = db.doc(`accounts/${accountId}`);
  const current = await root.get();
  if (current.exists && current.data().ownerUid !== ownerUid) throw new Error('account-owner-changed');
  await db.doc(`_deletion_accounts/${accountId}`).set({jobId});
  // Prefix includes all participant uploaders, including orphaned uploads.
  await receipts.removePrefix(`accounts/${accountId}/`);
  await removeAccountLinks(db, accountId);
  await db.recursiveDelete(root);
  await receipts.assertEmpty(`accounts/${accountId}/`);
}

async function detachFromOtherSpaces(db, receipts, uid, email, jobId) {
  const erasedUid = `deleted_${jobId}`;
  // Keep financial amounts in someone else's spaces while removing structured
  // identity fields. Do not delete the other owner's financial records.
  const fields = {
    clients: ['uid'], expenses: ['createdByUid'], operations: ['createdByUid'],
    advances: ['createdByUid', 'clientUid', 'creditedTreasuryUid'],
    treasuries: ['ownerUid'], lists: ['createdByUid'], sublists: ['createdByUid'],
    transactions: ['createdByUid'], contributions: ['actorUid'],
  };
  for (const [group, keys] of Object.entries(fields)) {
    for (const key of keys) {
      // Paginate even when a matching doc outside shared spaces is skipped.
      let cursor;
      while (true) {
        let q = db.collectionGroup(group).where(key, '==', uid).orderBy(FieldPath.documentId()).limit(100);
        if (cursor) q = q.startAfter(cursor);
        const page = await q.get();
        if (page.empty) break;
        for (const doc of page.docs) {
          if (!/^(accounts|shared_savings)\//.test(doc.ref.path)) continue;
          const patch = {[key]: erasedUid};
          const data = doc.data();
          if (key === 'uid') Object.assign(patch, {name: 'مستخدم محذوف', email: ''});
          if (key === 'clientUid') Object.assign(patch, {clientName: 'مستخدم محذوف', clientEmail: ''});
          if (key === 'actorUid') patch.actorName = 'مستخدم محذوف';
          if (key === 'createdByUid' && 'createdByName' in data) patch.createdByName = 'مستخدم محذوف';
          await doc.ref.update(patch);
        }
        cursor = page.docs.at(-1);
      }
    }
  }
  await eachQuery(db.collectionGroup('receipts').where('createdByUid', '==', uid), async doc => {
    await receipts.removeObject(`${doc.ref.parent.parent.path}/receipts/${uid}/${doc.id}`);
    await doc.ref.delete();
  });
  if (email) {
    await eachQuery(db.collectionGroup('lists').where('participantEmails', 'array-contains', email),
      d => d.ref.update({participantEmails: FieldValue.arrayRemove(email)}));
    await eachQuery(db.collection('shared_savings').where('memberEmails', 'array-contains', email),
      d => d.ref.update({memberEmails: FieldValue.arrayRemove(email)}));
    await eachQuery(db.collectionGroup('contributions').where('participantKey', '==', `email:${email}`),
      d => d.ref.update({participantKey: erasedUid, participantName: 'مستخدم محذوف'}));
    for (const c of ['account_invites', 'client_links']) {
      await eachQuery(db.collection(c).where('email', '==', email), d => d.ref.delete());
    }
  }
  await eachQuery(db.collection('account_invites').where('inviterUid', '==', uid), d => d.ref.delete());
  await eachQuery(db.collection('public_profiles').where('uid', '==', uid), d => d.ref.delete());
}

async function runDeletion(db, auth, receipts, jobId, now = Date.now()) {
  const ref = db.doc(`_deletion_jobs/${jobId}`);
  const token = require('node:crypto').randomUUID();
  let job;
  await db.runTransaction(async tx => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new Error('job-not-found');
    job = snap.data();
    if (job.status === 'complete' || (job.leaseUntil || 0) > now) { job = null; return; }
    tx.update(ref, {status: 'running', leaseToken: token, leaseUntil: now + 15 * 60 * 1000,
      attempts: FieldValue.increment(1), updatedAt: FieldValue.serverTimestamp()});
  });
  if (!job) return;
  try {
    let accountIds = job.accountIds;
    let jarIds = job.jarIds;
    let email = job.email || '';
    if (!accountIds) {
      if (job.kind === 'user') {
        const user = await auth.getUser(job.uid);
        email = (user.email || '').trim().toLowerCase();
        await auth.updateUser(job.uid, {disabled: true});
        await auth.revokeRefreshTokens(job.uid);
        accountIds = (await db.collection('accounts').where('ownerUid', '==', job.uid).get()).docs.map(d => d.id);
        jarIds = (await db.collection('shared_savings').where('ownerUid', '==', job.uid).get()).docs.map(d => d.id);
      } else { accountIds = [job.accountId]; jarIds = []; }
      await ref.update({accountIds, jarIds, email});
    }
    for (const id of accountIds) await eraseAccount(db, receipts, id, job.uid, jobId);
    for (const id of jarIds) {
      const jar = db.doc(`shared_savings/${id}`);
      const current = await jar.get();
      if (current.exists && current.data().ownerUid !== job.uid) throw new Error('jar-owner-changed');
      await db.doc(`_deletion_savings/${id}`).set({jobId});
      await db.recursiveDelete(jar);
    }
    if (job.kind === 'user') {
      await detachFromOtherSpaces(db, receipts, job.uid, email, jobId);
      await receipts.removeActor(job.uid);
      await receipts.removePrefix(`users/${job.uid}/`);
      await db.recursiveDelete(db.doc(`users/${job.uid}`));
      await receipts.assertEmpty(`users/${job.uid}/`);
    }
    // Repeat cleanup after in-flight upload requests have expired, including
    // an uploader crashing between storage success and its access recheck.
    if (!job.cleanedAt || now - job.cleanedAt < 10 * 60 * 1000) {
      await ref.update({status:'verifying', cleanedAt:job.cleanedAt || now,
        leaseUntil:0, leaseToken:FieldValue.delete()});
      return;
    }
    if (job.kind === 'user') {
      // Auth is last: a storage/database failure keeps this job resumable.
      try { await auth.deleteUser(job.uid); }
      catch (e) { if (e.code !== 'auth/user-not-found') throw e; }
    }
    await ref.update({status: 'complete', leaseUntil: 0, leaseToken: FieldValue.delete(),
      email: FieldValue.delete(), completedAt: FieldValue.serverTimestamp()});
  } catch (error) {
    await ref.update({status: 'retry', leaseUntil: 0, leaseToken: FieldValue.delete(),
      // Store a bounded code only; never tokens, raw storage URLs, or contents.
      errorCode: String(error.code || 'cleanup-failed').slice(0,80), updatedAt: FieldValue.serverTimestamp()});
    throw error;
  }
}

module.exports = {requestDeletion, runDeletion, removeAccountLinks};
