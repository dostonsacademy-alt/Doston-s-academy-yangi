/* Fon: Kelajak edu ma'lumotini Doston Academy bazasiga (Supabase, kelajak_yukla) yuboradi.
   Ruxsat — saytdagi «Kelajak edu» sahifasidan olingan sinxron kaliti (kengaytma oynasida kiritiladi). */
const URL = "https://htrzsqsajcdffnjgunpl.supabase.co/rest/v1/rpc/kelajak_yukla";
const KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh0cnpzcXNhamNkZmZuamd1bnBsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwMzEzMTcsImV4cCI6MjExMTYwNzMxN30.g7Uh1tkbIpkEeoNJOeILMMdpGjeP5Lw4z6qtgGbiWqE";   // ochiq (public) kalit — saytdagi bilan bir xil
chrome.runtime.onMessage.addListener((x, s, javob) => {
  if (!x || x.tur !== "yukla") return;
  (async () => {
    const { kalit } = await chrome.storage.local.get("kalit");
    if (!kalit) return javob({ xato: "Sinxron kaliti kiritilmagan — kengaytma belgisini bosing" });
    try {
      const r = await fetch(URL, { method: "POST", headers: { apikey: KEY, Authorization: "Bearer " + KEY, "Content-Type": "application/json" },
        body: JSON.stringify({ p_kalit: kalit, p_oy: x.oy, p_items: x.items, p_token_tugash: x.tokenTugash }) });
      const j = await r.json().catch(() => ({}));
      javob(r.ok ? j : { xato: j.message || ("Sayt xatosi " + r.status) });
    } catch (e) { javob({ xato: "Saytga ulanib bo'lmadi: " + e.message }); }
  })();
  return true;
});
