'use strict';
const fs = require('node:fs');
const path = require('node:path');

// Минимальный разбор .env без внешних зависимостей. Секреты лежат только в .env (он в .gitignore).
function loadEnv(file = path.resolve('.env')) {
  if (!fs.existsSync(file)) return;
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
    if (m && !(m[1] in process.env)) process.env[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
}
module.exports = { loadEnv };
