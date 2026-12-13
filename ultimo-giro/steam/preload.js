/* Expone al juego un objeto PLATFORM mínimo. El HTML lo detecta y, si no existe, juega igual en navegador. */
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('PLATFORM', {
  name: 'steam',
  unlock: (id) => ipcRenderer.send('ach', String(id)),
  quit: () => ipcRenderer.send('quit'),
  setFullscreen: () => ipcRenderer.send('fullscreen'),
  storage: {
    get: (k) => ipcRenderer.sendSync('store-get', String(k)),
    set: (k, v) => ipcRenderer.send('store-set', String(k), v === null ? null : String(v)),
  },
});
