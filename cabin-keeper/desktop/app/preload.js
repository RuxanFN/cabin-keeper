// A tiny bridge so the game's menu can toggle real (window) fullscreen in the desktop build.
const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('desktop', {
  toggleFullscreen: () => ipcRenderer.invoke('fs-toggle'),
  isFullscreen: () => ipcRenderer.invoke('fs-get'),
  onFullscreen: cb => ipcRenderer.on('fs-changed', (_e, on) => cb(on)),
});
