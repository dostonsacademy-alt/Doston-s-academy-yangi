/* NAMUNA: bazasiz ko'rsatish uchun soxta ma'lumot. Ismlar va summalar o'ylab topilgan, jonli saytga ulanmaydi. */
(function () {
  try { if (localStorage.getItem('sekin')) { const m = window.matchMedia.bind(window); window.matchMedia = x => /reduced-motion/.test(x) ? { matches: true, addEventListener() { } } : m(x); } } catch (e) { }
  const Asl = Date, N = window.NAMUNA = { siljish: 0, rol: (location.search.match(/rol=(\w+)/)||[])[1] || "admin" };
  class Soxta extends Asl { constructor(...a) { if (a.length) super(...a); else super(Asl.now() + N.siljish); } static now() { return Asl.now() + N.siljish; } }
  window.Date = Soxta;
  { const o = (location.search.match(/ob=(-?\d+)?_(\w*)/) || []); const x = o[0] ? { harorat: Number(o[1] || 0), belgi: o[2] || '' } : null; window.Obhavo = { qobiq() { }, xom: () => N.ob === undefined ? x : N.ob }; }
  // Toshkent vaqti bilan berilgan kunga o'tish
  N.ot = (y, oy, kun, soat, daq) => { N.siljish = Asl.UTC(y, oy - 1, kun, soat - 5, daq || 0) - Asl.now(); };
  window.DA_CONFIG = { SUPABASE_URL: "namuna", SUPABASE_ANON_KEY: "namuna", MARKAZ: "Doston's Academy" };
  const ISM = ["Aziza N.", "Bekzod N.", "Charos N.", "Davron N.", "Elyor N.", "Feruza N.", "Gulnoza N.", "Hasan N.", "Iroda N.", "Jasur N.", "Kamola N.", "Lola N.", "Madina N.", "Nodir N.", "Otabek N.", "Parizod N."];
  const kun = d => { const t = new Date(Date.now() - (d || 0) * 864e5 + 5 * 36e5); return t.toISOString().slice(0, 10); };
  const oyK = () => kun().slice(0, 7);
  const oylar = () => { const [y, m] = oyK().split("-").map(Number); return [2, 1, 0].map(i => { const t = new Asl(Asl.UTC(y, m - 1 - i, 1)); return t.toISOString().slice(0, 7); }); };
  const HAFTA = [1, 3, 5, 0, 2, 4, 6];
  const GUR = [["Matematika", "1-guruh", "14:00"], ["Ingliz tili", "2-guruh", "15:30"], ["Fizika", "3-guruh", "17:00"], ["Ingliz tili", "4-guruh", "09:00"]].map(([fan, guruh, vaqt], i) => ({ fan, guruh, vaqt, oqt: ["Ustoz A.", "Ustoz B.", "Ustoz D.", "Ustoz B."][i], kunlar: "Du, Chor, Ju", hafta: HAFTA, soni: 10 + i, reestr: i, otilgan: 7, jami: 13, qarz: i, belgilanmagan: i === 3 ? 1 : 0 }));
  const TAL = () => ISM.map((ism, i) => { const g = GUR[i % 4]; return { id: "N-" + (101 + i), ism, fan: g.fan, guruh: g.guruh, oqt: g.oqt, ketgan: false, reestr: i % 7 === 6, tel: "", tolov: i % 7 === 6 ? "reestr" : i % 3 ? "toladi" : "qarz", qarz: i % 3 || i % 7 === 6 ? 0 : 200000, qOld: 0, qJor: i % 3 ? 0 : 200000, qOylar: [oyK()], avans: 0, narx: {}, narx0: 200000, tarix: [], dav: { [oyK()]: .7 + (i % 4) * .08 } }; });
  // Xabarlar va qizil belgilar (66-qism): soxta, sahifa yangilansa boshidan
  const t = m => new Asl(Asl.now() - m * 6e4).toISOString();
  const XAB = N.rol === "admin" ? [
    { id: 6, turi: "eslatma_ishlar", sarlavha: "3 ta ish sizni sog'inibdi", matn: "", havola: "", oqildi: false, vaqt: t(12), b: ["qarzdorlar", "oquvchilar", "oqituvchilar"], malumot: { tur: "ishlar", ochiq: ["kut", "narx", "ulush"], qatorlar: [
      { kalit: "kut", sarlavha: "Ketganlar hisobi tasdiq kutyapti: 4 ta", havola: "#/qarzdorlar?b=kut" }, { kalit: "narx", sarlavha: "Oylik narxi yozilmagan: 2 ta", havola: "#/oquvchilar?f=narxsiz" }, { kalit: "ulush", sarlavha: "Ulush foizi yozilmagan: 1 ta ustoz", havola: "#/oqituvchilar" }] } },
    { id: 5, turi: "eslatma_admin_davomat", sarlavha: "Jurnal bo'sh: 2-guruh, 3-guruh", matn: "Kataklar hali oppoq. Qor yog'gani yo'q, davomat olinmagan.", havola: "#/davomat", oqildi: false, vaqt: t(40), b: ["davomat"], malumot: { tur: "eslatma" } },
    { id: 4, turi: "kurs_ariza", sarlavha: "Kursga ariza: Matematika", matn: "Aziza N. (ota-onasi botdan yozdi)", havola: "#/sorovlar", oqildi: false, vaqt: t(95), b: ["sorovlar"], malumot: null },
    { id: 3, turi: "eslatma_davomat", sarlavha: "Davomat olinmagan: 1-guruh", matn: "Jurnal sizni sog'inibdi. Kim keldi, kim kelmadi, bir belgilab qo'ying.", havola: "#/jurnal/Matematika/1-guruh", oqildi: true, hal: true, vaqt: t(300), b: [], malumot: { tur: "eslatma" } }]
   : N.rol === "kassir" ? [] : [
    { id: 2, turi: "eslatma_davomat", sarlavha: "Davomat olinmagan: 1-guruh", matn: "Jurnal sizni sog'inibdi. Kim keldi, kim kelmadi, bir belgilab qo'ying.", havola: "#/jurnal/Matematika/1-guruh", oqildi: false, vaqt: t(8), b: ["davomat"], malumot: { tur: "eslatma" } },
    { id: 1, turi: "eslatma_eski", sarlavha: "Belgilanmagan darslar: 2 ta", matn: "Kechagi kataklar bugun ham bo'sh. Choydan oldin bir daqiqa yetadi.", havola: "#/davomat", oqildi: true, hal: true, vaqt: t(1500), b: [], malumot: { tur: "eslatma" } }];
  if (N.rol === "admin") XAB.push({ id: 2, turi: "reestr_kechki", sarlavha: "Reestr: bugun 2 ta kelmadi", matn: "", havola: "#/kelajak", oqildi: false, vaqt: t(1100), b: [], malumot: { tur: "kechki", kun: kun(1), keldi: 9, jami: 11, kelmadi: [{ vaqt: "14:00", ism: "Bekzod N.", guruh: "1-guruh", fan: "Matematika", tel: "", keldi: 8, reja: 13 }, { vaqt: "15:30", ism: "Iroda N.", guruh: "2-guruh", fan: "Ingliz tili", tel: "", keldi: 10, reja: 13 }] } });
  XAB.forEach(x => { x.tabOqildi = x.oqildi; });
  
  const belgi = () => ({ bildirishnoma: XAB.filter(x => !x.oqildi).length, qizil: [...new Set(XAB.flatMap(x => x.b))], tablar: [...new Set(XAB.filter(x => !x.tabOqildi).map(x => x.turi))], sorovSoni: N.rol === "admin" ? 1 : 0 });
  // E'tiborsiz qoldirish (67-qism): soxta
  const ET = N.rol === "admin" ? [["narx", "a1", "Jasur N.", "Ingliz tili · 2-guruh · N-108"], ["narx", "a2", "Malika N.", "Matematika · 1-guruh · N-113"], ["ulush", "b1", "Ustoz D.", "O'qituvchi"]].map(([tur, obyekt, nom, izoh]) => ({ tur, obyekt, nom, izoh, chet: false })) : [];
  const etN = t => ET.filter(x => x.tur === t && !x.chet).length, etS = () => ET.filter(x => x.chet).length;
  const etXab = () => { const m = XAB[0] && XAB[0].malumot; if (!m || !m.qatorlar) return; m.ochiq = ["kut"]; m.chet = []; m.qatorlar.forEach(q => { const n = etN(q.kalit); if (q.kalit === "kut") return; if (n) { m.ochiq.push(q.kalit); q.sarlavha = q.kalit === "narx" ? `Oylik narxi yozilmagan: ${n} ta` : `Ulush foizi yozilmagan: ${n} ta ustoz`; } else m.chet.push(q.kalit); });
    XAB[0].b = XAB[0].b.filter(b => !(b === "oquvchilar" && !etN("narx")) && !(b === "oqituvchilar" && !etN("ulush"))); };
  const men = () => ({ admin: N.rol === "admin", kassir: N.rol === "kassir", markaz: "Doston's Academy", foy: { ism: N.rol === "admin" ? "Administrator" : N.rol === "kassir" ? "Kassir" : "Ustoz A.", rol: N.rol, login: "namuna", oqituvchi: "Ustoz A." },
    oylar: oylar(), joriy: oyK(), yopiq: [oylar()[0]], oqituvchilar: ["Ustoz A.", "Ustoz B.", "Ustoz D."], sifatida: "", ...belgi(), kelajakSinx: new Date(Date.now() - 36e5).toISOString(), pinDaqiqa: 1e6, yangilandi: new Date().toISOString() });
  const J = {
    men,
    bosh: () => ({ oy: oyK(), yopiq: false, faol: 58, yangi: 4, ketdi: 1, guruhSoni: 2, toladiSoni: 17, qarzSoni: 4, fanSoni: { Matematika: 21, "Ingliz tili": 24, Fizika: 13 }, bugunKassa: { Naqd: 600000, Click: 400000 }, haftaKassa: 4200000, oqtBerish: 2350000,
      moliya: { tolandi: 8600000, kutilma: 11600000, kassa: 9100000, ulush: 4300000 }, kunlikKassa: Array.from({ length: 30 }, (_, i) => i < 24 ? [2, 4, 0, 6, 3, 5, 1][i % 7] * 100000 : 0), qarzdor: { soni: 9, summa: 1900000 },
      diqqat: [{ tur: "davomat", sarl: "4-guruh: davomat belgilanmagan", matn: "1 ta dars", havola: "#/davomat" }, { tur: "tolov", sarl: "9 ta o'quvchi to'lamagan", matn: "Joriy oy uchun", havola: "#/qarzdorlar" }].concat(etN("narx") ? [{ tur: "narx", sarl: etN("narx") + " ta o'quvchining oylik narxi yozilmagan", matn: ET.filter(x => x.tur === "narx" && !x.chet).map(x => x.nom).join(", ") + " — pul 0 hisoblanyapti", havola: "#/oquvchilar?f=narxsiz" }] : [], etN("ulush") ? [{ tur: "oqt", sarl: 'Ustoz D.: "Ulush %" yozilmagan', matn: "Oyligi 0 hisoblanyapti", havola: "#/oqituvchilar" }] : []), etiborsiz: etS(),
      reestr: { soni: 6, prog: 2900000, ish: 1700000, maks: 3400000, yoq: 210000, foiz: 86 }, bugungi: GUR.slice(0, 3).map((g, i) => Object.assign({ belgilandi: i === 0 }, g)), qarzGuruh: GUR.slice(0, 3).map((g, i) => ({ fan: g.fan, guruh: g.guruh, oqt: g.oqt, soni: 4 - i, summa: (4 - i) * 200000 })), oqtHisob: { qoldiq: 850000, ulush: 1600000 } }),
    guruhlar: () => ({ admin: N.rol === "admin", guruhlar: GUR, fanlar: ["Matematika", "Ingliz tili", "Fizika"], oqituvchilar: men().oqituvchilar }),
    oquvchilar: () => ({ admin: N.rol === "admin", joriy: oyK(), tal: TAL(), fanlar: [{ fan: "Matematika" }, { fan: "Ingliz tili" }, { fan: "Fizika" }], guruhlar: GUR }),
    qarzdorlar: () => ({ admin: N.rol === "admin", joriy: oyK(), tal: TAL().filter(t => t.qarz) }),
    tolovlar: () => ({ joriy: oyK(), oylar: oylar(), kassir: N.rol === "kassir", kassa: { [kun()]: { Naqd: 600000, Click: 400000 }, [kun(1)]: { Naqd: 800000 } }, tolovlar: ISM.slice(0, 14).map((oq, i) => ({ q: i, id: "N-" + (101 + i), oq, sana: kun(i >> 1), summa: 200000, usul: ["Naqd", "Click", "Karta"][i % 3], oqt: GUR[i % 4].oqt, taq: "joriy oy", izoh: "", qabul: "Kassir" })) }),
    jurnal: p => { const [y, m] = oyK().split("-").map(Number), ds = [], bg = kun(); for (let k = 1; k <= 28; k += 2) ds.push(`${y}-${String(m).padStart(2, "0")}-${String(k).padStart(2, "0")}`); if (!ds.includes(bg)) { ds.push(bg); ds.sort(); }
      return { fan: p.fan, guruh: p.guruh, oqt: "Ustoz A.", kunlar: "Du, Chor, Ju", vaqt: "14:00", oy: oyK(), oylar: oylar(), bugun: bg, yopiq: false, kelajak: false, testlar: [], natija: [], darslar: ds.map(s => ({ sana: s, ochiq: s <= bg, otdi: s < bg })), qatorlar: ISM.slice(0, 12).map((ism, i) => ({ id: "N-" + (101 + i), ism, faol: true, reestr: false, D: ds.map((s, j) => s > bg ? 0 : (i + j) % 5 ? 1 : 0), V: ds.map((s, j) => (i + j) % 3 ? 1 : 0), T: [], N: [] })) }; },
    push: p => { const L = JSON.parse(localStorage.getItem('sinov_push') || 'null'); let h = L; if (p.amal === 'yoq') { h = { endpoint: p.endpoint, davomat: p.davomat, ishlar: p.ishlar, s: { endpoint: p.endpoint, p256dh: p.p256dh, auth: p.auth }, nom: p.nom }; } if (p.amal === 'ochir') h = null; localStorage.setItem('sinov_push', JSON.stringify(h)); const y = !!h && h.endpoint === p.endpoint; return { kalit: 'BANNLOhrNtmUZ71RKZSgHojdWnxTsSxkErk917wzlCJzmoLEQYYaiFfEjlZBj7Bmb6Cd1q_c0qo58H-yr6c6YYA', yoqiq: y, davomat: h ? h.davomat : true, ishlar: h ? h.ishlar : true, admin: N.rol === 'admin', boshqa: 0, t1: 90, t2: 180, t3: 210 }; },
    etiborsiz: p => { const x = ET.find(x => x.tur === p.tur && x.obyekt === p.obyekt); if (p.amal === "qoy") { x.chet = true; x.vaqt = new Date().toISOString(); } if (p.amal === "qaytar") x.chet = false; if (p.amal !== "royxat") etXab(); const f = "faqat" in p ? p.faqat : p.tur; return Object.assign(belgi(), { etiborsiz: etS(), qatorlar: ET.filter(x => !f || x.tur === f).map(x => Object.assign({}, x)) }); },
    belgilar: p => { if (p.korildi) XAB.forEach(x => { x.b = x.b.filter(b => b !== p.korildi); }); return belgi(); },
    bildirishnomalar: p => { const r = XAB.filter(x => !p.turi || x.turi.startsWith(p.turi)).map(x => Object.assign({}, x)); if (p.oqildi) XAB.forEach(x => { if (x.id <= (p.gacha || 1e9) && x.turi.startsWith(p.oqilganTuri || "")) { x.oqildi = true; if (p.oqilganTuri) x.tabOqildi = true; } }); return Object.assign(belgi(), { oqilmagan: belgi().bildirishnoma, etiborsiz: etS(), royxat: r }); },
    belgila: () => ({ ok: true })
  };
  const FARZAND = () => ({ id: 1, fish: "Aziza N.", markaz: "Doston's Academy", oy: oyK(), joriy: oyK(), oylar: oylar(), fanlar: [{ fan: "Matematika", guruh: "1-guruh", oqituvchi: "Ustoz A.", kunlar: "Du, Chor, Ju", vaqt: "14:00", kel: 6, otilgan: 7, vazifa: 5, ozlashtirish: 82, darslar: [1, 3, 5, 8, 10, 12, 15].map((k, i) => ({ sana: `${oyK()}-${String(k).padStart(2, "0")}`, keldi: i !== 3, otildi: true, vazifa: i % 3 !== 1 })), testlar: [], tolov: { hisob: 200000, tolandi: 200000, qarz: 0, avans: 0, narx: 200000 } }] });
  const MINI = { mini_men: () => ({ markaz: "Doston's Academy", xodim: null, farzandlar: [{ holat: "tasdiqlangan", oquvchi_id: 1, fish: "Aziza N." }], tg: { ism: "Ota-ona" }, obuna: {} }), mini_farzand: FARZAND, mini_obuna: () => ({}) };
  const sessiya = () => ({ user: { id: "n" } });
  window.supabase = { createClient: () => ({
    auth: { getSession: async () => ({ data: { session: N.rol === "kirish" ? null : sessiya() } }), onAuthStateChange() { }, signOut: async () => ({}), signInWithPassword: async () => ({ error: { message: "Bu namuna: parol kerak emas" } }) },
    rpc: async (nom, a) => { await new Promise(r => setTimeout(r, 60)); if (MINI[nom]) return { data: MINI[nom](a) }; const f = J[nom.replace("sayt_", "")]; return f ? { data: f((a && a.p) || {}) } : { error: { message: "Bu sahifa namunada yo'q. Bosh sahifa, Davomat, O'quvchilar va To'lovlarni ko'ring" } }; }
  }) };
  try { for (const k of Object.keys(localStorage)) if (/^da_(kesh|oy|sifatida|pin)/.test(k)) localStorage.removeItem(k); } catch (e) { }
  if (window.DA_MINI) window.Telegram = { WebApp: { initData: "namuna", ready() { }, expand() { } } };
})();
