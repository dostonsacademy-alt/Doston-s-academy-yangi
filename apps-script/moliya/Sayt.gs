/*
 * ============================================================
 *  DOSTON ACADEMY — SAYT API  (v1.0)
 *  MOLIYA jadvalining Apps Script loyihasiga YANGI FAYL sifatida qo'shiladi: "Sayt.gs".
 *  Moliya kodidagi funksiyalardan foydalanadi (cfg_, fanlar_, manba_, hisob_, ledger_,
 *  tolovQatorlar_, oylikTahrir_, oquvchilarSinx_ ...) — Moliya kodini O'ZGARTIRISH SHART EMAS.
 * ============================================================
 *  • Sayt (GitHub Pages) shu API ga so'rov yuboradi. Ma'lumot jadvallarda qoladi:
 *    saytda yozilgani jadvalga, jadvalda yozilgani saytga tushadi.
 *  • Login + parol bir marta, keyin har SAYT_PIN_DAQIQA daqiqada PIN kod so'raladi.
 *  • Rollar: Admin (hammasi + "o'qituvchi sifatida" ko'rish), O'qituvchi (faqat o'z guruhlari).
 *  • Hech narsa o'chirilmaydi: o'quvchi "Ketgan" qilinadi, to'lov va oyliklar saqlanadi.
 *    Saytdagi har bir o'zgarish yashirin "Sayt jurnali" varag'iga yoziladi.
 * ------------------------------------------------------------
 *  O'RNATISH (README.md da batafsil):
 *   1) Shu faylni Moliya → Kengaytmalar → Apps Script ga "Sayt.gs" nomi bilan qo'shing.
 *   2) Funksiyalar ro'yxatidan "saytSozlash" ni tanlab ▶ Run bosing (bir marta).
 *   3) "Sayt foydalanuvchilar" varag'iga admin login va "Yangi parol" ni yozing.
 *   4) Deploy → New deployment → Web app: Execute as: Me, Who has access: Anyone.
 *      Berilgan /exec havolani saytdagi js/config.js ga qo'ying.
 * ============================================================
 */
const SY_VERSIYA = "1.0";
const SY = { FOY: "Sayt foydalanuvchilar", LOG: "Sayt jurnali" };
const SY_FOY = ["Login", "Ism", "Rol", "O'qituvchi", "Faol", "Yangi parol", "Parol xesh", "Tuz", "PIN xesh", "Oxirgi kirish"];
const SY_NATIJA = ["Davomat %", "Vazifa %", "Test %", "Umumiy %", "O'sish"];
const SY_SOZ = [
  ["SAYT_PIN_DAQIQA", 60, "Sayt: har necha daqiqada PIN kod so'ralsin"],
  ["SAYT_TOKEN_KUN", 30, "Sayt: login + parol necha kunda bir qayta so'ralsin"],
  ["SAYT_KALIT", "", "Sayt ↔ fan jadvallari maxfiy kaliti (o'zi yoziladi, o'zgartirmang)"]
];

// ============================================================ KIRISH NUQTASI
function doGet() { return syJson_({ ok: true, nom: "Doston Academy API", versiya: SY_VERSIYA }); }

function doPost(e) {
  let q;
  try { q = JSON.parse(e && e.postData && e.postData.contents || "{}"); }
  catch (x) { return syJson_({ ok: false, xato: "So'rov noto'g'ri" }); }
  try {
    return syJson_(Object.assign({ ok: true }, syIsh_(q) || {}));
  } catch (x) {
    if (!x || !x.kod) console.error((q && q.amal) + ": " + (x && x.stack || x));
    return syJson_({ ok: false, kod: (x && x.kod) || "", xato: String(x && x.message || x) });
  }
}

function syJson_(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }
function syX_(matn, kod) { const e = new Error(matn); e.kod = kod || "XATO"; throw e; }

function syIsh_(q) {
  const amal = String(q.amal || "");
  if (amal === "salom") return { versiya: SY_VERSIYA, markaz: cfg_().MARKAZ_NOMI || "Doston's Academy" };
  if (amal === "kirish") return syKirish_(q);
  const s = sySessiya_(q.token);
  const u = syFoy_().find(x => x.login === s.login);
  if (!u || !u.faol) { sySessiyaOchir_(q.token); syX_("Foydalanuvchi o'chirilgan. Qayta kiring.", "KIRISH"); }
  if (amal === "chiqish") { sySessiyaOchir_(q.token); return {}; }
  if (amal === "pin") return syPin_(q, s, u);
  if (amal === "pinOrnat") return syPinOrnat_(q, s, u);
  if (!u.pin) syX_("Avval PIN kod o'rnating", "PIN_ORNAT");
  if (Date.now() > s.pin) syX_("PIN kodni kiriting", "PIN");
  const ctx = syCtx_(u, q.sifatida);
  const A = {
    men: syMen_, bosh: syBosh_, oquvchilar: syOquvchilar_, oquvchi: syOquvchi_, guruhlar: syGuruhlar_,
    jurnal: syJurnal_, belgila: syBelgila_, testlar: syTestlar_, testQosh: syTestQosh_,
    tolovlar: syTolovlar_, tolovQosh: syTolovQosh_, qarzdorlar: syQarzdorlar_, statistika: syStatistika_,
    oqituvchilar: syOqituvchilar_, oqituvchiSaqla: syOqituvchiSaqla_, oylikBer: syOylikBer_, oyligim: syOyligim_,
    reestr: syReestr_, oquvchiSaqla: syOquvchiSaqla_, moliyaSaqla: syMoliyaSaqla_, guruhSaqla: syGuruhSaqla_,
    foydalanuvchilar: syFoydalanuvchilar_, foySaqla: syFoySaqla_, parolOzgartir: syParolOzgartir_,
    sozlamalar: sySozlamalar_, sozSaqla: sySozSaqla_, yangila: syYangilaAmal_, jurnalLog: syLogKor_
  };
  if (!A[amal]) syX_("Noma'lum amal: " + amal);
  return A[amal](ctx, q);
}

// ctx: kim va nimani ko'ra oladi. Admin "sifatida" bilan o'qituvchi ko'rinishiga o'tadi.
function syCtx_(u, sifatida) {
  const ctx = { u, login: u.login, admin: u.rol === "admin", oqt: u.rol === "admin" ? "" : u.oqituvchi, sifatida: "" };
  if (ctx.admin && sifatida) { ctx.admin = false; ctx.oqt = String(sifatida).trim(); ctx.sifatida = ctx.oqt; }
  if (!ctx.admin && !ctx.oqt) syX_("Sizga o'qituvchi biriktirilmagan. Admin bilan bog'laning.");
  return ctx;
}
function syAdmin_(ctx) { if (!ctx.admin) syX_("Bu amal faqat admin uchun", "RUXSAT"); }

// ============================================================ DASTLABKI SOZLASH (Apps Script muharririda bir marta Run)
function saytSozlash() {
  const ss = SpreadsheetApp.getActive();
  const soz = ss.getSheetByName(M.SOZ);
  if (!soz) throw new Error("Avval Moliya menyusidan \"1) Dastlabki sozlash\" ni bajaring.");
  const bor = soz.getDataRange().getValues().map(r => String(r[0]).trim());
  SY_SOZ.forEach(r => { if (!bor.includes(r[0])) soz.appendRow(r); });
  _cfg = null;
  if (!String(cfg_().SAYT_KALIT || "").trim()) sySozYoz_("SAYT_KALIT", Utilities.getUuid().replace(/-/g, ""));
  _cfg = null;
  const kalit = cfg_().SAYT_KALIT;
  // Kalitni har bir fan jadvalining Sozlamalariga ham yozamiz (fan jadvali shu kalit bilan so'rovni tekshiradi)
  _fanlar = null;
  fanlar_().forEach(f => {
    const sh = f.ss.getSheetByName(F.SOZ);
    const v = sh.getDataRange().getValues(), i = v.findIndex(r => String(r[0]).trim() === "SAYT_KALIT");
    if (i >= 0) sh.getRange(i + 1, 2).setValue(kalit);
    else sh.appendRow(["SAYT_KALIT", kalit, "Sayt bilan aloqa kaliti (Moliya o'zi yozadi, o'zgartirmang)"]);
  });
  const fsh = syFoyVaraq_();
  syLogVaraq_();
  if (!String(fsh.getRange(2, 1).getValue()).trim()) {
    fsh.getRange(2, 1, 1, 6).setValues([["admin", "Administrator", "Admin", "", true, ""]]);
    fsh.getRange(2, 5).setDataValidation(SpreadsheetApp.newDataValidation().requireCheckbox().build());
  }
  console.log("✅ Sayt sozlandi.\n1) \"" + SY.FOY + "\" varag'ida admin qatoriga \"Yangi parol\" yozing (kamida 6 belgi).\n" +
    "2) Deploy → New deployment → Web app (Execute as: Me, Who has access: Anyone).\n3) /exec havolani saytdagi js/config.js ga qo'ying.");
  try { SpreadsheetApp.getUi().alert("✅ Sayt sozlandi. \"" + SY.FOY + "\" varag'ini oching."); } catch (e) { }
}

function sySozYoz_(kalit, qiymat) {
  const sh = SpreadsheetApp.getActive().getSheetByName(M.SOZ);
  const v = sh.getDataRange().getValues(), i = v.findIndex(r => String(r[0]).trim() === kalit);
  if (i >= 0) sh.getRange(i + 1, 2).setValue(qiymat);
  else { const iz = (SY_SOZ.find(r => r[0] === kalit) || [])[2] || ""; sh.appendRow([kalit, qiymat, iz]); }
  _cfg = null;
}

// ============================================================ FOYDALANUVCHILAR
function syFoyVaraq_() {
  const ss = SpreadsheetApp.getActive();
  let sh = ss.getSheetByName(SY.FOY);
  if (!sh) {
    sh = ss.insertSheet(SY.FOY);
    sh.getRange(1, 1, 1, SY_FOY.length).setValues([SY_FOY]).setFontWeight("bold").setBackground(YASHIL);
    sh.setFrozenRows(1);
    sh.getRange("A:A").setNumberFormat("@");
    sh.getRange("C2:C").setDataValidation(SpreadsheetApp.newDataValidation().requireValueInList(["Admin", "O'qituvchi"], true).build());
    sh.getRange("F1").setNote("Parol berish / tiklash: shu katakka yangi parolni yozing.\nSayt keyingi so'rovda uni shifrlab (xesh) qo'yadi va bu katakni tozalaydi.");
    sh.getRange("D1").setNote("O'qituvchi roli uchun: fan jadvalidagi \"Guruhlar\" → \"O'qituvchi\" bilan AYNAN bir xil ism.");
    sh.getRange("I1").setNote("PIN ni tozalash uchun shu katakni o'chiring — foydalanuvchi keyingi kirishda yangi PIN o'rnatadi.");
    sh.setColumnWidth(1, 120).setColumnWidth(2, 170).setColumnWidth(4, 140);
    sh.hideColumns(7, 3);
    sh.hideSheet();
    try { sh.protect().setDescription("DA · Sayt foydalanuvchilar").setWarningOnly(true); } catch (e) { }
  }
  return sh;
}

