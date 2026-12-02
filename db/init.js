'use strict';
// Создаёт файл базы данных, применяет схему и наполняет демонстрационными данными.
const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { loadEnv } = require('../src/env');
const { hashPassword } = require('../src/auth');

loadEnv();
const dbPath = path.resolve(process.env.DB_PATH || 'db/majestic_hub.db');
fs.mkdirSync(path.dirname(dbPath), { recursive: true });
if (fs.existsSync(dbPath)) {
  if (process.argv.includes('--if-missing')) {
    console.log('База уже существует:', dbPath);
    process.exit(0);
  }
  fs.unlinkSync(dbPath);
}

const db = new DatabaseSync(dbPath);
db.exec(fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8'));
db.exec(fs.readFileSync(path.join(__dirname, 'seed.sql'), 'utf8').replaceAll('{{HASH}}', hashPassword('demo1234')));

const tables = db.prepare("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name").all();
for (const { name } of tables) {
  const { n } = db.prepare(`SELECT COUNT(*) AS n FROM ${name}`).get();
  console.log(name.padEnd(20), n);
}
console.log('\nБаза создана:', dbPath, '\nДемо-пароль для всех пользователей: demo1234');
