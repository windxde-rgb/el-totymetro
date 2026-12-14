// Expone el mismo puente que la app de Mac: window.webkit.messageHandlers.totymetro.postMessage(...)
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('webkit', {
  messageHandlers: { totymetro: { postMessage: (m) => ipcRenderer.send('toty', m) } }
});
