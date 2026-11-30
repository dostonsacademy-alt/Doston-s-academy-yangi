/* NAMUNA (demo) rejim: API ulanmaguncha sayt shu o'ylab topilgan ma'lumotlar bilan ishlaydi.
   Javoblar shakli haqiqiy API (apps-script/moliya/Sayt.gs) bilan bir xil. Hech narsa jadvalga yozilmaydi. */
(function () {
  const LSK = "da_demo_v1";
  const pad = n => String(n).padStart(2, "0");
  const kunK = d => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  const oyK = d => kunK(d).slice(0, 7);
  const keyingi = oy => { let [y, m] = oy.split("-").map(Number); m++; if (m > 12) { m = 1; y++; } return `${y}-${pad(m)}`; };
  const oldingi = oy => { let [y, m] = oy.split("-").map(Number); m--; if (m < 1) { m = 12; y--; } return `${y}-${pad(m)}`; };
  const BUGUN = kunK(new Date()), ERTAGA = kunK(new Date(Date.now() + 864e5)), JORIY = oyK(new Date());
  const OYLAR = [oldingi(JORIY), JORIY, keyingi(JORIY)], OTGAN = OYLAR.slice(0, 2);
  const KUNMAP = { Du: 1, Se: 2, Chor: 3, Pay: 4, Ju: 5, Sha: 6, Yak: 0 };
  const hafta = s => String(s).split(/[,\s]+/).map(x => KUNMAP[x]).filter(x => x !== undefined);
  const darsSana = (oy, h) => { const [y, m] = oy.split("-").map(Number), n = new Date(y, m, 0).getDate(), r = []; for (let d = 1; d <= n; d++) { const t = new Date(y, m - 1, d); if (h.includes(t.getDay())) r.push(kunK(t)); } return r; };
  let seed = 7;
  const rnd = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; };

  function yarat() {
    const ISM = ["Rahimov Sardor", "Qodirova Malika", "Ergasheva Nilufar", "Toshev Bekzod", "Karimov Sardor", "Qodirova Malika", "Rahimov Bekzod", "Sobirova Nilufar", "Toshpulatov Aziz",
      "Umarova Dilnoza", "Valiyev Jasur", "Xolmatova Gulnoza", "Valiyev Doniyor", "Zokirov Islom", "Ergasheva Madina", "Nazarov Otabek", "Mirzayeva Kamola", "Saidov Shoxrux", "Hasanova Zarina",
      "Ibragimov Doniyor", "Jo'rayeva Munisa", "Latipov Ulug'bek", "Normatova Sabina", "Olimov Asadbek", "Po'latova Iroda", "Raxmonov Temur", "Sharipova Laylo", "Tursunov Behruz",
      "Usmonova Feruza", "Xasanov Akmal", "Ortiqova Ra'no", "Qosimov Elyor", "G'aniyeva Shaxlo", "Sultonov Ravshan", "Aliyeva Mohinur", "Bakirov Firdavs", "Davronova Sitora", "Eshmatov Nodir",
      "Fayzullayeva Durdona", "G'ofurov Sanjar", "Hamidova Oysha", "Ismoilov Abbos", "Jalilova Muslima", "Komilov Shahzod", "Mahmudova Gulruh", "Nurmatov Jahongir"];
    const guruhlar = [
      { fan: "Matematika", guruh: "Aziz", oqt: "Aziz", kunlar: "Se, Pay, Sha", vaqt: "09:00" },
      { fan: "Matematika", guruh: "Bobur", oqt: "Bobur", kunlar: "Se, Pay, Sha", vaqt: "16:00" },
      { fan: "Ingliz tili", guruh: "2-guruh", oqt: "Sardor", kunlar: "Du, Chor, Ju", vaqt: "14:00" },
      { fan: "Ingliz tili", guruh: "5-guruh", oqt: "Gulnora", kunlar: "Du, Chor, Ju", vaqt: "16:00" }];
    const tal = [];
    let n = { Matematika: 1000, "Ingliz tili": 1000 }, k = 0;
    guruhlar.forEach((g, gi) => {
      for (let i = 0; i < 11; i++) {
        const ism = ISM[k++ % ISM.length], harf = g.fan[0];
        const ketgan = i === 10 && gi % 2 === 0;
        tal.push({ id: `${harf}-${++n[g.fan]}`, ism, fan: g.fan, guruh: g.guruh, tel: "90" + String(1000000 + Math.floor(rnd() * 8999999)), reestr: i < 2, narx0: i < 2 ? 0 : (i === 9 && gi === 1 ? 0 : 200),
          holat: ketgan ? "Ketgan" : "Faol", qosh: OTGAN[0] + "-01", ketganSana: ketgan ? JORIY + "-12" : "", cheg: "", oldingi: i === 5 ? 150 : 0, narx: {} });
      }
    });
    // Jurnal: har guruh, har oy
    const jur = {};
    guruhlar.forEach(g => OYLAR.forEach(oy => {
      const s = darsSana(oy, hafta(g.kunlar));
      const darslar = s.map((x, i) => ({ d: 4 + 2 * i, v: 5 + 2 * i, sana: x, ochiq: x <= ERTAGA }));
      const t0 = 4 + 2 * s.length, testlar = [0, 1, 2, 3].map(i => ({ c: t0 + i, nom: "T" + (i + 1), max: 0, izoh: "" }));
      const cells = {};
      const a = tal.filter(t => t.fan === g.fan && t.guruh === g.guruh);
      darslar.forEach(x => {
        if (!x.ochiq) return;
        const otdi = x.sana < BUGUN && !(x.sana >= kunK(new Date(Date.now() - 3 * 864e5)) && g.guruh === "5-guruh");
        a.forEach(t => {
          if (t.holat === "Ketgan" && x.sana > t.ketganSana) return;
          cells[t.id + "|" + x.d] = otdi ? rnd() < (t.reestr ? .72 : .88) : false;
          cells[t.id + "|" + x.v] = otdi ? rnd() < .6 : false;
        });
      });
      darslar.filter(x => x.ochiq && x.sana <= BUGUN).forEach((x, i) => {
        if (i % 4 === 3 && testlar[Math.floor(i / 4)]) { const tt = testlar[Math.floor(i / 4)]; tt.max = 15; tt.izoh = x.sana; a.forEach(t => { if (!(t.holat === "Ketgan" && x.sana > t.ketganSana)) cells[t.id + "|" + tt.c] = Math.floor(5 + rnd() * 11); }); }
      });
      jur[g.fan + "|" + g.guruh + "|" + oy] = { darslar, testlar, cells };
    }));
    // To'lovlar
    const tolovlar = [];
    const usul = ["Naqd", "Karta", "Click", "Payme"];
    tal.forEach(t => {
      if (t.reestr) return;
      if (t.narx0) tolovlar.push({ sana: OTGAN[0] + "-" + pad(3 + Math.floor(rnd() * 20)), id: t.id, summa: t.narx0 + (t.oldingi || 0), usul: usul[Math.floor(rnd() * 4)], izoh: "" });
      if (t.narx0 && rnd() < .7 && t.holat === "Faol") tolovlar.push({ sana: JORIY + "-" + pad(Math.min(1 + Math.floor(rnd() * 27), Number(BUGUN.slice(8)))), id: t.id, summa: t.narx0, usul: usul[Math.floor(rnd() * 4)], izoh: "" });
    });
    tal.filter(t => t.reestr).forEach(t => tolovlar.push({ sana: JORIY + "-10", id: t.id, summa: 420, usul: "Davlat", izoh: "" }));
    tolovlar.sort((a, b) => a.sana < b.sana ? -1 : 1);
    return {
      guruhlar, tal, jur, tolovlar, testJadval: [], oyliklar: [{ sana: JORIY + "-05", ism: "Aziz", oy: OTGAN[0], summa: 900, izoh: "" }],
      oqituvchilar: [{ ism: "Gulnora", fan: "Ingliz tili", ulush: 50, tel: "+998 90 000 00 01", tg: true }, { ism: "Bobur", fan: "Matematika", ulush: 50, tel: "", tg: true },
        { ism: "Sardor", fan: "Ingliz tili", ulush: 0, tel: "", tg: true }, { ism: "Aziz", fan: "Matematika", ulush: 50, tel: "", tg: false }],
      foy: [{ login: "admin", ism: "Administrator", rol: "admin", oqituvchi: "", faol: true, parol: "admin123", pin: "1234", oxirgi: "" },
        { login: "aziz", ism: "Aziz", rol: "oqituvchi", oqituvchi: "Aziz", faol: true, parol: "123456", pin: "1234", oxirgi: "" }],
      soz: { SAYT_PIN_DAQIQA: 60, SAYT_TOKEN_KUN: 30, REESTR_NARX: 659.2, REESTR_ULUSH: 30, MARKAZ_NOMI: "Doston's Academy", MARKAZ_TELEFON: "+998 95 000 00 00", QARZ_ESLATMA_KUNLARI: "10, 20, 30", KUNLIK_SOAT: 19 },
      log: [], sessiya: {}
    };
  }
  let DB;
  try { DB = JSON.parse(localStorage.getItem(LSK) || "null"); } catch (e) { DB = null; }
  if (!DB || DB.joriy !== JORIY) { DB = yarat(); DB.joriy = JORIY; }
  const saqla = () => { try { localStorage.setItem(LSK, JSON.stringify(DB)); } catch (e) { } };
  const X = (xato, kod) => { const e = new Error(xato); e.kod = kod || "XATO"; throw e; };
  const log = (u, a, t) => { DB.log.unshift([new Date().toISOString(), u, a, t]); DB.log = DB.log.slice(0, 300); };

  // ------------------------------------------------ Hisob (soddalashtirilgan Moliya mantiqi)
  function davomat(t, oy) {
    const j = DB.jur[t.fan + "|" + t.guruh + "|" + oy];
    if (!j) return null;
    let kel = 0, jami = j.darslar.length, otgan = 0, kelK = 0;
    const otdi = j.darslar.filter(x => Object.keys(j.cells).some(k => k.endsWith("|" + x.d) && j.cells[k] === true));
    j.darslar.forEach(x => { if (j.cells[t.id + "|" + x.d] === true) kel++; });
    otdi.forEach(x => { const v = j.cells[t.id + "|" + x.d]; if (typeof v === "boolean") { otgan++; if (v) kelK++; } });
    return { kel, jami, otgan, kelK };
  }
  function hisob() {
    const foiz = {}; DB.oqituvchilar.forEach(o => { foiz[o.ism] = o.ulush; });
    const gOqt = {}; DB.guruhlar.forEach(g => { gOqt[g.fan + "|" + g.guruh] = g.oqt; });
    const bo = () => ({ kutilgan: 0, tolangan: 0, zarar: 0, ulush: 0, kech: 0, kassa: 0, eski: 0, eskiZarar: 0 });
    const aggO = {}, aggJ = {}, aggR = {}, aggJR = {};
    OYLAR.forEach(o => { aggJ[o] = bo(); aggJR[o] = bo(); });
    const ao = (n, o) => ((aggO[n] = aggO[n] || {})[o] = aggO[n][o] || bo());
    const ar = (n, o) => ((aggR[n] = aggR[n] || {})[o] = aggR[n][o] || bo());
    const kassa = {};
    const tal = DB.tal.map(t => {
      const oqt = gOqt[t.fan + "|" + t.guruh] || "", ch = {}, dav = {}, oqtOy = {};
      let nx = t.narx0;
      OYLAR.forEach(o => {
        if (t.narx[o] !== undefined && t.narx[o] !== "") nx = Number(t.narx[o]);
        const d = davomat(t, o);
        dav[o] = d && d.otgan ? (t.reestr ? d.kel / d.jami : d.kelK / d.otgan) : "";
        oqtOy[o] = oqt;
        const ket = t.holat === "Ketgan" && t.ketganSana.slice(0, 7) === o;
        const cheg = Number(t.cheg) || 0;
        ch[o] = ket || (t.holat === "Ketgan" && t.ketganSana.slice(0, 7) < o) ? 0 : t.reestr ? (o > JORIY || !d ? 0 : Math.round(DB.soz.REESTR_NARX * d.kel / d.jami)) : Math.round(nx * (1 - cheg / 100) / 10) * 10;
      });
      const savat = [{ oy: "ESKI", q: Math.max(t.oldingi || 0, 0) }].concat(OTGAN.map(o => ({ oy: o, q: ch[o] })));
      let tol = 0, avans = 0;
      DB.tolovlar.filter(p => p.id === t.id && p.usul !== "Zarar").forEach(p => {
        let q = p.summa; tol += q;
        const po = p.sana.slice(0, 7);
        if (aggJ[po]) aggJ[po].kassa += p.summa;
        (kassa[p.sana] = kassa[p.sana] || {})[p.usul] = ((kassa[p.sana] || {})[p.usul] || 0) + p.summa;
        savat.forEach(b => {
          if (q <= 0 || b.q <= 0) return;
          const ol = Math.min(q, b.q); b.q -= ol; q -= ol;
          if (b.oy === "ESKI") { if (aggJ[po]) aggJ[po].eski += ol; return; }
          (t.reestr ? aggJR : aggJ)[b.oy].tolangan += ol;
          (t.reestr ? ar : ao)(oqt, b.oy).tolangan += ol;
          const ko = po > b.oy ? po : b.oy, f = t.reestr ? DB.soz.REESTR_ULUSH : (foiz[oqt] || 0), s = Math.round(ol * f / 100);
          const u = ao(oqt, ko); u.ulush += s; if (b.oy < po) u.kech += s;
          if (aggJ[ko]) aggJ[ko].ulush += s;
          if (t.reestr) { const r = ar(oqt, ko); r.ulush += s; if (b.oy < po) r.kech += s; }
        });
        avans += Math.max(q, 0);
      });
      let zarar = 0;
      if (t.holat === "Ketgan") savat.forEach(b => { if (b.q > 0 && (b.oy === "ESKI" || b.oy <= t.ketganSana.slice(0, 7))) { zarar += b.q; if (b.oy !== "ESKI") { (t.reestr ? aggJR : aggJ)[b.oy].zarar += b.q; (t.reestr ? ar : ao)(oqt, b.oy).zarar += b.q; } b.q = 0; } });
      OTGAN.forEach(o => { (t.reestr ? aggJR : aggJ)[o].kutilgan += ch[o]; (t.reestr ? ar : ao)(oqt, o).kutilgan += ch[o]; });
      const qarz = savat.reduce((a, b) => a + b.q, 0);
      const narx = {}; let nn = t.narx0; OYLAR.forEach(o => { if (t.narx[o] !== undefined && t.narx[o] !== "") nn = Number(t.narx[o]); narx[o] = t.reestr ? "Reestr" : nn; });
      return { id: t.id, ism: t.ism, fan: t.fan, guruh: t.guruh, oqt, holat: t.holat, ketgan: t.holat === "Ketgan", ketganSana: t.ketganSana, och: false, tel: t.tel, reestr: t.reestr, narx0: t.narx0,
        qosh: t.qosh, tarix: [[t.qosh, t.guruh, "Faol"]].concat(t.holat === "Ketgan" ? [[t.ketganSana, t.guruh, "Ketgan"]] : []), cheg: t.cheg, narx, oldingi: t.oldingi || 0, ch, dav, oqtOy,
        hisob: OTGAN.reduce((a, o) => a + ch[o], 0), tol, zarar, qarz, avans, qOld: savat.filter(b => b.oy !== JORIY).reduce((a, b) => a + b.q, 0), qJor: savat.filter(b => b.oy === JORIY).reduce((a, b) => a + b.q, 0),
        qOylar: savat.filter(b => b.q > 0).map(b => b.oy) };
    });
    const nomlar = [...new Set(DB.oqituvchilar.map(o => o.ism).concat(Object.keys(aggO)))].filter(Boolean).sort();
    const ledger = {};
    nomlar.forEach(nm => { let q = 0; ledger[nm] = OTGAN.map(o => { const u = (aggO[nm] || {})[o] || bo(), r = (aggR[nm] || {})[o] || bo(), b = DB.oyliklar.filter(x => x.ism === nm && x.oy === o).reduce((a, x) => a + x.summa, 0);
      const x = { oy: o, oldingi: q, ulush: u.ulush, kech: u.kech, uR: r.ulush, kR: r.kech, uO: u.ulush - r.ulush, kO: u.kech - r.kech, berildi: b, qoldiq: q + u.ulush - b }; q = x.qoldiq; return x; }); });
    return { tal, agg: { O: aggO, J: aggJ, R: aggR, JR: aggJR }, foiz, ledger, kassa, nomlar };
  }
  const guruhlarH = () => DB.guruhlar.map(g => Object.assign({}, g, { hafta: hafta(g.kunlar) }));
  const holat = t => t.reestr ? "reestr" : t.qarz > 0 ? "qarz" : "toladi";
  const oqtUchun = t => ({ id: t.id, ism: t.ism, fan: t.fan, guruh: t.guruh, holat: t.holat, ketgan: t.ketgan, ketganSana: t.ketganSana, tel: t.tel, reestr: t.reestr, qosh: t.qosh, dav: t.dav, tolov: holat(t), qOylar: t.qOylar });
  const korTal = (c, H) => c.admin ? H.tal : H.tal.filter(t => DB.guruhlar.some(g => g.oqt === c.oqt && g.fan === t.fan && g.guruh === t.guruh));

  function tahlil(oy) {
    const narx = DB.soz.REESTR_NARX, [y, m] = oy.split("-").map(Number), ox = new Date(y, m, 0).getDate();
    const E = new Array(ox).fill(0), Q = new Array(ox).fill(0), P = new Array(ox).fill(0), guruh = {}, talaba = [];
    DB.guruhlar.forEach(g => {
      const j = DB.jur[g.fan + "|" + g.guruh + "|" + oy]; if (!j) return;
      const a = DB.tal.filter(t => t.fan === g.fan && t.guruh === g.guruh);
      const ust = j.darslar.map(x => ({ ...x, otildi: a.some(t => j.cells[t.id + "|" + x.d] === true) }));
      const G = guruh[g.fan + "|" + g.guruh] = { fan: g.fan, guruh: g.guruh, jami: ust.length, otilgan: ust.filter(u => u.otildi).length, belgilangan: ust.filter(u => u.otildi).map(u => u.sana),
        belgilanmagan: ust.filter(u => !u.otildi && u.sana < BUGUN && u.ochiq).map(u => u.sana), r: { soni: 0, ish: 0, yoq: 0, maks: 0, prog: 0 } };
      a.filter(t => t.reestr).forEach(t => {
        const w = narx / ust.length; let kel = 0, yoq = 0, kg = 0;
        ust.forEach(u => { const v = j.cells[t.id + "|" + u.d], di = Number(u.sana.slice(8)) - 1;
          if (v === true) { kel++; E[di] += w; P[di] += w; } else if (v === false && u.otildi) { yoq++; Q[di] += w; P[di] += w; }
          else if (!u.otildi && (v === false || (v === undefined && u.sana > BUGUN && t.holat === "Faol"))) { kg++; P[di] += w; } });
        const rate = kel + yoq ? kel / (kel + yoq) : 1, x = { id: t.id, ism: t.ism, fan: g.fan, guruh: g.guruh, oqt: g.oqt, kel, yoq, kelgusi: kg, jami: ust.length,
          ish: Math.round(w * kel * 10) / 10, yoqS: Math.round(w * yoq * 10) / 10, maks: Math.round(w * (kel + yoq + kg) * 10) / 10, prog: Math.round((w * kel + w * kg * rate) * 10) / 10, foiz: kel + yoq ? Math.round(rate * 100) : null };
        talaba.push(x); G.r.soni++; G.r.ish += x.ish; G.r.yoq += x.yoqS; G.r.maks += x.maks; G.r.prog += x.prog;
      });
    });
    const R = { ish: 0, yoq: 0, maks: 0, prog: 0, soni: talaba.length };
    talaba.forEach(x => { R.ish += x.ish; R.yoq += x.yoqS; R.maks += x.maks; R.prog += x.prog; });
    const seriya = []; let e = 0, q = 0; const jp = P.reduce((a, x) => a + x, 0);
    for (let i = 0; i < ox; i++) { e += E[i]; q += Q[i]; if (`${oy}-${pad(i + 1)}` > BUGUN) break; const r = e + q ? e / (e + q) : 1; seriya.push({ kun: i + 1, ish: Math.round(e), prog: Math.round(e + (jp - e - q) * r), maks: Math.round(jp) }); }
    return { oy, guruh, talaba: talaba.sort((a, b) => a.ism.localeCompare(b.ism)), R, seriya, kunlar: ox, narx };
  }

  // ------------------------------------------------ Amallar
  const A = {
    men(c) { return { foy: { login: c.u.login, ism: c.u.ism, rol: c.u.rol, oqituvchi: c.u.oqituvchi }, sifatida: c.sif, admin: c.admin, oqt: c.oqt, markaz: DB.soz.MARKAZ_NOMI,
      oqituvchilar: c.u.rol === "admin" ? DB.oqituvchilar.map(o => o.ism) : [], fanlar: ["Matematika", "Ingliz tili"], joriy: JORIY, oylar: OTGAN, pinDaqiqa: DB.soz.SAYT_PIN_DAQIQA, yangilandi: new Date().toISOString(), versiya: "demo" }; },
    bosh(c) {
      const H = hisob(), T = tahlil(JORIY), tal = korTal(c, H), faol = tal.filter(t => !t.ketgan), hk = new Date().getDay();
      const gur = guruhlarH().filter(g => c.admin || g.oqt === c.oqt);
      const fanSoni = {}; faol.forEach(t => { fanSoni[t.fan] = (fanSoni[t.fan] || 0) + 1; });
      const diqqat = Object.values(T.guruh).filter(g => g.belgilanmagan.length && gur.some(x => x.fan === g.fan && x.guruh === g.guruh)).map(g => ({ tur: "davomat", sarl: `${g.guruh} · ${g.fan}: ${g.belgilanmagan.length} ta dars belgilanmagan`, matn: "Sanalar: " + g.belgilanmagan.map(s => s.slice(8) + "." + s.slice(5, 7)).join(", "), havola: `#/jurnal/${encodeURIComponent(g.fan)}/${encodeURIComponent(g.guruh)}` }));
      if (c.admin) { const ns = H.tal.filter(t => !t.ketgan && !t.reestr && !t.narx0); if (ns.length) diqqat.push({ tur: "narx", sarl: `${ns.length} ta o'quvchining oylik narxi yozilmagan`, matn: ns.map(t => t.ism).join(", ") + " — pul 0 hisoblanyapti", havola: "#/oquvchilar?f=narxsiz" }); }
      const r = { oy: JORIY, bugun: BUGUN, faol: faol.length, fanSoni, yangi: tal.filter(t => t.qosh.slice(0, 7) === JORIY).length, ketdi: tal.filter(t => t.ketgan && t.ketganSana.slice(0, 7) === JORIY).length, guruhSoni: gur.length,
        bugungi: gur.filter(g => g.hafta.includes(hk)).map(g => ({ fan: g.fan, guruh: g.guruh, oqt: g.oqt, vaqt: g.vaqt, soni: faol.filter(t => t.guruh === g.guruh).length, belgilandi: (T.guruh[g.fan + "|" + g.guruh] || { belgilangan: [] }).belgilangan.includes(BUGUN) })),
        diqqat, yangilandi: new Date().toISOString() };
      if (c.admin) {
        r.reestr = Object.assign({ oy: JORIY }, T.R);
        const J = H.agg.J[JORIY], q = H.tal.filter(t => t.qarz > 0 && !t.reestr && !t.ketgan);
        r.moliya = { kutilma: J.kutilgan - J.zarar, tolandi: J.tolangan, kassa: J.kassa, eski: J.eski, zarar: J.zarar, ulush: J.ulush };
        r.qarzdor = { soni: q.length, summa: q.reduce((a, t) => a + t.qarz, 0) };
        r.bugunKassa = H.kassa[BUGUN] || {};
        const [y, m] = JORIY.split("-").map(Number); r.kunlikKassa = [];
        for (let d = 1; d <= new Date(y, m, 0).getDate(); d++) r.kunlikKassa.push(Object.values(H.kassa[`${JORIY}-${pad(d)}`] || {}).reduce((a, x) => a + x, 0));
        const hf = kunK(new Date(Date.now() - 6 * 864e5));
        r.haftaKassa = Object.keys(H.kassa).filter(k => k >= hf && k <= BUGUN).reduce((a, k) => a + Object.values(H.kassa[k]).reduce((p, x) => p + x, 0), 0);
        r.oqtBerish = Object.values(H.ledger).reduce((a, l) => a + (l.length ? l[l.length - 1].qoldiq : 0), 0);
        const gq = {}; q.forEach(t => { const k = t.fan + "|" + t.guruh; gq[k] = gq[k] || { fan: t.fan, guruh: t.guruh, oqt: t.oqt, soni: 0, summa: 0 }; gq[k].soni++; gq[k].summa += t.qarz; });
        r.qarzGuruh = Object.values(gq).sort((a, b) => b.summa - a.summa);
      } else {
        const t = T.talaba.filter(x => x.oqt === c.oqt);
        r.reestr = { oy: JORIY, soni: t.length, foiz: t.length ? Math.round(t.reduce((a, x) => a + (x.foiz || 0), 0) / t.length) : null };
        const l = H.ledger[c.oqt] || []; r.oqtHisob = l[l.length - 1] || null;
        r.qarzSoni = faol.filter(t => !t.reestr && t.qarz > 0).length; r.toladiSoni = faol.filter(t => !t.reestr && !(t.qarz > 0)).length;
      }
      return r;
    },
    oquvchilar(c) { const H = hisob(), t = korTal(c, H);
      return { joriy: JORIY, oylar: OYLAR, fanlar: [{ fan: "Matematika", harf: "M" }, { fan: "Ingliz tili", harf: "I" }], guruhlar: DB.guruhlar.filter(g => c.admin || g.oqt === c.oqt).map(g => ({ fan: g.fan, guruh: g.guruh, oqt: g.oqt })),
        tal: c.admin ? t.map(x => Object.assign({ tolov: holat(x) }, x)) : t.map(oqtUchun), admin: c.admin }; },
    oquvchi(c, q) { const H = hisob(), t = korTal(c, H).find(x => x.id === q.id); if (!t) X("O'quvchi topilmadi");
      return c.admin ? { t: Object.assign({ tolov: holat(t) }, t), tolovlar: DB.tolovlar.filter(p => p.id === t.id).map(p => ({ ...p, oq: t.ism, taq: "" })), oylar: OYLAR, joriy: JORIY } : { t: oqtUchun(t), oylar: OYLAR }; },
    guruhlar(c) { const H = hisob(), T = tahlil(JORIY);
      return { guruhlar: guruhlarH().filter(g => c.admin || g.oqt === c.oqt).map(g => { const a = H.tal.filter(t => !t.ketgan && t.fan === g.fan && t.guruh === g.guruh), x = T.guruh[g.fan + "|" + g.guruh] || { jami: 0, otilgan: 0, belgilanmagan: [] };
        return Object.assign({}, g, { soni: a.length, reestr: a.filter(t => t.reestr).length, jami: x.jami, otilgan: x.otilgan, belgilanmagan: x.belgilanmagan.length, qarz: a.filter(t => !t.reestr && t.qarz > 0).length }); }),
        fanlar: ["Matematika", "Ingliz tili"], oqituvchilar: DB.oqituvchilar.map(o => o.ism), admin: c.admin }; },
    jurnal(c, q) {
      const g = DB.guruhlar.find(x => x.fan === q.fan && x.guruh === q.guruh); if (!g) X("Guruh topilmadi"); if (!c.admin && g.oqt !== c.oqt) X("Bu guruh sizniki emas", "RUXSAT");
      const oy = OYLAR.includes(q.oy) ? q.oy : JORIY, j = DB.jur[g.fan + "|" + g.guruh + "|" + oy], H = hisob();
      const a = DB.tal.filter(t => t.fan === g.fan && t.guruh === g.guruh), v = k => { const x = j.cells[k]; return x === true ? 1 : x === false ? 0 : null; };
      const nat = ["Davomat %", "Vazifa %", "Test %", "Umumiy %", "O'sish"].map((n, i) => ({ c: 500 + i, nom: n }));
      return { fan: g.fan, guruh: g.guruh, oqt: g.oqt, kunlar: g.kunlar, vaqt: g.vaqt, oylar: OYLAR, bugun: BUGUN, admin: c.admin, oy, darslar: j.darslar, testlar: j.testlar, natija: nat,
        qatorlar: a.map(t => { const h = H.tal.find(x => x.id === t.id), D = j.darslar.map(x => v(t.id + "|" + x.d)), V = j.darslar.map(x => v(t.id + "|" + x.v));
          const dv = D.filter((x, i) => x !== null && j.darslar.some(() => true) && a.some(s => j.cells[s.id + "|" + j.darslar[i].d] === true)), vv = V.filter(x => x !== null);
          const T = j.testlar.map(tt => j.cells[t.id + "|" + tt.c] === undefined ? "" : j.cells[t.id + "|" + tt.c]);
          const tp = j.testlar.reduce((s, tt, i) => T[i] !== "" && tt.max ? [s[0] + T[i], s[1] + tt.max] : s, [0, 0]);
          const n0 = dv.length ? dv.filter(x => x === 1).length / dv.length : "", n1 = vv.length ? vv.filter(x => x === 1).length / vv.length : "", n2 = tp[1] ? tp[0] / tp[1] : "";
          const ar = [n0, n1, n2].filter(x => x !== ""), n3 = ar.length ? ar.reduce((s, x) => s + x, 0) / ar.length : "";
          return { id: t.id, ism: t.ism, belgi: t.holat === "Ketgan" ? "ketgan" : "", faol: t.holat === "Faol", reestr: t.reestr, D, V, T, N: [n0, n1, n2, n3, ""] }; })
          .filter(r => r.faol || r.D.some(x => x !== null)).sort((a, b) => (b.faol - a.faol) || a.ism.localeCompare(b.ism)) };
    },
    belgila(c, q) {
      const g = DB.guruhlar.find(x => x.fan === q.fan && x.guruh === q.guruh); if (!c.admin && g.oqt !== c.oqt) X("Bu guruh sizniki emas", "RUXSAT");
      let n = 0;
      q.ozg.forEach(o => { const j = OYLAR.map(oy => DB.jur[g.fan + "|" + g.guruh + "|" + oy]).find(j => j.darslar.some(x => x.d === o.c || x.v === o.c) || j.testlar.some(t => t.c === o.c && t.max));
        if (!j) X("Ustun topilmadi"); const k = o.id + "|" + o.c;
        if (j.testlar.some(t => t.c === o.c)) j.cells[k] = o.v === "" ? undefined : Number(o.v); else { if (typeof j.cells[k] !== "boolean") X("Bu dars hali ochilmagan yoki o'quvchi o'sha kuni guruhda emas"); j.cells[k] = !!o.v; } n++; });
      log(c.u.login, "Jurnal", `${g.fan} · ${g.guruh}: ${n} ta belgi`); saqla(); return { soni: n };
    },
    testlar(c, q) { return { testlar: DB.testJadval.filter(t => t.fan === q.fan && t.guruh === q.guruh) }; },
    testQosh(c, q) { if (!q.sana) X("Test sanasini tanlang"); if (!(Number(q.savol) > 0)) X("Savollar sonini yozing");
      DB.testJadval.unshift({ fan: q.fan, guruh: q.guruh, sana: q.sana, savol: Number(q.savol), holat: q.sana <= ERTAGA ? "Ochildi" : "" });
      const j = DB.jur[q.fan + "|" + q.guruh + "|" + q.sana.slice(0, 7)];
      if (j && q.sana <= ERTAGA) { const t = j.testlar.find(x => !x.max); if (t) { t.max = Number(q.savol); t.izoh = q.sana; } }
      log(c.u.login, "Test qo'shildi", `${q.fan} · ${q.guruh} · ${q.sana}`); saqla(); return { guruhVaraq: "darhol" }; },
    tolovlar(c) { if (!c.admin) X("Faqat admin", "RUXSAT"); const H = hisob(), m = {}; H.tal.forEach(t => { m[t.id] = t; });
      return { tolovlar: DB.tolovlar.map((p, i) => ({ q: i + 2, sana: p.sana, oq: `${p.id} — ${(m[p.id] || {}).ism} (${(m[p.id] || {}).fan})`, summa: p.summa, usul: p.usul, izoh: p.izoh, id: p.id, oqt: (m[p.id] || {}).oqt, taq: p.usul === "Zarar" ? "Zararga chiqarildi" : "" })).reverse(),
        usullar: [], kassa: H.kassa, oylar: OTGAN, joriy: JORIY }; },
    tolovQosh(c, q) { if (!c.admin) X("Faqat admin", "RUXSAT"); const H = hisob(), t = H.tal.find(x => x.id === q.id); if (!t) X("O'quvchi topilmadi");
      let s = q.summa === "" ? (q.usul === "Zarar" ? t.qarz : 0) : Number(q.summa); if (!(s > 0)) X("Summani yozing");
      DB.tolovlar.push({ sana: q.sana || BUGUN, id: t.id, summa: s, usul: q.usul, izoh: q.izoh || "" }); log(c.u.login, "To'lov", `${t.id} ${t.ism}: ${s} ming · ${q.usul}`); saqla();
      return { summa: s, oqt: t.oqt, taq: q.usul === "Zarar" ? "Zararga chiqarildi" : `${s} ${["Yanvar", "Fevral", "Mart", "Aprel", "May", "Iyun", "Iyul", "Avgust", "Sentabr", "Oktabr", "Noyabr", "Dekabr"][Number(JORIY.slice(5)) - 1]}` }; },
    qarzdorlar(c) { const H = hisob(), t = korTal(c, H).filter(x => x.qarz > 0); return c.admin ? { tal: t, admin: true, joriy: JORIY } : { tal: t.filter(x => !x.ketgan).map(oqtUchun), admin: false, joriy: JORIY }; },
    statistika(c, q) { if (!c.admin) X("Faqat admin", "RUXSAT"); const H = hisob(), oy = OTGAN.includes(q.oy) ? q.oy : JORIY, bo = { kutilgan: 0, tolangan: 0, zarar: 0 };
      const qa = (nm, a) => { const k = a.kutilgan - (a.zarar || 0); return { nm, kutilma: k, tolandi: a.tolangan, tolanmadi: Math.max(k - a.tolangan, 0), foiz: k > 0 ? Math.round(a.tolangan / k * 100) : null }; };
      const J = H.agg.J[oy], usul = {}; Object.keys(H.kassa).filter(k => k.slice(0, 7) === oy).forEach(k => Object.keys(H.kassa[k]).forEach(u => { usul[u] = (usul[u] || 0) + H.kassa[k][u]; }));
      return { oy, oylar: OTGAN, oqt: H.nomlar.map(nm => qa(nm, (H.agg.O[nm] || {})[oy] || bo)), jami: qa("UMUMIY", J), J: { eski: J.eski, zarar: J.zarar, kassa: J.kassa },
        ledger: H.nomlar.map(nm => Object.assign({ nm }, (H.ledger[nm] || []).find(x => x.oy === oy))), usul, rUlush: DB.soz.REESTR_ULUSH,
        fanlar: ["Matematika", "Ingliz tili"].map(f => ({ fan: f, faol: H.tal.filter(t => t.fan === f && !t.ketgan).length, reestr: H.tal.filter(t => t.fan === f && !t.ketgan && t.reestr).length, yangi: H.tal.filter(t => t.fan === f && t.qosh.slice(0, 7) === oy).length, ketdi: H.tal.filter(t => t.fan === f && t.ketgan && t.ketganSana.slice(0, 7) === oy).length })),
        dinamika: OTGAN.map(o => ({ oy: o, kutilma: H.agg.J[o].kutilgan - H.agg.J[o].zarar, tolandi: H.agg.J[o].tolangan, kassa: H.agg.J[o].kassa, reestr: H.agg.JR[o].kutilgan })) }; },
    oqituvchilar(c) { if (!c.admin) X("Faqat admin", "RUXSAT"); const H = hisob();
      return { joriy: JORIY, oylar: OTGAN, oqt: DB.oqituvchilar.map(o => { const l = H.ledger[o.ism] || []; return Object.assign({}, o, { guruhlar: DB.guruhlar.filter(g => g.oqt === o.ism).map(g => `${g.guruh} (${g.fan})`), ledger: l, qoldiq: l.length ? l[l.length - 1].qoldiq : 0, login: (DB.foy.find(u => u.oqituvchi === o.ism) || {}).login || "" }); }),
        oyliklar: DB.oyliklar.slice().reverse() }; },
    oqituvchiSaqla(c, q) { const o = DB.oqituvchilar.find(x => x.ism === q.ism); o.ulush = Number(q.ulush) || 0; o.tel = q.tel; if (q.tg) o.tg = true; saqla(); return {}; },
    oylikBer(c, q) { if (!(q.summa > 0)) X("Summani yozing"); DB.oyliklar.push({ sana: BUGUN, ism: q.ism, oy: q.oy, summa: q.summa, izoh: q.izoh, xabar: "✅ Yuborildi" }); log(c.u.login, "Oylik berildi", `${q.ism}: ${q.summa}`); saqla(); return { xabar: "✅ Yuborildi (namuna)" }; },
    oyligim(c) { if (c.admin) X("Bu sahifa o'qituvchi uchun"); const H = hisob(), o = DB.oqituvchilar.find(x => x.ism === c.oqt) || {};
      return { ism: c.oqt, ulush: o.ulush || 0, rUlush: DB.soz.REESTR_ULUSH, ledger: H.ledger[c.oqt] || [], oyliklar: DB.oyliklar.filter(x => x.ism === c.oqt).reverse() }; },
    reestr(c, q) { const oy = OTGAN.includes(q.oy) ? q.oy : JORIY, T = tahlil(oy), H = hisob();
      if (!c.admin) return { oy, oylar: OTGAN, talaba: T.talaba.filter(x => x.oqt === c.oqt), guruh: Object.values(T.guruh).filter(g => g.r.soni && DB.guruhlar.some(x => x.oqt === c.oqt && x.guruh === g.guruh)), admin: false };
      const JR = H.agg.JR[oy]; return { oy, oylar: OTGAN, talaba: T.talaba, guruh: Object.values(T.guruh).filter(g => g.r.soni), R: T.R, seriya: T.seriya, kunlar: T.kunlar, narx: T.narx, ulush: DB.soz.REESTR_ULUSH, davlat: { kutilgan: JR.kutilgan, tolangan: JR.tolangan, zarar: JR.zarar }, admin: true }; },
    oquvchiSaqla(c, q) { if (!c.admin) X("Faqat admin", "RUXSAT"); if (!q.fish || q.fish.length < 3) X("FISH to'liq yozilmagan"); if (!q.guruh) X("Guruh tanlanmagan");
      let t;
      if (q.id) { t = DB.tal.find(x => x.id === q.id); } else {
        if (!q.majbur && DB.tal.some(x => x.fan === q.fan && x.holat === "Faol" && x.ism.toLowerCase() === q.fish.toLowerCase())) X(`${q.fan} da shu ismli faol o'quvchi bor. Baribir qo'shilsinmi?`, "TAKROR");
        const h = q.fan[0], mx = Math.max(1000, ...DB.tal.filter(x => x.fan === q.fan).map(x => Number(x.id.slice(2))));
        t = { id: `${h}-${mx + 1}`, fan: q.fan, qosh: q.qosh || BUGUN, ketganSana: "", cheg: "", oldingi: 0, narx: {}, narx0: 0 }; DB.tal.push(t);
        OYLAR.forEach(oy => { const j = DB.jur[q.fan + "|" + q.guruh + "|" + oy]; if (j) j.darslar.forEach(x => { if (x.ochiq && x.sana >= (q.qosh || BUGUN)) { j.cells[t.id + "|" + x.d] = false; j.cells[t.id + "|" + x.v] = false; } }); }); }
      Object.assign(t, { ism: q.fish, guruh: q.guruh, tel: q.tel, reestr: !!q.reestr, holat: q.holat === "Ketgan" ? "Ketgan" : "Faol", ketganSana: q.holat === "Ketgan" ? (q.ketgan || BUGUN) : "" });
      if (q.narx !== "" && q.narx !== undefined) t.narx0 = Number(q.narx);
      log(c.u.login, q.id ? "O'quvchi o'zgartirildi" : "O'quvchi qo'shildi", `${t.id} ${t.ism}`); saqla(); return { id: t.id, yangi: !q.id, guruhVaraq: "darhol" }; },
    moliyaSaqla(c, q) { const t = DB.tal.find(x => x.id === q.id); if (q.cheg !== undefined) t.cheg = q.cheg; if (q.oldingi !== undefined) t.oldingi = Number(q.oldingi) || 0; if (q.narx !== "" && q.oy) OYLAR.filter(o => o >= q.oy).forEach(o => { t.narx[o] = Number(q.narx); }); saqla(); return {}; },
    guruhSaqla(c, q) { if (!c.admin) X("Faqat admin", "RUXSAT"); let g = DB.guruhlar.find(x => x.fan === q.fan && x.guruh === q.guruh);
      if (q.yangi) { if (g) X("Bunday guruh bor"); g = { fan: q.fan, guruh: q.guruh }; DB.guruhlar.push(g); OYLAR.forEach(oy => { const s = darsSana(oy, hafta(q.kunlar)); DB.jur[q.fan + "|" + q.guruh + "|" + oy] = { darslar: s.map((x, i) => ({ d: 4 + 2 * i, v: 5 + 2 * i, sana: x, ochiq: x <= ERTAGA })), testlar: [0, 1, 2, 3].map(i => ({ c: 4 + 2 * s.length + i, nom: "T" + (i + 1), max: 0 })), cells: {} }; }); }
      Object.assign(g, { oqt: q.oqt, kunlar: q.kunlar, vaqt: q.vaqt }); saqla(); return { guruhVaraq: "darhol" }; },
    foydalanuvchilar(c) { if (!c.admin) X("Faqat admin", "RUXSAT"); return { foy: DB.foy.map(u => ({ login: u.login, ism: u.ism, rol: u.rol, oqituvchi: u.oqituvchi, faol: u.faol, pin: !!u.pin, parol: !!u.parol, oxirgi: u.oxirgi })), oqituvchilar: DB.oqituvchilar.map(o => o.ism) }; },
    foySaqla(c, q) { if (!/^[a-z0-9._-]{3,30}$/.test(q.login || "")) X("Login: 3–30 ta lotin harf / raqam"); let u = DB.foy.find(x => x.login === q.login);
      if (q.yangi) { if (u) X("Bunday login bor"); if ((q.parol || "").length < 6) X("Parol kamida 6 belgi bo'lsin"); u = { login: q.login, pin: "" }; DB.foy.push(u); }
      Object.assign(u, { ism: q.ism, rol: q.rol, oqituvchi: q.rol === "admin" ? "" : q.oqituvchi, faol: q.faol !== false }); if (q.parol) { u.parol = q.parol; u.pin = ""; } if (q.pinTozala) u.pin = ""; saqla(); return {}; },
    parolOzgartir(c, q) { if (q.eski !== c.u.parol) X("Joriy parol noto'g'ri"); if ((q.yangi || "").length < 6) X("Yangi parol kamida 6 belgi bo'lsin"); c.u.parol = q.yangi; c.u.pin = ""; saqla(); return { pinOrnat: true }; },
    sozlamalar(c) { if (!c.admin) X("Faqat admin", "RUXSAT"); return { soz: DB.soz, fanlar: [{ fan: "Matematika", harf: "M", sayt: true }, { fan: "Ingliz tili", harf: "I", sayt: false }], fanHolat: [], versiya: "demo" }; },
    sozSaqla(c, q) { Object.assign(DB.soz, q.soz); Object.keys(q.soz).forEach(k => { if (!isNaN(Number(q.soz[k])) && k !== "MARKAZ_TELEFON" && k !== "MARKAZ_NOMI" && k !== "QARZ_ESLATMA_KUNLARI") DB.soz[k] = Number(q.soz[k]); }); saqla(); return {}; },
    yangila() { return {}; },
    jurnalLog(c) { return { qatorlar: DB.log }; }
  };

  async function ish(q) {
    await new Promise(r => setTimeout(r, 120));
    try {
      if (q.amal === "kirish") {
        const u = DB.foy.find(x => x.login === String(q.login || "").toLowerCase());
        if (!u || !u.faol || u.parol !== q.parol) X("Login yoki parol noto'g'ri");
        const token = "demo-" + Math.random().toString(36).slice(2);
        DB.sessiya[token] = { login: u.login, pin: Date.now() + DB.soz.SAYT_PIN_DAQIQA * 60000 };
        u.oxirgi = new Date().toISOString(); log(u.login, "Kirish", ""); saqla();
        return { ok: true, token, pinOrnat: !u.pin, pinDaqiqa: DB.soz.SAYT_PIN_DAQIQA };
      }
      const s = DB.sessiya[q.token];
      if (!s) X("Sessiya tugagan. Qayta kiring.", "KIRISH");
      const u = DB.foy.find(x => x.login === s.login);
      if (q.amal === "chiqish") { delete DB.sessiya[q.token]; saqla(); return { ok: true }; }
      if (q.amal === "pin") { if (q.pin !== u.pin) X("PIN noto'g'ri", "PIN_XATO"); s.pin = Date.now() + DB.soz.SAYT_PIN_DAQIQA * 60000; saqla(); return { ok: true, pinDaqiqa: DB.soz.SAYT_PIN_DAQIQA }; }
      if (q.amal === "pinOrnat") { if (!/^\d{4,6}$/.test(q.yangiPin || "")) X("PIN 4–6 ta raqamdan iborat bo'lsin"); if (u.pin && q.parol !== u.parol) X("Joriy parol noto'g'ri"); u.pin = q.yangiPin; s.pin = Date.now() + DB.soz.SAYT_PIN_DAQIQA * 60000; saqla(); return { ok: true }; }
      if (!u.pin) X("Avval PIN kod o'rnating", "PIN_ORNAT");
      if (Date.now() > s.pin) X("PIN kodni kiriting", "PIN");
      const c = { u, admin: u.rol === "admin", oqt: u.rol === "admin" ? "" : u.oqituvchi, sif: "" };
      if (c.admin && q.sifatida) { c.admin = false; c.oqt = q.sifatida; c.sif = q.sifatida; }
      if (!A[q.amal]) X("Noma'lum amal: " + q.amal);
      return JSON.parse(JSON.stringify(Object.assign({ ok: true }, A[q.amal](c, q) || {})));
    } catch (e) { return { ok: false, kod: e.kod || "", xato: e.message }; }
  }
  window.DA_DEMO = { ish, tozala: () => { localStorage.removeItem(LSK); location.reload(); } };
})();
