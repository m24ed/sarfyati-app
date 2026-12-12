const path = require('node:path');
const fs = require('node:fs');
const {app,BrowserWindow} = require('electron');
const {createStaticServer} = require('../desktop/static-server.cjs');
const profile=path.resolve('tmp/r241-auth-profile-'+process.argv[2]);
const stage=process.argv[3];
app.setPath('userData',profile);
const server=createStaticServer(path.resolve('tmp/r241-auth-web'),47839);
app.whenReady().then(async()=>{
  await new Promise(resolve=>server.listen(47839,'127.0.0.1',resolve));
  const w=new BrowserWindow({show:false,webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  const log=(s)=>fs.appendFileSync('tmp/r241-auth-results.log',s+'\n');
  log(JSON.stringify({pid:process.pid,profile,stage,session:app.getPath('sessionData')}));
  w.webContents.on('console-message',(event)=>{
    const s=event.message;
    if(!s.includes('STORE '))return;
    log(s);
    if(s.includes('STORE PASS'))app.quit();
    if(s.includes('STORE FAIL'))app.exit(1);
  });
  setTimeout(()=>app.exit(2),60000);
  await w.loadURL('http://localhost:47839/?stage='+stage+'&fixture='+process.argv[2]);
}).catch(()=>app.exit(3));


