const http = require('node:http');
const path = require('node:path');

// Hostinger supplies NODE_ENV and PORT; production is the safe default.
process.chdir(__dirname);
process.env.NODE_ENV ||= 'production';
require('dotenv').config({ path: path.join(__dirname, 'backend', '.env') });
const next = require('next');
const { app: api, mongoReady, mongoose, isProduction } = require('./backend/server');
const port = Number(process.env.PORT || 3000);
const site = next({ dev: !isProduction, dir: path.join(__dirname, 'web_app'), port });
const handleSite = site.getRequestHandler();
let server;
let stopping = false;

async function shutdown() {
  if (stopping) return;
  stopping = true;
  const timer = setTimeout(() => process.exit(1), 10000);
  timer.unref();
  if (server) await new Promise(resolve => server.close(resolve));
  await Promise.allSettled([site.close(), mongoose.disconnect()]);
  clearTimeout(timer);
  process.exit(0);
}

process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);

async function start() {
  const ready = await mongoReady;
  if (isProduction && !ready) { process.exitCode = 1; return; }
  await site.prepare();
  server = http.createServer((req, res) => {
    const pathname = new URL(req.url || '/', 'http://localhost').pathname;
    if (pathname === '/api' || pathname.startsWith('/api/') || pathname === '/uploads' || pathname.startsWith('/uploads/')) return api(req, res);
    Promise.resolve(handleSite(req, res)).catch((error) => {
      console.error('Site request failed:', error);
      if (!res.headersSent) res.statusCode = 500;
      if (!res.writableEnded) res.end('Internal server error');
    });
  });
  server.listen(port, () => console.log(`My Canteen website and API running on port ${port}`));
}

start().catch(async () => {
  console.error('Could not start My Canteen.');
  await Promise.allSettled([site.close(), mongoose.disconnect()]);
  process.exitCode = 1;
});
