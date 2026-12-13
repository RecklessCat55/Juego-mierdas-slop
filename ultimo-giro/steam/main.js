/* Envoltorio de escritorio para Steam.
   - Carga app/index.html (el mismo HTML de un solo archivo que juega en navegador).
   - Logros vía Steamworks (si Steam no está abierto, el juego sigue sin ellos).
   - Guardado en archivos JSON dentro de userData/save, para Steam Cloud (Auto-Cloud). */
const { app, BrowserWindow, ipcMain } = require('electron');
const path = require('path');
const fs = require('fs');

// Pon aquí tu App ID cuando Steam te lo asigne. 480 es Spacewar, la app de pruebas de Valve.
const APP_ID = Number((() => { try { return fs.readFileSync(path.join(__dirname, 'steam_appid.txt'), 'utf8').trim(); } catch (e) { return '480'; } })()) || 480;

let steam = null;
try {
  const sw = require('steamworks.js');
  steam = sw.init(APP_ID);
  sw.electronEnableSteamOverlay();
} catch (e) {
  console.warn('[steam] sin Steamworks:', e.message);
}

const saveDir = () => {
  const d = path.join(app.getPath('userData'), 'save');
  fs.mkdirSync(d, { recursive: true });
  return d;
};
const fileFor = (k) => path.join(saveDir(), String(k).replace(/[^a-z0-9._-]/gi, '_') + '.json');

ipcMain.on('store-get', (ev, k) => {
  try { ev.returnValue = fs.readFileSync(fileFor(k), 'utf8'); } catch (e) { ev.returnValue = null; }
});
ipcMain.on('store-set', (ev, k, v) => {
  try {
    const f = fileFor(k);
    if (v === null) { fs.rmSync(f, { force: true }); return; }
    const tmp = f + '.tmp';
    fs.writeFileSync(tmp, v, 'utf8');
    fs.renameSync(tmp, f);            // escritura atómica: un corte de luz no corrompe el guardado
  } catch (e) { console.error('[save]', e.message); }
});
ipcMain.on('ach', (ev, id) => {
  try { if (steam && !steam.achievement.isActivated(id)) steam.achievement.activate(id); } catch (e) { console.warn('[ach]', e.message); }
});
ipcMain.on('quit', () => app.quit());
ipcMain.on('fullscreen', (ev) => {
  const w = BrowserWindow.fromWebContents(ev.sender);
  if (w) w.setFullScreen(!w.isFullScreen());
});

function createWindow() {
  const win = new BrowserWindow({
    width: 1280, height: 720, minWidth: 960, minHeight: 540,
    fullscreen: true, backgroundColor: '#000000', autoHideMenuBar: true, show: false,
    title: 'Último Giro',
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, nodeIntegration: false, sandbox: false },
  });
  win.removeMenu();
  win.once('ready-to-show', () => win.show());
  win.loadFile(path.join(__dirname, 'app', 'index.html'));
  // el juego no navega fuera de sí mismo
  win.webContents.on('will-navigate', (e) => e.preventDefault());
  win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
}

app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');
app.whenReady().then(createWindow);
app.on('window-all-closed', () => app.quit());
