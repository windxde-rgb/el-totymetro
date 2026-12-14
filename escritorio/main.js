// El Totymetro para Windows (y Linux): la misma página que la app de Mac, en una ventana de Electron.
// Habla el mismo "puente" que la app de Mac (window.webkit.messageHandlers.totymetro), así index.html no cambia.
const { app, BrowserWindow, protocol, ipcMain, Notification, shell, Menu } = require('electron');
const path = require('path');
const fs = require('fs');

const WEB = path.join(__dirname, 'web');
const UA = 'ElTotymetro/1.0 (app personal de clima)';
// Solo estas fuentes gratuitas y públicas: pronósticos y ensemble de Open-Meteo, satélite y rayos de la NOAA,
// partes de aeropuertos (aviationweather.gov) y avisos de la DMH.
const PERMITIDOS = new Set(['api.open-meteo.com', 'ensemble-api.open-meteo.com', 'cdn.star.nesdis.noaa.gov',
  'aviationweather.gov', 'www.meteorologia.gov.py']);
const TIPOS = { '.html': 'text/html; charset=utf-8', '.json': 'application/json; charset=utf-8', '.png': 'image/png' };

protocol.registerSchemesAsPrivileged([{ scheme: 'totymetro', privileges: { standard: true, secure: true, supportFetchAPI: true } }]);
app.setAppUserModelId('py.totymetro.app');
if (!app.requestSingleInstanceLock()) app.quit();

let win = null;

function responder(wc, id, ok, texto) {
  if (wc.isDestroyed()) return;
  wc.executeJavaScript(`window.__totyResp(${Number(id) | 0}, ${ok ? 'true' : 'false'}, ${JSON.stringify(String(texto))})`).catch(() => {});
}

async function traer(wc, m) {
  let url;
  try { url = new URL(String(m.url)); } catch { return; }
  if (url.protocol !== 'https:' || !PERMITIDOS.has(url.hostname)) return;
  try {
    const ctrl = new AbortController(), t = setTimeout(() => ctrl.abort(), 40000);
    const r = await fetch(url, { headers: { 'User-Agent': UA }, signal: ctrl.signal });
    clearTimeout(t);
    if (r.status !== 200) return responder(wc, m.id, false, 'HTTP ' + r.status);
    const datos = Buffer.from(await r.arrayBuffer());
    responder(wc, m.id, true, m.as === 'base64' ? datos.toString('base64') : datos.toString('utf8'));
  } catch (e) {
    responder(wc, m.id, false, e.name === 'AbortError' ? 'tiempo agotado' : e.message);
  }
}

function guardar(wc, m) {
  // Flyers en PNG: van a Descargas/El Totymetro y se muestran en el explorador de archivos.
  const carpeta = path.join(app.getPath('downloads'), 'El Totymetro');
  const guardados = [];
  try {
    fs.mkdirSync(carpeta, { recursive: true });
    for (const f of (Array.isArray(m.files) ? m.files : []).slice(0, 8)) {
      const nombre = String(f.name || '').replace(/[^A-Za-z0-9_-]/g, '').slice(0, 80);
      const datos = Buffer.from(String(f.b64 || ''), 'base64');
      if (!nombre || datos.length > 15e6 || datos.subarray(0, 4).toString('hex') !== '89504e47') continue;
      const destino = path.join(carpeta, nombre + '.png');
      fs.writeFileSync(destino, datos);
      guardados.push(destino);
    }
    if (guardados.length) shell.showItemInFolder(guardados[0]);
    responder(wc, m.id, guardados.length > 0, guardados.length ? carpeta : 'no se guardó nada');
  } catch (e) {
    responder(wc, m.id, false, e.message);
  }
}

ipcMain.on('toty', (e, m) => {
  if (!m || typeof m !== 'object' || !win || e.sender !== win.webContents) return;
  if (m.type === 'fetch') traer(e.sender, m);
  else if (m.type === 'notify') {
    const body = String(m.body || '').slice(0, 300);
    if (Notification.isSupported()) new Notification({ title: 'El Totymetro', body }).show();
    if (!win.isFocused()) win.flashFrame(true);
  } else if (m.type === 'badge') {
    if (process.platform === 'darwin') app.dock.setBadge(String(m.text || ''));
    else if (m.text && !win.isFocused()) win.flashFrame(true);
  } else if (m.type === 'save') guardar(e.sender, m);
});

function crearVentana() {
  win = new BrowserWindow({
    width: 1180, height: 860, minWidth: 420, minHeight: 500, title: 'El Totymetro',
    icon: path.join(__dirname, 'icono.png'), backgroundColor: '#14102a',
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true, nodeIntegration: false, backgroundThrottling: false }
  });
  // Los enlaces externos se abren en el navegador.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:\/\//.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (e, url) => { if (!url.startsWith('totymetro://')) { e.preventDefault(); if (/^https?:\/\//.test(url)) shell.openExternal(url); } });
  win.on('focus', () => win.flashFrame(false));
  win.loadURL('totymetro://app/index.html');
}

app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });

app.whenReady().then(() => {
  protocol.handle('totymetro', (req) => {
    let ruta = decodeURIComponent(new URL(req.url).pathname);
    if (ruta === '/' || !ruta) ruta = '/index.html';
    const archivo = path.normalize(path.join(WEB, ruta));
    if (!archivo.startsWith(WEB + path.sep)) return new Response('no encontrado', { status: 404 });
    try {
      return new Response(fs.readFileSync(archivo), { headers: { 'content-type': TIPOS[path.extname(archivo)] || 'application/octet-stream', 'cache-control': 'no-store' } });
    } catch { return new Response('no encontrado', { status: 404 }); }
  });
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    ...(process.platform === 'darwin' ? [{ role: 'appMenu' }] : []),
    { label: 'Archivo', submenu: [{ role: 'quit', label: 'Salir' }] },
    { label: 'Edición', submenu: [{ role: 'copy', label: 'Copiar' }, { role: 'paste', label: 'Pegar' }, { role: 'selectAll', label: 'Seleccionar todo' }] },
    { label: 'Ver', submenu: [{ role: 'reload', label: 'Recargar' }, { role: 'togglefullscreen', label: 'Pantalla completa' }, { role: 'resetZoom', label: 'Tamaño normal' }, { role: 'zoomIn', label: 'Agrandar' }, { role: 'zoomOut', label: 'Achicar' }] }
  ]));
  crearVentana();
});

app.on('window-all-closed', () => app.quit());
