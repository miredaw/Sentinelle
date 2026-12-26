// Turns static/*.jsx into static/panel.bundle.js, so browsers get ready-made
// JavaScript instead of compiling the interface on every visit.
// Run after changing any .jsx file:   node tools/build_ui.js
const fs = require('fs'), path = require('path');
const Babel = require('./babel.min.js');
const dir = path.join(__dirname, '..', 'static');
const files = ['icons', 'data', 'components', 'map', 'sidebar', 'dashboard', 'users',
               'onlineusers', 'inbounds', 'servers', 'settings', 'app'];
const source = files.map(f => fs.readFileSync(path.join(dir, f + '.jsx'), 'utf8')).join('\n');
let code;
try {
  ({ code } = Babel.transform(`(function () {\n'use strict';\n${source}\n})();`,
  { presets: ['react'], comments: false, compact: true, sourceType: 'script' }));
} catch (e) {
  console.error(e.message);   // the message alone; the stack drags in all of Babel
  process.exit(1);
}
fs.writeFileSync(path.join(dir, 'panel.bundle.js'), code);
console.log(`panel.bundle.js  ${Math.round(code.length / 1024)} KB`);
