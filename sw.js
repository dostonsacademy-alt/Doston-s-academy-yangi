/* Doston Academy — service worker: saytni ilova qilib o'rnatish (PWA), tez ochilish, internet yo'qligida xabar.
   Ma'lumotlar (Supabase) keshlanmaydi — har doim bazadan olinadi. Har yangilanishda VERSIYA o'zgaradi (index.html ?v= bilan birga). */
const VERSIYA = "da-v68";
const OLDINDAN = ["manifest.webmanifest", "img/icon-192.png", "img/belgi.png", "img/logo.png", "img/favicon-32.png", "img/push-belgi.png"];
const SAHIFA_KUTISH = 1500;   // ms: tarmoq shu vaqtda javob bermasa, sahifa keshdan ochiladi

const OFLAYN_LOGO = new URL("img/logo.png", self.registration ? self.registration.scope : self.location.href).href;
const OFLAYN = `<!doctype html><html lang="uz"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Doston Academy — internet yo'q</title><style>body{margin:0;min-height:100vh;display:grid;place-items:center;font-family:system-ui,sans-serif;background:#f5f6f8;color:#111827;text-align:center;padding:20px}
.l{width:112px;height:112px;border-radius:24px;background:#fff;display:block;object-fit:contain;margin:0 auto 18px}
button{margin-top:18px;height:44px;padding:0 22px;border:0;border-radius:12px;background:#2563eb;color:#fff;font-size:15px;font-weight:600;cursor:pointer}
@media(prefers-color-scheme:dark){body{background:#0b1220;color:#e5e7eb}}</style></head>
<body><div><img class="l" src="${OFLAYN_LOGO}" alt=""><h2 style="margin:0 0 6px">Internet yo'q</h2><p style="margin:0;color:#6b7280">Ulanish tiklangach, sahifani yangilang.</p>
<button onclick="location.reload()">Qayta urinish</button></div></body></html>`;

// Yangi versiyaning hamma kodi oldindan olinadi (ro'yxati index.html dan): «Yangilash» bosilgach yoki keyingi ochilishda qayta yuklanmaydi
self.addEventListener("install", e => {
  e.waitUntil((async () => {
    const c = await caches.open(VERSIYA);
    await c.addAll(OLDINDAN).catch(() => {});
    const j = await fetch("./", { cache: "no-cache" }).catch(() => null);
    if (!j || !j.ok) return;
    const html = await j.clone().text();
    await c.put("./", j);
    await Promise.all(Array.from(new Set(html.match(/(?:js|css)\/[\w./-]+\?v=[\w.]+/g) || []), u => c.add(u).catch(() => {})));
  })());
});

self.addEventListener("activate", e => {
  e.waitUntil((async () => {
    for (const k of await caches.keys()) if (k !== VERSIYA) await caches.delete(k);
    if (self.registration.navigationPreload) await self.registration.navigationPreload.enable().catch(() => {});
    await self.clients.claim();
  })());
});

// Sahifa «Yangilash» tugmasi bosilganda yangi versiya darhol ishga tushadi
self.addEventListener("message", e => { if (e.data === "yangila") self.skipWaiting(); });

// ---------------------------------------------------------------- Telefonga eslatma (push): matn bazadan tayyor keladi (supabase/functions/push)
self.addEventListener("push", e => {
  let n = {};
  try { n = e.data.json().notification || {}; } catch (_) { /* bo'sh yoki buzuq xabar: baribir ko'rsatish shart */ }
  e.waitUntil(self.registration.showNotification(n.title || "Doston Academy", {
    body: n.body || "Saytda sizni kutayotgan ish bor.", tag: n.tag || "eslatma", renotify: true, lang: "uz",
    icon: "img/icon-192.png", badge: "img/push-belgi.png", data: { url: n.navigate || "" }
  }));
});
// Bosilganda: sayt ochiq bo'lsa o'sha oyna, bo'lmasa yangisi — kerakli sahifada. Faqat shu saytning manzili ochiladi
self.addEventListener("notificationclick", e => {
  e.notification.close();
  const asos = self.registration.scope;
  let otish = "#/";
  try { const u = new URL((e.notification.data || {}).url, asos); if (u.href.startsWith(asos) && u.hash.startsWith("#/")) otish = u.hash; } catch (_) { }
  e.waitUntil((async () => {
    for (const o of await self.clients.matchAll({ type: "window", includeUncontrolled: true })) {
      if (!o.url.startsWith(asos) || o.url.includes("/mini/") || !("focus" in o)) continue;
      const f = await o.focus().catch(() => null);
      if (f) { f.postMessage({ otish }); return; }
    }
    await self.clients.openWindow(asos + otish);
  })());
});

const shriftmi = u => u.hostname === "fonts.googleapis.com" || u.hostname === "fonts.gstatic.com";

self.addEventListener("fetch", e => {
  const r = e.request;
  if (r.method !== "GET") return;
  const u = new URL(r.url);
  const ozimiz = u.origin === self.location.origin;
  if (!ozimiz && !shriftmi(u)) return;                         // Supabase va boshqa so'rovlar — to'g'ridan-to'g'ri tarmoqqa
  if (ozimiz && (u.pathname.includes("/mini/") || u.pathname.includes("/kengaytma") || u.pathname.endsWith("/sw.js"))) return;

  // Sahifa: avval tarmoq (doim eng yangi). 1,5 soniyada javob bo'lmasa — keshdagi, u ham bo'lmasa tarmoq kutiladi, internet yo'q bo'lsa — «internet yo'q»
  if (r.mode === "navigate") {
    let html = null;   // tarmoqdan kelgan sahifa matni (keshga yozilgach)
    const tarmoq = (async () => {
      const javob = (await e.preloadResponse) || await fetch(r);
      if (javob.ok) { const n = javob.clone(), m = javob.clone(); html = caches.open(VERSIYA).then(c => c.put("./", n)).then(() => m.text()).catch(() => ""); e.waitUntil(html); }
      return javob;
    })();
    e.waitUntil(tarmoq.catch(() => {}));
    e.respondWith((async () => {
      const kesh = await (await caches.open(VERSIYA)).match("./");
      try {
        if (!kesh) return await tarmoq;
        const j = await Promise.race([tarmoq, new Promise(k => setTimeout(k, SAHIFA_KUTISH))]);
        if (j) return j;
        // Kech kelgan javob «tuzatish kiritilyapti» sahifasi bo'lsa — ochilgan oynalar unga o'tadi
        e.waitUntil(tarmoq.then(async () => {
          if (/tuzatish kiritilyapti<\/title>/.test(await html || "")) for (const o of await self.clients.matchAll({ type: "window" })) if (!o.url.includes("/mini/")) o.postMessage("tamir");
        }).catch(() => {}));
        return kesh;
      } catch (_) {
        return kesh || new Response(OFLAYN, { headers: { "Content-Type": "text/html; charset=utf-8" } });
      }
    })());
    return;
  }

  // ?v= li fayllar va shriftlar o'zgarmaydi — avval kesh; qolganlari — keshdan berib, orqada yangilash
  e.respondWith((async () => {
    const c = await caches.open(VERSIYA);
    const bor = await c.match(r);
    if (bor && (u.searchParams.has("v") || shriftmi(u))) return bor;
    const ol = fetch(r).then(j => { if (j.ok || j.type === "opaque") c.put(r, j.clone()); return j; });
    if (bor) { e.waitUntil(ol.catch(() => {})); return bor; }
    return ol;
  })());
});
