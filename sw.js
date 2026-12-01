// 離線用：先用網絡，冇網先用 cache
const CACHE = 'jcl-v4';
const FILES = ['./', 'index.html', 'manifest.json', 'icon-180.png', 'icon-192.png', 'icon-512.png'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES)));
  self.skipWaiting();
});
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {
  // 登入同雲端同步嘅請求唔好掂，直接行網絡
  const host = new URL(e.request.url).hostname;
  if (e.request.method !== 'GET' || (/(googleapis|firebaseapp)\.com$/.test(host) && host !== 'fonts.googleapis.com')) return;
  e.respondWith(
    fetch(e.request)
      .then(r => { const copy = r.clone(); caches.open(CACHE).then(c => c.put(e.request, copy)); return r; })
      .catch(() => caches.match(e.request))
  );
});
