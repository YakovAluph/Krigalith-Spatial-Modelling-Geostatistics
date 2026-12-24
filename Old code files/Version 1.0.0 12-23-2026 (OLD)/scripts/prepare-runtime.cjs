'use strict';
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const extract = require('extract-zip');
const root = path.resolve(__dirname, '..');
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'runtime-manifest.json'), 'utf8'));
const cache = path.join(root, '.runtime-downloads');
const rHome = path.join(root, 'runtime', 'R');

async function fetchVerified(url, filename, expected) {
  fs.mkdirSync(cache, { recursive: true });
  const file = path.join(cache, filename);
  if (!fs.existsSync(file)) {
    const response = await fetch(url);
    if (!response.ok) throw new Error(`Download failed (${response.status}): ${url}`);
    const data = Buffer.from(await response.arrayBuffer());
    fs.writeFileSync(file + '.part', data);
    fs.renameSync(file + '.part', file);
  }
  const digest = crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
  if (digest !== expected) throw new Error(`Checksum mismatch: ${filename}`);
  return file;
}

(async () => {
  const versionOf = name => {
    const file = path.join(rHome, 'library', name, 'DESCRIPTION');
    if (!fs.existsSync(file)) return null;
    return /^Version:\s*(.+)$/m.exec(fs.readFileSync(file, 'utf8'))?.[1].trim();
  };
  if (fs.existsSync(path.join(rHome, 'bin', 'x64', 'Rscript.exe')) &&
      versionOf('base') === manifest.r_version && manifest.packages.every(record => versionOf(record.name) === record.version)) {
    console.log('Existing bundled runtime matches the pinned package versions; no download needed.');
    return;
  }
  const zip = await fetchVerified(manifest.r_runtime_url, 'portable-r.zip', manifest.r_runtime_sha256);
  if (!fs.existsSync(path.join(rHome, 'bin', 'x64', 'Rscript.exe'))) {
    const unpack = path.join(cache, 'runtime-unpack');
    await extract(zip, { dir: unpack });
    const folder = fs.readdirSync(unpack).find(name => fs.existsSync(path.join(unpack, name, 'bin', 'x64', 'Rscript.exe')));
    if (!folder) throw new Error('Unexpected portable R archive layout.');
    fs.mkdirSync(path.dirname(rHome), { recursive: true });
    fs.renameSync(path.join(unpack, folder), rHome);
  }
  const queue = [...manifest.packages];
  let completed = 0;
  async function worker() {
    while (queue.length) {
      const record = queue.shift();
      const filename = `${record.name}_${record.version}.zip`;
      const archive = await fetchVerified(record.url, filename, record.sha256);
      await extract(archive, { dir: path.join(rHome, 'library') });
      console.log(`${++completed}/${manifest.packages.length} ${record.name} ${record.version}`);
    }
  }
  await Promise.all(Array.from({ length: 4 }, worker));
  console.log('Pinned Windows R runtime and packages are ready.');
})().catch(error => { console.error(error.message); process.exitCode = 1; });
