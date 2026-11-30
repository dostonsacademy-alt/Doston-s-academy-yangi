/* API: Apps Script web app bilan aloqa. Token — localStorage da; PIN muddati o'tsa server "PIN" qaytaradi. */
(function () {
  const CFG = window.DA_CONFIG || {};
  const DEMO = !CFG.API_URL || /[?&]demo=1/.test(location.search);
  const LS = {
    get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
    set(k, v) { try { v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch (e) { } }
  };
  const holat = { token: LS.get("da_token"), sifatida: LS.get("da_sifatida") || "", kutish: null };
  const kesh = new Map();

  function xato(xabar, kod) { const e = new Error(xabar); e.kod = kod || ""; return e; }

  async function yubor(q) {
    if (DEMO) return window.DA_DEMO.ish(q);
    let r;
    try {
      r = await fetch(CFG.API_URL, { method: "POST", body: JSON.stringify(q), redirect: "follow" });
    } catch (e) { throw xato("Internet yoki server bilan aloqa yo'q. Qayta urinib ko'ring.", "TARMOQ"); }
    if (!r.ok) throw xato("Server xatosi: " + r.status, "TARMOQ");
    let j;
    try { j = await r.json(); } catch (e) { throw xato("Server javobi noto'g'ri (API havolasi to'g'rimi?)", "TARMOQ"); }
    return j;
  }

  // so'rov: PIN / kirish kerak bo'lsa — App ga aytadi, PIN kiritilgach o'zi qayta yuboradi
  async function soro(amal, p, opt) {
    opt = opt || {};
    const q = Object.assign({ amal, token: holat.token, sifatida: holat.sifatida || undefined }, p || {});
    const j = await yubor(q);
    if (j.ok) {
      if (opt.kesh) kesh.set(opt.kesh, j);
      return j;
    }
    if (j.kod === "KIRISH") { API.chiqdi(); throw xato(j.xato, "KIRISH"); }
    if ((j.kod === "PIN" || j.kod === "PIN_ORNAT") && API.pinKerak && !opt.pinsiz) {
      await API.pinKerak(j.kod);           // foydalanuvchi PIN kiritguncha kutadi
      return soro(amal, p, opt);
    }
    throw xato(j.xato || "Xato", j.kod);
  }

  const API = {
    DEMO,
    get token() { return holat.token; },
    get sifatida() { return holat.sifatida; },
    setSifatida(v) { holat.sifatida = v || ""; LS.set("da_sifatida", v || null); kesh.clear(); },
    kesh(k) { return kesh.get(k); },
    keshTozala() { kesh.clear(); },
    pinKerak: null,
    onChiqdi: null,
    async kirish(login, parol) {
      const j = await yubor({ amal: "kirish", login, parol });
      if (!j.ok) throw xato(j.xato, j.kod);
      holat.token = j.token; LS.set("da_token", j.token);
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    async pin(pin) {
      const j = await yubor({ amal: "pin", token: holat.token, pin });
      if (!j.ok) { if (j.kod === "KIRISH") API.chiqdi(); throw xato(j.xato, j.kod); }
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    async pinOrnat(yangiPin, parol) {
      const j = await yubor({ amal: "pinOrnat", token: holat.token, yangiPin, parol });
      if (!j.ok) { if (j.kod === "KIRISH") API.chiqdi(); throw xato(j.xato, j.kod); }
      LS.set("da_pin_vaqt", String(Date.now()));
      return j;
    },
    async chiqish() { try { await yubor({ amal: "chiqish", token: holat.token }); } catch (e) { } API.chiqdi(); },
    chiqdi() { holat.token = null; LS.set("da_token", null); kesh.clear(); if (API.onChiqdi) API.onChiqdi(); },
    pinVaqt() { return Number(LS.get("da_pin_vaqt") || 0); },
    soro,
    LS
  };
  window.API = API;
})();
