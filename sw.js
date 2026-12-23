/* CheckTiva service worker V23
   La pagina siempre se pide primero por internet para no quedar en version vieja.
   Supabase nunca se guarda en cache: eventos, cuentas y pendientes viajan en vivo. */
var CACHE = 'checktiva-v23';
var ARCHIVOS = ['./manifest.json', './icon-192.png', './icon-512.png'];

self.addEventListener('install', function(event) {
  event.waitUntil(
    caches.open(CACHE)
      .then(function(cache) { return cache.addAll(ARCHIVOS); })
      .then(function() { return self.skipWaiting(); })
  );
});

self.addEventListener('activate', function(event) {
  event.waitUntil(
    caches.keys().then(function(keys) {
      return Promise.all(keys.map(function(key) {
        return key === CACHE ? null : caches.delete(key);
      }));
    }).then(function() { return self.clients.claim(); })
  );
});

self.addEventListener('fetch', function(event) {
  var url = new URL(event.request.url);
  if (event.request.method !== 'GET') return;
  if (url.hostname.indexOf('supabase.co') !== -1) return;
  if (event.request.mode === 'navigate') {
    event.respondWith(
      fetch(event.request).catch(function() {
        return caches.match('./index.html?v=23');
      })
    );
    return;
  }
  event.respondWith(
    fetch(event.request).then(function(response) {
      var copia = response.clone();
      caches.open(CACHE).then(function(cache) { cache.put(event.request, copia); });
      return response;
    }).catch(function() {
      return caches.match(event.request);
    })
  );
});
