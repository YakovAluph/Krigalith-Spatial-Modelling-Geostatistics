'use strict';
const fs = require('node:fs');
const path = require('node:path');
const net = require('node:net');
const http = require('node:http');
const { spawnSync } = require('node:child_process');

function resolvePaths(base) {
  const rHome = path.join(base, 'runtime', 'R');
  const candidates = [path.join(rHome, 'bin', 'x64', 'Rscript.exe'), path.join(rHome, 'bin', 'Rscript.exe')];
  const rscript = candidates.find(file => fs.existsSync(file));
  if (!rscript) throw new Error('The bundled R runtime is missing. Reinstall Krigalith.');
  return { rHome, rscript, appDir: path.join(base, 'app'), bootstrap: path.join(base, 'desktop', 'bootstrap.R') };
}

function buildRLaunch(paths, sessionDir, port) {
  const library = path.join(paths.rHome, 'library');
  return {
    command: paths.rscript,
    args: ['--vanilla', paths.bootstrap, paths.appDir, sessionDir, String(port)],
    options: {
      cwd: paths.appDir, windowsHide: true, shell: false, stdio: ['ignore', 'pipe', 'pipe'],
      env: { ...process.env, R_HOME: paths.rHome, R_LIBS: library, R_LIBS_USER: library,
        R_LIBS_SITE: library, TMPDIR: sessionDir, TMP: sessionDir, TEMP: sessionDir,
        OMP_NUM_THREADS: '1', OPENBLAS_NUM_THREADS: '1', MKL_NUM_THREADS: '1' }
    }
  };
}

function findFreePort() {
  return new Promise((resolve, reject) => {
    const server = net.createServer();
    server.once('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const port = server.address().port;
      server.close(error => error ? reject(error) : resolve(port));
    });
  });
}

async function waitForHttp(url, isAlive, timeout = 120000) {
  const deadline = Date.now() + timeout;
  while (Date.now() < deadline) {
    if (!isAlive()) throw new Error('The analysis service exited during startup.');
    const ready = await new Promise(resolve => {
      const request = http.get(url, response => { response.resume(); resolve(response.statusCode === 200); });
      request.setTimeout(1200, () => request.destroy());
      request.on('error', () => resolve(false));
    });
    if (ready) return;
    await new Promise(resolve => setTimeout(resolve, 150));
  }
  throw new Error('Krigalith took too long to start. See the startup log for details.');
}

async function stopOwnedProcess(child, sessionDir) {
  if (!child || child.exitCode !== null || child.signalCode !== null) return;
  fs.writeFileSync(path.join(sessionDir, 'shutdown.request'), 'close');
  const exited = await new Promise(resolve => {
    const timer = setTimeout(() => { child.removeListener('exit', finish); resolve(false); }, 2200);
    function finish() { clearTimeout(timer); resolve(true); }
    child.once('exit', finish);
  });
  if (!exited && child.exitCode === null && child.signalCode === null) {
    if (process.platform === 'win32') {
      const taskkill = path.join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'taskkill.exe');
      spawnSync(taskkill, ['/PID', String(child.pid), '/T', '/F'], { windowsHide: true, timeout: 8000 });
    } else child.kill('SIGTERM');
    await new Promise(resolve => {
      if (child.exitCode !== null || child.signalCode !== null) return resolve();
      child.once('exit', resolve); setTimeout(resolve, 1000);
    });
  }
}

function safeExternalUrl(value) {
  try { const url = new URL(value); return ['https:', 'http:'].includes(url.protocol) ? url.href : null; }
  catch { return null; }
}
module.exports = { resolvePaths, buildRLaunch, findFreePort, waitForHttp, stopOwnedProcess, safeExternalUrl };
