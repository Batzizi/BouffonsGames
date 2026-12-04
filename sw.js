// Service worker : le site est toujours à jour, sans Ctrl + F5.
// - Pages, CSS, JS et images du site : on redemande toujours au serveur s'il y a du nouveau
//   (réponse « rien n'a changé » très rapide si c'est le cas). Hors ligne : dernière copie connue.
// - Bibliothèques externes (jsdelivr) : servies tout de suite depuis le cache, mises à jour en fond.
// - Supabase (données, temps réel) et Deezer : jamais touchés.
const CACHE = "bg-v1";

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => {
  e.waitUntil((async () => {
    for (const nom of await caches.keys()) if (nom !== CACHE) await caches.delete(nom);
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", (e) => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  if (url.origin === self.location.origin) {
    e.respondWith((async () => {
      try {
        const rep = await fetch(req, { cache: "no-cache" });
        if (rep.ok && rep.type === "basic") {
          const copie = rep.clone();
          caches.open(CACHE).then((c) => c.put(req, copie)).catch(() => {});
        }
        return rep;
      } catch (err) {
        const enCache = await caches.match(req, { ignoreSearch: req.mode === "navigate" });
        if (enCache) return enCache;
        throw err;
      }
    })());
    return;
  }

  if (url.hostname === "cdn.jsdelivr.net") {
    e.respondWith((async () => {
      const cache = await caches.open(CACHE);
      const enCache = await cache.match(req);
      const frais = fetch(req).then((rep) => { if (rep.ok || rep.type === "opaque") cache.put(req, rep.clone()); return rep; });
      if (enCache) { e.waitUntil(frais.catch(() => {})); return enCache; }
      return frais;
    })());
  }
});
