'use strict';
// Older releases used Firebase Storage. A missing legacy bucket is empty;
// permission/network errors must block completion rather than skip cleanup.
function legacyStorage(bucket) {
  const valid = prefix => {
    if (!/^(accounts|users)\/[A-Za-z0-9_-]+\//.test(prefix) || prefix.includes('/../')) throw new Error('unsafe-storage-path');
    return prefix;
  };
  const absent = async fn => {try {return await fn();} catch(e) {if(e.code!==404)throw e;return [];}};
  return {
    removePrefix: prefix => absent(()=>bucket.deleteFiles({prefix:valid(prefix)})),
    removeObject: path => absent(()=>bucket.file(valid(path)).delete()),
    assertEmpty: async prefix => {
      const result=await absent(()=>bucket.getFiles({prefix:valid(prefix),maxResults:1,autoPaginate:false}));
      if(result[0]?.length)throw new Error('legacy-storage-not-empty');
    },
    removeActor: async uid => {
      if(!/^[A-Za-z0-9_-]{1,128}$/.test(uid))throw new Error('invalid-uid');
      let query={prefix:'accounts/',maxResults:100,autoPaginate:false};
      while(query){
        const result=await absent(()=>bucket.getFiles(query));
        if(!result.length)return;
        for(const file of result[0])if(file.name.includes(`/receipts/${uid}/`))await file.delete({ignoreNotFound:true});
        query=result[1];
      }
    },
  };
}
function combineStorage(...stores) {
  return Object.fromEntries(['removePrefix','removeObject','removeActor','assertEmpty']
    .map(method=>[method,async argument=>{for(const storage of stores)await storage[method](argument);} ]));
}
module.exports={legacyStorage,combineStorage};
