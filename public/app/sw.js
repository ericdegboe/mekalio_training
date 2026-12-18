// No private page, account data or exercise is written to Cache Storage.
self.addEventListener('install', () => self.skipWaiting())
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()))
self.addEventListener('fetch', event => {
  if (event.request.mode !== 'navigate' || event.request.method !== 'GET') return
  event.respondWith(fetch(event.request).catch(() => new Response(
    '<!doctype html><html lang="fr"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>MeKalio</title><body style="background:#14232a;color:white;font:18px system-ui;text-align:center;padding:12%"><h1>Pause connexion</h1><p>Retrouve Internet pour reprendre ta séance.</p><a style="color:#90efe2" href="/app">Réessayer</a></body></html>',
    {headers:{'Content-Type':'text/html; charset=utf-8'}})))
})
