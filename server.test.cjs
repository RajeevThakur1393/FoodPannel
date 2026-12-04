const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const net = require('node:net');
const { spawn } = require('node:child_process');
const { once } = require('node:events');

test('production server serves the website and API on one port', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'mycanteen-host-'));
  const preload = path.join(dir, 'mock-db.cjs');
  const mongoosePath = fs.existsSync(path.join(__dirname, 'backend', 'node_modules', 'mongoose'))
    ? require.resolve('./backend/node_modules/mongoose')
    : require.resolve('mongoose');
  fs.writeFileSync(preload, `const m=require(${JSON.stringify(mongoosePath)});m.connect=async()=>m;const models=require(${JSON.stringify(path.join(__dirname, 'backend', 'models.js'))});models.Restaurant.countDocuments=async()=>1;\n`);
  const socket = net.createServer(); socket.listen(0, '127.0.0.1'); await once(socket, 'listening');
  const port = socket.address().port; await new Promise(resolve => socket.close(resolve));
  const child = spawn(process.execPath, ['--require', preload, path.join(__dirname, 'server.cjs')], {
    cwd: dir,
    env: { ...process.env, NODE_ENV: 'production', PORT: String(port), MONGO_URI: 'mongodb://127.0.0.1:1/test', JWT_SECRET: 'test-secret-with-many-unique-characters-0123456789', ADMIN_EMAIL: 'admin@example.test', ADMIN_PASSWORD: 'a-test-password-123' },
    stdio: 'ignore',
  });
  const base = `http://127.0.0.1:${port}`;
  try {
    let ready = false;
    for (let i = 0; i < 100; i++) {
      try { if ((await fetch(`${base}/api/health`)).ok) { ready = true; break; } } catch {}
      await new Promise(resolve => setTimeout(resolve, 100));
    }
    assert.ok(ready, 'hosting server did not start');
    const health = await (await fetch(`${base}/api/health`)).json();
    assert.equal(health.database, 'mongodb');
    for (const route of ['/', '/admin']) {
      const response = await fetch(`${base}${route}`);
      assert.equal(response.status, 200);
      assert.match(response.headers.get('content-type'), /text\/html/);
    }
    assert.equal((await fetch(`${base}/api/nonexistent`)).status, 404);
    assert.equal((await fetch(`${base}/uploads/nonexistent`)).status, 404);
  } finally {
    if (child.exitCode === null && child.signalCode === null) { child.kill(); await once(child, 'exit'); }
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
