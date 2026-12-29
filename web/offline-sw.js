const scope = new URL(self.registration.scope);
const cacheName = `gitars-app-shell-v1:${scope.pathname}`;
const home = new URL('index.html', scope).href;

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    await cache.addAll([home, new URL('flutter_bootstrap.js', scope).href]);
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET' || request.headers.has('range')) return;

  const url = new URL(request.url);
  if (url.origin !== scope.origin || !url.pathname.startsWith(scope.pathname)) return;

  const path = url.pathname.slice(scope.pathname.length);
  const navigation = request.mode === 'navigate' && (path === '' || path === 'index.html');
  const catalog = path === 'data/catalog.json';
  const runtimeAsset = /^(?:main\.dart[.-]|flutter_bootstrap\.js$|assets\/|canvaskit\/|icons\/|manifest\.json$)/.test(path);
  if (!navigation && !runtimeAsset && !catalog) return;

  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    const key = navigation ? home : catalog ? new URL(path, scope).href : request;
    try {
      const refresh = catalog || navigation || path === 'flutter_bootstrap.js' || path.startsWith('main.dart');
      const response = await fetch(request, refresh ? {cache: 'no-cache'} : undefined);
      if (response.ok) {
        try {
          await cache.put(key, response.clone());
        } catch (_) {
          // A storage limit should not block loading the app online.
        }
      }
      if (response.ok) return response;
      return (await cache.match(key)) ?? response;
    } catch (_) {
      return (await cache.match(key)) ?? Response.error();
    }
  })());
});