function syFoyOxirgi_(sh) {   // A ustundagi oxirgi to'ldirilgan qator (checkbox bo'sh qatorlarni hisobga olmaydi)
  const m = sh.getLastRow();
  if (m < 2) return 1;
  const v = sh.getRange(1, 1, m, 1).getValues();
  for (let i = v.length - 1; i > 0; i--) if (String(v[i][0]).trim()) return i + 1;
  return 1;
}
function syFoy_() {
  const sh = syFoyVaraq_();
  syParollarniXeshla_(sh);
  const n = syFoyOxirgi_(sh) - 1;
  if (n < 1) return [];
  return sh.getRange(2, 1, n, SY_FOY.length).getValues().map((r, i) => ({
    q: i + 2, login: String(r[0]).trim().toLowerCase(), ism: String(r[1]).trim(),
    rol: String(r[2]).trim() === "Admin" ? "admin" : "oqituvchi", oqituvchi: String(r[3]).trim(),
    faol: r[4] === true || /^(ha|true)$/i.test(String(r[4]).trim()),
    hash: String(r[6]), tuz: String(r[7]), pin: String(r[8]).trim(), oxirgi: r[9] instanceof Date ? r[9].toISOString() : ""
  })).filter(u => u.login);
}

// "Yangi parol" ustunidagi ochiq parollarni xeshlab, katakni tozalaydi
function syParollarniXeshla_(sh) {
  const n = syFoyOxirgi_(sh) - 1;
  if (n < 1) return;
  const v = sh.getRange(2, 6, n, 3).getValues();
  let ozg = false;
  v.forEach(r => { const p = String(r[0]); if (p.trim()) { r[2] = Utilities.getUuid(); r[1] = syXesh_(p.trim(), r[2]); r[0] = ""; ozg = true; } });
  if (ozg) sh.getRange(2, 6, n, 3).setValues(v);
}

function syXesh_(matn, tuz) {
  let s = tuz + "|" + matn;
  for (let i = 0; i < 300; i++) s = Utilities.base64Encode(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, s + "|" + tuz, Utilities.Charset.UTF_8));
  return s;
}
function syFoyYoz_(q, ustun, qiymat) { syFoyVaraq_().getRange(q, SY_FOY.indexOf(ustun) + 1).setValue(qiymat); }

// ============================================================ SESSIYA (token + PIN)
function syProps_() { return PropertiesService.getScriptProperties(); }
function syTokenKalit_(t) { return "SYT_" + Utilities.base64EncodeWebSafe(Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, String(t))).slice(0, 40); }
function syPinMs_() { return Math.max(Number(cfg_().SAYT_PIN_DAQIQA) || 60, 1) * 60000; }

function sySessiya_(token) {
  if (!token) syX_("Kirish kerak", "KIRISH");
  const k = syTokenKalit_(token), v = syProps_().getProperty(k);
  if (!v) syX_("Sessiya tugagan. Qayta kiring.", "KIRISH");
  const s = JSON.parse(v);
  if (Date.now() > s.exp) { syProps_().deleteProperty(k); syX_("Sessiya muddati tugadi. Qayta kiring.", "KIRISH"); }
  s.k = k;
  return s;
}
function sySessiyaSaqla_(s) { const k = s.k; const x = Object.assign({}, s); delete x.k; syProps_().setProperty(k, JSON.stringify(x)); }
function sySessiyaOchir_(token) { if (token) syProps_().deleteProperty(syTokenKalit_(token)); }
function syTozala_() {
  const p = syProps_(), hamma = p.getProperties(), hozir = Date.now();
  Object.keys(hamma).forEach(k => { if (k.indexOf("SYT_") === 0) { try { if (JSON.parse(hamma[k]).exp < hozir) p.deleteProperty(k); } catch (e) { p.deleteProperty(k); } } });
}

function syKirish_(q) {
  const login = String(q.login || "").trim().toLowerCase(), parol = String(q.parol || "");
  const kc = CacheService.getScriptCache(), xk = "SYX_" + login, xs = Number(kc.get(xk) || 0);
  if (xs >= 5) syX_("Ko'p marta noto'g'ri kiritildi. 15 daqiqadan keyin urinib ko'ring.");
  const u = syFoy_().find(x => x.login === login);
  if (!u || !u.faol || !u.hash || syXesh_(parol, u.tuz) !== u.hash) {
    kc.put(xk, String(xs + 1), 900);
    Utilities.sleep(700);
    syX_("Login yoki parol noto'g'ri");
  }
  kc.remove(xk);
  try { syTozala_(); } catch (e) { }
  const token = Utilities.getUuid() + Utilities.getUuid();
  const kun = Math.max(Number(cfg_().SAYT_TOKEN_KUN) || 30, 1);
  syProps_().setProperty(syTokenKalit_(token), JSON.stringify({ login, exp: Date.now() + kun * 864e5, pin: Date.now() + syPinMs_(), px: 0 }));
  syFoyYoz_(u.q, "Oxirgi kirish", new Date());
  syLog_(login, "Kirish", "");
  return { token, pinOrnat: !u.pin, pinDaqiqa: syPinMs_() / 60000 };
}

function syPin_(q, s, u) {
  if (!u.pin) syX_("Avval PIN kod o'rnating", "PIN_ORNAT");
  if (syXesh_(String(q.pin || ""), u.tuz) !== u.pin) {
    s.px = (s.px || 0) + 1;
    if (s.px >= 5) { syProps_().deleteProperty(s.k); syX_("PIN 5 marta noto'g'ri. Login va parol bilan qayta kiring.", "KIRISH"); }
    sySessiyaSaqla_(s);
    syX_(`PIN noto'g'ri (${5 - s.px} ta urinish qoldi)`, "PIN_XATO");
  }
  s.px = 0; s.pin = Date.now() + syPinMs_();
  sySessiyaSaqla_(s);
  return { pinDaqiqa: syPinMs_() / 60000 };
}

// PIN o'rnatish: birinchi marta — erkin; o'zgartirish — joriy parol bilan
function syPinOrnat_(q, s, u) {
  const pin = String(q.yangiPin || "").trim();
  if (!/^\d{4,6}$/.test(pin)) syX_("PIN 4–6 ta raqamdan iborat bo'lsin");
  if (u.pin && syXesh_(String(q.parol || ""), u.tuz) !== u.hash) syX_("Joriy parol noto'g'ri");
  if (u.pin && Date.now() > s.pin) syX_("PIN kodni kiriting", "PIN");
  syFoyYoz_(u.q, "PIN xesh", syXesh_(pin, u.tuz));
  s.pin = Date.now() + syPinMs_(); s.px = 0;
  sySessiyaSaqla_(s);
  syLog_(u.login, "PIN o'rnatildi", "");
  return { pinDaqiqa: syPinMs_() / 60000 };
}

function syParolOzgartir_(ctx, q) {
  const u = ctx.u, yangi = String(q.yangi || "");
  if (syXesh_(String(q.eski || ""), u.tuz) !== u.hash) syX_("Joriy parol noto'g'ri");
  if (yangi.length < 6) syX_("Yangi parol kamida 6 belgi bo'lsin");
  const tuz = Utilities.getUuid(), sh = syFoyVaraq_();
  // Tuz o'zgaradi — PIN ham shu tuz bilan qayta xeshlanadi (PIN o'zgarmaydi, lekin ochiq holda bilmaymiz) — shuning uchun PIN qayta o'rnatiladi
  sh.getRange(u.q, 7, 1, 3).setValues([[syXesh_(yangi, tuz), tuz, ""]]);
  syLog_(u.login, "Parol o'zgartirildi", "");
  return { pinOrnat: true };
}

// ============================================================ JURNAL (kim nima qildi)
function syLogVaraq_() {
  const ss = SpreadsheetApp.getActive();
  let sh = ss.getSheetByName(SY.LOG);
  if (!sh) {
    sh = ss.insertSheet(SY.LOG);
    sh.getRange(1, 1, 1, 4).setValues([["Vaqt", "Login", "Amal", "Tafsilot"]]).setFontWeight("bold").setBackground(YASHIL);
    sh.setFrozenRows(1); sh.setColumnWidth(1, 140).setColumnWidth(3, 160).setColumnWidth(4, 520);
    sh.hideSheet();
  }
  return sh;
}
function syLog_(login, amal, tafsilot) {
  try { syLogVaraq_().appendRow([new Date(), login, amal, String(tafsilot || "").slice(0, 1000)]); } catch (e) { console.warn("Jurnal: " + e); }
}
function syLogKor_(ctx, q) {
  syAdmin_(ctx);
  const sh = syLogVaraq_(), n = sh.getLastRow() - 1;
  if (n < 1) return { qatorlar: [] };
  const k = Math.min(n, Number(q.soni) || 200);
  return { qatorlar: sh.getRange(n - k + 2, 1, k, 4).getValues().reverse().map(r => [r[0] instanceof Date ? r[0].toISOString() : String(r[0]), r[1], r[2], r[3]]) };
}

// ============================================================ KESH (tez ishlashi uchun)
// Og'ir hisob (fan jadvallari + moliya) 2 daqiqa keshda turadi. Saytdan yozilsa — kesh yangilanadi.
// Jadvalda qo'lda yozilgani ham ko'pi bilan 2 daqiqada saytda ko'rinadi.
function syVer_() { return syProps_().getProperty("SY_VER") || "0"; }
function syYangiVer_() { syProps_().setProperty("SY_VER", String(Date.now())); _cfg = null; _fanlar = null; _manba = null; _hisob = null; }
function syKesh_(nom, fn, soniya) {
  const c = CacheService.getScriptCache(), k = "SYK_" + syVer_() + "_" + nom;
  const bosh = c.get(k);
  if (bosh) {
    if (bosh.indexOf("@@") !== 0) return JSON.parse(bosh);
    const n = Number(bosh.slice(2)), kl = [];
    for (let i = 0; i < n; i++) kl.push(k + "_" + i);
    const b = c.getAll(kl);
    if (kl.every(x => b[x])) return JSON.parse(kl.map(x => b[x]).join(""));
  }
  const x = fn(), s = JSON.stringify(x), Q = 90000, t = soniya || 120;
  try {
    if (s.length <= Q) c.put(k, s, t);
    else {
      const o = {}, n = Math.ceil(s.length / Q);
      for (let i = 0; i < n; i++) o[k + "_" + i] = s.slice(i * Q, (i + 1) * Q);
      c.putAll(o, t + 5); c.put(k, "@@" + n, t);
    }
  } catch (e) { console.warn("Kesh: " + e); }
  return x;
}

