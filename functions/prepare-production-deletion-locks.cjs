const fs=require('node:fs');
let source=fs.readFileSync('output/account-deletion-production-before.rules','utf8').replace(/\r\n/g,'\n');
const replacements=[
  ['function owns(accountId) {\n      return signedIn() &&','function owns(accountId) {\n      return signedIn() &&\n        !exists(/databases/$(database)/documents/_deletion_accounts/$(accountId)) &&'],
  ['allow create: if signedIn() && request.resource.data.ownerUid == uid();','allow create: if signedIn() &&\n        !exists(/databases/$(database)/documents/_deletion_accounts/$(accountId)) && request.resource.data.ownerUid == uid();']
];
const linkedStart=source.indexOf('function linked(accountId) {');
const linkedEnd=source.indexOf('\n    }',linkedStart);
if(linkedStart<0||linkedEnd<0)throw new Error('linked-rule-missing');
const linked=source.slice(linkedStart,linkedEnd);
source=source.slice(0,linkedStart)+linked.replace('return signedIn() &&','return signedIn() &&\n        !exists(/databases/$(database)/documents/_deletion_accounts/$(accountId)) &&')+source.slice(linkedEnd);
for(const [before,after] of replacements){
  if(source.split(before).length!==2)throw new Error('expected-rule-boundary-missing');
  source=source.replace(before,after);
}
fs.writeFileSync('output/account-deletion-production-locks.rules',source);
fs.writeFileSync('firebase.account-deletion-locks.json',JSON.stringify({firestore:{rules:'output/account-deletion-production-locks.rules'},emulators:{firestore:{host:'127.0.0.1',port:8180},ui:{enabled:false},singleProjectMode:true}},null,2));
console.log('Prepared production-compatible account locks only');
