// Cache only game files. Never save login pages, browser storage or API calls.
const root = self.registration.scope;
const cacheName = 'ant-life-static-v1:' + root;
const local = ['127.0.0.1', 'localhost'].includes(self.location.hostname);
const shell = [
  'install.js', 'manifest.json', 'favicon.png', 'flutter_bootstrap.js',
  'main.dart.js', 'icons/Icon-192.png', 'icons/Icon-512.png',
  'icons/Icon-maskable-192.png', 'icons/Icon-maskable-512.png',
];
const documents = ['', 'index.html'];
const runtime = ['assets/', 'canvaskit/'];

self.addEventListener('install', event => {
  // On the local development server, the first load can happen before this
  // worker takes control. Save the launcher too so the local app can reopen.
  if (local) {
    event.waitUntil(caches.open(cacheName).then(cache =>
      cache.addAll([...shell, 'index.html'])));
  }
});
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || !request.url.startsWith(root) ||
      request.headers.has('range')) return;
  const path = request.url.slice(root.length);
  const document = local && documents.includes(path);
  if (!document && !shell.includes(path) &&
      !runtime.some(prefix => path.startsWith(prefix) && !path.includes('?'))) return;
  const key = document ? root + 'index.html' : request.url;
  event.respondWith((async () => {
    let response;
    try {
      response = await fetch(request);
    } catch (error) {
      const cached = await caches.match(key, {cacheName});
      if (cached) return cached;
      throw error;
    }
    const html = response.headers.get('Content-Type')?.includes('text/html');
    if (response.status === 200 && response.type === 'basic' && !response.redirected &&
        (document || !html) && !response.headers.get('Cache-Control')?.includes('no-store')) {
      const copy = response.clone();
      event.waitUntil(caches.open(cacheName).then(cache => cache.put(key, copy)).catch(() => {}));
    }
    return response;
  })());
});
