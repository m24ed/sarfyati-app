const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('sarfiyatDesktop', {
  signInWithGoogle: () => ipcRenderer.invoke('sarfiyat:google-sign-in'),
  cancelGoogleSignIn: () => ipcRenderer.invoke('sarfiyat:google-cancel'),
});
