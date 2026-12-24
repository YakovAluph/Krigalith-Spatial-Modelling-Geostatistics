'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const root = path.resolve(__dirname, '..');
require('./sync-version.cjs');
const temporary = path.join(root, '.build-tmp');
fs.mkdirSync(temporary, { recursive: true });
const moduleFile = require.resolve('app-builder-lib/out/targets/nsis/NsisTarget.js');
const original = fs.readFileSync(moduleFile, 'utf8');
const utilFile = require.resolve('app-builder-lib/out/targets/nsis/nsisUtil.js');
const utilOriginal = fs.readFileSync(utilFile, 'utf8');
let patched = false;
// electron-builder already uses its pure-JS NSIS uninstaller reader on macOS.
// Use that identical reader for Linux cross-builds, avoiding execution of a
// generated Windows helper just to extract the unsigned uninstaller payload.
if (process.platform === 'linux') {
  const needle = '        else {\n            const wineVm = new WineVm_1.WineVmManager';
  const replacement = '        else if (process.platform === "linux") {\n' +
    '            await nsisUtil_1.UninstallerReader.exec(installerPath, uninstallerPath);\n' +
    '        }\n        else {\n            const wineVm = new WineVm_1.WineVmManager';
  if (!original.includes(needle)) throw new Error('Unsupported electron-builder internals; use the pinned package-lock.json.');
  fs.writeFileSync(moduleFile, original.replace(needle, replacement));
  patched = true;
}
try {
  // Some NSIS stubs built with MinGW place the import table and NSIS data
  // in separate PE sections. Count those when locating the uninstaller.
  if (patched) fs.writeFileSync(utilFile, utilOriginal.replace('case ".rsrc":', 'case ".idata": case ".ndata": case ".rsrc":'));
  const extra = process.env.KRIGALITH_ELECTRON_ZIP ?
    ['--config.electronDist=' + path.resolve(process.env.KRIGALITH_ELECTRON_ZIP)] : [];
  const result = spawnSync(process.execPath, [require.resolve('electron-builder/cli.js'),
    '--win', 'nsis', '--x64', '--publish', 'never', '--config.nsis.multiLanguageInstaller=false', ...extra], {
    cwd: root, stdio: 'inherit', env: { ...process.env, TMPDIR: temporary }
  });
  process.exitCode = result.status === null ? 1 : result.status;
} finally {
  if (patched) {
    fs.writeFileSync(moduleFile, original);
    fs.writeFileSync(utilFile, utilOriginal);
  }
}
