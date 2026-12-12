const path = require('node:path');
const {app,BrowserWindow,session} = require('electron');
const {createStaticServer} = require('../desktop/static-server.cjs');
const fs = require('node:fs');
const port = 47839;
const server = createStaticServer(path.resolve('tmp/closure-web'),port);
app.setPath('userData',path.resolve('tmp',process.env.CLOSURE_RUN,process.argv[2]));
app.whenReady().then(async () => {
  session.defaultSession.webRequest.onBeforeRequest((details,cb) => {
    const u = new URL(details.url);
    cb({cancel: !['http:','ws:','blob:','data:','about:'].includes(u.protocol) ||
      (['http:','ws:'].includes(u.protocol) && !['127.0.0.1','localhost'].includes(u.hostname))});
  });
  await new Promise((resolve,reject)=>server.once('error',reject).listen(port,'127.0.0.1',resolve));
  const win = new BrowserWindow({show:false,webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  const log = path.resolve('tmp/closure-runtime.log');
  win.webContents.on('console-message',(_event, ...args)=>{
    const msg=typeof _event.message === 'string' ? _event.message : String(args[1]||'');
    fs.appendFileSync(log,msg+'\n');
    if(msg.includes('CLOSURE PASS')) app.exit(0);
    if(msg.includes('CLOSURE FAIL')) app.exit(1);
  });
  setTimeout(()=>app.exit(2),200000);
  fs.appendFileSync(log,JSON.stringify({pid:process.pid,profile:app.getPath('userData'),run:process.argv[2],stage:process.argv[3]})+'\n');
  await win.loadURL('http://localhost:'+port+'/?run='+process.argv[2]+'&stage='+process.argv[3]+'&auth='+process.argv[4]);
}).catch(error=>{console.error(error);app.exit(1);});