function syLock_() {
  const l = LockService.getDocumentLock() || LockService.getScriptLock();
  if (!l.tryLock(25000)) syX_("Jadval band (avtomatik yangilanish ketyapti). Bir necha soniyadan keyin qayta urinib ko'ring.");
  return l;
}

// ============================================================ ASOSIY MA'LUMOT (hamma sahifalar shundan)
function syAsos_() {
  return syKesh_("asos", () => {
    _cfg = null; _fanlar = null; _manba = null; _hisob = null;
    const c = cfg_(), S = manba_(), H = hisob_(), L = ledger_();
    // Moliya → O'quvchilar: chegirma, oldingi qarz, oylar bo'yicha narx
    const msh = SpreadsheetApp.getActive().getSheetByName(M.OQU);
    const mv = msh.getLastRow() > 1 ? msh.getDataRange().getValues() : [[]];
    const oyK = mv[0].map((x, j) => j >= OQ_OY - 1 ? oyKalitNomdan_(x) : "");
    const mol = {};
    mv.slice(1).forEach(r => {
      const id = String(r[0]).trim();
      if (!id) return;
      const narx = {};
      oyK.forEach((k, j) => { if (k) narx[k] = r[j] === "" ? "" : r[j]; });
      mol[id] = { cheg: r[8] === "" ? "" : Number(r[8]) || 0, narx };
    });
    const tal = H.talabalar.map(t => {
      const m = S.talabalar[t.id] || {}, x = mol[t.id] || {};
      return {
        id: t.id, ism: String(t.ism || ""), fan: t.fan, guruh: t.guruh || "", oqt: t.oqituvchi === "—" ? "" : t.oqituvchi,
        holat: t.ketgan ? "Ketgan" : t.holat, ketgan: !!t.ketgan, ketganSana: t.ketganSana || (m.L ? kun_(m.L) : ""), och: !!t.ochirilgan,
        tel: String(t.tel || ""), reestr: !!t.reestr, narx0: m.narx0 || 0, qosh: m.J ? kun_(m.J) : "",
        tarix: (m.tl || []).map(e => [e.sana, e.guruh, e.holat]), cheg: x.cheg === undefined ? "" : x.cheg, narx: x.narx || {},
        oldingi: t.oldingi, ch: t.ch, dav: t.dav, oqtOy: t.oqt, hisob: t.hisob, tol: t.tolangan, zarar: t.zarar,
        qarz: t.qoldiq, avans: t.avans, qOld: t.qarzOldin, qJor: t.qarzJoriy, qOylar: t.qarzOylar
      };
    });
    // Fan jadvalida bor, lekin Moliyaga hali tushmagan (yangi) o'quvchilar
    Object.values(S.talabalar).forEach(m => {
      if (H.map[m.id]) return;
      tal.push({ id: m.id, ism: m.ism, fan: m.fan, guruh: m.guruh, oqt: m.oqituvchi, holat: m.holat, ketgan: m.holat !== "Faol", ketganSana: m.L ? kun_(m.L) : "",
        och: false, tel: m.tel, reestr: m.reestr, narx0: m.narx0, qosh: m.J ? kun_(m.J) : "", tarix: (m.tl || []).map(e => [e.sana, e.guruh, e.holat]),
        cheg: "", narx: {}, oldingi: 0, ch: {}, dav: {}, oqtOy: {}, hisob: 0, tol: 0, zarar: 0, qarz: 0, avans: 0, qOld: 0, qJor: 0, qOylar: [], yangi: true });
    });
    // Guruhlar (dars vaqti bilan)
    const guruhlar = [];
    fanlar_().forEach(f => obj_(f.ss.getSheetByName(F.GUR)).forEach(g => {
      const gr = String(g["Guruh"] || "").trim();
      if (!gr) return;
      const vq = g["Dars vaqti"];
      guruhlar.push({ fan: f.fan, guruh: gr, oqt: String(g["O'qituvchi"] || "").trim(), kunlar: String(g["Dars kunlari"] || ""),
        vaqt: vq instanceof Date ? Utilities.formatDate(vq, TZ, "HH:mm") : String(vq || ""), hafta: [...darsKunlari_(g["Dars kunlari"])] });
    }));
    // To'lovlar
    const tolovlar = [], kassa = {};
    mJ_(M.TOL).forEach(t => {
      const sana = sanaO_(t["Sana"]), s = Number(t["Summa (ming)"]) || 0;
      if (!String(t["O'quvchi"] || "").trim() && !s) return;
      const usul = String(t["Usul"] || "");
      tolovlar.push({ q: t._q, sana: sana ? kun_(sana) : "", oq: String(t["O'quvchi"] || ""), summa: s, usul, izoh: String(t["Izoh"] || ""),
        id: String(t["ID"] || "").trim(), oqt: String(t["O'qituvchi"] || ""), taq: String(t["Taqsimot"] || "") });
      if (sana && s > 0 && usul !== "Zarar" && String(t["ID"] || "").trim()) {
        const k = kun_(sana);
        (kassa[k] = kassa[k] || {})[usul || "—"] = (kassa[k][usul || "—"] || 0) + s;
      }
    });
    // O'qituvchilar va berilgan oyliklar
    const osh = SpreadsheetApp.getActive().getSheetByName(M.OQT), on = Math.max(osh.getLastRow() - 1, 0);
    const ov = on ? osh.getRange(2, 1, on, OYL_C + 5).getValues() : [];
    const oqituvchilar = ov.filter(r => String(r[0]).trim()).map(r => ({ ism: String(r[0]).trim(), fan: String(r[1] || ""), ulush: foizNorm_(r[2]), ulushYoz: r[2] !== "", tel: String(r[3] || ""), tg: !!String(r[4] || "").trim() }));
    const oyliklar = ov.map((r, i) => ({ q: i + 2, sana: sanaO_(r[OYL_C - 1]) ? kun_(r[OYL_C - 1]) : "", ism: String(r[OYL_C] || "").trim(), oy: oyStr_(r[OYL_C + 1]), summa: Number(r[OYL_C + 2]) || 0, izoh: String(r[OYL_C + 3] || ""), xabar: String(r[OYL_C + 4] || "") }))
      .filter(x => x.ism && x.summa);
    const fanlar = fanlar_().map(f => ({ fan: f.fan, harf: String(f.soz.ID_HARF || ""), qisqa: String(f.soz.QISQA || ""), sayt: !!String(f.soz.SAYT_URL || "").trim(), test: Number(f.soz.TEST_SONI) || 4 }));
    return {
      yangilandi: new Date().toISOString(), oylar: H.oylar, otgan: H.otgan, joriy: H.joriy, kelgusi: H.kelgusi,
      tal, guruhlar, tolovlar, kassa, oqituvchilar, oyliklar, fanlar, fanHolat: Object.keys(_fanHolat).map(l => ({ link: l, holat: _fanHolat[l] })),
      agg: { O: H.aggO, J: H.aggJ, R: H.aggR, JR: H.aggJR }, foiz: H.foiz, rUlush: H.rUlush, ledger: L,
      cfg: { REESTR_NARX: Number(c.REESTR_NARX) || 0, REESTR_ULUSH: H.rUlush, MARKAZ_NOMI: c.MARKAZ_NOMI || "Doston's Academy", BOSHLANISH_OYI: c.BOSHLANISH_OYI }
    };
  }, 120);
}

// O'qituvchining guruhlari (hozir yoki shu oyda dars bergan)
function syOqtGuruh_(A, oqt) { return new Set(A.guruhlar.filter(g => g.oqt === oqt).map(g => g.fan + "|" + g.guruh)); }
function syTalabaKor_(ctx, A) {
  if (ctx.admin) return A.tal;
  const G = syOqtGuruh_(A, ctx.oqt);
  return A.tal.filter(t => G.has(t.fan + "|" + t.guruh) || t.oqtOy[A.joriy] === ctx.oqt);
}
// O'qituvchiga summasiz to'lov holati
function syHolat_(t) { return t.reestr ? "reestr" : t.qarz > 0 ? "qarz" : "toladi"; }
function syOqtUchun_(t) {
  return { id: t.id, ism: t.ism, fan: t.fan, guruh: t.guruh, holat: t.holat, ketgan: t.ketgan, ketganSana: t.ketganSana, tel: t.tel, reestr: t.reestr,
    qosh: t.qosh, dav: t.dav, tolov: syHolat_(t), qOylar: t.qOylar };
}

// ============================================================ MEN (sayt ochilganda)
function syMen_(ctx) {
  const A = syAsos_();
  const nomlar = [...new Set(A.guruhlar.map(g => g.oqt).concat(A.oqituvchilar.map(o => o.ism)))].filter(Boolean).sort();
  return {
    foy: { login: ctx.u.login, ism: ctx.u.ism || ctx.u.login, rol: ctx.u.rol, oqituvchi: ctx.u.oqituvchi },
    sifatida: ctx.sifatida, admin: ctx.admin, oqt: ctx.oqt, markaz: A.cfg.MARKAZ_NOMI, oqituvchilar: ctx.u.rol === "admin" ? nomlar : [],
    fanlar: A.fanlar.map(f => f.fan), joriy: A.joriy, oylar: A.otgan, pinDaqiqa: syPinMs_() / 60000, yangilandi: A.yangilandi, versiya: SY_VERSIYA
  };
}

