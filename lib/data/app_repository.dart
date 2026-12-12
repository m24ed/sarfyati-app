import '../core/data/list_receipt_mapper.dart';
import 'package:sarfiyat_app/features/wallet/data/wallet_transaction_mapper.dart';
import '../features/wallet/domain/wallet_repository.dart';
import '../core/models/shared_savings.dart';
import '../features/savings/domain/savings_jar_draft.dart';
import '../features/savings/domain/savings_contribution_errors.dart';
import '../features/savings/data/savings_jar_mapper.dart';
import '../core/models/personal_planner.dart';
import '../core/utils/commitment_payments.dart';
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import '../core/config/supabase_config.dart';
import '../core/models/list_receipt.dart';
import '../core/services/receipt_capture_service.dart';
import '../core/services/desktop_google.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/models/domain_models.dart';
import '../core/models/personal_note.dart';
import '../core/models/financial_commitment_models.dart';
import '../core/models/finance_planning_models.dart';
import '../core/utils/financial_calculations.dart';
import 'local_database_service.dart';
import 'operation_visibility.dart';
import '../features/wallet/data/transfer_intent_store.dart';
import '../features/accounts/data/mobile_account_deletions.dart';

part '../features/wallet/data/transfer_receipt.dart';
part '../features/wallet/data/wallet_balance_operations.dart';
part '../features/wallet/data/wallet_transfer_operations.dart';
part '../features/wallet/data/wallet_purchase_operations.dart';
part 'receipt_repository.dart';
part 'financial_ledger.dart';
part '../features/reports/data/fund_closure_store.dart';
part 'financial_commitments_repository.dart';
part 'finance_planning_repository.dart';
part 'notes_repository.dart';
part 'personal_planner_repository.dart';
part 'shared_savings_repository.dart';

class _TransferOwnershipError extends StateError {
  _TransferOwnershipError() : super('لا يمكنك الترحيل من صندوق لا تملكه');
}

class _TransferFundsError implements Exception {
  _TransferFundsError(this.message);
  final String message;
  @override
  String toString() => message;
}

class AppRepository extends GetxService implements WalletRepository {
  @override
  Stream<List<ListReceipt>> watchReceipts(ReceiptScope scope,{required bool isAccountOwner}) => ReceiptRepository(this).watchReceipts(scope,isAccountOwner:isAccountOwner);
  @override
  Future<Uint8List> readReceipt(ReceiptScope scope,ListReceipt receipt) => ReceiptRepository(this).readReceipt(scope,receipt);
  AppRepository(
      {FirebaseAuth? auth,
      FirebaseFirestore? firestore,
      TransferIntentStore? transferIntents})
      : _transferIntents = transferIntents ?? SqliteTransferIntentStore(),
        _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final TransferIntentStore _transferIntents;
  final Set<String> _pendingTransfers = {};
  final Set<String> _maintainingAccountUsers = {};
  final _deletions = MobileAccountDeletions();
  ValueListenable<Set<({String uid, String id})>> get sendingDeletions =>
      _deletions.sending;

  @override
  void onClose() {
    _deletions.dispose();
    super.onClose();
  }
  LocalDatabaseService get _local => Get.find<LocalDatabaseService>();

  User? get currentUser => _auth.currentUser;
  @override
  String get uid => currentUser!.uid;
  Stream<User?> get authChanges => _auth.authStateChanges();

  // Capture this key once per stream: late results must never be written to
  // another user's cache after an authentication change.
  String _sessionCacheKey(String key) => '${jsonEncode(uid)}:$key';
  bool _ownsCacheKey(String key) =>
      currentUser != null && key.startsWith('${jsonEncode(currentUser!.uid)}:');

  CollectionReference<Map<String, dynamic>> get users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get accounts =>
      _db.collection('accounts');
  CollectionReference<Map<String, dynamic>> get publicProfiles =>
      _db.collection('public_profiles');

