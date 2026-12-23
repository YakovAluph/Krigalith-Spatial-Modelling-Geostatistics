'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const http = require('node:http');
const { spawn } = require('node:child_process');
const { resolvePaths, buildRLaunch, findFreePort, waitForHttp, stopOwnedProcess, safeExternalUrl } = require('../runtime.cjs');

test('bundled runtime resolves paths with spaces and launches without a shell', () => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'Krigalith paths '));
  try {
    fs.mkdirSync(path.join(folder, 'runtime/R/bin/x64'), { recursive: true });
    fs.writeFileSync(path.join(folder, 'runtime/R/bin/x64/Rscript.exe'), 'fixture');
    const paths = resolvePaths(folder);
    const request = buildRLaunch(paths, path.join(folder, 'session one'), 23456);
    assert.equal(request.options.shell, false);
    assert.equal(request.args[0], '--vanilla');
    assert.equal(request.args[2], path.join(folder, 'app'));
    assert.equal(request.options.env.R_LIBS_USER, path.join(folder, 'runtime/R/library'));
  } finally { fs.rmSync(folder, { recursive: true, force: true }); }
});

test('startup waits for a real loopback HTTP response and detects a dead service', async () => {
  const port = await findFreePort();
  const server = http.createServer((_request, response) => { response.end('Krigalith'); });
  await new Promise(resolve => server.listen(port, '127.0.0.1', resolve));
  try { await waitForHttp(`http://127.0.0.1:${port}/`, () => true, 2000); }
  finally { await new Promise(resolve => server.close(resolve)); }
  await assert.rejects(waitForHttp(`http://127.0.0.1:${port}/`, () => false), /exited/);
});

test('closing signals the owned process and allows graceful exit', async () => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'Krigalith shutdown '));
  const child = spawn(process.execPath, ['-e',
    'const fs=require("fs"),p=require("path");setInterval(()=>{if(fs.existsSync(p.join(process.argv[1],"shutdown.request")))process.exit(0)},25)', folder]);
  try {
    await stopOwnedProcess(child, folder);
    assert.equal(child.exitCode, 0);
    assert.ok(fs.existsSync(path.join(folder, 'shutdown.request')));
  } finally { if (child.exitCode === null) child.kill(); fs.rmSync(folder, { recursive: true, force: true }); }
});

test('external links allow web addresses and reject executable/file protocols', () => {
  assert.equal(safeExternalUrl('https://example.org/help'), 'https://example.org/help');
  for (const value of ['file:///C:/Windows/notepad.exe', 'javascript:alert(1)', 'cmd:run', 'invalid'])
    assert.equal(safeExternalUrl(value), null);
});
