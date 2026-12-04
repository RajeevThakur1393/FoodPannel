const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const net = require('node:net');
const { spawn } = require('node:child_process');
const { once } = require('node:events');

function isolatedBackend() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'mycanteen-production-'));
  for (const file of ['server.js', 'models.js', 'seed.js', 'delivery.js']) fs.copyFileSync(path.join(__dirname, file), path.join(dir, file));
  return dir;
}

async function freePort() {
  const socket = net.createServer(); socket.listen(0, '127.0.0.1'); await once(socket, 'listening');
  const port = socket.address().port; await new Promise(resolve => socket.close(resolve)); return port;
}

const config = {
  NODE_ENV: 'production',
  MONGO_URI: 'mongodb://127.0.0.1:1/test?serverSelectionTimeoutMS=250',
  JWT_SECRET: 'test-secret-with-many-unique-characters-0123456789',
  ADMIN_EMAIL: 'admin@example.test', ADMIN_PASSWORD: 'a-test-password-123',
};

test('production fails closed when configuration is missing or MongoDB is unavailable', async () => {
  const dir = isolatedBackend();
  try {
    for (const overrides of [{ JWT_SECRET: '' }, {}]) {
      const port = await freePort();
      const child = spawn(process.execPath, [path.join(dir, 'server.js')], { cwd: dir, env: { ...process.env, ...config, ...overrides, NODE_PATH: path.join(__dirname, 'node_modules'), PORT: String(port) }, stdio: 'ignore' });
      const [code] = await once(child, 'exit');
      assert.equal(code, 1);
      await assert.rejects(fetch(`http://127.0.0.1:${port}/api/health`));
    }
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test('production allows configured admin and rejects default demo portal accounts', async () => {
  const dir = isolatedBackend();
  const port = await freePort();
  const preload = path.join(dir, 'mock-db.js');
  fs.writeFileSync(preload, "const m=require('mongoose');m.connect=async()=>m;const models=require('./models');models.Restaurant.countDocuments=async()=>1;\n");
  fs.mkdirSync(path.join(dir, '.data'));
  fs.writeFileSync(path.join(dir, '.data', 'store.json'), JSON.stringify({ providers: { r1: { email: 'provider@ziyka.com', passwordHash: 'unused' } } }));
  const child = spawn(process.execPath, ['--require', preload, path.join(dir, 'server.js')], { cwd: dir, env: { ...process.env, ...config, NODE_PATH: path.join(__dirname, 'node_modules'), PORT: String(port) }, stdio: 'ignore' });
  const base = `http://127.0.0.1:${port}/api`;
  const login = async (email, password, role) => fetch(`${base}/portal/login`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password, role }) });
  try {
    let ready = false;
    for (let attempt = 0; attempt < 80; attempt++) {
      try { if ((await fetch(`${base}/health`)).ok) { ready = true; break; } } catch {}
      await new Promise(resolve => setTimeout(resolve, 100));
    }
    assert.ok(ready, 'isolated API did not start');
    assert.equal((await login('admin@ziyka.com', 'admin123', 'admin')).status, 401);
    assert.equal((await login('provider@ziyka.com', 'provider123', 'provider')).status, 401);
    assert.equal((await login(config.ADMIN_EMAIL, config.ADMIN_PASSWORD, 'admin')).status, 200);
  } finally { if (child.exitCode === null && child.signalCode === null) { child.kill(); await once(child, 'exit'); } fs.rmSync(dir, { recursive: true, force: true }); }
});