  /// Firestore persists the write locally first and synchronizes it when the
  /// network returns. Its returned Future can remain pending while offline,
  /// so the UI must not wait indefinitely before confirming the local write.
  Future<void> _completeOfflineFirst(
    Future<void> write, {
    String operation = 'write',
  }) async {
    try {
      await write.timeout(const Duration(milliseconds: 900));
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint('[offline-sync] $operation queued for synchronization');
      }
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _readDocumentCacheFirst(
    DocumentReference<Map<String, dynamic>> reference,
  ) async {
    try {
      final cached = await reference.get(
        const GetOptions(source: Source.cache),
      );
      if (cached.exists) return cached;
    } on FirebaseException {
      // A first-time online read below can still hydrate the cache.
    }
    return reference.get().timeout(const Duration(seconds: 3));
  }

  String _emailKey(String email) => base64Url
      .encode(utf8.encode(email.trim().toLowerCase()))
      .replaceAll('=', '');

  DocumentReference<Map<String, dynamic>> _publicProfile(String email) =>
      publicProfiles.doc(_emailKey(email));

  Future<UserCredential> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> register(
      String name, String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.updateDisplayName(name.trim());
    await ensureProfile(preferredName: name.trim());
    return credential;
  }

  Future<UserCredential?> signInWithGoogle() async {
    if (const bool.fromEnvironment('SARFIYAT_DESKTOP')) {
      return _auth.signInWithCredential(GoogleAuthProvider.credential(
        idToken: await desktopGoogleSignIn(),
      ));
    }
    if (kIsWeb) {
      return _auth.signInWithPopup(GoogleAuthProvider());
    }
    final account = await GoogleSignIn().signIn();
    if (account == null) return null;
    final authentication = await account.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: authentication.accessToken,
      idToken: authentication.idToken,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> sendVerificationEmail() async {
    final user = currentUser;
    if (user == null) throw StateError('سجّل الدخول أولًا');
    await user.sendEmailVerification();
  }

  Future<void> refreshVerifiedProfile() async {
    await currentUser?.reload();
    await currentUser?.getIdToken(true);
    if (currentUser?.emailVerified != true) {
      throw StateError('افتح رابط التأكيد في بريدك، ثم اضغط تحقق مجددًا');
    }
    await ensureProfile();
  }

  Future<void> signOut() async {
    if (!kIsWeb) await GoogleSignIn().signOut();
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Stream<AppUserProfile?> profileStream() {
    final user = currentUser;
    if (user == null) return Stream.value(null);
    return users.doc(user.uid).snapshots().map((doc) =>
        doc.exists ? AppUserProfileMapper.fromMap(doc.id, doc.data()!) : null);
  }

  Future<AppUserProfile?> readCachedProfile() async {
    final user = currentUser;
    if (user == null) return null;
    try {
      final document = await users.doc(user.uid).get(
            const GetOptions(source: Source.cache),
          );
      if (!document.exists || document.data() == null) return null;
      return AppUserProfileMapper.fromMap(document.id, document.data()!);
    } catch (_) {
      return null;
    }
  }

  Future<AppUserProfile> ensureProfile({String? preferredName}) async {
    final user = currentUser!;
    final userRef = users.doc(user.uid);
    final existing = await userRef.get();
    final email = (user.email ?? '').trim().toLowerCase();
    if (kDebugMode) {
      debugPrint('[invite-sync] start uid=${user.uid} email=$email');
    }
    final inviteSnapshot = email.isEmpty || !user.emailVerified
        ? null
        : await _db
            .collection('account_invites')
            .where('email', isEqualTo: email)
            .get();
    if (kDebugMode) {
      debugPrint(
        '[invite-sync] invites=${inviteSnapshot?.docs.length ?? 0}',
      );
    }
    final accountClientIds = <String, String>{};
    for (final invite in inviteSnapshot?.docs ?? const []) {
      final data = invite.data();
      final accountId = data['accountId'] as String?;
      final clientId = data['clientId'] as String?;
      if (accountId != null && clientId != null) {
        accountClientIds[accountId] = clientId;
      }
    }
    final invitedAccounts = <String>{
      ...accountClientIds.keys,
    }.toList();
    if (kDebugMode) {
      debugPrint('[invite-sync] accountIds=$invitedAccounts');
    }

    final currentData = existing.data();
    final resolvedPhotoUrl = user.photoURL?.isNotEmpty == true
        ? user.photoURL
        : currentData?['photoUrl'] as String?;
    final currentRole = currentData?['role'] as String?;
    final role = currentRole == 'owner'
        ? 'owner'
        : (invitedAccounts.isNotEmpty ? 'client' : 'owner');
    final oldAccounts =
        (currentData?['accountIds'] as List?)?.whereType<String>().toSet() ??
            <String>{};
    final allAccounts = {...oldAccounts, ...invitedAccounts}.toList();
    final allClientIds = Map<String, dynamic>.from(
      currentData?['clientIds'] as Map? ?? const {},
    )..addAll(accountClientIds);

    await userRef.set({
      'uid': user.uid,
      'name': preferredName?.isNotEmpty == true
          ? preferredName
          : (user.displayName?.isNotEmpty == true
              ? user.displayName
              : (currentData?['name'] ?? 'مستخدم صرفياتي')),
      'email': email,
      'role': role,
      'accountIds': allAccounts,
      'clientIds': allClientIds,
      if (resolvedPhotoUrl?.isNotEmpty == true) 'photoUrl': resolvedPhotoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
      if (!existing.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (email.isNotEmpty) {
      try {
        await _publicProfile(email).set({
          'uid': user.uid,
          'name': preferredName?.isNotEmpty == true
              ? preferredName
              : (user.displayName?.isNotEmpty == true
                  ? user.displayName
                  : (currentData?['name'] ?? 'مستخدم صرفياتي')),
          if (resolvedPhotoUrl?.isNotEmpty == true)
            'photoUrl': resolvedPhotoUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } on FirebaseException catch (error) {
        if (kDebugMode) {
          debugPrint('[public-profile] sync skipped: ${error.code}');
        }
      }
    }

    if (invitedAccounts.isNotEmpty) {
      for (final accountId in invitedAccounts) {
        final clientId = accountClientIds[accountId];
        if (clientId == null) continue;
        final accountRef = accounts.doc(accountId);
        try {
          await accountRef.collection('clients').doc(clientId).set({
            'uid': user.uid,
            if (resolvedPhotoUrl?.isNotEmpty == true)
              'photoUrl': resolvedPhotoUrl,
            'linkedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } on FirebaseException catch (error) {
          // Keep linking compatible with older deployed rules that allowed
          // uid updates before photoUrl syncing was introduced.
          if (error.code == 'permission-denied' &&
              resolvedPhotoUrl?.isNotEmpty == true) {
            try {
              await accountRef.collection('clients').doc(clientId).set({
                'uid': user.uid,
                'linkedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
            } on FirebaseException {
              // The debug message below records the original sync failure.
            }
          }
          if (kDebugMode) {
            debugPrint(
              '[invite-sync] optional client update skipped: ${error.code}',
            );
          }
        }
        if (kDebugMode) {
          debugPrint(
            '[invite-sync] linked account=$accountId client=$clientId',
          );
        }

        // قد يمنح صاحب الحساب السلفة قبل أول دخول للعميل. في هذه الحالة
        // تكون السلفة محفوظة بمعرّف العميل فقط، لذلك نربطها الآن بالـ UID.
        final unlinkedAdvances = await accountRef
            .collection('advances')
            .where('clientId', isEqualTo: clientId)
            .get();
        if (unlinkedAdvances.docs.isNotEmpty) {
          final batch = _db.batch();
          for (final advance in unlinkedAdvances.docs) {
            if (advance.data()['clientUid'] == user.uid) continue;
            batch.update(advance.reference, {
              'clientUid': user.uid,
              'clientEmail': email,
              'linkedAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
          if (kDebugMode) {
            debugPrint(
              '[invite-sync] advances linked=${unlinkedAdvances.docs.length}',
            );
          }
        }
        await _creditLinkedAdvances(
          accountRef: accountRef,
          clientUid: user.uid,
          advances: unlinkedAdvances.docs,
        );
      }
    }

    if (allAccounts.isNotEmpty) {
      final accountDocs = await Future.wait(
        allAccounts.map((accountId) => accounts.doc(accountId).get()),
      );
      await _repairOwnedAccountInvites(accountDocs, user.uid);
    }

    final result = await userRef.get();
    return AppUserProfileMapper.fromMap(result.id, result.data()!);
  }

  @override
  Stream<List<FinancialAccount>> watchAccounts(AppUserProfile profile,
      {bool archived = false}) =>
      _deletions.visible(profile.uid, watchAccountDirectory(profile)).map(
          (items) => items.where((item) => item.archived == archived).toList());

  /// Listen once when a report needs both active and archived accounts.
  Stream<List<FinancialAccount>> watchAccountDirectory(
      AppUserProfile profile, {bool completeOnly = false}) async* {
    if (currentUser?.uid != profile.uid) return;
    // A financial total must not use the first partial directory or stale IDs.
    if (completeOnly) {
      yield* _watchAccountDocuments(profile, waitForAll: true)
          .takeWhile((_) => currentUser?.uid == profile.uid)
          .map((docs) => _sortedAccounts(
              docs.map(FinancialAccountMapper.fromDoc).toList()));
      return;
    }
    final cacheKey = _sessionCacheKey('accounts:${profile.uid}');
    List<Map<String, dynamic>> cached = const [];
    try {
      cached = await _local
          .readCollection(cacheKey)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // The local cache must not prevent listening to Firestore.
    }
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield _sortedAccounts(
        cached
            .map((map) => FinancialAccountMapper.fromMap(map['_id'] as String, map))
            .toList(),
      );
    }
    yield* _watchAccountDocuments(profile)
        .takeWhile((_) => _ownsCacheKey(cacheKey))
        .map((documents) {
      final result = documents.map(FinancialAccountMapper.fromDoc).toList();
      unawaited(_maintainAccountDocuments(documents, profile, cacheKey));
      return _sortedAccounts(result);
    });
  }

  // A revoked/deleted invitation, or the rules' query lookup limit, must not
  // reject every other account in a document-ID whereIn query.
  Stream<List<DocumentSnapshot<Map<String, dynamic>>>> _watchAccountDocuments(
      AppUserProfile profile, {bool waitForAll = false}) {
    final ids = profile.accountIds.toSet().toList();
    if (ids.isEmpty) {
      return accounts
          .where('ownerUid', isEqualTo: profile.uid)
          .snapshots()
          .map((snapshot) => snapshot.docs);
    }
    late StreamController<List<DocumentSnapshot<Map<String, dynamic>>>> output;
    final subscriptions =
        <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
    final documents = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    final received = <String>{};
    final errors = <String, Object>{};
    void emit() {
      if (output.isClosed) return;
      if (waitForAll && received.length < ids.length) return;
      if (documents.isNotEmpty ||
          received.length == ids.length && errors.isEmpty) {
        output.add(documents.values.toList());
      } else if (received.length == ids.length && errors.isNotEmpty) {
        output.addError(errors.values.first);
      }
    }

    output = StreamController(onListen: () {
      for (final id in ids) {
        subscriptions.add(accounts.doc(id).snapshots().listen((document) {
          received.add(id);
          errors.remove(id);
          if (document.exists) {
            documents[id] = document;
          } else {
            documents.remove(id);
          }
          emit();
        }, onError: (Object error) {
          received.add(id);
          documents.remove(id);
          errors[id] = error;
          emit();
        }));
      }
    }, onCancel: () async {
      await Future.wait(
          subscriptions.map((subscription) => subscription.cancel()));
    });
    return output.stream;
  }

  Future<void> _maintainAccountDocuments(
      List<DocumentSnapshot<Map<String, dynamic>>> documents,
      AppUserProfile profile,
      String cacheKey) async {
    if (!_ownsCacheKey(cacheKey)) return;
    try {
      await _local.replaceCollection(
          cacheKey,
          documents
              .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()!})
              .toList());
    } catch (_) {
      // Cache failures do not hide the successfully loaded accounts.
    }
    if (!_ownsCacheKey(cacheKey) ||
        !_maintainingAccountUsers.add(profile.uid)) {
      return;
    }
    try {
      final missingOwnerNames = documents.where((doc) {
        final data = doc.data()!;
        return data['ownerUid'] == profile.uid &&
            (data['ownerName'] as String? ?? '').trim().isEmpty;
      }).toList();
      if (missingOwnerNames.isNotEmpty) {
        final batch = _db.batch();
        for (final doc in missingOwnerNames) {
          batch.update(doc.reference, {'ownerName': profile.name});
        }
        await batch.commit();
      }
      if (_ownsCacheKey(cacheKey)) {
        await _repairOwnedAccountInvites(documents, profile.uid);
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[accounts] optional maintenance failed: $error');
      }
    } finally {
      _maintainingAccountUsers.remove(profile.uid);
    }
  }

  List<FinancialAccount> _sortedAccounts(List<FinancialAccount> items) =>
      items..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _repairOwnedAccountInvites(
    List<DocumentSnapshot<Map<String, dynamic>>> accountDocs,
    String ownerUid,
  ) async {
    for (final account in accountDocs) {
      if (currentUser?.uid != ownerUid) return;
      if (account.data()?['ownerUid'] != ownerUid) continue;
      final clients = await account.reference.collection('clients').get();
      if (currentUser?.uid != ownerUid) return;
      final linkable = clients.docs.where(
        (client) => (client.data()['email'] as String? ?? '').trim().isNotEmpty,
      );
      if (linkable.isEmpty) continue;
      final batch = _db.batch();
      for (final client in linkable) {
        final data = client.data();
        final email = (data['email'] as String).trim().toLowerCase();
        batch.set(
          _accountInvite(email, account.id),
          {
            'email': email,
            'accountId': account.id,
            'clientId': client.id,
            'ownerUid': ownerUid,
            'inviterUid': ownerUid,
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      await batch.commit();
      for (final client in linkable) {
        if (currentUser?.uid != ownerUid) return;
        final clientUid = client.data()['uid'] as String?;
        if (clientUid == null || clientUid.isEmpty) continue;
        final advances = await account.reference
            .collection('advances')
            .where('clientId', isEqualTo: client.id)
            .get();
        if (currentUser?.uid != ownerUid) return;
        await _creditLinkedAdvances(
          accountRef: account.reference,
          clientUid: clientUid,
          advances: advances.docs,
        );
      }
    }
  }

  DocumentReference<Map<String, dynamic>> _accountInvite(
    String email,
    String accountId,
  ) =>
      _db.collection('account_invites').doc('${_emailKey(email)}_$accountId');

  DocumentReference<Map<String, dynamic>> _memberTreasury(
    DocumentReference<Map<String, dynamic>> accountRef,
    String memberUid,
  ) =>
      accountRef.collection('treasuries').doc('member_$memberUid');

  Future<void> _creditLinkedAdvances({
    required DocumentReference<Map<String, dynamic>> accountRef,
    required String clientUid,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> advances,
  }) async {
    final treasury = _memberTreasury(accountRef, clientUid);
    for (final advance in advances) {
      if (advance.data()['direction'] == 'received') continue;
      await _runFinancialTransaction('_creditLinkedAdvances',
          (transaction) async {
        final current = await transaction.get(advance.reference);
        final data = current.data();
        if (data == null || data['creditedTreasuryUid'] == clientUid) return;
        transaction.set(
          treasury,
          {
            'name': 'الصندوق الرئيسي',
            'ownerUid': clientUid,
            'balance': _BalanceDelta(numberFrom(data['amount'])),
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
        transaction.update(advance.reference, {
          'creditedTreasuryUid': clientUid,
          'clientTreasuryId': treasury.id,
          'creditedAt': FieldValue.serverTimestamp(),
        });
      });
    }
  }

  Future<String> createAccount(
    String name,
    String description, {
    required String ownerName,
  }) async {
    final ref = accounts.doc();
    await _completeOfflineFirst(
      ref.set({
        'name': name.trim(),
        'description': description.trim(),
        'ownerUid': uid,
        'ownerName': ownerName.trim(),
        'archived': false,
        'summaryClosed': false,
        'totalExpenses': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'create-account-root',
    );
    final treasury = ref.collection('treasuries').doc();
    final batch = _db.batch();
    batch.set(treasury, {
      'name': 'الصندوق الرئيسي',
      'ownerUid': uid,
      'balance': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      users.doc(uid),
      {
        'uid': uid,
        'name': ownerName.trim(),
        'email': currentUser?.email?.trim().toLowerCase() ?? '',
        'accountIds': FieldValue.arrayUnion([ref.id]),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'create-account',
    );
    return ref.id;
  }

  Future<void> archiveAccount(String accountId, bool archived) async {
    await _completeOfflineFirst(
      accounts.doc(accountId).update({
        'archived': archived,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'archive-account',
    );
  }

  Future<void> updateAccount({
    required String accountId,
    required String name,
    required String description,
  }) async {
    await _completeOfflineFirst(
      accounts.doc(accountId).update({
        'name': name.trim(),
        'description': description.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'update-account',
    );
  }

  /// Only the server can recursively erase account data and storage. Never
  /// fall back to a partial client deletion if the server is unavailable.
  Future<bool> deleteAccount(String accountId) async {
    final user = currentUser;
    if (user == null) throw const FormatException('يرجى تسجيل الدخول');
    Future<void> verifyOwner() async {
      final account = await accounts
          .doc(accountId)
          .get(const GetOptions(source: Source.server));
      if (account.exists && account.data()?['ownerUid'] != user.uid) {
        throw const FormatException('فقط منشئ الحساب يمكنه حذفه');
      }
    }
    Future<String> invoke(String action) async {
      final token = await user.getIdToken();
      final response = await http
          .post(
            Uri.parse(SupabaseConfig.accountDeletionEndpoint),
            headers: {
              'authorization': 'Bearer $token',
              'apikey': SupabaseConfig.publishableKey,
              'content-type': 'application/json'
            },
            body: jsonEncode({'action': action, 'accountId': accountId}),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 403) {
        throw const FormatException('فقط منشئ الحساب يمكنه حذفه');
      }
      if (response.statusCode != 200) {
        throw const FormatException(
            'تعذر تنفيذ الحذف الآن. أعد المحاولة؛ لن يُعلن اكتماله قبل نجاحه.');
      }
      return (jsonDecode(response.body) as Map<String, dynamic>)['status']
          as String;
    }

    if (_deletions.enabled) {
      return _deletions.request(user.uid, accountId, () async {
        await verifyOwner();
        if (currentUser?.uid != user.uid) {
          throw const FormatException('تغيّرت جلسة المستخدم');
        }
        return invoke('delete');
      });
    }
    await verifyOwner();
    var status = await invoke('delete');
    for (var attempt = 0; attempt < 15; attempt++) {
      if (status == 'complete') return true;
      if (status == 'verifying') return false;
      await Future<void>.delayed(const Duration(seconds: 2));
      status = await invoke('status');
    }
    return false;
  }

  Stream<List<ClientRecord>> watchDirectoryClients() async* {
    if (currentUser == null) {
      yield const [];
      return;
    }
    final cacheKey = _sessionCacheKey('client-directory:$uid');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield cached
          .map((map) => ClientRecord.fromMap(map['_id'] as String, map))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }
    await for (final snapshot in users.doc(uid).snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = (snapshot.data()?['customerDirectory'] as List?)
              ?.whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .where((item) => item['id'] is String)
              .map((item) {
            final copy = Map<String, dynamic>.from(item);
            final id = copy.remove('id') as String;
            return <String, dynamic>{'_id': id, ...copy};
          }).toList() ??
          const <Map<String, dynamic>>[];
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield raw
          .map((map) => ClientRecord.fromMap(map['_id'] as String, map))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }
  }

  Future<String> addDirectoryClient({
    required String name,
    String email = '',
  }) async {
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedName.isEmpty) throw Exception('أدخل اسم العميل');
    Map<String, dynamic>? publicProfile;
    if (normalizedEmail.isNotEmpty) {
      try {
        publicProfile = (await _readDocumentCacheFirst(
          _publicProfile(normalizedEmail),
        ))
            .data();
      } catch (_) {
        publicProfile = null;
      }
    }
    final id = accounts.doc().id;
    final userRef = users.doc(uid);
    final snapshot = await _readDocumentCacheFirst(userRef);
    final directory = (snapshot.data()?['customerDirectory'] as List?)
            ?.whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList() ??
        <Map<String, dynamic>>[];
    final duplicate = directory.any((item) {
      final itemEmail = (item['email'] as String? ?? '').toLowerCase();
      final itemName = (item['name'] as String? ?? '').trim().toLowerCase();
      return normalizedEmail.isNotEmpty
          ? itemEmail == normalizedEmail
          : itemEmail.isEmpty && itemName == normalizedName.toLowerCase();
    });
    if (duplicate) throw Exception('هذا العميل موجود في دليلك بالفعل');
    directory.add({
      'id': id,
      'name': normalizedName,
      'email': normalizedEmail,
      'uid': publicProfile?['uid'] as String?,
      if ((publicProfile?['photoUrl'] as String?)?.isNotEmpty == true)
        'photoUrl': publicProfile!['photoUrl'],
      'isVirtual': normalizedEmail.isEmpty,
      'createdAt': Timestamp.now(),
    });
    await _completeOfflineFirst(
      userRef.set(
        {
          'customerDirectory': directory,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      ),
      operation: 'add-directory-client',
    );
    return id;
  }

  Future<void> deleteDirectoryClient(String clientId) async {
    final userRef = users.doc(uid);
    final snapshot = await _readDocumentCacheFirst(userRef);
    final directory = (snapshot.data()?['customerDirectory'] as List?)
            ?.whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((item) => item['id'] != clientId)
            .toList() ??
        <Map<String, dynamic>>[];
    await _completeOfflineFirst(
      userRef.set(
        {
          'customerDirectory': directory,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      ),
      operation: 'delete-directory-client',
    );
  }

  Stream<List<ClientRecord>> watchClients(String accountId,
      {String? addedByUid}) async* {
    Query<Map<String, dynamic>> query =
        accounts.doc(accountId).collection('clients');
    if (addedByUid != null) {
      query = query.where('addedByUid', isEqualTo: addedByUid);
    }
    final cacheKey =
        _sessionCacheKey('clients:$accountId:${addedByUid ?? 'all'}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield cached
          .map((map) => ClientRecord.fromMap(map['_id'] as String, map))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield snapshot.docs.map(ClientRecord.fromDoc).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }
  }

  Future<List<ClientOverview>> loadClientOverviews({
    required List<ClientRecord> directoryClients,
    required List<FinancialAccount> ownedAccounts,
  }) async {
    final enrichedClients =
        await _enrichDirectoryClientPhotos(directoryClients);
    final summaries = <String, List<ClientAccountSummary>>{
      for (final client in enrichedClients) client.id: [],
    };
    final accountResults = await Future.wait(
      ownedAccounts.map(
        (account) => _loadAccountClientSummaries(account, enrichedClients),
      ),
    );
    for (final result in accountResults) {
      for (final entry in result.entries) {
        summaries[entry.key]?.add(entry.value);
      }
    }
    return enrichedClients
        .map(
          (client) => ClientOverview(
            client: client,
            accounts: summaries[client.id] ?? const [],
          ),
        )
        .toList();
  }

  Future<List<ClientAccountSummary>> loadAccountClientSummaries(
    FinancialAccount account,
  ) async {
    final accountRef = accounts.doc(account.id);
    final snapshots = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      accountRef.collection('clients').get(),
      accountRef.collection('advances').get(),
      accountRef.collection('lists').get(),
      accountRef.collection('expenses').get(),
    ]);
    final accountClients = snapshots[0].docs;
    final advances = snapshots[1].docs;
    final lists = snapshots[2].docs;
    final expenses = snapshots[3].docs;
    final sublists = await _loadClientSummarySublists(lists);

    return _buildAccountClientSummaries(
      account: account,
      accountClients: accountClients,
      advances: advances,
      lists: lists.map(ExpenseListRecordMapper.fromDoc).toList(),
      sublists: sublists,
      expenses: expenses,
    );
  }

  Stream<List<ClientAccountSummary>> watchAccountClientSummaries(
    FinancialAccount account,
  ) {
    final accountRef = accounts.doc(account.id);
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? accountClients;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? advances;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? lists;
    List<QueryDocumentSnapshot<Map<String, dynamic>>>? expenses;
    List<SublistRecord>? sublists;
    var sublistsRevision = 0;
    late final StreamController<List<ClientAccountSummary>> controller;
    late final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
        subscriptions;

    void emitWhenReady() {
      if (accountClients == null ||
          advances == null ||
          expenses == null ||
          sublists == null ||
          controller.isClosed) {
        return;
      }
      controller.add(
        _buildAccountClientSummaries(
          account: account,
          accountClients: accountClients!,
          advances: advances!,
          lists: lists!.map(ExpenseListRecordMapper.fromDoc).toList(),
          sublists: sublists!,
          expenses: expenses!,
        ),
      );
    }

    void addError(Object error, StackTrace stackTrace) {
      if (!controller.isClosed) controller.addError(error, stackTrace);
    }

    Future<void> refreshSublists() async {
      final currentLists = lists;
      if (currentLists == null) return;
      final revision = ++sublistsRevision;
      try {
        final loaded = await _loadClientSummarySublists(currentLists);
        if (revision != sublistsRevision || controller.isClosed) return;
        sublists = loaded;
        emitWhenReady();
      } catch (error, stackTrace) {
        if (revision == sublistsRevision) addError(error, stackTrace);
      }
    }

    controller = StreamController<List<ClientAccountSummary>>(
      onListen: () {
        subscriptions = [
          accountRef.collection('clients').snapshots().listen(
            (snapshot) {
              accountClients = snapshot.docs;
              emitWhenReady();
            },
            onError: addError,
          ),
          accountRef.collection('advances').snapshots().listen(
            (snapshot) {
              advances = snapshot.docs;
              emitWhenReady();
            },
            onError: addError,
          ),
          accountRef.collection('lists').snapshots().listen(
            (snapshot) {
              lists = snapshot.docs;
              sublists = null;
              unawaited(refreshSublists());
            },
            onError: addError,
          ),
          accountRef.collection('expenses').snapshots().listen(
            (snapshot) {
              expenses = snapshot.docs;
              emitWhenReady();
            },
            onError: addError,
          ),
        ];
      },
      onCancel: () async {
        sublistsRevision++;
        await Future.wait(
          subscriptions.map((subscription) => subscription.cancel()),
        );
      },
    );
    return controller.stream;
  }

  Future<List<SublistRecord>> _loadClientSummarySublists(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> lists,
  ) async {
    final snapshots = await Future.wait(
      lists.map((list) => list.reference.collection('sublists').get()),
    );
    return [
      for (var index = 0; index < lists.length; index++)
        for (final sublist in snapshots[index].docs)
          SublistRecord.fromMap(
            sublist.id,
            {
              ...sublist.data(),
              'listId': lists[index].id,
            },
          ),
    ];
  }

  List<ClientAccountSummary> _buildAccountClientSummaries({
    required FinancialAccount account,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> accountClients,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> advances,
    required List<ExpenseListRecord> lists,
    required List<SublistRecord> sublists,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> expenses,
  }) {
    return accountClients.map((clientDoc) {
      final client = ClientRecord.fromDoc(clientDoc);
      final clientAdvances = advances.where((advance) {
        final data = advance.data();
        return data['clientId'] == client.id && data['direction'] != 'received';
      }).toList();
      final advancesTotal = clientAdvances.fold<double>(
        0,
        (total, advance) => total + numberFrom(advance.data()['amount']),
      );
      final attributedSublists = sublists
          .where((sublist) => sublistIncludesClient(sublist, client))
          .toList();
      final expensesTotal = expenses
          .map(ExpenseRecordMapper.fromDoc)
          .where(
            (expense) => expenseIsAttributedToClient(
              expense: expense,
              client: client,
              attributedSublists: attributedSublists,
              assignedLists: lists,
              allSublists: sublists,
              allClients: accountClients.map(ClientRecord.fromDoc),
            ),
          )
          .fold<double>(
            0,
            (total, expense) => total + expense.total,
          );
      final remainingBalance = calculateClientRemainingBalance(
        advancesTotal: advancesTotal,
        attributedExpensesTotal: expensesTotal,
      );
      return ClientAccountSummary(
        account: account,
        client: client,
        advancesCount: clientAdvances.length,
        advancesTotal: advancesTotal,
        expensesTotal: expensesTotal,
        remainingBalance: remainingBalance,
        listsCount: {
          ...lists
              .where((list) => expenseListIncludesClient(list, client))
              .map((list) => list.id),
          ...attributedSublists.map((sublist) => sublist.listId),
        }.length,
      );
    }).toList()
      ..sort((a, b) => a.client.name.compareTo(b.client.name));
  }

  Future<List<ClientRecord>> _enrichDirectoryClientPhotos(
    List<ClientRecord> clients,
  ) async {
    final candidates = clients
        .where((client) =>
            client.email.trim().isNotEmpty &&
            client.photoUrl?.isNotEmpty != true)
        .toList();
    if (candidates.isEmpty) return clients;
    final snapshots = await Future.wait(
      candidates.map((client) async {
        try {
          return await _publicProfile(client.email.trim().toLowerCase()).get();
        } on FirebaseException {
          return null;
        }
      }),
    );
    final profileByEmail = <String, Map<String, dynamic>>{};
    for (var index = 0; index < candidates.length; index++) {
      final data = snapshots[index]?.data();
      if (data != null) {
        profileByEmail[candidates[index].email.trim().toLowerCase()] = data;
      }
    }
    return clients.map((client) {
      final profile = profileByEmail[client.email.trim().toLowerCase()];
      final photoUrl = profile?['photoUrl'] as String?;
      if (photoUrl?.isNotEmpty != true) return client;
      return ClientRecord(
        id: client.id,
        name: client.name,
        email: client.email,
        uid: client.uid ?? profile?['uid'] as String?,
        isVirtual: client.isVirtual,
        directoryClientId: client.directoryClientId,
        photoUrl: photoUrl,
      );
    }).toList();
  }

  Future<Map<String, ClientAccountSummary>> _loadAccountClientSummaries(
    FinancialAccount account,
    List<ClientRecord> directoryClients,
  ) async {
    final accountSummaries = await loadAccountClientSummaries(account);
    final result = <String, ClientAccountSummary>{};

    for (final summary in accountSummaries) {
      final client = summary.client;
      final directoryId = client.directoryClientId;
      final email = client.email.trim().toLowerCase();
      final name = client.name.trim().toLowerCase();
      ClientRecord? directoryClient;
      for (final candidate in directoryClients) {
        final sameDirectory =
            directoryId != null && candidate.id == directoryId;
        final sameEmail =
            email.isNotEmpty && candidate.email.trim().toLowerCase() == email;
        final sameVirtualName = email.isEmpty &&
            candidate.email.isEmpty &&
            candidate.name.trim().toLowerCase() == name;
        if (sameDirectory || sameEmail || sameVirtualName) {
          directoryClient = candidate;
          break;
        }
      }
      if (directoryClient == null) continue;
      result[directoryClient.id] = summary;
    }
    return result;
  }

  Future<String> addClient({
    required String accountId,
    required String name,
    String email = '',
    String? directoryClientId,
  }) async {
    final account = await _readDocumentCacheFirst(accounts.doc(accountId));
    final isAccountOwner = account.data()?['ownerUid'] == uid;
    Query<Map<String, dynamic>> existingQuery =
        accounts.doc(accountId).collection('clients');
    if (!isAccountOwner) {
      existingQuery = existingQuery.where('addedByUid', isEqualTo: uid);
    }
    QuerySnapshot<Map<String, dynamic>> existing;
    try {
      existing = await existingQuery.get(
        const GetOptions(source: Source.cache),
      );
    } on FirebaseException {
      existing = await existingQuery.get().timeout(const Duration(seconds: 3));
    }
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedName = name.trim().toLowerCase();
    final duplicate = existing.docs.any((doc) {
      final data = doc.data();
      if (directoryClientId != null &&
          data['directoryClientId'] == directoryClientId) {
        return true;
      }
      final itemEmail = (data['email'] as String? ?? '').toLowerCase();
      final itemName = (data['name'] as String? ?? '').trim().toLowerCase();
      return normalizedEmail.isNotEmpty
          ? itemEmail == normalizedEmail
          : itemEmail.isEmpty && itemName == normalizedName;
    });
    if (duplicate) throw Exception('هذا العميل مرتبط بالحساب بالفعل');
    final client = accounts.doc(accountId).collection('clients').doc();
    final batch = _db.batch();
    batch.set(client, {
      'name': name.trim(),
      'email': normalizedEmail,
      if (directoryClientId != null) 'directoryClientId': directoryClientId,
      'uid': null,
      'addedByUid': uid,
      'isVirtual': normalizedEmail.isEmpty,
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (normalizedEmail.isNotEmpty) {
      batch.set(_accountInvite(normalizedEmail, accountId), {
        'email': normalizedEmail,
        'accountId': accountId,
        'clientId': client.id,
        'ownerUid': uid,
        'inviterUid': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'add-account-client',
    );
    return client.id;
  }

  Future<String> addDirectoryClientToAccount({
    required String accountId,
    required ClientRecord client,
  }) {
    return addClient(
      accountId: accountId,
      name: client.name,
      email: client.email,
      directoryClientId: client.id,
    );
  }

  Future<void> deleteClient(String accountId, String clientId) async {
    final client = accounts.doc(accountId).collection('clients').doc(clientId);
    final snapshot = await client.get();
    final email =
        (snapshot.data()?['email'] as String? ?? '').trim().toLowerCase();
    final batch = _db.batch()..delete(client);
    if (email.isNotEmpty) batch.delete(_accountInvite(email, accountId));
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'delete-account-client',
    );
  }

  Stream<List<ExpenseListRecord>> watchLists(
    String accountId,
    AppUserProfile profile, {
    required ListKind kind,
    bool isAccountOwner = false,
  }) async* {
    final collection = accounts.doc(accountId).collection('lists');
    Query<Map<String, dynamic>> query;
    if (isAccountOwner) {
      query = collection.where('kind', isEqualTo: kind.name);
    } else if (profile.email.trim().isEmpty) {
      query = collection.where('createdByUid', isEqualTo: profile.uid);
    } else {
      query = collection.where(
        Filter.or(
          Filter('createdByUid', isEqualTo: profile.uid),
          Filter(
            'participantEmails',
            arrayContains: profile.email.trim().toLowerCase(),
          ),
        ),
      );
    }
    final cacheKey = _sessionCacheKey(
        'lists:$accountId:${kind.name}:${isAccountOwner ? 'owner' : profile.uid}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield sortListsForDisplay(
        cached
            .map((map) => ExpenseListRecordMapper.fromMap(map['_id'] as String, map))
            .where((list) => list.kind == kind),
      );
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final visibleDocs = snapshot.docs
          .where((doc) =>
              isAccountOwner ||
              (doc.data()['kind'] as String? ?? 'regular') == kind.name)
          .toList();
      final raw = visibleDocs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield sortListsForDisplay(
        visibleDocs.map(ExpenseListRecordMapper.fromDoc),
      );
    }
  }

  Future<String> createList(
    String accountId,
    String name,
    ListKind kind, {
    DateTime? date,
  }) async {
    final ref = accounts.doc(accountId).collection('lists').doc();
    await _completeOfflineFirst(
        ref.set({
          'name': name.trim(),
          'kind': kind.name,
          'createdByUid': uid,
          'participantEmails': const <String>[],
          'participantClientIds': const <String>[],
          'total': 0,
          'sortOrder': DateTime.now().microsecondsSinceEpoch,
          'createdAt': date == null
              ? FieldValue.serverTimestamp()
              : Timestamp.fromDate(date),
          'lastActivityAt': Timestamp.now(),
        }),
        operation: 'create-list');
    return ref.id;
  }

  Future<void> updateList({
    required String accountId,
    required String listId,
    required String name,
    required DateTime date,
  }) async {
    if (name.trim().isEmpty) throw Exception('أدخل اسم القائمة');
    await _completeOfflineFirst(
      accounts.doc(accountId).collection('lists').doc(listId).update({
        'name': name.trim(),
        'createdAt': Timestamp.fromDate(date),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'update-list',
    );
  }

  Future<void> reorderLists({
    required String accountId,
    required List<String> orderedListIds,
  }) async {
    if (orderedListIds.isEmpty) return;
    final collection = accounts.doc(accountId).collection('lists');
    final batch = _db.batch();
    for (final entry in orderedListIds.indexed) {
      batch.update(collection.doc(entry.$2), {
        'sortOrder': entry.$1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'reorder-lists',
    );
  }

  Future<void> addListParticipant({
    required String accountId,
    required String listId,
    required ClientRecord client,
  }) async {
    final email = client.email.trim().toLowerCase();
    await _completeOfflineFirst(
      accounts.doc(accountId).collection('lists').doc(listId).update({
        'participantClientIds': FieldValue.arrayUnion([client.id]),
        if (email.isNotEmpty)
          'participantEmails': FieldValue.arrayUnion([email]),
        'lastActivityAt': Timestamp.now(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'add-list-client',
    );
  }

  Future<void> removeListParticipant({
    required String accountId,
    required String listId,
    required ClientRecord client,
  }) async {
    final email = client.email.trim().toLowerCase();
    await _completeOfflineFirst(
      accounts.doc(accountId).collection('lists').doc(listId).update({
        'participantClientIds': FieldValue.arrayRemove([client.id]),
        if (email.isNotEmpty)
          'participantEmails': FieldValue.arrayRemove([email]),
        'lastActivityAt': Timestamp.now(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'remove-list-client',
    );
  }

  Future<void> deleteList(String accountId, String listId) async {
    final root = accounts.doc(accountId);
    final ref = root.collection('lists').doc(listId);
    final snapshot = await ref.get();
    if (!snapshot.exists) return;
    final list = ExpenseListRecordMapper.fromDoc(snapshot);
    await _runFinancialTransaction('lockListDeletion', (tx) async {
      if ((await tx.get(root)).data()?['ownerUid'] != uid) throw StateError('حذف القائمة من صلاحية منشئ الحساب المالي فقط');
      if ((await tx.get(ref)).exists) tx.update(ref, {'deleting': true});
    });
    final expenses = await root
        .collection('expenses')
        .where('listId', isEqualTo: listId)
        .get();
    for (final doc in expenses.docs) {
      await deleteExpense(
          accountId: accountId,
          list: list,
          expense: ExpenseRecordMapper.fromDoc(doc));
    }
    await _deleteListReceipts(
        ReceiptScope.account(accountId: accountId, listId: listId));
    final sublists = await ref.collection('sublists').get();
    for (final sublist in sublists.docs) {
      await _deleteListReceipts(ReceiptScope.accountSublist(
          accountId: accountId, listId: listId, sublistId: sublist.id));
      await sublist.reference.delete();
    }
    await _runFinancialTransaction('finishListDeletion', (tx) async {
      final current = await tx.get(ref);
      if (!current.exists) return;
      if (numberFrom(current.data()?['total']).abs() > 0.000001) {
        throw StateError('لم يكتمل حذف العناصر؛ أعد محاولة حذف القائمة');
      }
      tx.delete(ref);
    });
  }

  Stream<List<SublistRecord>> watchSublists(
      String accountId, String listId, AppUserProfile profile,
      {bool isAccountOwner = false}) async* {
    Query<Map<String, dynamic>> query = accounts
        .doc(accountId)
        .collection('lists')
        .doc(listId)
        .collection('sublists');
    if (!isAccountOwner) {
      final email = profile.email.trim().toLowerCase();
      query = email.isEmpty ? query.where('createdByUid', isEqualTo: profile.uid)
        : query.where(Filter.or(Filter('createdByUid', isEqualTo: profile.uid), Filter('participantEmails', arrayContains: email)));
    }
    final cacheKey = _sessionCacheKey(
        'sublists:$accountId:$listId:${isAccountOwner ? 'owner' : profile.uid}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield sortSublistsForDisplay(
        cached.map(
          (map) => SublistRecord.fromMap(
            map['_id'] as String,
            {...map, 'listId': listId},
          ),
        ),
      );
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield sortSublistsForDisplay(
        snapshot.docs.map(
          (doc) => SublistRecord.fromMap(
            doc.id,
            {...doc.data(), 'listId': listId},
          ),
        ),
      );
    }
  }

  Future<String> createSublist(
    String accountId,
    String listId,
    String name, {
    DateTime? date,
  }) async {
    final collection = accounts
        .doc(accountId)
        .collection('lists')
        .doc(listId)
        .collection('sublists');
    final existing = await collection.get();
    var nextSortOrder = existing.docs.length;
    for (final document in existing.docs) {
      final order = (document.data()['sortOrder'] as num?)?.toInt();
      if (order != null && order >= nextSortOrder) {
        nextSortOrder = order + 1;
      }
    }
    final ref = collection.doc();
    final listRef = accounts.doc(accountId).collection('lists').doc(listId);
    final batch = _db.batch();
    batch.set(ref, {
      'name': name.trim(),
      'createdByUid': uid,
      'participantEmails': const <String>[],
      'participantClientIds': const <String>[],
      'total': 0,
      'sortOrder': nextSortOrder,
      'createdAt': date == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(date),
    });
    batch.update(listRef, {
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'create-sublist',
    );
    return ref.id;
  }

  Future<void> updateSublist({
    required String accountId,
    required String listId,
    required String sublistId,
    required String name,
    required DateTime date,
  }) async {
    if (name.trim().isEmpty) throw Exception('أدخل اسم القائمة الفرعية');
    final listRef = accounts.doc(accountId).collection('lists').doc(listId);
    final batch = _db.batch();
    batch.update(listRef.collection('sublists').doc(sublistId), {
      'name': name.trim(),
      'createdAt': Timestamp.fromDate(date),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(listRef, {
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'update-sublist',
    );
  }

  Future<void> addSublistParticipant({
    required String accountId,
    required String listId,
    required String sublistId,
    required ClientRecord client,
  }) async {
    final email = client.email.trim().toLowerCase();
    final listRef = accounts.doc(accountId).collection('lists').doc(listId);
    final batch = _db.batch();
    batch.update(listRef.collection('sublists').doc(sublistId), {
      'participantClientIds': FieldValue.arrayUnion([client.id]),
      if (email.isNotEmpty) 'participantEmails': FieldValue.arrayUnion([email]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(listRef, {
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'add-sublist-client',
    );
  }

  Future<void> removeSublistParticipant({
    required String accountId,
    required String listId,
    required String sublistId,
    required ClientRecord client,
  }) async {
    final email = client.email.trim().toLowerCase();
    final listRef = accounts.doc(accountId).collection('lists').doc(listId);
    final batch = _db.batch();
    batch.update(listRef.collection('sublists').doc(sublistId), {
      'participantClientIds': FieldValue.arrayRemove([client.id]),
      if (email.isNotEmpty)
        'participantEmails': FieldValue.arrayRemove([email]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(listRef, {
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'remove-sublist-client',
    );
  }

  Future<void> deleteSublist({
    required FinancialAccount account,
    required ExpenseListRecord list,
    required SublistRecord sublist,
  }) async {
    if (account.ownerUid != uid) throw StateError('الحذف لمالك الحساب فقط');
    final root = accounts.doc(account.id);
    final ref = root
        .collection('lists')
        .doc(list.id)
        .collection('sublists')
        .doc(sublist.id);
    if (!(await ref.get()).exists) return;
    await _runFinancialTransaction('lockSublistDeletion', (tx) async {
      if ((await tx.get(ref)).exists) tx.update(ref, {'deleting': true});
    });
    final expenses = await root
        .collection('expenses')
        .where('listId', isEqualTo: list.id)
        .where('sublistId', isEqualTo: sublist.id)
        .get();
    for (final doc in expenses.docs) {
      await deleteExpense(
          accountId: account.id,
          list: list,
          expense: ExpenseRecordMapper.fromDoc(doc));
    }
    await _deleteListReceipts(ReceiptScope.accountSublist(
        accountId: account.id, listId: list.id, sublistId: sublist.id));
    await _runFinancialTransaction('finishSublistDeletion', (tx) async {
      final current = await tx.get(ref);
      if (!current.exists) return;
      if (numberFrom(current.data()?['total']).abs() > 0.000001) {
        throw StateError('لم يكتمل حذف العناصر؛ أعد المحاولة');
      }
      tx.delete(ref);
    });
  }

  Future<void> reorderSublists({
    required String accountId,
    required String listId,
    required List<String> orderedSublistIds,
  }) async {
    if (orderedSublistIds.isEmpty) return;
    final collection = accounts
        .doc(accountId)
        .collection('lists')
        .doc(listId)
        .collection('sublists');
    final batch = _db.batch();
    for (final entry in orderedSublistIds.indexed) {
      batch.update(collection.doc(entry.$2), {
        'sortOrder': entry.$1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.update(accounts.doc(accountId).collection('lists').doc(listId), {
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _completeOfflineFirst(
      batch.commit(),
      operation: 'reorder-sublists',
    );
  }

  Stream<List<ExpenseRecord>> watchExpenses({
    required String accountId,
    required String listId,
    String? sublistId,
    required AppUserProfile profile,
    bool isAccountOwner = false,
  }) async* {
    Query<Map<String, dynamic>> query = accounts
        .doc(accountId)
        .collection('expenses')
        .where('listId', isEqualTo: listId)
        .where('sublistId', isEqualTo: sublistId ?? '');
    if (!isAccountOwner) {
      query = query.where('createdByUid', isEqualTo: profile.uid);
    }
    final cacheKey = _sessionCacheKey(
        'expenses:$accountId:$listId:${sublistId ?? 'root'}:${isAccountOwner ? 'owner' : profile.uid}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield sortExpensesByCreation(
        cached.map(
          (map) => ExpenseRecordMapper.fromMap(map['_id'] as String, map),
        ),
      );
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield sortExpensesByCreation(
        snapshot.docs.map(ExpenseRecordMapper.fromDoc),
      );
    }
  }

  Stream<double> watchVisibleListTotal({
    required FinancialAccount account,
    required ExpenseListRecord list,
    required AppUserProfile profile,
  }) {
    if (account.ownerUid == profile.uid) {
      return Stream.value(list.total);
    }
    return watchListExpenses(
      accountId: account.id,
      listId: list.id,
      profile: profile,
    ).map(
      (expenses) => calculateClientVisibleListTotal(
        visibleExpenses: expenses,
      ),
    );
  }

  Stream<List<ExpenseRecord>> watchListExpenses({
    required String accountId,
    required String listId,
    required AppUserProfile profile,
    bool isAccountOwner = false,
  }) async* {
    Query<Map<String, dynamic>> query = accounts
        .doc(accountId)
        .collection('expenses')
        .where('listId', isEqualTo: listId);
    if (!isAccountOwner) {
      query = query.where('createdByUid', isEqualTo: profile.uid);
    }
    final cacheKey = _sessionCacheKey(
        'list-expenses:$accountId:$listId:${isAccountOwner ? 'owner' : profile.uid}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield sortExpensesByCreation(
        cached.map(
          (map) => ExpenseRecordMapper.fromMap(map['_id'] as String, map),
        ),
      );
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield sortExpensesByCreation(
        snapshot.docs.map(ExpenseRecordMapper.fromDoc),
      );
    }
  }

  Stream<Map<String, double>> watchVisibleListTotals({
    required FinancialAccount account,
    required List<ExpenseListRecord> lists,
    required AppUserProfile profile,
  }) {
    if (lists.isEmpty) return Stream.value(const <String, double>{});
    final totals = <String, double>{};
    late final StreamController<Map<String, double>> controller;
    late final List<StreamSubscription<double>> subscriptions;

    void addError(Object error, StackTrace stackTrace) {
      if (!controller.isClosed) controller.addError(error, stackTrace);
    }

    controller = StreamController<Map<String, double>>(
      onListen: () {
        subscriptions = lists
            .map(
              (list) => watchVisibleListTotal(
                account: account,
                list: list,
                profile: profile,
              ).listen(
                (total) {
                  totals[list.id] = total;
                  if (totals.length == lists.length && !controller.isClosed) {
                    controller.add(Map.unmodifiable(totals));
                  }
                },
                onError: addError,
              ),
            )
            .toList();
      },
      onCancel: () async {
        await Future.wait(
          subscriptions.map((subscription) => subscription.cancel()),
        );
      },
    );
    return controller.stream;
  }

  Future<ExpenseListRecord?> loadListsForClientFunding(
      String accountId, String listId) async {
    final snapshot = await _readDocumentCacheFirst(
      accounts.doc(accountId).collection('lists').doc(listId),
    );
    return snapshot.exists ? ExpenseListRecordMapper.fromDoc(snapshot) : null;
  }

  Future<List<ClientRecord>> loadClientForUser(
      String accountId, String userUid) async {
    final query = accounts
        .doc(accountId)
        .collection('clients')
        .where('uid', isEqualTo: userUid);
    QuerySnapshot<Map<String, dynamic>>? snapshot;
    try {
      final cached = await query.get(const GetOptions(source: Source.cache));
      if (cached.docs.isNotEmpty) snapshot = cached;
    } on FirebaseException {
      // The server read below hydrates a first-time client session.
    }
    snapshot ??= await query.get().timeout(const Duration(seconds: 3));
    return snapshot.docs.map(ClientRecord.fromDoc).toList();
  }

  Future<void> _validateExpenseClient(
    _LedgerTransaction transaction,
    DocumentReference<Map<String, dynamic>> accountRef,
    ExpenseListRecord list, {
    String? sublistId,
    String? clientId,
    String? previousClientId,
  }) async {
    if (clientId == null || clientId.isEmpty) return;
    final clientDoc =
        await transaction.get(accountRef.collection('clients').doc(clientId));
    if (!clientDoc.exists) throw StateError('العميل لم يعد موجودًا');
    final client = ClientRecord.fromDoc(clientDoc);
    final account = await transaction.get(accountRef);
    if (account.data()?['ownerUid'] != uid && client.uid != uid) {
      throw StateError('لا يمكنك تسجيل مصروف على سلفة عميل آخر');
    }
    var assigned = expenseListIncludesClient(list, client);
    if (sublistId != null && sublistId.isNotEmpty) {
      final sublistDoc = await transaction.get(accountRef
          .collection('lists')
          .doc(list.id)
          .collection('sublists')
          .doc(sublistId));
      if (sublistDoc.exists) {
        final sublist = SublistRecord.fromDoc(sublistDoc);
        if (sublist.participantClientIds.isNotEmpty ||
            sublist.participantEmails.isNotEmpty) {
          assigned = sublistIncludesClient(sublist, client);
        }
      }
    }
    if (!assigned && previousClientId != clientId) {
      throw StateError('العميل غير مضاف إلى هذه القائمة');
    }
  }

  Future<void> addExpense({
    required String accountId,
    required ExpenseListRecord list,
    String? sublistId,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
    String? treasuryId,
    String? clientId,
    String partySide = 'عليه',
    bool usePersonalTreasury = false,
  }) async {
    if (!unitPrice.isFinite ||
        !quantity.isFinite ||
        unitPrice <= 0 ||
        quantity <= 0 ||
        !(unitPrice * quantity).isFinite) {
      throw ArgumentError('أدخل سعراً وكمية صالحين');
    }
    final total = unitPrice * quantity;
    final accountRef = accounts.doc(accountId);
    final listRef = accountRef.collection('lists').doc(list.id);
    final expenseRef = accountRef.collection('expenses').doc();
    final operationRef = accountRef.collection('operations').doc();
    if (treasuryId == null && usePersonalTreasury) {
      treasuryId = (await _ensureUserTreasury(accountId)).id;
    }
    final treasuryRef = treasuryId == null ? null : accountRef.collection('treasuries').doc(treasuryId);
    await _runFinancialTransaction('addExpense', (batch) async {
      final storedList = await batch.get(listRef);
      if (!storedList.exists) throw StateError('القائمة لم تعد موجودة');
      if (storedList.data()?['deleting'] == true) {
        throw StateError('القائمة قيد الحذف');
      }
      final list = ExpenseListRecordMapper.fromDoc(storedList);
      await _validateExpenseClient(batch, accountRef, list,
          sublistId: sublistId, clientId: clientId);
      if (list.kind == ListKind.private &&
          treasuryRef == null &&
          (clientId == null || clientId.isEmpty)) {
        throw StateError('اختر الصندوق الذي يُستقطع منه المصروف');
      }
      if (treasuryRef != null) {
        final treasury = await batch.get(treasuryRef);
        if (!treasury.exists) {
          throw StateError('الصندوق غير موجود');
        }
      }
      if (sublistId != null && sublistId.isNotEmpty) {
        final sublist =
            await batch.get(listRef.collection('sublists').doc(sublistId));
        if (!sublist.exists || sublist.data()?['deleting'] == true) {
          throw StateError('القائمة الفرعية غير متاحة أو قيد الحذف');
        }
      }
      batch.set(expenseRef, {
        'itemName': itemName.trim(),
        'unitPrice': unitPrice,
        'quantity': quantity,
        'total': total,
        'date': Timestamp.fromDate(date),
        'listId': list.id,
        'sublistId': sublistId ?? '',
        'kind': list.kind.name,
        'createdByUid': uid,
        'clientId': clientId,
        'treasuryId': treasuryId,
        'partySide': partySide,
        'settled': false,
        'operationId': operationRef.id,
        'createdAt': Timestamp.now(),
      });
      batch.update(listRef, {
        'total': FieldValue.increment(total),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (sublistId != null) {
        batch.update(listRef.collection('sublists').doc(sublistId), {
          'lastExpenseId': expenseRef.id,
          'total': FieldValue.increment(total),
        });
      }
      if (list.kind == ListKind.regular) {
        batch.update(accountRef, {
          'totalExpenses': FieldValue.increment(total),
        });
      }
      if (treasuryRef != null) {
        batch.update(treasuryRef, {
          'balance': _BalanceDelta(-total),
        });
      }
      batch.set(operationRef, {
        'title': 'إضافة $itemName',
        'amount': total,
        'type': 'debit',
        'source': list.kind == ListKind.private ? 'مصروف خاص' : list.name,
        'createdByUid': uid,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Reclassifies one purchase without creating another charge or changing money.
  @override
  Future<void> moveExpense({
    String? accountId,
    required String expenseId,
    required String sourceListId,
    required String destinationListId,
  }) async {
    if (sourceListId == destinationListId) {
      throw ArgumentError('اختر قائمة أخرى');
    }
    final actor = uid;
    final root = accountId == null
        ? users.doc(actor).collection('wallets').doc('personal')
        : accounts.doc(accountId);
    final expenseRef = root.collection('expenses').doc(expenseId);
    final sourceRef = root.collection('lists').doc(sourceListId);
    final destinationRef = root.collection('lists').doc(destinationListId);
    await _runFinancialTransaction('moveExpense', (transaction) async {
      final purchase = await transaction.get(expenseRef);
      if (!purchase.exists) throw StateError('العملية لم تعد موجودة');
      final data = purchase.data()!;
      if (data['listId'] != sourceListId) {
        throw StateError('تغيّر مكان العملية؛ حدّث القائمة قبل المحاولة');
      }
      final source = await transaction.get(sourceRef);
      final destination = await transaction.get(destinationRef);
      if (source.data()?['deleting'] == true ||
          destination.data()?['deleting'] == true) {
        throw StateError('إحدى القائمتين قيد الحذف');
      }
      if (!source.exists || !destination.exists) {
        throw StateError('إحدى القائمتين لم تعد موجودة');
      }
      if (accountId != null) {
        final account = await transaction.get(root);
        if (account.data()?['ownerUid'] != actor &&
            data['createdByUid'] != actor) {
          throw StateError('لا يمكنك نقل مشتريات مستخدم آخر');
        }
      }
      final kind = source.data()?['kind'] ?? 'regular';
      if (kind != (destination.data()?['kind'] ?? 'regular') ||
          kind != (data['kind'] ?? 'regular')) {
        throw StateError('اختر قائمة من نوع القائمة الحالية نفسه');
      }
      final total = numberFrom(data['total']);
      if (!total.isFinite || total <= 0) {
        throw StateError('مبلغ العملية غير صالح');
      }
      final sublistId = data['sublistId'] as String? ?? '';
      final sublistRef = accountId != null && sublistId.isNotEmpty
          ? sourceRef.collection('sublists').doc(sublistId)
          : null;
      if (sublistRef != null && !(await transaction.get(sublistRef)).exists) {
        throw StateError('القائمة الفرعية الأصلية لم تعد موجودة');
      }
      final entryId =
          data[accountId == null ? 'walletTransactionId' : 'operationId']
              as String?;
      final entryRef = entryId == null || entryId.isEmpty
          ? null
          : root
              .collection(accountId == null ? 'transactions' : 'operations')
              .doc(entryId);
      if (entryRef != null && !(await transaction.get(entryRef)).exists) {
        throw StateError('سجل العملية المرتبط غير موجود');
      }
      transaction.update(expenseRef, {
        'listId': destinationListId,
        'sublistId': '',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(sourceRef, {
        'total': FieldValue.increment(-total),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(destinationRef, {
        'total': FieldValue.increment(total),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (sublistRef != null) {
        transaction.update(sublistRef, {'total': FieldValue.increment(-total), 'lastExpenseId': expenseRef.id});
      }
      if (entryRef != null) {
        transaction.update(entryRef, {
          if (accountId == null) 'listId': destinationListId,
          'source':
              kind == 'private' ? 'مصروف خاص' : destination.data()!['name'],
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> updateExpense({
    required String accountId,
    required ExpenseListRecord list,
    required ExpenseRecord expense,
    String? sublistId,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
    String? treasuryId,
    String? clientId,
    required String partySide,
  }) async {
    final normalizedName = itemName.trim();
    final newTotal = unitPrice * quantity;
    if (normalizedName.isEmpty) throw Exception('أدخل تفاصيل المنتج');
    if (!unitPrice.isFinite ||
        !quantity.isFinite ||
        !newTotal.isFinite ||
        unitPrice <= 0 ||
        quantity <= 0 ||
        newTotal <= 0) {
      throw Exception('أدخل السعر والعدد بصورة صحيحة');
    }

    final accountRef = accounts.doc(accountId);
    final listRef = accountRef.collection('lists').doc(list.id);
    final expenseRef = accountRef.collection('expenses').doc(expense.id);
    await _runFinancialTransaction('updateExpense', (batch) async {
      final snapshot = await batch.get(expenseRef);
      if (!snapshot.exists) throw StateError('المصروف لم يعد موجوداً');
      if (snapshot.data()?['listId'] != listRef.id) {
        throw StateError('تم نقل العملية؛ حدّث القائمة');
      }
      final expense = ExpenseRecordMapper.fromDoc(snapshot);
      final storedList = await batch.get(listRef);
      if (!storedList.exists) throw StateError('القائمة لم تعد موجودة');
      if (storedList.data()?['deleting'] == true) {
        throw StateError('القائمة قيد الحذف');
      }
      final list = ExpenseListRecordMapper.fromDoc(storedList);
      final sublistId = snapshot.data()?['sublistId'] as String?;
      final effectiveClientId =
          expense.settled ? expense.clientId : clientId ?? expense.clientId;
      await _validateExpenseClient(batch, accountRef, list,
          sublistId: sublistId,
          clientId: effectiveClientId,
          previousClientId: expense.clientId);
      final oldTreasuryId = expense.treasuryId;
      final effectiveTreasuryId =
          expense.settled ? oldTreasuryId : treasuryId ?? oldTreasuryId;
      final oldTreasury = oldTreasuryId == null || oldTreasuryId.isEmpty
          ? null
          : accountRef.collection('treasuries').doc(oldTreasuryId);
      final newTreasury =
          effectiveTreasuryId == null || effectiveTreasuryId.isEmpty
              ? null
              : accountRef.collection('treasuries').doc(effectiveTreasuryId);

      final oldTotal = expense.total;
      final settled = expense.settled;
      if (!settled) {
        if (list.kind == ListKind.private &&
            newTreasury == null &&
            (effectiveClientId == null || effectiveClientId.isEmpty)) {
          throw Exception('اختر الصندوق الذي يُستقطع منه المصروف');
        }
        if (newTreasury != null) {
          final newTreasurySnapshot = await batch.get(newTreasury);
          if (!newTreasurySnapshot.exists) {
            throw StateError('الصندوق غير موجود');
          }
        }
      }

      final delta = newTotal - oldTotal;
      batch.update(expenseRef, {
        'itemName': normalizedName,
        'unitPrice': unitPrice,
        'quantity': quantity,
        'total': newTotal,
        'date': Timestamp.fromDate(date),
        'partySide': partySide,
        'treasuryId': effectiveTreasuryId,
        'clientId': effectiveClientId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(listRef, {
        if (delta != 0) 'total': FieldValue.increment(delta),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (delta != 0 && sublistId != null && sublistId.isNotEmpty) {
        batch.update(
          listRef.collection('sublists').doc(sublistId),
          {'total': FieldValue.increment(delta), 'lastExpenseId': expenseRef.id},
        );
      }
      if (delta != 0 && list.kind == ListKind.regular) {
        batch.update(accountRef, {
          'totalExpenses': FieldValue.increment(delta),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (!settled) {
        if (oldTreasury?.path == newTreasury?.path) {
          if (delta != 0 && newTreasury != null) {
            batch.update(
              newTreasury,
              {'balance': _BalanceDelta(-delta)},
            );
          }
        } else {
          if (oldTreasury != null) {
            batch.update(
              oldTreasury,
              {'balance': _BalanceDelta(oldTotal)},
            );
          }
          if (newTreasury != null) {
            batch.update(newTreasury, {'balance': _BalanceDelta(-newTotal)});
          }
        }
      }

      final operationId = expense.operationId;
      if (operationId != null && operationId.isNotEmpty) {
        batch.update(
          accountRef.collection('operations').doc(operationId),
          {
            'title': 'إضافة $normalizedName',
            'amount': newTotal,
            'source': list.kind == ListKind.private ? 'مصروف خاص' : list.name,
            'date': Timestamp.fromDate(date),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
    });
  }

  Future<void> settlePrivateExpense(
      String accountId, ExpenseRecord expense) async {
    final accountRef = accounts.doc(accountId);
    final expenseRef = accountRef.collection('expenses').doc(expense.id);
    final settlementOperation = accountRef.collection('operations').doc();
    final actor = uid;
    await _runFinancialTransaction('settlePrivateExpense', (batch) async {
      final snapshot = await batch.get(expenseRef);
      if (!snapshot.exists) return;
      final stored = ExpenseRecordMapper.fromDoc(snapshot);
      if (stored.settled) return;
      batch.update(expenseRef, {
        'settled': true,
        'settledAt': FieldValue.serverTimestamp(),
      });
      final storedTreasuryId = stored.treasuryId;
      if (storedTreasuryId != null && storedTreasuryId.isNotEmpty) {
        batch.update(
          accountRef.collection('treasuries').doc(storedTreasuryId),
          {'balance': _BalanceDelta(stored.total)},
        );
      }
      batch.set(settlementOperation, {
        'title': 'تسديد ${stored.itemName}',
        'amount': stored.total,
        'type': 'credit',
        'source': 'تسديد مصروف خاص',
        'createdByUid': actor,
        'date': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteExpense({
    required String accountId,
    required ExpenseListRecord list,
    required ExpenseRecord expense,
    String? sublistId,
  }) async {
    final accountRef = accounts.doc(accountId);
    final expenseRef = accountRef.collection('expenses').doc(expense.id);
    final listRef = accountRef.collection('lists').doc(list.id);
    await _runFinancialTransaction('deleteExpense', (batch) async {
      final snapshot = await batch.get(expenseRef);
      if (!snapshot.exists) return;
      if (snapshot.data()?['listId'] != listRef.id) {
        throw StateError('تم نقل العملية؛ حدّث القائمة');
      }
      final expense = ExpenseRecordMapper.fromDoc(snapshot);
      final storedList = await batch.get(listRef);
      if (!storedList.exists) throw StateError('القائمة لم تعد موجودة');
      final list = ExpenseListRecordMapper.fromDoc(storedList);
      final sublistId = snapshot.data()?['sublistId'] as String?;
      batch.delete(expenseRef);
      batch.update(accountRef.collection('lists').doc(list.id), {
        'total': FieldValue.increment(-expense.total),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (sublistId != null && sublistId.isNotEmpty) {
        batch.update(
          accountRef
              .collection('lists')
              .doc(list.id)
              .collection('sublists')
              .doc(sublistId),
          {'total': FieldValue.increment(-expense.total), 'lastExpenseId': expenseRef.id},
        );
      }
      if (list.kind == ListKind.regular) {
        batch.update(accountRef, {
          'totalExpenses': FieldValue.increment(-expense.total),
        });
      }
      if (expense.treasuryId != null &&
          expense.treasuryId!.isNotEmpty &&
          !expense.settled) {
        batch.update(
          accountRef.collection('treasuries').doc(expense.treasuryId),
          {'balance': _BalanceDelta(expense.total)},
        );
      }
      if (expense.operationId != null && expense.operationId!.isNotEmpty) {
        batch.delete(
          accountRef.collection('operations').doc(expense.operationId),
        );
      }
    });
  }

  /// Financial input forms can render cached choices immediately. The actual
  /// balance is still validated from a fresh snapshot inside the transaction.
  Future<List<TreasuryRecord>> loadTreasuriesForExpense(String accountId,
          {String? ownerUid}) =>
      watchTreasuries(accountId, ownerUid: ownerUid).first;

  @override
  Stream<List<TreasuryRecord>> watchTreasuries(String accountId,
      {String? ownerUid}) async* {
    Query<Map<String, dynamic>> query =
        accounts.doc(accountId).collection('treasuries');
    if (ownerUid != null) {
      query = query.where('ownerUid', isEqualTo: ownerUid);
    }
    final cacheKey =
        _sessionCacheKey('treasuries:$accountId:${ownerUid ?? 'all'}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield cached
          .map((map) => TreasuryRecordMapper.fromMap(map['_id'] as String, map))
          .toList();
    }
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield snapshot.docs.map(TreasuryRecordMapper.fromDoc).toList();
    }
  }

  Future<String> createTreasury(String accountId, String name) async {
    final ref = accounts.doc(accountId).collection('treasuries').doc();
    await _completeOfflineFirst(
      ref.set({
        'name': name.trim(),
        'ownerUid': uid,
        'balance': 0,
        'createdAt': FieldValue.serverTimestamp(),
      }),
      operation: 'create-treasury',
    );
    return ref.id;
  }

  Future<void> addTreasuryMoney({
    required String accountId,
    required String treasuryId,
    required double amount,
    required String source,
    required DateTime date,
    String? senderEmail,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('أدخل مبلغاً صحيحاً');
    }
    final treasury =
        accounts.doc(accountId).collection('treasuries').doc(treasuryId);
    final operation = accounts.doc(accountId).collection('operations').doc();
    final tx = treasury.collection('transactions').doc();
    await _runFinancialTransaction('addTreasuryMoney', (batch) async {
      if (!(await batch.get(treasury)).exists) {
        throw StateError('الصندوق لم يعد موجوداً');
      }
      batch.update(treasury, {'balance': _BalanceDelta(amount)});
      final data = {
        'title': 'إضافة إلى الصندوق',
        'category': 'treasury_deposit',
        'treasuryId': treasuryId,
        'amount': amount,
        'type': 'credit',
        'source': source.trim(),
        'senderEmail': senderEmail?.trim().toLowerCase(),
        'createdByUid': uid,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      };
      batch.set(tx, data);
      batch.set(operation, data);
    });
  }

  Future<DocumentReference<Map<String, dynamic>>> _ensureUserTreasury(
      String accountId) async {
    final accountRef = accounts.doc(accountId);
    final query = accountRef
        .collection('treasuries')
        .where('ownerUid', isEqualTo: uid)
        .limit(1);
    QuerySnapshot<Map<String, dynamic>>? snapshot;
    try {
      snapshot = await query.get(const GetOptions(source: Source.cache));
    } on FirebaseException {
      snapshot = null;
    }
    if (snapshot == null || snapshot.docs.isEmpty) {
      try {
        snapshot = await query.get().timeout(const Duration(seconds: 2));
      } on FirebaseException {
        snapshot = null;
      } on TimeoutException {
        snapshot = null;
      }
    }
    if (snapshot != null && snapshot.docs.isNotEmpty) {
      return snapshot.docs.first.reference;
    }
    final treasury = _memberTreasury(accountRef, uid);
    await _runFinancialTransaction('_ensureUserTreasury', (transaction) async {
      final existing = await transaction.get(treasury);
      if (existing.exists) return;
      transaction.set(treasury, {
        'name': 'الصندوق الرئيسي',
        'ownerUid': uid,
        'balance': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    return treasury;
  }

  Future<bool> _ensureWalletDataVersion() async {
    if (currentUser == null) return false;
    final wallet = users.doc(uid).collection('wallets').doc('personal');
    final cached = await _readDocumentCacheFirst(wallet);
    if ((cached.data()?['dataVersion'] as int? ?? 0) >= 2) return false;
    // Re-read online before initializing. An absent/stale cache must never
    // overwrite an existing balance, including balances from older versions.
    await _runFinancialTransaction('_ensureWalletDataVersion',
        (transaction) async {
      final current = await transaction.get(wallet);
      if ((current.data()?['dataVersion'] as int? ?? 0) >= 2) return;
      final metadata = <String, dynamic>{
        'dataVersion': 2,
        'updatedAt': FieldValue.serverTimestamp()
      };
      if (current.exists) {
        transaction.update(wallet, metadata);
      } else {
        transaction.set(wallet, {'balance': 0, ...metadata});
      }
    });
    return false;
  }

  @override
  Stream<double> watchWalletBalance() => _WalletBalanceData(this).watchWalletBalance();
  @override
  Future<void> addWalletMoney({
    required double amount,
    required String source,
    required DateTime date,
  }) => _WalletBalanceData(this).addWalletMoney(amount:amount, source:source, date:date);
  @override
  Future<void> transferTreasuryWallet({
    required String accountId,
    required String treasuryId,
    required double amount,
    required bool toWallet,
    String? operationId,
  }) => _WalletTransferData(this).transferTreasuryWallet(accountId:accountId, treasuryId:treasuryId, amount:amount, toWallet:toWallet, operationId:operationId);
  @override
  Stream<List<WalletTransactionRecord>> watchWalletTransactions() => _WalletTransferData(this).watchWalletTransactions();
  @override
  Future<void> deleteWalletTransaction(
      WalletTransactionRecord requestedEntry) => _WalletTransferData(this).deleteWalletTransaction(requestedEntry);
  @override
  Stream<List<ExpenseListRecord>> watchWalletLists({bool archived = false}) => _WalletPurchaseData(this).watchWalletLists(archived: archived);
  @override
  Future<void> setWalletListArchived(String listId, bool archived) => users.doc(uid).collection('wallets').doc('personal').collection('lists').doc(listId).update({'archived': archived});
  @override
  Future<void> resetWalletBalance() => _WalletBalanceData(this).resetWalletBalance();
  @override
  Future<String> createWalletList(String name) => _WalletPurchaseData(this).createWalletList(name);
  @override
  Future<void> updateWalletListName({
    required String listId,
    required String name,
  }) => _WalletPurchaseData(this).updateWalletListName(listId:listId, name:name);
  @override
  Stream<List<ExpenseRecord>> watchWalletExpenses(String listId) => _WalletPurchaseData(this).watchWalletExpenses(listId);
  @override
  Future<void> reorderWalletLists({
    required List<String> orderedIds,
  }) => _WalletPurchaseData(this).reorderWalletLists(orderedIds:orderedIds);
  @override
  Future<void> updateWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  }) => _WalletPurchaseData(this).updateWalletExpense(list:list, expense:expense, itemName:itemName, unitPrice:unitPrice, quantity:quantity, date:date);
  @override
  Future<void> addWalletExpense({
    required ExpenseListRecord list,
    required String itemName,
    required double unitPrice,
    required double quantity,
    required DateTime date,
  }) => _WalletPurchaseData(this).addWalletExpense(list:list, itemName:itemName, unitPrice:unitPrice, quantity:quantity, date:date);
  @override
  Future<void> deleteWalletExpense({
    required ExpenseListRecord list,
    required ExpenseRecord expense,
  }) => _WalletPurchaseData(this).deleteWalletExpense(list:list, expense:expense);
  @override
  Future<void> deleteWalletList(ExpenseListRecord list) => _WalletPurchaseData(this).deleteWalletList(list);

  Future<void> addAdvance({
    required String accountId,
    required String clientId,
    required String clientName,
    required double amount,
    required String source,
    required DateTime date,
  }) async {
    if (!amount.isFinite || amount <= 0) throw Exception('أدخل مبلغًا صحيحًا');
    final accountRef = accounts.doc(accountId);
    final treasury = await _ensureUserTreasury(accountId);
    final ref = accountRef.collection('advances').doc();
    final operation = accountRef.collection('operations').doc();
    await _runFinancialTransaction('addAdvance', (batch) async {
      final client = await batch.get(
        accountRef.collection('clients').doc(clientId),
      );
      if (!client.exists) throw Exception('العميل غير موجود');
      final clientUid = client.data()?['uid'] as String?;
      final clientEmail =
          (client.data()?['email'] as String? ?? '').trim().toLowerCase();
      final treasurySnapshot = await batch.get(treasury);
      final treasuryBalance = numberFrom(treasurySnapshot.data()?['balance']);
      if (!treasurySnapshot.exists || treasuryBalance < amount) {
        throw Exception('رصيد الصندوق غير كافٍ');
      }
      final account = await batch.get(accountRef);
      final canCreditRecipientNow = account.data()?['ownerUid'] == uid;
      batch.update(treasury, {'balance': _BalanceDelta(-amount)});
      DocumentReference<Map<String, dynamic>>? clientTreasury;
      if (canCreditRecipientNow && clientUid != null && clientUid.isNotEmpty) {
        clientTreasury = _memberTreasury(accountRef, clientUid);
        batch.set(
          clientTreasury,
          {
            'name': 'الصندوق الرئيسي',
            'ownerUid': clientUid,
            'balance': _BalanceDelta(amount),
            'createdAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      }
      batch.set(ref, {
        'clientId': clientId,
        'clientName': clientName,
        'clientUid': clientUid,
        'clientEmail': clientEmail,
        'amount': amount,
        'source': source.trim(),
        'direction': 'granted',
        'treasuryId': treasury.id,
        'operationId': operation.id,
        'date': Timestamp.fromDate(date),
        'createdByUid': uid,
        if (clientTreasury != null) ...{
          'creditedTreasuryUid': clientUid,
          'clientTreasuryId': clientTreasury.id,
          'creditedAt': FieldValue.serverTimestamp(),
        },
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(operation, {
        'title': 'سلفة إلى $clientName',
        'amount': amount,
        'type': 'debit',
        'category': 'advance_granted',
        'source': source.trim(),
        'clientId': clientId,
        'treasuryId': treasury.id,
        'createdByUid': uid,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> addReceivedAdvance({
    required String accountId,
    required String personOrSource,
    required double amount,
    required DateTime date,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('أدخل مبلغاً صحيحاً');
    }
    final accountRef = accounts.doc(accountId);
    final treasury = await _ensureUserTreasury(accountId);
    final advance = accountRef.collection('advances').doc();
    final operation = accountRef.collection('operations').doc();
    final transaction = treasury.collection('transactions').doc();
    await _runFinancialTransaction('addReceivedAdvance', (batch) async {
      if (!(await batch.get(treasury)).exists) {
        throw StateError('الصندوق لم يعد موجوداً');
      }

      batch.update(treasury, {'balance': _BalanceDelta(amount)});

      batch.set(advance, {
        'personOrSource': personOrSource.trim(),
        'amount': amount,
        'direction': 'received',
        'clientUid': uid,
        'treasuryId': treasury.id,
        'operationId': operation.id,
        'transactionId': transaction.id,
        'date': Timestamp.fromDate(date),
        'createdByUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      final operationData = {
        'title': 'سلفة مستلمة',
        'amount': amount,
        'type': 'credit',
        'category': 'advance_received',
        'source': personOrSource.trim(),
        'createdByUid': uid,
        'date': Timestamp.fromDate(date),
        'createdAt': FieldValue.serverTimestamp(),
      };
      batch.set(operation, operationData);
      batch.set(transaction, operationData);
    });
  }

  Future<void> updateAdvance({
    required String accountId,
    required MoneyOperation advance,
    required String personOrSource,
    required double amount,
    required DateTime date,
  }) async {
    if (!amount.isFinite || amount <= 0) throw Exception('أدخل مبلغًا صحيحًا');
    final accountRef = accounts.doc(accountId);
    final advanceRef = accountRef.collection('advances').doc(advance.id);
    await _runFinancialTransaction('updateAdvance', (batch) async {
      final snapshot = await batch.get(advanceRef);
      if (!snapshot.exists) throw Exception('السلفة غير موجودة');
      final data = snapshot.data()!;
      if (data['fundClosureId'] != null) throw Exception('لا يمكن تعديل حركة تقفيل');
      final oldAmount = numberFrom(data['amount']);
      final direction = data['direction'] as String? ?? 'granted';
      final storedTreasuryId = data['treasuryId'] as String?;
      DocumentReference<Map<String, dynamic>>? treasury;
      if (storedTreasuryId != null && storedTreasuryId.isNotEmpty) {
        treasury = accountRef.collection('treasuries').doc(storedTreasuryId);
      } else if (direction == 'received') {
        throw StateError('السلفة القديمة تحتاج مراجعة ربط الصندوق');
      }
      final operationId = data['operationId'] as String?;
      final transactionId = data['transactionId'] as String?;
      final delta =
          direction == 'received' ? amount - oldAmount : oldAmount - amount;
      if (treasury != null) {
        final treasuryDoc = await batch.get(treasury);
        final current = numberFrom(treasuryDoc.data()?['balance']);
        if (current + delta < 0) {
          throw Exception('رصيد الصندوق غير كافٍ');
        }
      }

      final clientTreasuryId = data['clientTreasuryId'] as String?;
      if (direction == 'granted' && clientTreasuryId != null) {
        final recipient = await batch
            .get(accountRef.collection('treasuries').doc(clientTreasuryId));
        final recipientDelta = amount - oldAmount;
        if (!recipient.exists ||
            numberFrom(recipient.data()?['balance']) + recipientDelta < 0) {
          throw StateError('رصيد المستلم لا يسمح بعكس هذه السلفة');
        }
      }
      if (treasury != null) {
        batch.update(treasury, {'balance': _BalanceDelta(delta)});
      }
      if (direction == 'granted' && clientTreasuryId != null) {
        batch.update(
          accountRef.collection('treasuries').doc(clientTreasuryId),
          {'balance': _BalanceDelta(amount - oldAmount)},
        );
      }
      batch.update(advanceRef, {
        if (direction == 'received')
          'personOrSource': personOrSource.trim()
        else
          'source': personOrSource.trim(),
        'amount': amount,
        'date': Timestamp.fromDate(date),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final historyData = {
        'amount': amount,
        'source': personOrSource.trim(),
        'date': Timestamp.fromDate(date),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (operationId != null) {
        batch.update(
          accountRef.collection('operations').doc(operationId),
          historyData,
        );
      }
      if (transactionId != null && treasury != null) {
        batch.update(
          treasury.collection('transactions').doc(transactionId),
          historyData,
        );
      }
    });
  }

  Future<void> deleteAdvance({
    required String accountId,
    required MoneyOperation advance,
  }) async {
    final accountRef = accounts.doc(accountId);
    final advanceRef = accountRef.collection('advances').doc(advance.id);
    await _runFinancialTransaction('deleteAdvance', (batch) async {
      final snapshot = await batch.get(advanceRef);
      if (!snapshot.exists) return;
      final data = snapshot.data()!;
      if (data['fundClosureId'] != null) throw Exception('لا يمكن حذف حركة تقفيل');
      final amount = numberFrom(data['amount']);
      final direction = data['direction'] as String? ?? 'granted';
      final storedTreasuryId = data['treasuryId'] as String?;
      DocumentReference<Map<String, dynamic>>? treasury;
      if (storedTreasuryId != null && storedTreasuryId.isNotEmpty) {
        treasury = accountRef.collection('treasuries').doc(storedTreasuryId);
      } else if (direction == 'received') {
        throw StateError('السلفة القديمة تحتاج مراجعة ربط الصندوق');
      }
      final operationId = data['operationId'] as String?;
      final transactionId = data['transactionId'] as String?;

      final clientTreasuryId = data['clientTreasuryId'] as String?;
      if (direction == 'granted' && clientTreasuryId != null) {
        final recipient = await batch
            .get(accountRef.collection('treasuries').doc(clientTreasuryId));
        final recipientDelta = -amount;
        if (!recipient.exists ||
            numberFrom(recipient.data()?['balance']) + recipientDelta < 0) {
          throw StateError('رصيد المستلم لا يسمح بعكس هذه السلفة');
        }
      }
      if (treasury != null) {
        final delta = direction == 'received' ? -amount : amount;
        final current = await batch.get(treasury);
        if (!current.exists ||
            numberFrom(current.data()?['balance']) + delta < 0) {
          throw StateError('رصيد الصندوق لا يسمح بحذف السلفة');
        }
        batch.update(treasury, {'balance': _BalanceDelta(delta)});
      }
      if (direction == 'granted' && clientTreasuryId != null) {
        batch.update(
          accountRef.collection('treasuries').doc(clientTreasuryId),
          {'balance': _BalanceDelta(-amount)},
        );
      }
      batch.delete(advanceRef);
      if (operationId != null) {
        batch.delete(accountRef.collection('operations').doc(operationId));
      }
      if (transactionId != null && treasury != null) {
        batch.delete(treasury.collection('transactions').doc(transactionId));
      }
    });
  }

  Stream<List<MoneyOperation>> watchReceivedAdvances(String accountId) async* {
    final query = accounts
        .doc(accountId)
        .collection('advances')
        .where('clientUid', isEqualTo: uid);
    final cacheKey = _sessionCacheKey('advances:$accountId:received:$uid');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) yield _mapAdvances(cached, received: true);
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield _mapAdvances(raw, received: true);
    }
  }

  Future<double> loadReceivedAdvancesTotal(String accountId) async {
    final snapshot = await accounts
        .doc(accountId)
        .collection('advances')
        .where('clientUid', isEqualTo: uid)
        .get();
    return snapshot.docs
        .where((doc) => doc.data()['direction'] == 'received')
        .fold<double>(
          0,
          (total, doc) => total + numberFrom(doc.data()['amount']),
        );
  }

  Stream<List<MoneyOperation>> watchTreasuryIncoming(String accountId) async* {
    final query = accounts
        .doc(accountId)
        .collection('advances')
        .where('clientUid', isEqualTo: uid);
    final cacheKey = _sessionCacheKey('advances:$accountId:incoming:$uid');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) yield _mapIncomingAdvances(cached);
    // Propagate cancellation immediately when the shared fund changes scope.
    yield* query.snapshots()
        .takeWhile((_) => _ownsCacheKey(cacheKey))
        .asyncMap((snapshot) async {
          final raw = snapshot.docs
              .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
              .toList();
          await _local.replaceCollection(cacheKey, raw);
          return raw;
        })
        .takeWhile((_) => _ownsCacheKey(cacheKey))
        .map(_mapIncomingAdvances);
  }

  Stream<List<MoneyOperation>> watchAdvances(String accountId,
      {String? clientId, String? clientUid, String? createdByUid}) async* {
    Query<Map<String, dynamic>> query =
        accounts.doc(accountId).collection('advances');
    if (clientId != null) {
      query = query.where('clientId', isEqualTo: clientId);
    } else if (clientUid != null) {
      query = query.where('clientUid', isEqualTo: clientUid);
    } else if (createdByUid != null) {
      query = query.where('createdByUid', isEqualTo: createdByUid);
    }
    final scope = clientId ?? clientUid ?? createdByUid ?? 'all';
    final cacheKey = _sessionCacheKey('advances:$accountId:granted:$scope');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) yield _mapAdvances(cached, received: false);
    await for (final snapshot in query.snapshots()) {
      if (!_ownsCacheKey(cacheKey)) return;
      final raw = snapshot.docs
          .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
          .toList();
      await _local.replaceCollection(cacheKey, raw);
      if (!_ownsCacheKey(cacheKey)) return;
      yield _mapAdvances(raw, received: false);
    }
  }

  List<MoneyOperation> _mapIncomingAdvances(
    List<Map<String, dynamic>> items,
  ) =>
      items.map((data) {
        final directlyReceived = data['direction'] == 'received';
        final source = directlyReceived
            ? data['personOrSource'] as String? ?? ''
            : data['source'] as String? ?? '';
        return MoneyOperation(
          id: data['_id'] as String,
          title: directlyReceived
              ? (data['personOrSource'] as String? ?? 'سلفة مستلمة')
              : 'سلفة مستلمة',
          amount: numberFrom(data['amount']),
          type: 'credit',
          date: dateFrom(data['date']),
          source: source,
          category: data['fundClosureId'] == null ? 'advance_received' : 'fund_transfer',
          direction: 'received',
          clientId: data['clientId'] as String?,
          treasuryId: data['clientTreasuryId'] as String? ??
              data['treasuryId'] as String?,
          createdByUid: data['createdByUid'] as String? ?? '',
        );
      }).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  List<MoneyOperation> _mapAdvances(
    List<Map<String, dynamic>> items, {
    required bool received,
  }) {
    final result = items.where((data) {
      final isReceived = data['direction'] == 'received';
      if (data['direction'] == 'fund_closure') return false;
      return received ? isReceived : !isReceived;
    }).map((data) {
      final source = received
          ? data['personOrSource'] as String? ?? ''
          : data['source'] as String? ?? '';
      return MoneyOperation(
        id: data['_id'] as String,
        title: received
            ? (data['personOrSource'] as String? ?? 'سلفة مستلمة')
            : (data['clientName'] as String? ?? 'سلفة ممنوحة'),
        amount: numberFrom(data['amount']),
        type: received ? 'credit' : 'debit',
        date: dateFrom(data['date']),
        source: source,
        category: received ? 'advance_received' : 'advance_granted',
        direction: received ? 'received' : 'granted',
        clientId: data['clientId'] as String?,
        treasuryId: data['treasuryId'] as String?,
        createdByUid: data['createdByUid'] as String? ?? '',
      );
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  Future<List<ExpenseRecord>> loadExpensesForList({
    required String accountId,
    required String listId,
    String? sublistId,
    String? createdByUid,
  }) async {
    Query<Map<String, dynamic>> query = accounts
        .doc(accountId)
        .collection('expenses')
        .where('listId', isEqualTo: listId);
    if (sublistId != null) {
      query = query.where('sublistId', isEqualTo: sublistId);
    }
    if (createdByUid != null) {
      query = query.where('createdByUid', isEqualTo: createdByUid);
    }
    final snapshot = await query.get();
    return sortExpensesByCreation(
      snapshot.docs.map(ExpenseRecordMapper.fromDoc),
    );
  }

  Future<List<SublistRecord>> loadSublistsForList({
    required String accountId,
    required String listId,
    String? createdByUid,
    String? participantEmail,
  }) async {
    Query<Map<String, dynamic>> query = accounts
        .doc(accountId)
        .collection('lists')
        .doc(listId)
        .collection('sublists');
    if (createdByUid != null) {
      final email = participantEmail?.trim().toLowerCase() ?? '';
      query = email.isEmpty ? query.where('createdByUid', isEqualTo: createdByUid) : query.where(Filter.or(Filter('createdByUid', isEqualTo: createdByUid), Filter('participantEmails', arrayContains: email)));
    }
    final snapshot = await query.get();
    return sortSublistsForDisplay(
      snapshot.docs.map(SublistRecord.fromDoc),
    );
  }

  Future<void> closeExpenseSummary({
    required String accountId,
    required double finalSummary,
  }) async {
    await _completeOfflineFirst(
      accounts.doc(accountId).update({
        'summaryClosed': true,
        'summaryClosedAt': FieldValue.serverTimestamp(),
        'finalSummary': finalSummary,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      operation: 'close-expense-summary',
    );
  }

  Stream<List<MoneyOperation>> watchRecentOperations(String accountId,
      {String? createdByUid}) async* {
    Query<Map<String, dynamic>> query =
        accounts.doc(accountId).collection('operations');
    if (createdByUid != null) {
      query = query.where('createdByUid', isEqualTo: createdByUid);
    }
    final cacheKey =
        _sessionCacheKey('operations:$accountId:${createdByUid ?? 'all'}');
    final cached = await _local.readCollection(cacheKey);
    if (!_ownsCacheKey(cacheKey)) return;
    if (cached.isNotEmpty) {
      yield _sortedOperations(cached
          .where(isVisibleOperation)
          .map((map) => MoneyOperation.fromMap(map['_id'] as String, map))
          .toList());
    }
    var limit = 30;
    while (_ownsCacheKey(cacheKey)) {
      await for (final snapshot in query.limit(limit).snapshots()) {
        if (!_ownsCacheKey(cacheKey)) return;
        final live =
            snapshot.docs.where((doc) => isVisibleOperation(doc.data())).take(30).toList();
        if (live.length < 30 && snapshot.docs.length == limit) {
          limit += 30;
          break;
        }
        final raw = live
            .map((doc) => <String, dynamic>{'_id': doc.id, ...doc.data()})
            .toList();
        await _local.replaceCollection(cacheKey, raw);
        if (!_ownsCacheKey(cacheKey)) return;
        yield _sortedOperations(
          live.map(MoneyOperation.fromDoc).toList(),
        );
      }
    }
  }

  List<MoneyOperation> _sortedOperations(List<MoneyOperation> items) =>
      items..sort((a, b) => b.date.compareTo(a.date));
}
