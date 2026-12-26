/* Telefonga eslatma (web push): davomat kechiksa yoki ishlar e'tiborsiz qolsa — sayt yopiq bo'lsa ham qurilmaga xabar keladi.
   Har kim o'z qurilmasida yoqadi: Profil → «Telefonga eslatma» yoki bosh sahifadagi taklif. Kimga va qachon — bazada (63-qism, push.yig).
   Bu yerda faqat obuna: ruxsat so'rash, qurilma manzilini sayt_push ga berish, o'chirish. Xabarni sw.js ko'rsatadi. */
(function () {
  const { esc, ic, toast } = UI, { LS } = API;
  const BOR = "serviceWorker" in navigator && "PushManager" in window && "Notification" in window;
  const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
  const KIM = "da_push", KEYIN = "da_push_keyin";   // KIM — shu qurilmada kim yoqqan (login); KEYIN — taklif shu vaqtgacha chiqmaydi
  const kerakmi = () => App.men && !App.men.kassir && !API.MINI;
  const login = () => App.men.foy.login;
  const reg = () => Promise.race([navigator.serviceWorker.ready, new Promise((_, x) => setTimeout(() => x(new Error("Sayt hali tayyor emas. Sahifani yangilab, qayta urinib ko'ring")), 8000))]);
  const obuna = async () => { const g = BOR && await navigator.serviceWorker.getRegistration(); return g ? g.pushManager.getSubscription() : null; };
  const ub = s => Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), c => c.charCodeAt(0));
  const b64 = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const soro = p => API.soro("push", p, { jim: true });
  function qurilma() {
    const u = navigator.userAgent, t = ios ? "iPhone / iPad" : /android/i.test(u) ? "Android" : /windows/i.test(u) ? "Windows" : /mac/i.test(u) ? "Mac" : "Qurilma";
    return t + " · " + (/edg\//i.test(u) ? "Edge" : /samsungbrowser/i.test(u) ? "Samsung Internet" : /firefox/i.test(u) ? "Firefox" : /chrome|crios/i.test(u) ? "Chrome" : "Safari");
  }
  const yubor = (s, qosh) => soro(Object.assign({ amal: "yoq", endpoint: s.endpoint, p256dh: b64(s.getKey("p256dh")), auth: b64(s.getKey("auth")), nom: qurilma() }, qosh));

  // h — bazadan kelgan holat (kalit oldindan olinadi: iPhone ruxsatni faqat bosishning o'zida so'rashga qo'yadi)
  async function yoq(h) {
    if (!h.kalit) throw new Error("Eslatmalar hali ishga tushirilmagan");
    const r = await Notification.requestPermission();
    if (r !== "granted") throw new Error(r === "denied" ? "Telefon ruxsat bermadi. Pastdagi yo'l bilan ruxsatni yoqing" : "Ruxsat berilmadi. Qayta bosib, «Ruxsat berish» ni tanlang");
    const g = await reg(), kalit = ub(h.kalit);
    let s = await g.pushManager.getSubscription();
    if (s && s.options && s.options.applicationServerKey && b64(s.options.applicationServerKey) !== h.kalit) { await s.unsubscribe(); s = null; }
    s = s || await g.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: kalit });
    const j = await yubor(s, { davomat: h.davomat, ishlar: h.ishlar });
    LS.set(KIM, login()); LS.set(KEYIN, null);
    return j;
  }
  async function ochir() {
    const s = await obuna().catch(() => null);
    LS.set(KIM, null);
    if (!s) return;
    const e = s.endpoint;
    await s.unsubscribe().catch(() => {});
    await soro({ amal: "ochir", endpoint: e });
  }

  // Nega ishlamasligi va nima qilish kerakligi
  function tosiq() {
    if (!BOR && ios && !PWA.standalone()) return { m: "iPhone'da eslatma faqat ekranga o'rnatilgan ilovaga keladi. Avval saytni ekranga qo'shing, keyin uni o'sha belgidan ochib, shu yerda yoqing.", ornat: true };
    if (!BOR && ios) return { m: "Buning uchun iOS 16.4 yoki undan yangisi kerak: Sozlamalar → Umumiy → Dasturiy ta'minotni yangilash." };
    if (!BOR) return { m: "Bu brauzer eslatmani qo'llamaydi. Saytni Chrome'da oching." };
    if (Notification.permission === "denied") return { m: ios ? "Ruxsat o'chirilgan: telefon Sozlamalari → Bildirishnomalar → Doston Academy → yoqing, keyin shu sahifani qayta oching."
      : "Ruxsat bloklangan: manzil yonidagi belgini bosing (o'rnatilgan ilovada: telefon Sozlamalari → Ilovalar → Doston Academy) → Bildirishnomalar → Ruxsat berish. Keyin sahifani yangilang." };
    return null;
  }

  const soat = d => String(Math.round(d / 6) / 10).replace(".", ",");
  const tugma = (k, y, sarl, izoh) => `<label class="list-item push-q"><div class="tx"><b>${sarl}</b><span>${izoh}</span></div><input type="checkbox" class="yoqgich" role="switch" data-p="${k}" ${y ? "checked" : ""} aria-label="${sarl}"></label>`;

  // Profil kartasi
  async function karta(w) {
    if (!w || !kerakmi()) return;
    const yoz = async h => {
      const t = tosiq(), y = !t && h.yoqiq && LS.get(KIM) === login();
      w.innerHTML = `${tugma("asosiy", y, "Shu qurilmaga eslatma", y ? "Yoqilgan" + (h.boshqa ? ` · yana ${h.boshqa} ta qurilmangizda ham` : "") : "Sayt yopiq bo'lsa ham keladi")}
        ${t ? `<div class="card-b"><div class="note"><span>${ic("alert")}</span><div><p style="margin:0">${esc(t.m)}</p>${t.ornat ? `<button class="btn sm" id="pOrnat" style="margin-top:10px">Qanday o'rnatiladi</button>` : ""}</div></div></div>` : ""}
        ${y ? tugma("davomat", h.davomat, "Davomat kechiksa", h.admin ? `O'z guruhingiz: dars boshlanganidan ${soat(h.t1)} va ${soat(h.t2)} soat o'tsa. Boshqa ustozlarniki: ${soat(h.t3)} soat` : `Faqat o'z guruhlaringiz: dars boshlanganidan ${soat(h.t1)} va ${soat(h.t2)} soat o'tsa`) : ""}
        ${y && h.admin ? tugma("ishlar", h.ishlar, "Kutib qolgan ishlar", "10:00 da bitta xabarda. So'rovlar 17:00 da ham") : ""}
        <div class="card-b small muted" style="display:flex;gap:10px;align-items:center;flex-wrap:wrap"><span style="flex:1;min-width:200px">Xabarlarda o'quvchi ismi, telefon va summa bo'lmaydi. Kechqurun, tunda va belgilab bo'lingach jim.</span>${y ? `<button class="btn sm" id="pSina">${ic("bell")} Sinab ko'rish</button>` : ""}</div>`;
      const a = w.querySelector('[data-p="asosiy"]'); if (t && !y) a.disabled = true;
      const o = w.querySelector("#pOrnat"); if (o) o.onclick = () => PWA.ornat();
      const s = w.querySelector("#pSina"); if (s) s.onclick = async () => { s.disabled = true; try { await soro({ amal: "sina", endpoint: (await obuna()).endpoint }); toast("Yuborildi, bir necha soniyada keladi", "ok"); } catch (e) { toast(e.message, "err"); } setTimeout(() => { s.disabled = false; }, 5000); };
      w.querySelectorAll("[data-p]").forEach(i => i.onchange = async () => {
        i.disabled = true;
        try {
          if (i.dataset.p === "asosiy") { if (i.checked) { h = await yoq(h); toast("Eslatma yoqildi", "ok"); } else { await ochir(); h = Object.assign({}, h, { yoqiq: false }); toast("Shu qurilmada eslatma o'chirildi"); } }
          else h = await yubor(await obuna(), { davomat: h.davomat, ishlar: h.ishlar, [i.dataset.p]: i.checked });
        } catch (e) { toast(e.message, "err"); }
        yoz(h);
      });
    };
    try { const s = await obuna().catch(() => null); await yoz(await soro({ amal: "holat", endpoint: s ? s.endpoint : null })); }
    catch (e) { w.innerHTML = `<div class="card-b"><div class="err-t">${esc(e.message)}</div></div>`; }
  }

  // Bosh sahifada bir marta taklif: «Keyin» — ikki hafta chiqmaydi
  let holat = null;
  async function bosh(el) {
    if (!kerakmi() || API.sifatida || LS.get(KIM) === login() || Number(LS.get(KEYIN) || 0) > Date.now()) return;
    if (!BOR ? !(ios && !PWA.standalone()) : Notification.permission === "denied") return;
    try { holat = holat || await soro({ amal: "holat" }); } catch (e) { return; }
    const s = el.querySelector(".salom");
    if (!s || !holat.kalit || el.querySelector(".push-taklif")) return;
    const d = document.createElement("div");
    d.className = "note blue push-taklif"; d.style.marginBottom = "16px";
    d.innerHTML = `<span>${ic("bell")}</span><div style="flex:1"><b>Telefonga eslatma kelsinmi?</b><p>Davomat${holat.admin ? " yoki muhim ish" : ""} esdan chiqsa, kichkina hazil bilan turtib qo'yamiz.</p>
      <div style="display:flex;gap:8px;margin-top:10px"><button class="btn pri sm" data-ha>${BOR ? "Yoqish" : "Qanday qilinadi"}</button><button class="btn sm" data-keyin>Keyin</button></div></div>`;
    d.querySelector("[data-keyin]").onclick = () => { LS.set(KEYIN, String(Date.now() + 14 * 864e5)); d.remove(); };
    d.querySelector("[data-ha]").onclick = async e => {
      if (!BOR) { location.hash = "#/profil"; return; }
      const b = e.currentTarget; b.disabled = true;
      try { await yoq(holat); toast("Eslatma yoqildi. Sozlash: Profil", "ok"); d.remove(); } catch (x) { toast(x.message, "err"); b.disabled = false; if (Notification.permission === "denied") location.hash = "#/profil"; }
    };
    s.after(d);
  }

  // Sayt ochilganda: eski xabarlar yig'ishtiriladi; brauzer obunani yangilagan yoki yo'qotgan bo'lsa — jimgina tiklanadi
  let tekshirildi = false;
  async function qobiq() {
    if (!BOR || !kerakmi()) return;
    try {
      const g = await reg();
      if (g.getNotifications) (await g.getNotifications()).forEach(n => n.close());
      if (tekshirildi || LS.get(KIM) !== login() || Notification.permission !== "granted") return;
      tekshirildi = true;
      const s = await g.pushManager.getSubscription(), h = await soro({ amal: "holat", endpoint: s ? s.endpoint : null });
      if (!h.yoqiq) await yoq(h);
    } catch (e) { /* eslatma ishlamasa ham sayt odatdagidek ishlaydi */ }
  }
  // Xabar bosilganda sayt ochiq bo'lsa — kerakli sahifaga o'tadi (sw.js)
  if (BOR) navigator.serviceWorker.addEventListener("message", e => { if (e.data && typeof e.data.otish === "string" && e.data.otish.startsWith("#/")) location.hash = e.data.otish; });

  // Chiqishda shu qurilmaga xabar kelishi to'xtaydi (keyingi odam birovning eslatmasini olmasin)
  const chiq = () => LS.get(KIM) ? Promise.race([ochir().catch(() => {}), new Promise(r => setTimeout(r, 2500))]) : Promise.resolve();

  window.Push = { karta, bosh, qobiq, chiq };
})();
