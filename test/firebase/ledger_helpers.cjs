const path=require('node:path');
const req=require('node:module').createRequire(path.resolve('tmp/receipt-rule-tools/package.json'));
const {doc,collection,serverTimestamp}=req('firebase/firestore');
function recordBalance(batch,db,rootPath,before,after,actor='owner',revision=1,extra={}) {
  const root=doc(db,rootPath),entry=doc(collection(db,rootPath+'/balance_entries'));
  const parts=rootPath.split('/');
  const accountId=parts[0]==='accounts'?parts[1]:'';
  const treasuryId=parts[0]==='accounts'?parts[3]:'';
  const sourceId='source_'+entry.id;
  const sourceType=parts[0]==='users'?'walletTransaction':after<before?'advance':'treasuryDeposit';
  const sourcePath=sourceType==='walletTransaction'?rootPath+'/transactions/'+sourceId:
    'accounts/'+accountId+'/'+(sourceType==='advance'?'advances':'operations')+'/'+sourceId;
  batch.set(doc(db,sourcePath),sourceType==='advance'?{createdByUid:actor,clientId:'c',amount:before-after,direction:'granted',treasuryId}:
    {createdByUid:actor,amount:after-before,type:sourceType==='walletTransaction'?'deposit':'credit',category:'treasury_deposit',treasuryId});
  batch.update(root,{balance:after,balanceRevision:revision,lastBalanceEntryId:entry.id});
  batch.set(entry,{actorUid:actor,previousBalance:before,balance:after,delta:after-before,
    revision,sourceType,sourceId,accountId,treasuryId,sourceUid:actor,jarId:'',operation:'test',references:[],createdAt:serverTimestamp(),...extra});
  return entry;
}
module.exports={recordBalance};
