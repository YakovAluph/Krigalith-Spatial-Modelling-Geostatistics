'use strict';
const {installControls} = require('./controls.cjs');
const { app, BrowserWindow, Menu, dialog, shell, session, ipcMain } = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { spawn } = require('node:child_process');
const { resolvePaths, buildRLaunch, findFreePort, waitForHttp, stopOwnedProcess, safeExternalUrl } = require('./runtime.cjs');

app.setName('Krigalith');
app.setAppUserModelId('com.yakovaluph.krigalith');
const hasLock = app.requestSingleInstanceLock();
let window, controls, child, sessionDir, logStream, stopping = false, allowQuit = false, failureShown = false;
const logDir = path.join(app.getPath('userData'), 'logs');
const logPath = path.join(logDir, 'last-startup.log');
const base = app.isPackaged ? process.resourcesPath : path.resolve(__dirname, '..');

if (!hasLock) app.quit();
else {
  app.on('second-instance', () => { if (window) { if (window.isMinimized()) window.restore(); window.focus(); } });
  app.whenReady().then(start).catch(showFailure);
}

async function start() {
  fs.mkdirSync(logDir, { recursive: true });
  logStream = fs.createWriteStream(logPath, { flags: 'w' });
  // Remove only stale Krigalith session directories while holding the single-instance lock.
  const sessions = path.join(app.getPath('userData'), 'sessions');
  fs.mkdirSync(sessions, { recursive: true });
  for (const entry of fs.readdirSync(sessions)) {
    if (/^session-/.test(entry)) fs.rmSync(path.join(sessions, entry), { recursive: true, force: true });
  }
  sessionDir = fs.mkdtempSync(path.join(sessions, 'session-'));
  // Retain the display preference, while keeping HTTP plot/tile caching off.
  const browserSession = session.fromPartition('persist:krigalith', { cache: false });
  window = new BrowserWindow({ width: 1440, height: 960, minWidth: 900, minHeight: 650,
    title: 'Krigalith', backgroundColor: '#07111d',
    icon: app.isPackaged ? path.join(base, 'icon.png') : path.join(base, 'build', 'icon.png'),
    webPreferences: { preload:path.join(__dirname,'preload.cjs'), session: browserSession, nodeIntegration: false, contextIsolation: true, sandbox: true, webSecurity: true,
      allowRunningInsecureContent: false, spellcheck: false }
  });
  window.webContents.on('page-title-updated', event => { event.preventDefault(); window.setTitle('Krigalith'); });
  window.webContents.session.setPermissionRequestHandler((wc, permission, callback) =>
    callback(permission === 'fullscreen' && wc === window.webContents));
  window.webContents.session.setPermissionCheckHandler((wc, permission) =>
    permission === 'fullscreen' && wc === window.webContents);
  window.webContents.setWindowOpenHandler(({ url }) => {
    const safe = safeExternalUrl(url); if (safe) shell.openExternal(safe);
    return { action: 'deny' };
  });
  const port = await findFreePort();
  const origin = `http://127.0.0.1:${port}`;
  controls = installControls({window, ipcMain, base, packaged:app.isPackaged, origin});
  const menu = Menu.buildFromTemplate([
    { label: 'File', submenu: [controls.back, { type: 'separator' }, { role: 'quit', label: 'Exit Krigalith' }] },
    { label: 'View', submenu: [controls.toggle, { type: 'separator' }, { role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' },
      { type: 'separator' }, { role: 'togglefullscreen' }] },
    { label: 'Help', submenu: [
      { label: 'About Krigalith', click: () => dialog.showMessageBox(window, { title: 'Krigalith',
        message: 'Krigalith', detail: `Spatial Modelling & Geostatistics\nFull edition ${app.getVersion()}\n\nLead developer: Yakov Aluph\nSupervisor: Ashok Krishnamurthy\n\nR and required packages are included. Analysis runs locally. Online basemaps require internet.` }) },
      { label: 'Open startup log', click: () => shell.openPath(logPath) }
    ] }
  ]);
  controls.bind(menu);
  Menu.setApplicationMenu(menu);
  await window.loadFile(path.join(__dirname, 'loading.html'));
  const paths = resolvePaths(base);
  window.webContents.on('will-navigate', (event, url) => {
    if (!url.startsWith(origin + '/') && url !== origin) event.preventDefault();
  });
  const launch = buildRLaunch(paths, sessionDir, port);
  child = spawn(launch.command, launch.args, launch.options);
  child.stdout.on('data', data => logStream.write(data));
  child.stderr.on('data', data => logStream.write(data));
  child.on('error', showFailure);
  child.on('exit', code => {
    if (!stopping) showFailure(new Error(`The local analysis service stopped (code ${code}).`));
  });
  await waitForHttp(origin + '/', () => child.exitCode === null && child.signalCode === null);
  if (!stopping && !window.isDestroyed()) await window.loadURL(origin + '/');
}

function showFailure(error) {
  if (stopping || failureShown) return;
  failureShown = true;
  if (logStream) logStream.write(String(error && error.stack || error) + os.EOL);
  dialog.showMessageBox(window && !window.isDestroyed() ? window : undefined, {
    type: 'error', title: 'Krigalith could not start', message: 'Krigalith could not start its local analysis service.',
    detail: `${error.message || error}\n\nStartup log: ${logPath}`, buttons: ['Close', 'Open startup log']
  }).then(({ response }) => { if (response === 1) shell.openPath(logPath); app.quit(); });
}

app.on('window-all-closed', () => app.quit());
app.on('before-quit', event => {
  if (allowQuit) return;
  event.preventDefault();
  if (stopping) return;
  stopping = true;
  controls?.dispose();
  (async () => {
    try { await stopOwnedProcess(child, sessionDir); }
    finally {
      if (sessionDir) try { fs.rmSync(sessionDir, { recursive: true, force: true, maxRetries: 3 }); } catch {}
      if (logStream) logStream.end();
      allowQuit = true; app.quit();
    }
  })();
});
