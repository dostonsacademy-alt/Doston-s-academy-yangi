/* API: Supabase bilan aloqa.
   Kirish — Supabase Auth (login@doston.local + parol), keyin PIN (bazada tekshiriladi).
   Har sahifa — baza funksiyasi: sayt_<amal>(p jsonb). Oxirgi javoblar qurilmada saqlanadi — sahifa darhol ochiladi.
   Telegram Mini App (window.DA_MINI): kirish Telegram imzosi bilan — har so'rov mini_soro(initData, amal, p) orqali. */
(function () {
  const CFG = window.DA_CONFIG || {};
  const LS = {
    get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
    set(k, v) { try { v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch (e) { } }
  };
  if (!window.supabase || !CFG.SUPABASE_URL) {
    document.addEventListener("DOMContentLoaded", () => { document.body.innerHTML = "<p style='padding:24px;font-family:sans-serif'>Sozlama xatosi: Supabase ulanmagan (js/config.js).</p>"; });
    return;
  }
  const MINI = !!window.DA_MINI;
  const TG = window.Telegram && window.Telegram.WebApp;
  const initData = () => (TG && TG.initData) || "";
  const sb = window.supabase.createClient(CFG.SUPABASE_URL, CFG.SUPABASE_ANON_KEY, {
    auth: MINI ? { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }
               : { persistSession: true, autoRefreshToken: true, storageKey: "da_auth", detectSessionInUrl: false }
  });
  const holat = { sessiya: null, sifatida: LS.get("da_sifatida") || "" };

  // ------------------------------------------------ Qurilmadagi kesh
  const KS = MINI ? "da_kesh_mini" : "da_kesh_v3";
  let kesh = {};
  try { kesh = JSON.parse(LS.get(KS) || "{}") || {}; } catch (e) { kesh = {}; }
  let saqlaT = null;
  const keshSaqla = () => {
    clearTimeout(saqlaT);
    saqlaT = setTimeout(() => {
      let s = JSON.stringify(kesh);
      while (s.length > 3e6 && Object.keys(kesh).length > 1) {
        const eski = Object.keys(kesh).sort((a, b) => kesh[a].t - kesh[b].t)[0];
        delete kesh[eski]; s = JSON.stringify(kesh);
      }
      LS.set(KS, s);
    }, 300);
  };
  const keshTozala = () => { kesh = {}; LS.set(KS, null); };

  function xato(xabar, kod) { const e = new Error(xabar); e.kod = kod || ""; return e; }
  // Supabase xatosi → { xabar, kod } (kod bazadan "hint" da keladi)
  function xatoAyir(e) {
    if (!e) return xato("Noma'lum xato");
    if (/Failed to fetch|NetworkError|network|Load failed|fetch failed/i.test(e.message || "")) return xato("Internet yoki server bilan aloqa yo'q. Qayta urinib ko'ring.", "TARMOQ");
    if (e.code === "PGRST301" || /JWT expired|invalid JWT|JWSError/i.test(e.message || "")) return xato("Sessiya tugagan. Qayta kiring.", "KIRISH");
    if (e.code === "57014" || /statement timeout/i.test(e.message || "")) return xato("Server ulgurmadi, hech narsa o'zgarmadi. Bir daqiqadan keyin yana urinib ko'ring.", "VAQT");
    return xato(e.message || "Xato", e.hint || e.code || "");
  }

  // chegara (ms) — faqat o'qiydigan so'rovlarga: shu vaqtda javob kelmasa to'xtatiladi va «Qayta urinish» chiqadi (yozadigan so'rov hech qachon uzilmaydi)
  async function rpc(nom, args, chegara) {
    let so = sb.rpc(nom, args || {}), t = 0, uzildi = false;
    if (chegara && window.AbortController && so.abortSignal) { const c = new AbortController(); t = setTimeout(() => { uzildi = true; c.abort(); }, chegara); so = so.abortSignal(c.signal); }
    try {
      const { data, error } = await so;
      if (error) throw uzildi ? xato("Internet juda sekin: javob kelmadi. Qayta urinib ko'ring.", "TARMOQ") : xatoAyir(error);
      return data;
    } finally { clearTimeout(t); }
  }

  // Yuklanish belgisi uchun (js/ui.js): hozir kutilayotgan so'rovlar. Javob kelsa ham, xato bo'lsa ham ro'yxatdan chiqadi — belgi osilib qolmaydi
  const OQISH = new Set(["men", "bosh", "guruhlar", "jurnal", "oquvchilar", "oquvchi", "reestr", "davlat", "reestrJadval", "ulushTafsil", "tolovlar", "kassaOquvchilar", "qarzdorlar", "statistika", "foyda", "oqituvchilar",
    "oyligim", "otpechatka", "foydalanuvchilar", "sozlamalar", "testlar", "sorovlar", "jurnalLog", "oyNarx", "oyyopish", "kelajak"]);
  const OZI = new Set(["belgila", "reestrBelgila", "bildirishnomalar", "belgilar", "zaxira", "zaxirayukla", "hisobDavom", "yangila", "push", "etiborsiz"]);   // o'z joyida holatini ko'rsatadi
  const JIMLAR = new Set(["bildirishnomalar", "belgilar", "push", "etiborsiz"]);   // bulardan keyin menyudagi belgilarni qayta so'rash shart emas
  const kutish = new Set();
  const xabarBer = () => { try { if (API.onKutish) API.onKutish(kutish); } catch (e) { /* belgi ishga xalaqit bermaydi */ } };

  // so'rov: PIN / kirish kerak bo'lsa — App ga aytadi, PIN kiritilgach o'zi qayta yuboradi
  async function soro(amal, p, opt) {
    opt = opt || {};
    const arg = Object.assign({}, p || {}), sf = holat.sifatida, oqish = OQISH.has(amal);
    if (sf) arg.sifatida = sf;
    const k = opt.jim ? null : { t: Date.now(), tur: oqish || OZI.has(amal) ? "" : arg.tekshir ? "hisob" : "saqlash" };
    if (k) { kutish.add(k); xabarBer(); }
    try {
      let j;
      try {
        j = MINI ? await rpc("mini_soro", { p_init: initData(), p_amal: amal, p: arg }, oqish ? 30000 : 0)
                 : await rpc("sayt_" + amal.toLowerCase(), { p: arg }, oqish ? 30000 : 0);
      } finally { if (k) { kutish.delete(k); xabarBer(); } }
      if (amal === "men" && !MINI && j) LS.set("da_men", JSON.stringify({ t: Date.now(), login: LS.get("da_login"), sf, j }));
      if (j && j.pinXato) throw xato(j.pinXato, j.kod);   // muhim amalda PIN noto'g'ri: hech narsa saqlanmadi
      if (!oqish && !JIMLAR.has(amal) && API.onSaqlandi) API.onSaqlandi();
      if (opt.kesh) { kesh[opt.kesh] = { t: Date.now(), j }; keshSaqla(); }
      return j;
    } catch (e) {
      if (e.kod === "KIRISH") { document.querySelectorAll(".modal-bg").forEach(x => x.remove()); if (MINI) { if (API.onMiniKirish) API.onMiniKirish(e); } else API.chiqdi(); throw e; }
      if ((e.kod === "PIN" || e.kod === "PIN_ORNAT") && API.pinKerak && !opt.pinsiz) {
        await API.pinKerak(e.kod);
        return soro(amal, p, opt);
      }
      throw e;
    }
  }

  const API = {
    sb,
    MINI, TG,
    get token() { return MINI ? !!initData() : !!holat.sessiya; },
    // Mini App: mini_<nom>(p_init, ...) — Telegram imzosi har so'rovda
    mini(nom, args) { return rpc("mini_" + nom, Object.assign({ p_init: initData() }, args || {})); },
    get sifatida() { return holat.sifatida; },
    setSifatida(v) { holat.sifatida = v || ""; LS.set("da_sifatida", v || null); },
    kesh(k) { return kesh[k] && kesh[k].j; },
    keshQoy(k, j) { kesh[k] = { t: Date.now(), j }; keshSaqla(); },
    keshTozala,
    ozgardi() { if (API.onYangi) setTimeout(API.onYangi, 50); },   // baza darhol yangilanadi — joriy sahifani qayta o'qish
    // Hamma summa qayta hisoblanadigan amallar (56-qism): baza bo'lib-bo'lib hisoblaydi, qoldi = 0 bo'lguncha davom ettiramiz.
    // davom — keyingi bo'lak so'rovi (oyni yopish o'zini qayta chaqiradi); holat(bajarildi, jami) — ekranga
    async qismlab(amal, p, holat, davom) {
      let j = await soro(amal, Object.assign({ qism: true }, p)), oldin = j.qoldi, bosh = j;
      for (let i = 0; j.qoldi > 0 && i < 200; i++) {
        if (holat) holat(Math.max(bosh.jami - j.qoldi, 0), bosh.jami);
        if (i && j.qoldi >= oldin) await new Promise(r => setTimeout(r, 1500));   // orqa fondagi ish hisoblayapti — kutamiz
        oldin = j.qoldi;
        try { j = davom ? await soro(amal, Object.assign({ qism: true, davom: true }, p)) : await soro("hisobDavom", {}); }
        catch (e) { if (davom) throw e; return Object.assign({}, bosh, { orqada: true }); }   // o'zgarish saqlangan, qolganini baza o'zi tugatadi
      }
      return davom ? j : Object.assign({}, bosh, { orqada: j.qoldi > 0 });
    },
    // Oxirgi marta kim kirgani (menyu va qobiq uchun): sayt shu bilan darhol chiziladi, yangisi orqada so'raladi.
    // Faqat shu login va PIN muddati tugamagan bo'lsa beriladi; chiqishda va boshqa login kirganda o'chadi
    menSaqlangan() {
      try {
        const m = JSON.parse(LS.get("da_men") || "null");
        if (!m || !m.j || MINI || m.login !== LS.get("da_login") || (m.sf || "") !== holat.sifatida) return null;
        if (m.j.joriy !== new Date(Date.now() + 5 * 36e5).toISOString().slice(0, 7)) return null;   // yangi oy boshlangan
        return m.j;
      } catch (e) { return null; }
    },
    pinOtgan(m) { const v = API.pinVaqt(); return !v || Date.now() - v > ((m && m.pinDaqiqa) || 60) * 60000; },
    kirilgan() { return !!LS.get("da_auth"); },
    pinKerak: null, onChiqdi: null, onYangi: null, onKutish: null, onSaqlandi: null,
    async tayyor() {
      if (MINI) return !!initData();
      const { data } = await sb.auth.getSession();
      holat.sessiya = data.session;
      sb.auth.onAuthStateChange((ev, s) => { holat.sessiya = s; if (ev === "SIGNED_OUT" && API.onChiqdi) API.onChiqdi(); });
      return !!data.session;
    },
    async kirish(login, parol) {
      login = String(login || "").trim().toLowerCase();
      if (!/^[a-z0-9._-]{3,30}$/.test(login)) throw xato("Login noto'g'ri");
      const { data, error } = await sb.auth.signInWithPassword({ email: login + "@doston.local", password: parol });
      if (error) throw xato(/invalid/i.test(error.message) ? "Login yoki parol noto'g'ri" : error.message);
      holat.sessiya = data.session;
      if (LS.get("da_login") !== login) { keshTozala(); LS.set("da_men", null); }
      LS.set("da_login", login);
      const j = await rpc("pin_kirishda");
      if (j.kod === "PIN") throw xato("Kirishda xato, qayta urinib ko'ring");
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    // Barmoq izi bilan ochilgan yangi sessiya (js/otpechatka.js). Avval baza ruxsatini tekshiramiz: rad etilsa, hozirgi sessiya joyida qoladi
    async sessiyaBilan(d) {
      const so = (yol, tok, tana) => fetch(CFG.SUPABASE_URL + yol, { method: "POST", headers: { apikey: CFG.SUPABASE_ANON_KEY, Authorization: "Bearer " + tok, "Content-Type": "application/json" }, body: JSON.stringify(tana || {}) });
      let j;
      try { const r = await so("/rest/v1/rpc/pin_kirishda", d.access_token); j = await r.json(); if (!r.ok) throw xatoAyir(j); } catch (e) { throw e.kod === undefined ? xatoAyir(e) : e; }
      if (!j.ok) throw xato(j.xato || "Kirishda xato, qayta urinib ko'ring", j.kod === "KIRISH" ? "OTP_YOQ" : j.kod);
      const eski = holat.sessiya && holat.sessiya.access_token, login = String((d.user && d.user.email) || "").split("@")[0], boshqa = LS.get("da_login") !== login;
      const { data, error } = await sb.auth.setSession({ access_token: d.access_token, refresh_token: d.refresh_token });
      if (error) throw xatoAyir(error);
      holat.sessiya = data.session;
      if (eski && eski !== d.access_token) so("/auth/v1/logout?scope=local", eski).catch(() => { });   // almashgan eski sessiya ochiq qolmasin
      if (boshqa) { keshTozala(); LS.set("da_men", null); API.setSifatida(""); }
      LS.set("da_login", login);
      LS.set("da_pin_vaqt", j.pinHam || j.pinOrnat ? null : String(Date.now()));
      return Object.assign({ boshqa }, j);
    },
    async pin(pin) {
      const j = await rpc("pin_tekshir", { p_pin: pin });
      if (!j.ok) { if (j.kod === "KIRISH") { await sb.auth.signOut(); } throw xato(j.xato || "PIN noto'g'ri", j.kod); }
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    async pinOrnat(yangiPin, parol) {
      const j = await rpc("pin_ornat", { p_yangi: yangiPin, p_parol: parol || null });
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    async chiqish() { try { if (window.Push) await Push.chiq(); } catch (e) { } try { await sb.auth.signOut(); } catch (e) { } API.chiqdi(); },
    chiqdi() { holat.sessiya = null; keshTozala(); LS.set("da_men", null); LS.set("da_sifatida", null); holat.sifatida = ""; if (API.onChiqdi) API.onChiqdi(); },
    pinVaqt() { return Number(LS.get("da_pin_vaqt") || 0); },
    soro, rpc, LS
  };
  window.API = API;
})();
