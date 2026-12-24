'use strict';
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const { version } = require('../package.json');
for (const relative of ['app/ui.R', 'app/appearance_source/header.html', 'app/title_screen_source/intro.html']) {
  const file = path.join(root, relative);
  const text = fs.readFileSync(file, 'utf8');
  fs.writeFileSync(file, text.replace(/version \d+\.\d+\.\d+ \(Full edition\)/g, `version ${version} (Full edition)`));
}
