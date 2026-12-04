const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const net = require('node:net');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const { Restaurant } = require('./models');

test('restaurant schema retains category photo mappings', () => {
  const categoryImages = { Burgers: '/uploads/menu/burgers.jpg' };
  const restaurant = new Restaurant({ id: 'category-image-test', categoryImages });
  assert.deepEqual(restaurant.categoryImages, categoryImages);
});

test('restaurant location and all order endpoints enforce delivery range', async () => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'mycanteen-delivery-'));
  for (const name of ['server.js', 'models.js', 'seed.js', 'delivery.js']) fs.copyFileSync(path.join(__dirname, name), path.join(directory, name));
  const socket = net.createServer();
  socket.listen(0, '127.0.0.1');
  await once(socket, 'listening');
  const port = socket.address().port;
  await new Promise(resolve => socket.close(resolve));
  const child = spawn(process.execPath, [path.join(directory, 'server.js')], {
    cwd: directory,
    env: { ...process.env, NODE_PATH: path.join(__dirname, 'node_modules'), PORT: String(port), MONGO_URI: 'mongodb://127.0.0.1:1/test?serverSelectionTimeoutMS=250', JWT_SECRET: 'isolated-delivery-test' },
    stdio: 'ignore',
  });
  const base = `http://127.0.0.1:${port}/api`;
  const request = async (route, method = 'GET', body, token) => {
    const response = await fetch(`${base}${route}`, { method, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) }, ...(body ? { body: JSON.stringify(body) } : {}) });
    return { status: response.status, data: await response.json() };
  };
  try {
    let ready = false;
    for (let attempt = 0; attempt < 80; attempt++) {
      try { const health = await request('/health'); if (health.data.database === 'memory') { ready = true; break; } } catch {}
      await new Promise(resolve => setTimeout(resolve, 100));
    }
    assert.ok(ready, 'isolated API did not start');
    const admin = await request('/portal/login', 'POST', { email: 'admin@ziyka.com', password: 'admin123', role: 'admin' });
    assert.equal(admin.status, 200);
    const token = admin.data.token;
    const categoryImages = { Burgers: 'https://example.test/burgers.jpg' };
    const settings = { latitude: 12.97, longitude: 77.59, deliveryRadiusKm: 3, categoryImages };
    assert.equal((await request('/admin/restaurants/r1', 'PUT', settings, token)).status, 200);
    const saved = await request('/restaurants/r1');
    assert.deepEqual([saved.data.latitude, saved.data.longitude, saved.data.deliveryRadiusKm], [12.97, 77.59, 3]);
    assert.deepEqual(saved.data.categoryImages, categoryImages);
    const partner = await request('/portal/login', 'POST', { email: 'provider@ziyka.com', password: 'provider123', role: 'provider' });
    assert.equal(partner.status, 200);
    const partnerToken = partner.data.token;
    const partnerMenu = await request('/provider/menu/r1', 'GET', undefined, partnerToken);
    assert.deepEqual(partnerMenu.data.categoryImages, categoryImages);
    const partnerCategoryImages = { Burgers: 'https://example.test/partner-burgers.jpg' };
    assert.equal((await request('/provider/menu/r1', 'PUT', { menu: partnerMenu.data.menu, categoryImages: partnerCategoryImages }, partnerToken)).status, 200);
    const savedPartnerMenu = await request('/provider/menu/r1', 'GET', undefined, partnerToken);
    assert.deepEqual(savedPartnerMenu.data.categoryImages, partnerCategoryImages);
    assert.equal((await request('/provider/menu/r2', 'GET', undefined, partnerToken)).status, 403);
    assert.equal((await request('/provider/menu/r1', 'PUT', { categoryImages: [] }, partnerToken)).status, 400);
    assert.equal((await request('/admin/restaurants/r1', 'PUT', { longitude: null }, token)).status, 400);
    const order = { customer: { name: 'Test', phone: '1234567890' }, address: { line1: 'Test road', city: 'Bengaluru' }, restaurants: [{ restaurantId: 'r1', items: [{ id: 'm1', quantity: 1 }] }] };
    assert.equal((await request('/checkout/orders', 'POST', order)).status, 400);
    assert.equal((await request('/checkout/orders', 'POST', { ...order, address: { ...order.address, latitude: 13.2, longitude: 77.59 } })).status, 422);
    const within = { ...order.address, latitude: 12.98, longitude: 77.59 };
    const accepted = await request('/checkout/orders', 'POST', { ...order, address: within });
    assert.equal(accepted.status, 201);
    assert.equal(accepted.data.orders[0].address.latitude, within.latitude);
    assert.equal(accepted.data.orders[0].address.longitude, within.longitude);
    const customer = await request('/auth/login', 'POST', { email: 'demo@ziyka.com', password: '123456' });
    assert.equal(customer.status, 200);
    const legacyOrder = { restaurantId: 'r1', restaurantName: 'Meghana Foods', items: [{ id: 'm1', price: 299, quantity: 1 }], address: { ...within, latitude: 13.2 } };
    assert.equal((await request('/orders', 'POST', legacyOrder, customer.data.token)).status, 422);
    const legacy = await request('/orders', 'POST', { ...legacyOrder, address: within }, customer.data.token);
    assert.equal(legacy.status, 201);
    assert.equal((await request('/admin/restaurants/r1', 'PUT', { ...settings, latitude: 13.2 }, token)).status, 200);
    assert.equal((await request(`/orders/${legacy.data.id}/reorder`, 'POST', {}, customer.data.token)).status, 422);
  } finally {
    child.kill();
    if (child.exitCode === null && child.signalCode === null) await once(child, 'exit');
    const relative = path.relative(os.tmpdir(), directory);
    if (!relative.startsWith('mycanteen-delivery-') || relative.includes(path.sep)) throw new Error('Unsafe test cleanup target');
    fs.rmSync(directory, { recursive: true, force: true });
  }
});