// ============================================================ BOSH SAHIFA
function syBosh_(ctx) {
  const A = syAsos_(), oy = A.joriy, bugun = kun_(new Date()), hk = new Date().getDay();
  const T = syOyTahlil_(oy);
  const tal = syTalabaKor_(ctx, A), faol = tal.filter(t => !t.ketgan && t.holat === "Faol" && !t.och);
  const G = ctx.admin ? null : syOqtGuruh_(A, ctx.oqt);
  const guruhlar = A.guruhlar.filter(g => !G || G.has(g.fan + "|" + g.guruh));
  const bugungi = guruhlar.filter(g => g.hafta.includes(hk)).map(g => {
    const x = T.guruh[g.fan + "|" + g.guruh] || {};
    return { fan: g.fan, guruh: g.guruh, oqt: g.oqt, vaqt: g.vaqt, soni: faol.filter(t => t.fan === g.fan && t.guruh === g.guruh).length, belgilandi: (x.belgilangan || []).includes(bugun) };
  }).sort((a, b) => String(a.vaqt).localeCompare(String(b.vaqt)));
  const fanSoni = {};
  faol.forEach(t => { fanSoni[t.fan] = (fanSoni[t.fan] || 0) + 1; });
  const yangi = tal.filter(t => t.qosh && t.qosh.slice(0, 7) === oy).length;
  const ketdi = tal.filter(t => t.ketgan && t.ketganSana && t.ketganSana.slice(0, 7) === oy).length;
  const diqqat = syDiqqat_(ctx, A, T);
  const r = { oy, bugun, faol: faol.length, fanSoni, yangi, ketdi, guruhSoni: guruhlar.length, bugungi, diqqat, reestr: syReestrQisqa_(T, ctx), yangilandi: A.yangilandi };
  if (ctx.admin) {
    const J = A.agg.J[oy] || {}, qarzdor = A.tal.filter(t => t.qarz > 0 && !t.reestr && !t.ketgan);
    r.moliya = { kutilma: (J.kutilgan || 0) - (J.zarar || 0), tolandi: J.tolangan || 0, kassa: J.kassa || 0, eski: J.eski || 0, zarar: (J.zarar || 0) + (J.eskiZarar || 0), ulush: J.ulush || 0 };
    r.qarzdor = { soni: qarzdor.length, summa: qarzdor.reduce((a, t) => a + t.qarz, 0) };
    r.bugunKassa = A.kassa[bugun] || {};
    const [y, m] = oy.split("-").map(Number), ox = new Date(y, m, 0).getDate(), kunlik = [];
    for (let d = 1; d <= ox; d++) { const k = `${oy}-${String(d).padStart(2, "0")}`; kunlik.push(Object.values(A.kassa[k] || {}).reduce((a, x) => a + x, 0)); }
    r.kunlikKassa = kunlik;
    const hafta = kun_(new Date(Date.now() - 6 * 864e5));
    r.haftaKassa = Object.keys(A.kassa).filter(k => k >= hafta && k <= bugun).reduce((a, k) => a + Object.values(A.kassa[k]).reduce((p, x) => p + x, 0), 0);
    r.oqtBerish = Object.keys(A.ledger).reduce((a, nm) => { const l = A.ledger[nm]; return a + (l.length ? l[l.length - 1].qoldiq : 0); }, 0);
    const gq = {};
    qarzdor.forEach(t => { const k = t.fan + "|" + t.guruh; (gq[k] = gq[k] || { fan: t.fan, guruh: t.guruh, oqt: t.oqt, soni: 0, summa: 0 }); gq[k].soni++; gq[k].summa += t.qarz; });
    r.qarzGuruh = Object.values(gq).sort((a, b) => b.summa - a.summa).slice(0, 6);
  } else {
    const l = A.ledger[ctx.oqt] || [];
    r.oqtHisob = l.length ? l[l.length - 1] : null;
    r.qarzSoni = faol.filter(t => !t.reestr && t.qarz > 0).length;
    r.toladiSoni = faol.filter(t => !t.reestr && !(t.qarz > 0)).length;
  }
  return r;
}

