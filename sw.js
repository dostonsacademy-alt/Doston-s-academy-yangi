/* SINOV: sekin telefon internetini taqlid qiladi (150 ms, 1,6 Mbit/s) va bazaning o'rniga o'ylab topilgan javob beradi. Saytga chiqmaydi. */
const RTT = 150, BW = 200;                     // ms, bayt/ms
let S = { kesh: false, ushla: false, server: {} }, D = null, O = null, pipe = 0, ulan = {}, prefl = {}, L = [];
const kut = ms => new Promise(r => setTimeout(r, Math.max(ms, 0)));
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", e => e.waitUntil(self.clients.claim()));
self.addEventListener("message", e => { if (e.data.S) { S = Object.assign({ kesh: false, ushla: false, server: {} }, e.data.S); pipe = 0; ulan = {}; prefl = {}; L = []; } if (e.ports[0]) (async () => { await tayyor(); e.ports[0].postMessage(L); })(); });
const tayyor = async () => { if (!D) D = await (await fetch("data.json")).json(); if (!O) O = await (await fetch("olcham.json")).json(); };
async function tarmoq(host, bayt, server, pre) {   // ulanish (3 RTT) + javob (1 RTT) + server + yuklash navbati
  const n = Date.now(); if (!ulan[host]) ulan[host] = n + 3 * RTT;
  const bosh = Math.max(n, ulan[host]) + (pre ? RTT : 0) + RTT + (server || 0), ox = Math.max(bosh, pipe) + bayt / BW; pipe = ox; await kut(ox - Date.now());
}
self.addEventListener("fetch", e => {
  const u = new URL(e.request.url), yo = u.pathname.replace(new URL(self.registration.scope).pathname, "");
  if (/supabase\.co$/.test(u.hostname)) {
    const nom = u.pathname.split("/sayt_")[1]; if (!nom) return e.respondWith(new Response("{}", { status: 200 }));
    return e.respondWith((async () => { await tayyor(); const t = Date.now(); if (S.ushla) await kut(S.ushla); const b = JSON.stringify(D[nom] || {}), p = !prefl[nom]; prefl[nom] = 1; await tarmoq("api", b.length / 6, (S.server[nom] || 150), p); L.push([nom, t, Date.now()]); return new Response(b, { headers: { "Content-Type": "application/json", "Access-Control-Allow-Origin": "*" } }); })());
  }
  if (/fonts\.googleapis/.test(u.hostname)) return e.respondWith((async () => { if (!S.kesh) await tarmoq("gf", 900); return new Response("", { headers: { "Content-Type": "text/css" } }); })());
  if (!/^(eski|yangi)\//.test(yo)) return;
  e.respondWith((async () => {
    await tayyor(); const nav = e.request.mode === "navigate", k = yo.endsWith("/") ? yo + "index.html" : yo;
    if (nav) { ulan = {}; await tarmoq("gh", O[k] || 3000); if (S.oldindan) { ulan.api = Date.now() + 3 * RTT; } ulan.gf = Date.now() + 3 * RTT; }
    else if (!S.kesh) await tarmoq("gh", O[k] || 2000);
    const r = await fetch(e.request.url); return new Response(r.body, { headers: { "Content-Type": k.endsWith(".js") ? "text/javascript" : k.endsWith(".css") ? "text/css" : k.endsWith(".html") ? "text/html; charset=utf-8" : r.headers.get("Content-Type") || "" } });
  })());
});
