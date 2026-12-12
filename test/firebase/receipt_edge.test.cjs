// Executes the actual Edge handler with controlled HTTP/storage dependencies.
const {readFileSync} = require('node:fs');
const {stripTypeScriptTypes} = require('node:module');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const {webcrypto: crypto} = require('node:crypto');
(async () => {
  const pair = await crypto.subtle.generateKey({name:'RSASSA-PKCS1-v1_5',modulusLength:2048,publicExponent:new Uint8Array([1,0,1]),hash:'SHA-256'},true,['sign','verify']);
  const jwk = {...await crypto.subtle.exportKey('jwk',pair.publicKey),kid:'test'};
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  const token = async uid => {
    const data=encode({alg:'RS256',kid:'test'})+'.'+encode({sub:uid,iss:'https://securetoken.google.com/sarfiyat-app',aud:'sarfiyat-app',iat:Math.floor(Date.now()/1000),exp:Math.floor(Date.now()/1000)+300});
    return data+'.'+Buffer.from(await crypto.subtle.sign('RSASSA-PKCS1-v1_5',pair.privateKey,new TextEncoder().encode(data))).toString('base64url');
  };
  let handler, access=true, revokeDuringUpload=false, owner='owner', uploader='alice', state='uploading', touched=0, downloadError=null;
  const png = new Uint8Array([137,80,78,71,13,10,26,10]);
  const storage={upload:async()=>{touched++;if(revokeDuringUpload)access=false;return {};},download:async()=>{touched++;return downloadError?{error:downloadError}:{data:new Blob([png],{type:'image/png'})};},remove:async()=>{touched++;return {};}};
  const context={crypto,Request,Response,Headers,Blob,Uint8Array,TextEncoder,TextDecoder,atob,console,
    createClient:()=>({storage:{from:()=>storage}}),
    Deno:{env:{get:()=>undefined},serve:fn=>{handler=fn;}},
    fetch:async url=>{
      if(url.includes('/jwk/'))return Response.json({keys:[jwk]});
      if(!access)return new Response('',{status:403});
      return Response.json({fields:url.endsWith('/accounts/a')?{ownerUid:{stringValue:owner}}:{createdByUid:{stringValue:uploader},status:{stringValue:state},contentType:{stringValue:'image/png'},size:{integerValue:'8'}}});
    }
  };
  const source=readFileSync('supabase/functions/receipts-storage/index.ts','utf8').replace(/^import .*\n/,'');
  vm.runInNewContext(stripTypeScriptTypes(source),context);
  const call=async(method,{uid='alice',path='accounts/a/lists/l/receipts/alice/r',body,auth,extra={}}={})=>handler(new Request('https://test/',{method,headers:{authorization:auth??'Bearer '+await token(uid),'x-receipt-path':path,'content-type':'image/png',...extra},body}));
  let passed=0;
  const check=async(name,expected,method,options)=>{const before=touched;const res=await call(method,options);assert.equal(res.status,expected,name);if(expected>=400)assert.equal(touched,before,'denied requests cannot touch storage');passed++;console.log('PASS',name);};
  await check('valid upload',200,'POST',{body:png});
  await check('read own image',200,'GET');
  downloadError={message:'{}',originalError:Response.json({statusCode:'404',error:'not_found'},{status:400})};
  assert.equal((await call('GET')).status,404);passed++;console.log('PASS binary SDK missing-object response');
  downloadError={message:'{}',originalError:Response.json({statusCode:'500',error:'internal_server_error'},{status:500})};
  assert.equal((await call('GET')).status,500);passed++;console.log('PASS storage outage is not reported as missing');
  downloadError=null;
  await check('uploader deletes own image',200,'DELETE');
  await check('account owner deletes image',200,'DELETE',{uid:'owner'});
  await check('reader cannot delete others image',403,'DELETE',{uid:'bob'});
  await check('uploader path cannot be forged',403,'GET',{path:'accounts/a/lists/l/receipts/bob/r'});
  await check('cannot use readable document to overwrite another uploader',403,'POST',{uid:'bob',body:png});
  await check('other wallet blocked',400,'GET',{path:'users/bob/wallets/personal/receipts/bob/r'});
  await check('path traversal blocked',400,'GET',{path:'accounts/a/lists/../receipts/alice/r'});
  await check('malformed token rejected',401,'GET',{auth:'Bearer bad.bad.bad'});
  await check('invalid method rejected',405,'PATCH');
  await check('metadata length mismatch',400,'POST',{body:new Uint8Array([1,2])});
  await check('image signature checked',415,'POST',{body:new Uint8Array(8)});
  await check('oversized declared body rejected',413,'POST',{body:png,extra:{'content-length':'10485761'}});
  state='ready';await check('ready receipt cannot be overwritten',403,'POST',{body:png});
  access=false;await check('revoked user denied',403,'GET');
  access=true;state='uploading';revokeDuringUpload=true;
  const beforeCleanup=touched;
  const revoked=await call('POST',{body:png});
  assert.equal(revoked.status,403);
  assert.equal(touched,beforeCleanup+2,'upload followed by compensating removal');
  passed++;console.log('PASS deletion during upload removes the new object');
  console.log('PASSED',passed);
})().catch(e=>{console.error(e);process.exitCode=1;});