// "Diqqat talab qiladi" — avval shularni hal qiling
function syDiqqat_(ctx, A, T) {
  const d = [], G = ctx.admin ? null : syOqtGuruh_(A, ctx.oqt);
  const qoy = (tur, sarl, matn, havola) => d.push({ tur, sarl, matn, havola: havola || "" });
  Object.keys(T.guruh).forEach(k => {
    if (G && !G.has(k)) return;
    const x = T.guruh[k];
    if (x.belgilanmagan.length) qoy("davomat", `${x.guruh} · ${x.fan}: ${x.belgilanmagan.length} ta dars belgilanmagan`,
      "Sanalar: " + x.belgilanmagan.map(s => s.slice(8) + "." + s.slice(5, 7)).join(", ") + ". Reestr o'quvchilari puli shu darslarga bog'liq.", `#/jurnal/${encodeURIComponent(x.fan)}/${encodeURIComponent(x.guruh)}`);
  });
  if (!ctx.admin) return d;
  A.fanHolat.filter(x => !/^✅/.test(x.holat)).forEach(x => qoy("xato", "Fan jadvali ulanmagan", x.holat));
  A.guruhlar.filter(g => !g.oqt).forEach(g => qoy("guruh", `${g.guruh} · ${g.fan}: o'qituvchi biriktirilmagan`, "Guruh varag'i o'qituvchi yozilgandan keyin yaratiladi", "#/guruhlar"));
  const narxsiz = A.tal.filter(t => !t.ketgan && !t.reestr && !t.och && !(Number(t.narx[A.joriy]) > 0) && !(t.narx0 > 0));
  if (narxsiz.length) qoy("narx", `${narxsiz.length} ta o'quvchining oylik narxi yozilmagan`, narxsiz.slice(0, 6).map(t => t.ism).join(", ") + (narxsiz.length > 6 ? " ..." : "") + " — pul 0 hisoblanyapti", "#/oquvchilar?f=narxsiz");
  const tarixsiz = A.tal.filter(t => !t.ketgan && t.tarix.some(e => !e[1]));
  if (tarixsiz.length) qoy("tarix", `${tarixsiz.length} ta o'quvchining guruh tarixida bo'sh guruh bor`, tarixsiz.slice(0, 6).map(t => t.ism).join(", ") + " — saytda bir marta \"Saqlash\" bosilsa tuzaladi", "#/oquvchilar?f=tarix");
  const idsiz = A.tolovlar.filter(t => t.oq && !t.id);
  if (idsiz.length) qoy("tolov", `${idsiz.length} ta to'lovda o'quvchi aniqlanmagan`, "Bu to'lovlar hisobga kirmayapti — Moliya → To'lovlar varag'ida o'quvchini tanlang", "#/tolovlar");
  A.oqituvchilar.filter(o => !o.ulushYoz && o.fan.indexOf("guruhi yo'q") < 0).forEach(o => qoy("oqt", `${o.ism}: "Ulush %" yozilmagan`, "Oyligi 0 hisoblanyapti", "#/oqituvchilar"));
  const fanSet = {};
  A.tal.filter(t => !t.ketgan).forEach(t => { const k = t.fan + "|" + t.ism.toLowerCase().replace(/[ʻʼ'`‘’]/g, "").replace(/\s+/g, " ").trim(); (fanSet[k] = fanSet[k] || []).push(t); });
  Object.values(fanSet).filter(a => a.length > 1).forEach(a => qoy("takror", `Takror: ${a[0].ism} (${a[0].fan})`, a.map(t => `${t.guruh} (${t.id})`).join(", ")));
  return d;
}

// ============================================================ OY TAHLILI (guruh varaqlaridan: davomat, reestr)
// Har guruh: o'tilgan / belgilanmagan darslar. Reestr: ishlangan, prognoz, maksimal, yo'qotilgan (ming so'm).
function syOyTahlil_(oy) {
  return syKesh_("tahlil_" + oy, () => {
    const A = syAsos_(), narx = A.cfg.REESTR_NARX, bugun = kun_(new Date());
    const tMap = {};
    A.tal.forEach(t => { tMap[t.id] = t; });
    const [y, m] = oy.split("-").map(Number), ox = new Date(y, m, 0).getDate();
    const E = new Array(ox).fill(0), Q = new Array(ox).fill(0), P = new Array(ox).fill(0);   // kunlar bo'yicha: ishlangan, yo'qotilgan, rejadagi
    const guruh = {}, talaba = {};
    fanlar_().forEach(f => f.ss.getSheets().forEach(sh => {
      const nom = sh.getName();
      if (nom.indexOf("|") < 0 || sh.getLastRow() < BOSH) return;
      const d = sh.getDataRange().getValues();
      if (String(d[R_SANA - 1][C_ID - 1]) !== "ID") return;
      const gr = nom.split("|")[0].trim(), k = f.fan + "|" + gr;
      let j = "";
      const ust = [];
      d[0].forEach((x, c) => {
        const o = x ? oyKalitNomdan_(String(x)) : "";
        if (o) j = o;
        if (c >= C_ID && j === oy && d[R_TUR - 1][c] === DAV) ust.push({ c, sana: d[R_SANA - 1][c] instanceof Date ? kun_(d[R_SANA - 1][c]) : "" });
      });
      if (!ust.length) return;
      const qat = d.slice(BOSH - 1).filter(q => String(q[C_ID - 1]).trim());
      ust.forEach(u => { u.otildi = qat.some(q => q[u.c] === true); u.ochiq = qat.some(q => typeof q[u.c] === "boolean"); });
      const g = guruh[k] = { fan: f.fan, guruh: gr, jami: ust.length, otilgan: ust.filter(u => u.otildi).length,
        belgilangan: ust.filter(u => u.otildi).map(u => u.sana),
        belgilanmagan: ust.filter(u => !u.otildi && u.sana && u.sana < bugun && u.ochiq).map(u => u.sana),
        r: { soni: 0, ish: 0, yoq: 0, maks: 0, prog: 0 } };
      const jami = ust.length;
      qat.forEach(q => {
        const id = String(q[C_ID - 1]).trim(), t = tMap[id];
        if (!t || !t.reestr) return;
        const w = narx / jami;
        let kel = 0, yoq = 0, kelgusi = 0, a = false;
        ust.forEach(u => {
          const v = q[u.c], di = u.sana ? Number(u.sana.slice(8)) - 1 : -1;
          if (v === true) { kel++; a = true; if (di >= 0) { E[di] += w; P[di] += w; } }
          else if (v === false && u.otildi) { yoq++; a = true; if (di >= 0) { Q[di] += w; P[di] += w; } }
          else if (!u.otildi && (v === false || (v === "" && u.sana > bugun && t.guruh === gr && !t.ketgan))) {
            kelgusi++; a = true; if (di >= 0) P[di] += w;
          }
        });
        if (!a) return;
        const x = talaba[id] = talaba[id] || { id, ism: t.ism, fan: f.fan, guruh: gr, oqt: t.oqtOy[oy] || t.oqt, kel: 0, yoq: 0, kelgusi: 0, jami: 0 };
        x.kel += kel; x.yoq += yoq; x.kelgusi += kelgusi; x.jami = Math.max(x.jami, jami);
        g.r.soni++;
      });
    }));
    // Talaba bo'yicha summa (ming so'm): Moliyadagi kabi narx × kel ÷ jami
    const R = { ish: 0, yoq: 0, maks: 0, prog: 0, soni: 0 };
    Object.values(talaba).forEach(x => {
      const w = x.jami ? narx / x.jami : 0, rate = x.kel + x.yoq ? x.kel / (x.kel + x.yoq) : 1;
      x.ish = Math.round(w * x.kel * 10) / 10; x.yoqS = Math.round(w * x.yoq * 10) / 10;
      x.maks = Math.round(w * (x.kel + x.yoq + x.kelgusi) * 10) / 10; x.prog = Math.round((x.ish + w * x.kelgusi * rate) * 10) / 10;
      x.foiz = x.kel + x.yoq ? Math.round(rate * 100) : null;
      const g = guruh[x.fan + "|" + x.guruh];
      if (g) { g.r.ish += x.ish; g.r.yoq += x.yoqS; g.r.maks += x.maks; g.r.prog += x.prog; }
      R.ish += x.ish; R.yoq += x.yoqS; R.maks += x.maks; R.prog += x.prog; R.soni++;
    });
    // Kunlik chiziq: ishlangan (jamlanma), prognoz (o'sha kungi holat bo'yicha), maksimal
    const seriya = [];
    let e = 0, q = 0, p = 0;
    const jamiP = P.reduce((a, x) => a + x, 0);
    for (let i = 0; i < ox; i++) {
      e += E[i]; q += Q[i]; p += P[i];
      const kun = `${oy}-${String(i + 1).padStart(2, "0")}`;
      if (kun > bugun) break;
      const rate = e + q ? e / (e + q) : 1;
      seriya.push({ kun: i + 1, ish: Math.round(e), prog: Math.round(e + (jamiP - e - q) * rate), maks: Math.round(jamiP) });
    }
    return { oy, guruh, talaba: Object.values(talaba).sort((a, b) => a.ism.localeCompare(b.ism)), R, seriya, kunlar: ox, narx };
  }, 120);
}

function syReestrQisqa_(T, ctx) {
  if (ctx.admin) return Object.assign({ oy: T.oy }, T.R);
  const t = T.talaba.filter(x => x.oqt === ctx.oqt);
  return { oy: T.oy, soni: t.length, foiz: t.length ? Math.round(t.reduce((a, x) => a + (x.foiz || 0), 0) / t.length) : null };
}

function syReestr_(ctx, q) {
  const A = syAsos_(), oy = A.oylar.includes(q.oy) ? q.oy : A.joriy, T = syOyTahlil_(oy);
  let talaba = T.talaba, guruh = Object.values(T.guruh).filter(g => g.r.soni);
  if (!ctx.admin) {
    talaba = talaba.filter(x => x.oqt === ctx.oqt);
    const G = syOqtGuruh_(A, ctx.oqt);
    guruh = guruh.filter(g => G.has(g.fan + "|" + g.guruh));
    talaba = talaba.map(x => ({ id: x.id, ism: x.ism, fan: x.fan, guruh: x.guruh, kel: x.kel, yoq: x.yoq, kelgusi: x.kelgusi, jami: x.jami, foiz: x.foiz }));
    guruh = guruh.map(g => ({ fan: g.fan, guruh: g.guruh, jami: g.jami, otilgan: g.otilgan, belgilanmagan: g.belgilanmagan, r: { soni: g.r.soni } }));
    return { oy, oylar: A.otgan, talaba, guruh, admin: false };
  }
  const JR = A.agg.JR[oy] || {};
  const tol = A.tal.filter(t => t.reestr).map(t => ({ id: t.id, ism: t.ism, summa: t.ch[oy] || 0, qarz: t.qarz }));
  return { oy, oylar: A.otgan, talaba, guruh, R: T.R, seriya: T.seriya, kunlar: T.kunlar, narx: T.narx, ulush: A.rUlush,
    davlat: { kutilgan: JR.kutilgan || 0, tolangan: JR.tolangan || 0, zarar: JR.zarar || 0 }, tol, admin: true };
}

// ============================================================ O'QUVCHILAR
function syOquvchilar_(ctx) {
  const A = syAsos_(), tal = syTalabaKor_(ctx, A);
  return { joriy: A.joriy, oylar: A.oylar, fanlar: A.fanlar, guruhlar: A.guruhlar.filter(g => ctx.admin || g.oqt === ctx.oqt).map(g => ({ fan: g.fan, guruh: g.guruh, oqt: g.oqt })),
    tal: ctx.admin ? tal.map(t => Object.assign({}, t, { tolov: syHolat_(t) })) : tal.map(syOqtUchun_), admin: ctx.admin };
}

function syOquvchi_(ctx, q) {
  const A = syAsos_(), t = syTalabaKor_(ctx, A).find(x => x.id === q.id);
  if (!t) syX_("O'quvchi topilmadi");
  if (!ctx.admin) return { t: syOqtUchun_(t), oylar: A.oylar };
  return { t: Object.assign({}, t, { tolov: syHolat_(t) }), tolovlar: A.tolovlar.filter(x => x.id === t.id), oylar: A.oylar, joriy: A.joriy };
}

// Fan jadvalidagi "O'quvchilar" ga yozadi (Fan kodidagi oquvchiTahrir_ mantiqi bilan bir xil):
// ID, qo'shilgan / ketgan sana, guruh tarixi. Hech narsa o'chirilmaydi — "Ketgan" qilinadi.
function syOquvchiSaqla_(ctx, q) {
  syAdmin_(ctx);
  const f = syFan_(q.fan), sh = f.ss.getSheetByName(F.OQU);
  const fish = String(q.fish || "").replace(/\s+/g, " ").trim(), guruh = String(q.guruh || "").trim();
  if (fish.length < 3) syX_("FISH to'liq yozilmagan");
  if (!guruh) syX_("Guruh tanlanmagan");
  if (!obj_(f.ss.getSheetByName(F.GUR)).some(g => String(g["Guruh"]).trim() === guruh)) syX_(`${f.fan} da "${guruh}" guruhi yo'q`);
  const holat = q.holat === "Ketgan" ? "Ketgan" : "Faol";
  const lock = syLock_();
  let id, yangi = false;
  try {
    const h = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0].map(x => String(x).trim());
    const ci = k => { const i = h.indexOf(k); if (i < 0) syX_(`${f.fan}: "O'quvchilar" varag'ida "${k}" sarlavhasi yo'q`); return i; };
    const C = { id: ci("ID"), fish: ci("FISH"), guruh: ci("Guruh"), tel: ci("Ota-ona telefoni"), narx: ci("Oylik narx (ming so'm)"), holat: ci("Holat"),
      qosh: ci("Qo'shilgan sana"), ket: ci("Ketgan sana"), tarix: ci("Guruh tarixi"), reestr: ci("Reestr") };
    const w = Math.max.apply(null, Object.values(C)) + 1, last = sh.getLastRow();
    const v = last > 1 ? sh.getRange(2, 1, last - 1, w).getValues() : [];
    let i, r;
    const norm = s => String(s || "").toLowerCase().replace(/[ʻʼ'`‘’"]/g, "").replace(/\s+/g, " ").trim().split(" ").sort().join(" ");
    if (q.id) {
      i = v.findIndex(x => String(x[C.id]).trim() === q.id);
      if (i < 0) syX_("O'quvchi fan jadvalida topilmadi: " + q.id);
      r = v[i].slice();
    } else {
      const takror = v.filter(x => norm(x[C.fish]) === norm(fish) && (String(x[C.holat]).trim() || "Faol") === "Faol");
      if (takror.length && !q.majbur) syX_(`${f.fan} da shu ismli faol o'quvchi bor: ${takror.map(x => `${x[C.guruh]} (${x[C.id]})`).join(", ")}. Baribir qo'shilsinmi?`, "TAKROR");
      const harf = String(f.soz.ID_HARF || "S").trim();
      const maks = v.reduce((a, x) => { const k = parseInt(String(x[C.id]).replace(/\D/g, ""), 10); return isNaN(k) ? a : Math.max(a, k); }, 1000);
      i = v.length;
      while (i > 0 && !String(v[i - 1][C.id]).trim() && !String(v[i - 1][C.fish]).trim()) i--;
      r = new Array(w).fill("");
      r[C.id] = `${harf}-${maks + 1}`;
      r[C.qosh] = sanaO_(q.qosh) || syQoshilgan_(f);
      yangi = true;
    }
    id = String(r[C.id]).trim();
    r[C.fish] = fish;
    r[C.guruh] = guruh;
    r[C.tel] = String(q.tel || "").replace(/[^\d+]/g, "");
    if (q.narx !== undefined && q.narx !== null && String(q.narx).trim() !== "") r[C.narx] = Number(q.narx) || 0;
    r[C.reestr] = !!q.reestr;
    r[C.holat] = holat;
    if (sanaO_(q.qosh)) r[C.qosh] = sanaO_(q.qosh);
    if (!(r[C.qosh] instanceof Date)) r[C.qosh] = syQoshilgan_(f);
    if (holat === "Ketgan") r[C.ket] = sanaO_(q.ketgan) || (r[C.ket] instanceof Date ? r[C.ket] : new Date());
    else r[C.ket] = "";
    r[C.tarix] = syTarix_(r[C.tarix], r[C.qosh], r[C.ket], guruh, holat, sanaO_(q.otishSana));
    if (i + 2 > sh.getMaxRows()) sh.insertRowsAfter(sh.getMaxRows(), 20);
    sh.getRange(i + 2, C.tel + 1).setNumberFormat("@");
    sh.getRange(i + 2, 1, 1, w).setValues([r]);
    if (sh.getRange(i + 2, C.reestr + 1).getDataValidation() === null) sh.getRange(i + 2, C.reestr + 1).setDataValidation(SpreadsheetApp.newDataValidation().requireCheckbox().build());
    SpreadsheetApp.flush();
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, yangi ? "O'quvchi qo'shildi" : "O'quvchi o'zgartirildi", `${id} ${fish} · ${f.fan} · ${guruh} · ${holat}${q.reestr ? " · reestr" : ""}${q.narx ? " · " + q.narx : ""}`);
  const ping = syFanPing_(f);
  try { _fanlar = null; _manba = null; _hisob = null; oquvchilarSinx_(); } catch (e) { console.warn("Sinx: " + e); }
  syYangiVer_();
  return { id, yangi, guruhVaraq: ping };
}

// Tizim boshlangan oyda kiritilganlar — oy boshidan (Fan kodidagi qoshilganSana_ kabi)
function syQoshilgan_(f) {
  const b = f.soz.BOSHLANISH_OYI instanceof Date ? oyKalit_(f.soz.BOSHLANISH_OYI) : String(f.soz.BOSHLANISH_OYI || "").trim();
  if (b && oyKalit_(new Date()) === b) { const [y, m] = b.split("-").map(Number); return new Date(y, m - 1, 1); }
  const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

function syTarix_(matn, qosh, ket, guruh, holat, otish) {
  let tl = tarix_(matn, null);
  // Guruh tanlanmasdan yozilgan bo'sh yozuv (keyingisi bilan bir kunda) — olib tashlanadi
  tl = tl.filter((e, i) => e.guruh || !(tl[i + 1] && tl[i + 1].sana === e.sana));
  const bugunK = kun_(otish || new Date());
  if (!tl.length) {
    tl.push({ sana: kun_(qosh), guruh, holat: "Faol" });
    if (holat !== "Faol") tl.push({ sana: kun_(ket), guruh, holat });
  } else {
    const ox = tl[tl.length - 1];
    if (ox.guruh !== guruh || ox.holat !== holat) {
      const sana = holat !== "Faol" && ket instanceof Date ? kun_(ket) : bugunK;
      tl.push({ sana: sana < ox.sana ? ox.sana : sana, guruh, holat });
    } else if (holat !== "Faol" && ket instanceof Date && kun_(ket) !== ox.sana && tl.length > 1) {
      ox.sana = kun_(ket) < tl[tl.length - 2].sana ? tl[tl.length - 2].sana : kun_(ket);
    }
    if (tl.length === 1 && kun_(qosh) !== tl[0].sana) tl[0].sana = kun_(qosh);
  }
  return tl.sort((a, b) => (a.sana < b.sana ? -1 : a.sana > b.sana ? 1 : 0)).map(e => `${e.sana} ${e.guruh} ${e.holat}`).join("; ");
}

// Moliya → O'quvchilar: chegirma %, oldingi qarz, narx (tanlangan oydan boshlab keyingi oylarga ham)
function syMoliyaSaqla_(ctx, q) {
  syAdmin_(ctx);
  const sh = SpreadsheetApp.getActive().getSheetByName(M.OQU);
  const lock = syLock_();
  try {
    let ids = sh.getRange(2, 1, Math.max(sh.getLastRow() - 1, 1), 1).getValues().map(r => String(r[0]).trim());
    if (!ids.includes(q.id)) { _manba = null; oquvchilarSinx_(); ids = sh.getRange(2, 1, Math.max(sh.getLastRow() - 1, 1), 1).getValues().map(r => String(r[0]).trim()); }
    const i = ids.indexOf(q.id);
    if (i < 0) syX_("O'quvchi Moliyada topilmadi: " + q.id);
    const r = i + 2;
    if (q.cheg !== undefined) sh.getRange(r, 9).setValue(q.cheg === "" ? "" : Number(q.cheg) || 0);
    if (q.oldingi !== undefined) sh.getRange(r, 10).setValue(q.oldingi === "" ? "" : Number(q.oldingi) || 0);
    if (q.narx !== undefined && q.narx !== "" && q.oy) {
      const h = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0];
      const cols = h.map((x, j) => j >= OQ_OY - 1 && oyKalitNomdan_(x) >= q.oy ? j + 1 : 0).filter(Boolean);
      const val = sh.getRange(r, OQ_OY).getValue();
      if (val === "Reestr") syX_("Reestr o'quvchida narx yozilmaydi — summa davomatdan hisoblanadi");
      cols.forEach(c => sh.getRange(r, c).setValue(Number(q.narx) || 0));
    }
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "Moliya ma'lumoti", `${q.id}: chegirma ${q.cheg}, oldingi ${q.oldingi}, narx ${q.narx} (${q.oy || ""} dan)`);
  syYangiVer_();
  return {};
}

// ============================================================ GURUHLAR
function syGuruhlar_(ctx) {
  const A = syAsos_(), G = ctx.admin ? null : syOqtGuruh_(A, ctx.oqt), T = syOyTahlil_(A.joriy);
  const faol = A.tal.filter(t => !t.ketgan && t.holat === "Faol" && !t.och);
  return {
    guruhlar: A.guruhlar.filter(g => !G || G.has(g.fan + "|" + g.guruh)).map(g => {
      const a = faol.filter(t => t.fan === g.fan && t.guruh === g.guruh), x = T.guruh[g.fan + "|" + g.guruh] || {};
      const r = Object.assign({}, g, { soni: a.length, reestr: a.filter(t => t.reestr).length, jami: x.jami || 0, otilgan: x.otilgan || 0, belgilanmagan: (x.belgilanmagan || []).length });
      if (ctx.admin) { r.qarz = a.filter(t => !t.reestr && t.qarz > 0).length; r.qarzSumma = a.reduce((s, t) => s + (t.reestr ? 0 : Math.max(t.qarz, 0)), 0); }
      return r;
    }),
    fanlar: A.fanlar.map(f => f.fan), oqituvchilar: [...new Set(A.guruhlar.map(g => g.oqt).concat(A.oqituvchilar.map(o => o.ism)))].filter(Boolean).sort(), admin: ctx.admin
  };
}

function syGuruhSaqla_(ctx, q) {
  syAdmin_(ctx);
  const f = syFan_(q.fan), sh = f.ss.getSheetByName(F.GUR);
  const guruh = String(q.guruh || "").trim(), oqt = String(q.oqt || "").trim(), kunlar = String(q.kunlar || "").trim(), vaqt = String(q.vaqt || "").trim();
  if (!guruh) syX_("Guruh nomi yozilmagan");
  if (/[|]/.test(guruh)) syX_("Guruh nomida | belgisi bo'lmasin");
  if (!darsKunlari_(kunlar).size) syX_("Dars kunlarini to'g'ri yozing: masalan Du, Chor, Ju");
  const lock = syLock_();
  try {
    const n = Math.max(sh.getLastRow() - 1, 0), v = n ? sh.getRange(2, 1, n, 4).getValues() : [];
    const i = v.findIndex(r => String(r[0]).trim() === guruh);
    if (q.yangi && i >= 0) syX_("Bunday guruh bor: " + guruh);
    if (!q.yangi && i < 0) syX_("Guruh topilmadi: " + guruh);
    let r = i >= 0 ? i + 2 : 2;
    if (i < 0) { let k = v.length; while (k > 0 && !String(v[k - 1][0]).trim()) k--; r = k + 2; }
    sh.getRange(r, 4).setNumberFormat("@");
    sh.getRange(r, 1, 1, 4).setValues([[guruh, oqt, kunlar, vaqt]]);
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, q.yangi ? "Guruh qo'shildi" : "Guruh o'zgartirildi", `${f.fan} · ${guruh} · ${oqt} · ${kunlar} ${vaqt}`);
  const ping = syFanPing_(f);
  syYangiVer_();
  return { guruhVaraq: ping };
}

// ============================================================ JURNAL (davomat, vazifa, test)
function syGuruhVaraq_(ctx, fan, guruh) {
  const A = syAsos_(), g = A.guruhlar.find(x => x.fan === fan && x.guruh === guruh);
  if (!g) syX_("Guruh topilmadi");
  if (!ctx.admin && g.oqt !== ctx.oqt) syX_("Bu guruh sizniki emas", "RUXSAT");
  const f = syFan_(fan), sh = f.ss.getSheetByName(`${guruh}|${f.soz.QISQA}`);
  if (!sh) syX_("Guruh varag'i hali yaratilmagan (o'qituvchi yozilgach yaratiladi)");
  return { f, sh, g };
}

function syJurnal_(ctx, q) {
  const { f, sh, g } = syGuruhVaraq_(ctx, q.fan, q.guruh);
  const d = sh.getDataRange().getValues(), izoh = sh.getRange(R_SANA, 1, 1, d[0].length).getNotes()[0];
  const bl = [];
  d[0].forEach((x, k) => { if (k < C_ID) return; const o = x ? oyKalitNomdan_(String(x)) : ""; if (o) bl.push({ oy: o, c0: k }); });
  bl.forEach((b, i) => { b.c1 = i + 1 < bl.length ? bl[i + 1].c0 - 1 : d[0].length - 1; });
  const res = { fan: f.fan, guruh: g.guruh, oqt: g.oqt, kunlar: g.kunlar, vaqt: g.vaqt, oylar: bl.map(b => b.oy), bugun: kun_(new Date()), admin: ctx.admin };
  if (!bl.length) return Object.assign(res, { oy: "", darslar: [], testlar: [], natija: [], qatorlar: [] });
  const joriy = oyKalit_(new Date());
  const b = bl.find(x => x.oy === q.oy) || bl.filter(x => x.oy <= joriy).pop() || bl[0];
  const darslar = [], testlar = [], natija = [];
  for (let k = b.c0; k <= b.c1; k++) {
    const r2 = d[R_SANA - 1][k], r3 = d[R_TUR - 1][k];
    if (r3 === DAV) darslar.push({ d: k + 1, v: k + 2, sana: r2 instanceof Date ? kun_(r2) : "", ochiq: izoh[k] === "ochildi" });
    else if (/^T\d+$/.test(String(r2))) testlar.push({ c: k + 1, nom: String(r2), max: Number(r3) || 0, izoh: izoh[k] || "" });
    else if (SY_NATIJA.includes(String(r2))) natija.push({ c: k + 1, nom: String(r2) });
  }
  const A = syAsos_(), tMap = {};
  A.tal.forEach(t => { tMap[t.id] = t; });
  const bq = x => x === true ? 1 : x === false ? 0 : null;
  const qatorlar = [];
  for (let r = BOSH - 1; r < d.length; r++) {
    const id = String(d[r][C_ID - 1]).trim();
    if (!id) continue;
    const D = darslar.map(x => bq(d[r][x.d - 1])), V = darslar.map(x => bq(d[r][x.v - 1]));
    const T = testlar.map(x => d[r][x.c - 1] === "" || d[r][x.c - 1] === null ? "" : d[r][x.c - 1]);
    const N = natija.map(x => typeof d[r][x.c - 1] === "number" ? d[r][x.c - 1] : "");
    const t = tMap[id], faol = !!(t && !t.ketgan && t.holat === "Faol" && t.guruh === g.guruh && t.fan === f.fan);
    if (!faol && D.every(x => x === null) && V.every(x => x === null) && T.every(x => x === "")) continue;
    const ism = String(d[r][1]), m = ism.match(/\s*\(([^()]*)\)$/);
    qatorlar.push({ id, ism: (t && t.ism) || ism.replace(/\s*\([^()]*\)$/, ""), belgi: m ? m[1] : "", faol, reestr: !!(t && t.reestr), D, V, T, N });
  }
  qatorlar.sort((a, b) => (b.faol - a.faol) || a.ism.localeCompare(b.ism));
  return Object.assign(res, { oy: b.oy, darslar, testlar, natija, qatorlar });
}

// Saytdan belgi qo'yish: { fan, guruh, ozg: [{ id, c, v }] } — c: ustun raqami, v: true/false yoki ball
function syBelgila_(ctx, q) {
  const { f, sh } = syGuruhVaraq_(ctx, q.fan, q.guruh);
  const ozg = (q.ozg || []).slice(0, 400);
  if (!ozg.length) return { soni: 0 };
  const lock = syLock_();
  const nav = [];
  let soni = 0;
  try {
    const last = sh.getLastRow();
    if (last < BOSH) syX_("Guruh varag'ida o'quvchi yo'q");
    const ids = sh.getRange(BOSH, C_ID, last - BOSH + 1, 1).getValues().map(r => String(r[0]).trim());
    const lc = sh.getLastColumn(), sarl = sh.getRange(R_SANA, 1, 2, lc).getValues();
    const ustun = {};
    ozg.forEach(o => {
      const c = Number(o.c), i = ids.indexOf(String(o.id));
      if (i < 0) syX_("O'quvchi guruh varag'ida topilmadi: " + o.id);
      if (!(c > C_ID && c <= lc)) syX_("Noto'g'ri ustun");
      (ustun[c] = ustun[c] || []).push({ i, v: o.v });
    });
    Object.keys(ustun).forEach(cs => {
      const c = Number(cs), tur = sarl[1][c - 1], nom = String(sarl[0][c - 1]), test = /^T\d+$/.test(nom);
      const cl = c > 1 ? sarl[1][c - 2] : "";
      const darsUstun = tur === DAV || (tur === "V" && cl === DAV);
      if (!darsUstun && !test) syX_("Bu ustunga yozib bo'lmaydi");
      const max = test ? Number(tur) || 0 : 0;
      if (test && !(max > 0)) syX_("Test hali ochilmagan (savollar soni yozilmagan)");
      const a = ustun[c], i0 = Math.min.apply(null, a.map(x => x.i)), i1 = Math.max.apply(null, a.map(x => x.i));
      const rng = sh.getRange(BOSH + i0, c, i1 - i0 + 1, 1), val = rng.getValues();
      a.forEach(x => {
        const k = x.i - i0;
        if (!test) {
          if (typeof val[k][0] !== "boolean") syX_("Bu dars hali ochilmagan yoki o'quvchi o'sha kuni guruhda emas");
          val[k][0] = x.v === true || x.v === 1;
        } else {
          if (x.v === "" || x.v === null) val[k][0] = "";
          else { const n = Number(x.v); if (isNaN(n) || n < 0 || n > max) syX_(`Ball 0 dan ${max} gacha bo'lsin`); val[k][0] = n; nav.push([new Date(), "TEST", sh.getName(), BOSH + x.i, c, "", "", ""]); }
        }
        soni++;
      });
      rng.setValues(val);
    });
    if (nav.length) { const n = f.ss.getSheetByName(F.NAV); if (n) n.getRange(n.getLastRow() + 1, 1, nav.length, 8).setValues(nav); }
    SpreadsheetApp.flush();
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "Jurnal", `${f.fan} · ${q.guruh}: ${soni} ta belgi${ctx.sifatida ? " (admin, " + ctx.sifatida + " sifatida)" : ""}`);
  return { soni };
}

function syTestlar_(ctx, q) {
  const { f, g } = syGuruhVaraq_(ctx, q.fan, q.guruh);
  const sh = f.ss.getSheetByName("Test jadvali");
  const v = sh && sh.getLastRow() > 1 ? sh.getRange(2, 1, sh.getLastRow() - 1, 4).getValues() : [];
  return { testlar: v.filter(r => String(r[1]).trim() === g.guruh && sanaO_(r[0])).map(r => ({ sana: kun_(sanaO_(r[0])), savol: Number(r[2]) || "", holat: String(r[3] || "") })).sort((a, b) => a.sana < b.sana ? 1 : -1) };
}

function syTestQosh_(ctx, q) {
  const { f, g } = syGuruhVaraq_(ctx, q.fan, q.guruh);
  const sana = sanaO_(q.sana), savol = Number(q.savol);
  if (!sana) syX_("Test sanasini tanlang");
  if (!(savol > 0 && savol <= 200)) syX_("Savollar sonini yozing");
  const sh = f.ss.getSheetByName("Test jadvali");
  const lock = syLock_();
  try {
    const v = sh.getLastRow() > 1 ? sh.getRange(2, 1, sh.getLastRow() - 1, 2).getValues() : [];
    if (v.some(r => String(r[1]).trim() === g.guruh && sanaO_(r[0]) && kun_(sanaO_(r[0])) === kun_(sana))) syX_("Shu kuni bu guruhga test allaqachon yozilgan");
    let k = v.length; while (k > 0 && !String(v[k - 1][1]).trim()) k--;
    sh.getRange(k + 2, 1, 1, 4).setValues([[sana, g.guruh, savol, ""]]);
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "Test qo'shildi", `${f.fan} · ${g.guruh} · ${kun_(sana)} · ${savol} savol`);
  return { guruhVaraq: syFanPing_(f) };
}

// ============================================================ TO'LOVLAR
function syTolovlar_(ctx, q) {
  syAdmin_(ctx);
  const A = syAsos_();
  let t = A.tolovlar.slice().reverse();
  if (q.oy) t = t.filter(x => x.sana.slice(0, 7) === q.oy);
  return { tolovlar: t.slice(0, Number(q.soni) || 300), usullar: USULLAR, kassa: A.kassa, oylar: A.otgan, joriy: A.joriy };
}

function syTolovQosh_(ctx, q) {
  syAdmin_(ctx);
  const A = syAsos_(), t = A.tal.find(x => x.id === q.id);
  if (!t) syX_("O'quvchi topilmadi");
  const usul = String(q.usul || "Naqd");
  if (!USULLAR.includes(usul)) syX_("To'lov usuli noto'g'ri");
  const summa = q.summa === "" || q.summa === null || q.summa === undefined ? "" : Number(q.summa);
  if (usul !== "Zarar" && !(summa > 0)) syX_("Summani yozing (ming so'mda: 200 = 200 000 so'm)");
  if (summa !== "" && summa > 100000) syX_("Summa juda katta — ming so'mda yozing (200 = 200 000 so'm)");
  const sana = sanaO_(q.sana) || new Date();
  const sh = SpreadsheetApp.getActive().getSheetByName(M.TOL);
  const lock = syLock_();
  let r, natija;
  try {
    const n = Math.max(sh.getLastRow() - 1, 0), b = n ? sh.getRange(2, 2, n, 1).getValues() : [];
    let k = b.length; while (k > 0 && !String(b[k - 1][0]).trim()) k--;
    r = k + 2;
    if (r > sh.getMaxRows()) sh.insertRowsAfter(sh.getMaxRows(), 50);
    sh.getRange(r, 1, 1, 5).setValues([[sana, `${t.id} — ${t.ism} (${t.fan})`, summa, usul, String(q.izoh || "").slice(0, 300)]]);
    _hisob = null; _manba = null;
    tolovQatorlar_(sh, r, r);
    SpreadsheetApp.flush();
    natija = sh.getRange(r, 1, 1, 8).getValues()[0];
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "To'lov", `${t.id} ${t.ism}: ${natija[2]} ming · ${usul}${q.izoh ? " · " + q.izoh : ""}`);
  syYangiVer_();
  return { qator: r, summa: natija[2], oqt: natija[6], taq: natija[7] };
}

function syQarzdorlar_(ctx) {
  const A = syAsos_();
  const tal = syTalabaKor_(ctx, A).filter(t => t.qarz > 0);
  if (!ctx.admin) return { tal: tal.filter(t => !t.ketgan).map(syOqtUchun_), admin: false, joriy: A.joriy };
  return { tal, admin: true, joriy: A.joriy };
}

// ============================================================ STATISTIKA
function syStatistika_(ctx, q) {
  syAdmin_(ctx);
  const A = syAsos_(), oy = A.otgan.includes(q.oy) ? q.oy : A.joriy;
  const nomlar = [...new Set(Object.keys(A.foiz).concat(Object.keys(A.agg.O)))].filter(x => x && x !== "—").sort();
  const bo = { kutilgan: 0, tolangan: 0, zarar: 0, ulush: 0, kech: 0 };
  const qator = (nm, a) => { const k = (a.kutilgan || 0) - (a.zarar || 0); return { nm, kutilma: k, tolandi: a.tolangan || 0, tolanmadi: Math.max(k - (a.tolangan || 0), 0), foiz: k > 0 ? Math.round((a.tolangan || 0) / k * 100) : null }; };
  const oqt = nomlar.map(nm => qator(nm, (A.agg.O[nm] || {})[oy] || bo));
  const J = A.agg.J[oy] || bo;
  const ledger = nomlar.map(nm => Object.assign({ nm }, (A.ledger[nm] || []).find(y => y.oy === oy) || { oldingi: 0, uO: 0, uR: 0, kO: 0, kR: 0, berildi: 0, qoldiq: 0 }));
  const usul = {};
  Object.keys(A.kassa).filter(k => k.slice(0, 7) === oy).forEach(k => Object.keys(A.kassa[k]).forEach(u => { usul[u] = (usul[u] || 0) + A.kassa[k][u]; }));
  const faol = A.tal.filter(t => !t.ketgan && !t.och);
  const fanlar = A.fanlar.map(f => ({ fan: f.fan, faol: faol.filter(t => t.fan === f.fan).length, reestr: faol.filter(t => t.fan === f.fan && t.reestr).length,
    yangi: A.tal.filter(t => t.fan === f.fan && t.qosh.slice(0, 7) === oy).length, ketdi: A.tal.filter(t => t.fan === f.fan && t.ketgan && t.ketganSana.slice(0, 7) === oy).length }));
  // Oylar bo'yicha dinamika
  const dinamika = A.otgan.map(o => { const j = A.agg.J[o] || bo, r = A.agg.JR[o] || bo; return { oy: o, kutilma: (j.kutilgan || 0) - (j.zarar || 0), tolandi: j.tolangan || 0, kassa: j.kassa || 0, reestr: r.kutilgan || 0 }; });
  return { oy, oylar: A.otgan, oqt, jami: qator("UMUMIY", J), J: { eski: J.eski || 0, zarar: (J.zarar || 0) + (J.eskiZarar || 0), kassa: J.kassa || 0 }, ledger, usul, fanlar, dinamika, rUlush: A.rUlush };
}

// ============================================================ O'QITUVCHILAR
function syOqituvchilar_(ctx) {
  syAdmin_(ctx);
  const A = syAsos_();
  const nomlar = [...new Set(A.oqituvchilar.map(o => o.ism).concat(A.guruhlar.map(g => g.oqt)))].filter(Boolean).sort();
  const foy = syFoy_();
  return {
    joriy: A.joriy, oylar: A.otgan,
    oqt: nomlar.map(nm => {
      const o = A.oqituvchilar.find(x => x.ism === nm) || { ism: nm, fan: "", ulush: 0, tel: "", tg: false };
      const l = A.ledger[nm] || [];
      return Object.assign({}, o, { guruhlar: A.guruhlar.filter(g => g.oqt === nm).map(g => `${g.guruh} (${g.fan})`), ledger: l, qoldiq: l.length ? l[l.length - 1].qoldiq : 0,
        login: (foy.find(u => u.oqituvchi === nm) || {}).login || "" });
    }),
    oyliklar: A.oyliklar.slice().reverse()
  };
}

function syOqituvchiSaqla_(ctx, q) {
  syAdmin_(ctx);
  const sh = SpreadsheetApp.getActive().getSheetByName(M.OQT), nm = String(q.ism || "").trim();
  const lock = syLock_();
  try {
    const n = Math.max(sh.getLastRow() - 1, 0), v = n ? sh.getRange(2, 1, n, 1).getValues() : [];
    const i = v.findIndex(r => String(r[0]).trim() === nm);
    if (i < 0) syX_("O'qituvchi \"O'qituvchilar\" varag'ida topilmadi (avval guruhga biriktiring)");
    sh.getRange(i + 2, 3, 1, 3).setValues([[q.ulush === "" ? "" : Number(q.ulush) || 0, String(q.tel || ""), String(q.tg || "").trim() || sh.getRange(i + 2, 5).getValue()]]);
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "O'qituvchi", `${nm}: ulush ${q.ulush}%, tel ${q.tel}`);
  syYangiVer_();
  return {};
}

function syOylikBer_(ctx, q) {
  syAdmin_(ctx);
  const nm = String(q.ism || "").trim(), summa = Number(q.summa);
  if (!nm) syX_("O'qituvchini tanlang");
  if (!(summa > 0)) syX_("Summani yozing (ming so'mda)");
  const sh = SpreadsheetApp.getActive().getSheetByName(M.OQT);
  const lock = syLock_();
  let r;
  try {
    const n = Math.max(sh.getLastRow() - 1, 0), v = n ? sh.getRange(2, OYL_C, n, 4).getValues() : [];
    let k = v.length; while (k > 0 && !String(v[k - 1][1]).trim() && !String(v[k - 1][3]).trim()) k--;
    r = k + 2;
    sh.getRange(r, OYL_C, 1, 5).setValues([[new Date(), nm, oyNomi_(q.oy || oyKalit_(new Date())), summa, String(q.izoh || "")]]);
    _hisob = null;
    try { oylikTahrir_(sh, sh.getRange(r, OYL_C, 1, 6)); } catch (e) { console.warn("Oylik xabari: " + e); }
  } finally { lock.releaseLock(); }
  syLog_(ctx.login, "Oylik berildi", `${nm}: ${summa} ming (${q.oy})`);
  syYangiVer_();
  return { xabar: sh.getRange(r, OYL_C + 5).getValue() };
}

// O'qituvchining o'z hisobi: ulush, berilgan, qoldiq + guruhlari bo'yicha to'lov holati (summasiz)
function syOyligim_(ctx) {
  if (ctx.admin) syX_("Bu sahifa o'qituvchi uchun. \"O'qituvchi sifatida\" ni tanlang.");
  const A = syAsos_(), l = A.ledger[ctx.oqt] || [];
  const o = A.oqituvchilar.find(x => x.ism === ctx.oqt) || {};
  return { ism: ctx.oqt, ulush: o.ulush || 0, rUlush: A.rUlush, ledger: l, oyliklar: A.oyliklar.filter(x => x.ism === ctx.oqt).reverse() };
}

// ============================================================ FOYDALANUVCHILAR (admin)
function syFoydalanuvchilar_(ctx) {
  syAdmin_(ctx);
  const A = syAsos_();
  return { foy: syFoy_().map(u => ({ login: u.login, ism: u.ism, rol: u.rol, oqituvchi: u.oqituvchi, faol: u.faol, pin: !!u.pin, parol: !!u.hash, oxirgi: u.oxirgi })),
    oqituvchilar: [...new Set(A.guruhlar.map(g => g.oqt).concat(A.oqituvchilar.map(o => o.ism)))].filter(Boolean).sort() };
}

function syFoySaqla_(ctx, q) {
  syAdmin_(ctx);
  const login = String(q.login || "").trim().toLowerCase();
  if (!/^[a-z0-9._-]{3,30}$/.test(login)) syX_("Login: 3–30 ta lotin harf / raqam");
  const rol = q.rol === "admin" ? "Admin" : "O'qituvchi";
  if (rol === "O'qituvchi" && !String(q.oqituvchi || "").trim()) syX_("O'qituvchi ismini tanlang");
  const sh = syFoyVaraq_(), hamma = syFoy_(), u = hamma.find(x => x.login === login);
  if (q.yangi && u) syX_("Bunday login bor");
  if (!q.yangi && !u) syX_("Foydalanuvchi topilmadi");
  if (u && u.login === ctx.login && (rol !== "Admin" || q.faol === false)) syX_("O'zingizni admin rolidan chiqara olmaysiz");
  const parol = String(q.parol || "");
  if (q.yangi && parol.length < 6) syX_("Parol kamida 6 belgi bo'lsin");
  if (parol && parol.length < 6) syX_("Parol kamida 6 belgi bo'lsin");
  const r = u ? u.q : syFoyOxirgi_(sh) + 1;
  if (r > sh.getMaxRows()) sh.insertRowsAfter(sh.getMaxRows(), 10);
  sh.getRange(r, 1, 1, 5).setValues([[login, String(q.ism || "").trim(), rol, rol === "Admin" ? "" : String(q.oqituvchi).trim(), q.faol !== false]]);
  if (!u) sh.getRange(r, 5).setDataValidation(SpreadsheetApp.newDataValidation().requireCheckbox().build());
  if (parol) { const tuz = Utilities.getUuid(); sh.getRange(r, 7, 1, 3).setValues([[syXesh_(parol, tuz), tuz, ""]]); }
  if (q.pinTozala) sh.getRange(r, 9).setValue("");
  if (parol || q.faol === false) { // shu foydalanuvchining sessiyalari yopiladi
    const p = syProps_(), all = p.getProperties();
    Object.keys(all).forEach(k => { if (k.indexOf("SYT_") === 0) { try { if (JSON.parse(all[k]).login === login) p.deleteProperty(k); } catch (e) { } } });
  }
  syLog_(ctx.login, q.yangi ? "Foydalanuvchi qo'shildi" : "Foydalanuvchi o'zgartirildi", `${login} · ${rol} · ${q.oqituvchi || ""}${parol ? " · parol yangilandi" : ""}${q.pinTozala ? " · PIN tozalandi" : ""}`);
  return {};
}

// ============================================================ SOZLAMALAR (admin)
const SY_SOZ_RUXSAT = ["SAYT_PIN_DAQIQA", "SAYT_TOKEN_KUN", "REESTR_NARX", "REESTR_ULUSH", "MARKAZ_NOMI", "MARKAZ_TELEFON", "QARZ_ESLATMA_KUNLARI", "KUNLIK_SOAT"];
function sySozlamalar_(ctx) {
  syAdmin_(ctx);
  _cfg = null;
  const c = cfg_(), A = syAsos_();
  const o = {};
  SY_SOZ_RUXSAT.forEach(k => { o[k] = c[k] === undefined ? "" : c[k]; });
  return { soz: o, fanlar: A.fanlar, fanHolat: A.fanHolat, versiya: SY_VERSIYA };
}
function sySozSaqla_(ctx, q) {
  syAdmin_(ctx);
  const ozg = [];
  Object.keys(q.soz || {}).forEach(k => {
    if (!SY_SOZ_RUXSAT.includes(k)) syX_("Bu sozlamani saytdan o'zgartirib bo'lmaydi: " + k);
    let v = q.soz[k];
    if (/DAQIQA|KUN$|NARX|ULUSH|SOAT/.test(k)) { v = Number(v); if (isNaN(v) || v < 0) syX_(k + ": son yozing"); }
    if (k === "SAYT_PIN_DAQIQA" && (v < 5 || v > 1440)) syX_("PIN muddati 5 daqiqadan 24 soatgacha");
    sySozYoz_(k, v); ozg.push(`${k}=${v}`);
  });
  syLog_(ctx.login, "Sozlamalar", ozg.join(", "));
  syYangiVer_();
  return {};
}

// Admin: hammasini hozir yangilash (Moliya: o'quvchilar, statistika, to'lov holati)
function syYangilaAmal_(ctx) {
  syAdmin_(ctx);
  syYangiVer_();
  try { yangilash_(); } catch (e) { console.warn(e); }
  fanlar_().forEach(f => syFanPing_(f));
  syYangiVer_();
  return {};
}

// ============================================================ FAN JADVALLARI BILAN ALOQA
function syFan_(fan) {
  const f = fanlar_().find(x => x.fan === fan);
  if (!f) syX_("Fan topilmadi: " + fan);
  return f;
}

// Fan jadvaliga "guruh varaqlarini yangila" deb xabar beradi (fan jadvalidagi SaytFan.gs web app).
// Ulanmagan bo'lsa — fan jadvali o'zi soatlik yangilanishda qiladi.
function syFanPing_(f) {
  const url = String(f.soz.SAYT_URL || "").trim();
  if (!url) return "soatlik";
  try {
    const r = UrlFetchApp.fetch(url, { method: "post", contentType: "text/plain", payload: JSON.stringify({ kalit: cfg_().SAYT_KALIT, amal: "yangila" }), muteHttpExceptions: true, followRedirects: true });
    const j = JSON.parse(r.getContentText());
    return j.ok ? "darhol" : "soatlik";
  } catch (e) { console.warn("Fan ping (" + f.fan + "): " + e); return "soatlik"; }
}
