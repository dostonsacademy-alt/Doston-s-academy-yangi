/* Barmoq izi, yuz yoki ekran qulfi bilan kirish (passkey / WebAuthn), 65-qism.
   Barmoq izi qurilmadan chiqmaydi: telefon faqat «egasi tasdiqladi» degan imzoni beradi, uni Supabase Auth tekshiradi (/auth/v1/passkeys/…),
   qaysi qurilmaga ruxsat borligini esa bazamiz (pin_kirishda, sayt_otpechatka*). Parol yoki kalit bu yerda saqlanmaydi.
   Supabase'da passkey tajriba holatida: o'zgarsa faqat shu fayl tuzatiladi. O'chiq bo'lsa login va parol odatdagidek ishlaydi. */
(function () {
  const API = window.API, CFG = window.DA_CONFIG || {};
  if (!API || API.MINI) return;
  const LS = API.LS, UA = navigator.userAgent, BELGI = "da_otp";   // shu brauzerda qo'shilgan: kirish oynasida tugma chiqadi
  const ios = /iphone|ipad|ipod/i.test(UA) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1), mac = !ios && /macintosh/i.test(UA), win = /windows/i.test(UA);
  const NOMI = ios || mac ? "Face ID yoki Touch ID" : win ? "Windows Hello" : "Barmoq izi";

  const xato = (m, kod) => { const e = new Error(m); e.kod = kod || ""; return e; };
  const b64 = b => { let s = ""; new Uint8Array(b).forEach(x => { s += String.fromCharCode(x); }); return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); };
  const bayt = s => { s = s.replace(/-/g, "+").replace(/_/g, "/"); return Uint8Array.from(atob(s + "===".slice((s.length + 3) % 4)), c => c.charCodeAt(0)); };

  async function auth(yol, tana, token) {
    let r, j = null;
    try { r = await fetch(CFG.SUPABASE_URL + "/auth/v1/passkeys/" + yol, { method: "POST", headers: { apikey: CFG.SUPABASE_ANON_KEY, Authorization: "Bearer " + (token || CFG.SUPABASE_ANON_KEY), "Content-Type": "application/json" }, body: JSON.stringify(tana || {}) }); }
    catch (e) { throw xato("Internet yoki server bilan aloqa yo'q. Qayta urinib ko'ring.", "TARMOQ"); }
    try { j = await r.json(); } catch (e) { /* bo'sh javob */ }
    if (r.ok) return j;
    const kod = (j && (j.error_code || (typeof j.code === "string" && j.code))) || "";
    if (kod === "passkey_disabled") throw xato("Barmoq izi bilan kirish hozir o'chiq. Login va parol bilan kiring.", "OTP_OCHIQMAS");
    if (r.status === 429) throw xato("Juda ko'p urinish bo'ldi. Bir necha daqiqadan keyin urinib ko'ring.", "KOP");
    if (kod === "webauthn_challenge_expired" || kod === "webauthn_challenge_not_found") throw xato("Vaqt o'tib ketdi. Yana bir marta bosing.", "VAQT");
    if (/^authentication/.test(yol) && r.status < 500) throw xato("Bu qurilma ro'yxatda yo'q yoki o'chirilgan. Login va parol bilan kiring.", "OTP_YOQ");
    throw xato("Qurilma qo'shilmadi. Qayta urinib ko'ring.", kod);
  }
  // Telefon oynasidagi xatolar
  function oynaXato(e) {
    if (e && e.name === "InvalidStateError") return xato("Bu qurilma allaqachon qo'shilgan. Kirish oynasida tugmasi chiqadi", "BOR");
    if (e && (e.name === "NotAllowedError" || e.name === "AbortError")) return xato("Tasdiqlanmadi. Yana bir marta urinib ko'ring.", "BEKOR");
    if (e && e.name === "NotSupportedError") return xato("Bu qurilmada barmoq izi bilan kirib bo'lmaydi. Telefonda ekran qulfi yoqilganini tekshiring.", "YOQ");
    return xato("Qurilma javob bermadi. Qayta urinib ko'ring.", "OYNA");
  }

  async function mavjud() {
    try { return !!(window.isSecureContext && navigator.credentials && window.PublicKeyCredential && await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable()); } catch (e) { return false; }
  }
  async function qurilmaNomi() {
    let model = "";
    try { model = (await navigator.userAgentData.getHighEntropyValues(["model"])).model || ""; } catch (e) { /* Safari, Firefox */ }
    const q = ios ? (/ipad/i.test(UA) || navigator.platform === "MacIntel" ? "iPad" : "iPhone") : /android/i.test(UA) ? "Android telefon" + (model ? " (" + model + ")" : "") : win ? "Windows kompyuter" : mac ? "Mac" : "Qurilma";
    const b = /edg/i.test(UA) ? "Edge" : /samsungbrowser/i.test(UA) ? "Samsung Internet" : /opr\/|opera/i.test(UA) ? "Opera" : /yabrowser/i.test(UA) ? "Yandex" : /firefox|fxios/i.test(UA) ? "Firefox" : /chrome|crios/i.test(UA) ? "Chrome" : /safari/i.test(UA) ? "Safari" : "";
    return q + (b ? ", " + b : "");
  }

  // Kirish: javob { boshqa: true } — oldin shu brauzerda boshqa xodim bo'lgan
  let ketyapti = false;
  async function kir() {
    if (ketyapti) throw xato("Kutib turing…", "BEKOR");
    ketyapti = true;
    try {
      const o = await auth("authentication/options");
      let c;
      try { c = await navigator.credentials.get({ publicKey: { challenge: bayt(o.options.challenge), rpId: o.options.rpId, timeout: 60000, userVerification: "required" } }); } catch (e) { throw oynaXato(e); }
      if (!c) throw oynaXato();
      let d;
      try {
        d = await auth("authentication/verify", { challenge_id: o.challenge_id, credential: { id: c.id, rawId: b64(c.rawId), type: c.type, authenticatorAttachment: c.authenticatorAttachment || undefined, clientExtensionResults: {},
          response: { authenticatorData: b64(c.response.authenticatorData), clientDataJSON: b64(c.response.clientDataJSON), signature: b64(c.response.signature), userHandle: c.response.userHandle ? b64(c.response.userHandle) : undefined } } });
      } catch (e) {
        // o'chirilgan kalit telefon ro'yxatida qolib ketmasin (yangi Chrome'da ishlaydi)
        if (e.kod === "OTP_YOQ") { LS.set(BELGI, null); try { await PublicKeyCredential.signalUnknownCredential({ rpId: o.options.rpId, credentialId: c.id }); } catch (x) { /* yo'q */ } }
        throw e;
      }
      let j;
      try { j = await API.sessiyaBilan(d); } catch (e) { if (e.kod === "OTP_YOQ") LS.set(BELGI, null); throw e; }
      LS.set(BELGI, "1");
      return j;
    } finally { ketyapti = false; }
  }

  // Qo'shish: PIN → telefonning o'z oynasi → ro'yxatga olish. Telefon oynasi tugma bosilishi bilan ochilishi kerak (iPhone), shuning uchun alohida qadam
  async function qosh() {
    const ok = await UI.pinTasdiq({ sarl: NOMI + " bilan kirish", ha: "Davom etish",
      html: `<p style="margin:0">Shu qurilmada login va parolsiz, ${ios || mac || win ? NOMI : "barmoq izi"} bilan kirasiz. Barmoq izingiz telefondan chiqmaydi, saytga yuborilmaydi.</p>
        <div class="note" style="margin-top:12px"><span>${UI.ic("alert")}</span><div><b>Faqat o'z qurilmangizda yoqing</b><p>Bu qurilmaning qulfini ocha oladigan har bir odam saytga ham sizning nomingizdan kira oladi.</p></div></div>`,
      yubor: pin => API.soro("otpechatkaBoshla", { pin }) });
    if (!ok) return false;
    const tok = (await API.sb.auth.getSession()).data.session.access_token;
    let o = await auth("registration/options", {}, tok), olindi = Date.now();
    return new Promise(res => {
      let r = false;
      UI.modal({ sarl: "Endi qurilmada tasdiqlang", yopildi: () => res(r), fokussiz: true,
        html: `<div class="otp-katta">${UI.ic("barmoq")}</div><p style="margin:0;text-align:center">Tugmani bossangiz, qurilmaning o'z oynasi ochiladi. U yerda barmog'ingizni qo'ying${ios || mac ? " yoki yuzingizni ko'rsating" : ""}.</p>`,
        tugmalar: [{ matn: "Bekor" }, { matn: "Tasdiqlash", cls: "pri", f: async () => {
          if (Date.now() - olindi > 240000) { o = await auth("registration/options", {}, tok); olindi = Date.now(); }
          const k = o.options, f = App.men && App.men.foy;
          let c;
          try {
            c = await navigator.credentials.create({ publicKey: { challenge: bayt(k.challenge), rp: k.rp, user: { id: bayt(k.user.id), name: (f && f.login) || k.user.name, displayName: (f && f.ism) || k.user.displayName },
              pubKeyCredParams: k.pubKeyCredParams, timeout: 60000, attestation: "none", excludeCredentials: (k.excludeCredentials || []).map(x => ({ type: x.type, id: bayt(x.id), transports: x.transports })),
              authenticatorSelection: { authenticatorAttachment: "platform", residentKey: "required", requireResidentKey: true, userVerification: "required" } } });
          } catch (e) { const x = oynaXato(e); if (x.kod === "BOR") LS.set(BELGI, "1"); throw x; }
          if (!c) throw oynaXato();
          let tr = []; try { tr = c.response.getTransports(); } catch (e) { /* eski brauzer */ }
          let y;
          try {
            y = await auth("registration/verify", { challenge_id: o.challenge_id, credential: { id: c.id, rawId: b64(c.rawId), type: c.type, authenticatorAttachment: c.authenticatorAttachment || undefined, clientExtensionResults: {},
              response: { attestationObject: b64(c.response.attestationObject), clientDataJSON: b64(c.response.clientDataJSON), transports: tr } } }, tok);
          } catch (e) { olindi = 0; throw e; }   // savol bir martalik: keyingi bosishda yangisi olinadi
          await API.soro("otpechatkaQosh", { id: y.id, nom: await qurilmaNomi() });
          LS.set(BELGI, "1"); r = true; UI.toast("Qo'shildi. Keyingi safar shu bilan kirasiz", "ok");
        } }] });
    });
  }

  async function ochir(q, kimniki) {
    if (!await UI.tasdiq(`<b>${UI.esc(q.nom)}</b>${kimniki ? " (" + UI.esc(kimniki) + ")" : ""} o'chirilsinmi? ${q.shu ? "Keyingi safar shu qurilmada login va parol bilan kirasiz." : "U qurilma saytdan chiqariladi, qaytib kirish uchun login va parol kerak bo'ladi."}`, "O'chirish")) return false;
    await API.soro("otpechatkaOchir", { id: q.id });
    if (q.shu) LS.set(BELGI, null);
    UI.toast("O'chirildi", "ok");
    return true;
  }

  const qator = (q, i, ism) => `<div class="list-item"><span class="ic blue">${UI.ic("barmoq")}</span><div class="tx"><b>${ism ? UI.esc(ism) + " · " : ""}${UI.esc(q.nom)}${q.shu ? ' <span class="pill green">shu qurilma</span>' : ""}</b><span>Qo'shilgan: ${UI.esc(UI.vaqtN(q.qoshildi))} · ${q.oxirgi ? "oxirgi kirish: " + UI.esc(UI.vaqtN(q.oxirgi)) : "hali ishlatilmagan"}</span></div><button class="btn sm danger" data-otp="${i}">O'chirish</button></div>`;

  // Profil: o'zimning qurilmalarim (yoqilmagan va qurilmasi yo'q bo'lsa karta chiqmaydi)
  async function profilKarta(w) {
    let d; try { d = await API.soro("otpechatka", {}, { jim: true }); } catch (e) { return; }
    if (!d.ruxsat && !d.men.length) { w.hidden = true; return; }
    const bor = await mavjud(), shu = d.men.some(q => q.shu);
    const past = !d.ruxsat ? `<div class="small muted">Hozir sizga yoqilmagan</div>` : !bor ? `<div class="small muted">Bu qurilmada barmoq izi, yuz yoki ekran qulfi topilmadi. Telefoningizdan kirib yoqing.</div>` : shu ? "" : `<button class="btn pri" id="otpQ">${UI.ic("barmoq")} Shu qurilmani qo'shish</button>`;
    w.hidden = false;
    w.innerHTML = `<div class="card-h" style="padding-bottom:14px"><h3>Barmoq izi bilan kirish</h3><p>Login va parol o'rniga. Muhim amallarda PIN baribir so'raladi</p></div>
      ${d.men.map((q, i) => qator(q, i)).join("")}
      ${past ? `<div class="card-b" style="padding-top:0">${past}</div>` : ""}`;
    const b = w.querySelector("#otpQ");
    if (b) b.onclick = async () => { b.disabled = true; try { await qosh(); await profilKarta(w); } catch (e) { UI.toast(e.message, "err"); } b.disabled = false; };
    w.querySelectorAll("[data-otp]").forEach(b => b.onclick = async () => { try { if (await ochir(d.men[b.dataset.otp])) profilKarta(w); } catch (e) { UI.toast(e.message, "err"); } });
  }

  // Xodimlar sahifasi (admin): kimga ruxsat va hamma qurilmalar
  async function adminKarta(w) {
    let d; try { d = await API.soro("otpechatka", {}, { jim: true }); } catch (e) { return; }
    if (!d.hammasi) return;
    const T = { hech: "O'chiq", admin: "Faqat admin", hamma: "Hamma xodimlar" };
    w.hidden = false;
    w.innerHTML = `<div class="card-h"><h3>Barmoq izi bilan kirish</h3><p>Har kim o'z qurilmasini Profil sahifasida PIN bilan qo'shadi. Telefon yo'qolsa, shu yerda o'chiring</p></div>
      <div class="card-b"><div class="fld" style="max-width:300px"><label for="otpK">Kimga ruxsat</label><select class="inp" id="otpK">${Object.keys(T).map(k => `<option value="${k}" ${k === d.kimga ? "selected" : ""}>${T[k]}</option>`).join("")}</select></div></div>
      ${d.hammasi.map((q, i) => qator(q, i, q.ism)).join("") || `<div class="card-b small muted" style="padding-top:0">Hali qurilma qo'shilmagan</div>`}`;
    const s = w.querySelector("#otpK");
    s.onchange = async () => {
      const kimga = s.value;
      const r = await UI.pinTasdiq({ ha: "Saqlash", html: `<p style="margin:0">Barmoq izi bilan kirish: <b>${T[kimga]}</b></p>`, yubor: pin => API.soro("otpechatkaSoz", { kimga, pin }) });
      if (r) { UI.toast("Saqlandi", "ok"); adminKarta(w); } else s.value = d.kimga;
    };
    w.querySelectorAll("[data-otp]").forEach(b => b.onclick = async () => { const q = d.hammasi[b.dataset.otp]; try { if (await ochir(q, q.ism)) adminKarta(w); } catch (e) { UI.toast(e.message, "err"); } });
  }

  // Kirish va PIN oynasiga tugma: faqat shu brauzerda qo'shilgan bo'lsa
  async function tugma(joy, matn, bajarildi, xatoYoz) {
    if (LS.get(BELGI) !== "1" || !await mavjud() || !joy.isConnected) return;
    joy.innerHTML = `<button type="button" class="btn otp-btn">${UI.ic("barmoq")} ${matn}</button><div class="otp-yoki"><span>yoki</span></div>`;
    const b = joy.querySelector("button");
    b.onclick = async () => {
      b.disabled = true; const eski = b.innerHTML; b.innerHTML = '<span class="spin"></span> Kutilmoqda…'; xatoYoz("");
      try { await bajarildi(await kir()); }
      catch (e) { xatoYoz(e.message); if (LS.get(BELGI) !== "1") { joy.innerHTML = ""; return; } }
      if (b.isConnected) { b.disabled = false; b.innerHTML = eski; }
    };
  }

  window.Otpechatka = { NOMI, mavjud, kir, qosh, profilKarta, adminKarta, tugma };
})();
