/* Jonzotlar: faslga qarab chiqadigan, ob-havoga qarab kiyinadigan kichkina qahramonlar. Kutubxonasiz, noldan chizilgan.
   Bu fayl umumiy qismi: harakat, kiyim, qo'ldagi narsalar, yog'in. Har jonzotning o'z rasmi jonzot-<nomi>.js da (kerakligi yuklanadi).
   Jonzot.qoy(joy, muhit, rejim) → tozalash(). muhit: { fasl, harorat, sovuq, yogin }, rejim: "oddiy" | "ish". Izoh: README.md. CSS: .pv, .pv-tugma */
(function () {
  "use strict";
  const EN = 260, BOY = 113, YER = 104, X = 126, BX = 192;        // o'lcham, jonzotning va yonidagi narsaning joyi
  const DAVR = 24, ISH = 15;                                       // bir aylanish (soniya): avval ish, keyin sayr
  const MUDDAT = { salom: 2.4, raqs: 5.4 };
  const TURLAR = {};

  const kes = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const silliq = t => { t = kes(t); return t * t * (3 - 2 * t); };
  const oraliq = (t, a, b) => kes((t - a) / (b - a));
  const tola = (a, b, t) => a + (b - a) * t;
  const pirpira = t => t % 3.7 > 3.55 ? .1 : 1;
  const f = v => v.toFixed(2);
  const S = a => Math.sin(a * Math.PI / 180), C = a => Math.cos(a * Math.PI / 180);

  // ---------------------------------------------------------------- Holat: fasl va ob-havo
  const FASL = ["qish", "qish", "bahor", "bahor", "bahor", "yoz", "yoz", "yoz", "kuz", "kuz", "kuz", "qish"];
  const FASL_TURI = { qish: "pingvin", bahor: "quyon", yoz: "toshbaqa", kuz: "tipratikan" };
  const fasl = oy => FASL[(oy === undefined ? new Date().getMonth() + 1 : oy) - 1];
  const SOVUQ = 10, ISSIQ = 28;                                     // °C: 10 dan past — kurtka, 28 va undan yuqori — sharfsiz, ko'zoynakda
  // Ob-havodan muhit yasash. harorat — °C yoki null, belgi — MET Norway kodi («lightsnow», «rainshowers_day»…), oy — 1..12
  function muhit({ oy, harorat, belgi } = {}) {
    const fs = fasl(oy), t = typeof harorat === "number" && isFinite(harorat) ? harorat : null, b = String(belgi || "");
    return { fasl: fs, harorat: t, sovuq: t === null ? fs === "qish" : t < SOVUQ, yogin: /snow/.test(b) ? "qor" : /rain|sleet/.test(b) ? "yomgir" : null };
  }
  // Muhit → qaysi jonzot, nima kiygan, nima qilyapti. Ob-havo noma'lum bo'lsa faslga xos ko'rinish
  function holat(m, rejim) {
    const fs = m.fasl || fasl(), t = typeof m.harorat === "number" ? m.harorat : null, sovuq = m.sovuq === undefined ? (t === null ? fs === "qish" : t < SOVUQ) : m.sovuq;
    const yogin = m.yogin || "", tur = FASL_TURI[fs];
    return { tur, fasl: fs, yogin, kiyim: yogin === "qor" || sovuq ? "sovuq" : (t === null ? fs === "yoz" : t >= ISSIQ) ? "issiq" : "iliq",
      ish: yogin === "qor" ? "kurak" : rejim === "ish" ? (fs === "qish" ? "kurak" : "supurgi") : yogin ? "soyabon" : (TURLAR[tur] || {}).ish || "choy" };
  }

  // ---------------------------------------------------------------- Harakatlar. p — bitta kadrdagi hamma narsaning joyi
  const tinch = () => ({ x: X, y: YER, yon: 1, ogish: 0, ezil: 0, chap: 14, ong: -14, oy1: 0, oy2: 0, bosh: 0, koz: 1, sharf: 0, buyum: [22, -18, 0], n: 0, uyum: 1, a: 0, uchgan: [], yog: [], bug: 0, belgi: 0, k: 1 });
  const yur = (p, t, k = 1) => { const s = Math.sin(t * 9); p.ogish += s * 5 * k; p.oy1 = Math.max(0, s) * 5 * k; p.oy2 = Math.max(0, -s) * 5 * k; p.y -= Math.abs(Math.cos(t * 9)) * 1.2 * k; };
  const qolda = (p, a, b) => { p.ong = a; p.buyum = [22 - S(a) * 20, -38 + C(a) * 20, b]; };                                    // narsa qo'l uchida
  const ushla = (p, x, y, a, n = 0) => { p.buyum = [x, y, -a]; p.n = n; p.ong = -Math.atan2(x + S(a) * 7 - 22, y + C(a) * 7 + 38) * 180 / Math.PI; };  // uzun dastani ushlaydi

  // Sayr: ishdan keyin chapga yurib boradi, qo'l silkitadi va qaytadi
  function sayr(p, u, t) {
    const L = 58;
    if (u < 2.6) { p.x = tola(X, L, silliq(u / 2.5)); p.yon = u > .05 ? -1 : 1; yur(p, t); }
    else if (u < 6) { p.x = L; p.yon = 1; p.chap = 128 + Math.sin(u * 10) * 22; p.bosh = Math.sin(u * 3.4) * 5; p.y -= u < 3 ? Math.sin((u - 2.6) / .4 * Math.PI) * 8 : 0; }
    else if (u < 8.6) { p.x = tola(L, X, silliq((u - 6) / 2.5)); yur(p, t); }
  }
  const ISHLAR = {
    // Qor kurash: uyumdan olib, orqaga sochadi, to'rtinchisidan keyin nafas rostlaydi
    kurak(p, t0) {
      const D = 3.2, n = Math.floor(t0 / D), t = t0 % D / D; p.chap = 30;
      if (n % 5 === 4) { ushla(p, 38, -39, 0); p.chap = 132 + Math.sin(t0 * 13) * 12; p.bosh = Math.sin(t0 * 4) * 3; return; }
      const sanch = silliq(oraliq(t, .04, .26)), kotar = silliq(oraliq(t, .36, .56)), qayt = silliq(oraliq(t, .7, .96)), u = oraliq(t, .5, .92);
      p.ogish = 12 * sanch - 20 * kotar + 8 * qayt; p.x += 7 * sanch - 7 * qayt; p.chap = 30 + 40 * kotar * (1 - qayt);
      ushla(p, 19 + 5 * sanch - 5 * qayt, -25 + 2 * sanch - 9 * kotar + 7 * qayt, 54 + 8 * sanch + 66 * kotar - 74 * qayt, sanch > .9 && u === 0 ? 1 : 0);
      p.ezil = sanch * (1 - kotar) * .06; p.uyum = 1 - .14 * kotar * (1 - qayt);
      if (u > 0 && u < 1) for (let i = 0; i < 9; i++) { const v = u * (.9 + i % 4 * .05); p.uchgan.push([176 + i % 3 * 3 - v * (112 + i * 37 % 48), 54 + i % 2 * 4 - 208 * v + 228 * v * v, 1 - oraliq(u, .75, 1), 0]); }
    },
    // Supurish: barglarni uyumga to'playdi, uyum to'lgach shamol sal sochadi
    supurgi(p, t) {
      if (t > ISH) { ushla(p, 36, -36, 6); p.uyum = 1; return sayr(p, t - ISH, t); }
      const D = 1.5, u = t % D / D, ket = silliq(oraliq(u, .1, .55)) - silliq(oraliq(u, .6, .98)), n = Math.floor(t / D);
      p.x = 104 + 14 * ket + Math.min(8, n); p.ogish = 7 + 6 * ket; p.chap = 34 + 18 * ket; yur(p, t * .7, .25);
      ushla(p, 24 + 7 * ket, -35, 12 + 30 * ket); p.uyum = tola(.35, 1, t / ISH);
      if (u > .15 && u < .75) for (let i = 0; i < 5; i++) { const v = (u - .15) / .6; p.uchgan.push([150 + v * (32 + i * 5), YER - 3 - Math.sin(v * Math.PI) * (7 + i * 4), 1 - oraliq(v, .8, 1), v * 260 + i * 70]); }
    },
    // Lola sug'orish: suv tegib, gullar birin-ketin ochiladi
    leyka(p, t) {
      if (t > ISH) { qolda(p, -34, 0); p.uyum = 1; return sayr(p, t - ISH, t); }
      const quy = silliq(oraliq(t, .8, 1.6)) - silliq(oraliq(t, 11, 11.8)), s = Math.sin(t * 1.5);
      p.x = 112 + s * 5 * quy; p.ogish = 2 * quy; p.chap = 26 + 8 * s; p.bosh = 5 * quy + s * 2; qolda(p, tola(-34, -88, quy), 24 * quy);
      p.uyum = tola(.25, 1, silliq(oraliq(t, 1.5, 11)));
      if (quy > .9) for (let i = 0; i < 8; i++) { const v = (t * 1.5 + i / 8) % 1; p.uchgan.push([p.x + 73 + v * 8 + i % 3 * 3.5, 80 + v * v * 20 + v * 3, 1 - oraliq(v, .85, 1), 0]); }
      if (t > 12) { const h = Math.abs(Math.sin((t - 12) * 4.2)); p.y -= h * 8; p.chap = 120 + h * 25; p.belgi = oraliq(t, 12, 12.4) * (1 - oraliq(t, 14.4, 15)); }
    },
    // Tarvuz yeyish: tilimni uch marta tishlaydi, keyin yangisini oladi
    tarvuz(p, t) {
      if (t > ISH) { p.n = 3; qolda(p, -20, 0); return sayr(p, t - ISH, t); }
      const D = 3, u = t % D / D, og = silliq(oraliq(u, .12, .32)) - silliq(oraliq(u, .46, .64)), n = Math.floor(t / D) % 5;
      p.n = n < 3 ? Math.min(3, n + (u > .4 ? 1 : 0)) : n === 3 ? 3 : 0;
      if (n > 2) { const k = silliq(oraliq(t % (5 * D) - 3 * D, .3, 1.6)) - silliq(oraliq(t % (5 * D) - 3 * D, 2.4, 4)); qolda(p, tola(62, -58, k), 0); p.ogish = 12 * k; p.x += 6 * k; p.n = t % (5 * D) - 3 * D > 1.8 ? 0 : 3; return; }
      qolda(p, tola(50, 82, og), -12 * og); p.bosh = 6 * og + (u > .5 ? Math.sin(t * 14) * 1.6 : 0); p.chap = 24 + Math.sin(t * 2) * 6; p.ogish = Math.sin(t * 2) * 1.5;
    },
    // Choy ichish: piyoladan ho'playdi, sovuqda oyoq do'pillatib isinadi
    choy(p, t, h) {
      if (t > ISH) { qolda(p, -30, 0); p.bug = 1; return sayr(p, t - ISH, t); }
      const D = 5, u = t % D, ho = silliq(oraliq(u, .5, 1.3)) - silliq(oraliq(u, 2.3, 3));
      qolda(p, tola(56, 90, ho), -14 * ho); p.bosh = 7 * ho; p.bug = 1 - ho * .8; p.chap = 22; p.koz = ho > .8 ? .12 : pirpira(t);
      if (u > 3.1) { if (h.kiyim === "sovuq") { yur(p, t * 1.5, .7); p.chap = 40 + Math.sin(t * 20) * 9; } else { p.ogish = Math.sin(u * 4) * 4; p.bosh = Math.sin(u * 4) * 5; } }
    },
    // Yomg'ir: soyabon ostida turadi, ko'lmakda sakraydi
    soyabon(p, t) {
      const s = Math.sin(t * 1.3); p.chap = 18 + s * 5; p.ogish = s * 2;
      if (t < 8) { p.x = 118; p.bosh = s * 4; if (t > 3 && t < 5.5) p.chap = 100 + Math.sin(t * 9) * 8; }                      // kaftini yomg'irga tutadi
      else if (t < 10) { p.x = tola(118, 170, silliq((t - 8) / 1.9)); yur(p, t); }
      else if (t < 16) { const k = Math.abs(Math.sin((t - 10) * 2.62)); p.x = 170; p.y -= k * 13; p.chap = 60 + k * 60; p.ezil = k < .15 ? .1 : 0; const v = (t - 10) * 2.62 / Math.PI % 1;
        if (t > 11 && v < .4) for (let i = 0; i < 8; i++) { const y = i < 4 ? -1 : 1, q = v / .4; p.uchgan.push([170 + y * (18 + (i % 4 * 6 + 8) * q), YER - 2 - Math.sin(q * Math.PI) * (6 + i % 4 * 4), 1 - q, 0]); } }
      else if (t < 18) { p.x = tola(170, 118, silliq((t - 16) / 1.9)); p.yon = t > 16.05 ? -1 : 1; yur(p, t); if (p.x < 119) p.yon = 1; }
      else { p.x = 118; if (t < 21) { p.chap = 128 + Math.sin(t * 10) * 22; p.bosh = Math.sin(t * 3.4) * 5; } }
      qolda(p, -34, -17); p.k = .86;
    }
  };

  // Yog'in va uchib tushayotgan narsalar
  function yogin(p, h, t) {
    if (h.yogin === "qor") for (let i = 0; i < 12; i++) { const v = (t * (.13 + i % 3 * .02) + i * .381) % 1; p.yog.push([12 + (i * 71 % 236) + Math.sin(t + i * 2) * 5, v * 104, Math.min(v * 5, (1 - v) * 5, 1), 0]); }
    else if (h.yogin === "yomgir") for (let i = 0; i < 12; i++) { const v = (t * (1.1 + i % 3 * .12) + i * .381) % 1; let x = 14 + i * 71 % 232 - v * 12; const past = Math.abs(x - p.x - 8) < 40 ? p.y - 88 : 101; const y = v * 116 - 14; p.yog.push([x, y, y > past ? 0 : Math.min(1, v * 4) * .9, 0]); }
    else if (h.tur === "tipratikan") for (let i = 0; i < 4; i++) { const v = (t * .09 + i * .29) % 1; p.yog.push([40 + i * 58 + Math.sin(t * 1.2 + i * 2) * 13, v * 108 - 6, Math.min(v * 6, (1 - v) * 6, 1), Math.sin(t * 1.5 + i) * 60]); }
  }

  function poza(h, t, amal, at) {
    const p = tinch(), ish = h.ish, d = ish === "kurak" ? t : t % DAVR;
    p.koz = pirpira(t); p.sharf = Math.sin(t * 2.2) * 6; p.bug = ish === "choy" ? 1 : 0;
    ISHLAR[ish](p, d, h); p.t = t; yogin(p, h, t);
    if (!amal) return p;
    if (ish === "soyabon") p.k = .86; p.uchgan = []; p.ogish = p.ezil = p.oy1 = p.oy2 = p.bosh = p.belgi = 0; p.y = YER; p.yon = 1; p.koz = pirpira(at + 1);
    const uzun = ish === "kurak" || ish === "supurgi", tut = () => uzun ? ushla(p, 38, -39, 0) : qolda(p, p.qol || (ish === "soyabon" ? -34 : -30), ish === "soyabon" ? -17 : 0);
    if (amal === "salom") { if (ish === "choy") p.qol = 50; p.chap = 132 - Math.sin(at * 11) * 22; p.bosh = Math.sin(at * 5) * 5; p.ogish = 3; p.y -= at < .4 ? Math.sin(at / .4 * Math.PI) * 8 : 0; tut(); }
    else {                                                          // raqs: yonga sakrash, qo'l silkitish, aylanish
      const k = Math.abs(Math.sin(at * 7)); p.y -= k * 8; p.x += Math.sin(at * 3.5) * 9; p.ogish = Math.sin(at * 7) * 11; p.ezil = k < .2 ? .11 : 0;
      p.chap = 80 + Math.sin(at * 14) * 45; p.bosh = Math.cos(at * 7) * 8; p.yon = !uzun && at % 1.8 > 1.35 ? -1 : 1; p.belgi = kes(at * 3) * kes((MUDDAT.raqs - at) * 3); tut();
    }
    return p;
  }

  // ---------------------------------------------------------------- Rasm
  const NAQSH = (x, y, a) => `<path transform="translate(${x} ${y}) rotate(${a})" d="M0 3.4C-2.6 2.6-2.5-1.2 0-3.4C.4-1.6 2.6-1 2.2 1C2 2.6 1 3.3 0 3.4Z" fill="none" stroke="#fff" stroke-width=".95"/>`;
  const DOPPI = u => `<path d="M-17.5-62L-15.5-74C-9-79.500 9-79.500 15.5-74L17.5-62C9-66-9-66-17.5-62Z" fill="${u("d")}" stroke="#5a6774" stroke-width=".7"/><path d="M-15.5-74C-7-71 7-71 15.5-74M0-78V-72" stroke="#fff" stroke-width=".7" opacity=".5" fill="none"/>${NAQSH(-9.5, -69, 14)}${NAQSH(0, -68.6, 0)}${NAQSH(9.5, -69, -14)}<path d="M-17.8-61.500C-9-65.500 9-65.500 17.8-61.500" stroke="#fff" stroke-width="1.7" fill="none" stroke-dasharray="1.700 1.500"/>`;
  const SHARF_UCHI = `<rect x="-5" width="10" height="19" rx="2.6" fill="#c8213f"/><path d="M-5 6l2.5-3 2.500 3 2.500-3 2.500 3v3.400l-2.500-3-2.500 3-2.500-3-2.500 3Z" fill="#f7c531"/><path d="M-5 12l2.5-3 2.500 3 2.500-3 2.500 3v2.600l-2.500-3-2.500 3-2.500-3-2.500 3Z" fill="#17859b"/><path d="M-3.800 19v3M-1.600 19v3M1.600 19v3M3.800 19v3" stroke="#c8213f" stroke-width="1.300" stroke-linecap="round"/>`;
  const SHARF = `<path d="M-21-43.500C-12-36.500 12-36.500 21-43.500C23-41 23-37.500 21-35.500C11-29.500-11-29.500-21-35.500C-23-37.500-23-41-21-43.500Z" fill="#c8213f"/><path d="M-17.500-40.500l4 5.600 4.500-3.700 4.500 5 4.500-5 4.500 5 4.500-5 4.500 3.700 4-5.600" stroke="#f7c531" stroke-width="1.700" fill="none" stroke-linejoin="round"/><path d="M-19-37.200C-10-31-5-31 0-31S10-31 19-37.200" stroke="#17859b" stroke-width="1.300" fill="none"/>`;
  // Qalin kurtka: qavatlari, tugmalari, cho'ntaklari va mo'ynali etagi bilan
  const KURTKA = u => `<path d="M0-45C16-45 25-37 27-24C28-16 27-11 25.500-7.500C16-3 -16-3-25.500-7.500C-27-11-28-16-27-24C-25-37-16-45 0-45Z" fill="${u("k")}"/><path d="M-26.500-26C-14-21 14-21 26.500-26M-27-17.500C-14-12.500 14-12.500 27-17.500" stroke="#000" stroke-opacity=".2" stroke-width="1.300" fill="none"/><path d="M-23-33C-13-28.500 -7-28-3-27.800M-24.500-23.800C-14-19.500-8-19-3-18.800" stroke="#fff" stroke-opacity=".35" stroke-width="1.200" fill="none" stroke-linecap="round"/><path d="M0-38V-5" stroke="#fff" stroke-opacity=".75" stroke-width="1.500"/><circle cx="3.600" cy="-25" r="1.500" fill="#ffd95e"/><circle cx="3.600" cy="-16" r="1.500" fill="#ffd95e"/><path d="M-18-13.500l8 2M18-13.500l-8 2" stroke="#000" stroke-opacity=".28" stroke-width="1.500" stroke-linecap="round"/><path d="M-25.500-8C-16-3.500 16-3.500 25.500-8" stroke="#fff6e8" stroke-width="4.600" stroke-linecap="round" fill="none"/><path d="M-25.500-7C-16-2.500 16-2.500 25.500-7" stroke="#e8d6bd" stroke-width="1.200" stroke-dasharray="1.500 2.500" stroke-linecap="round" fill="none"/>`;
  const YENG = (u, s) => `<path d="M${-s * 1}-6C${s * 9}-4 ${s * 12} 7 ${s * 9.800} 16.500L${-s * 2.600} 15.500C${-s * 4.500} 7 ${-s * 4.500}-3 ${-s * 1}-6Z" fill="${u("k")}"/><path d="M${s * 10.500} 5.500Q${s * 3.500} 7.500 ${-s * 3.700} 5" stroke="#000" stroke-opacity=".2" stroke-width="1.200" fill="none"/><path d="M${s * 9.400} 16.500L${-s * 2.200} 15.500" stroke="#fff6e8" stroke-width="4" stroke-linecap="round"/>`;
  const KOZOYNAK = `<path d="M-23-57.500L-15-56.500M23-57.500L16-56.500" stroke="#1b232d" stroke-width="1.700"/><path d="M-15.500-59.500H-1.500C-.5-52-4-48.700-8.500-48.700S-16.500-52-15.500-59.500ZM1.500-59.500H16C17-52 13.500-48.700 9-48.700S.5-52 1.500-59.500Z" fill="#1b232d"/><path d="M-1.500-58.500H1.500" stroke="#1b232d" stroke-width="2"/><path d="M-13-57.500l5 6.500M4-57.500l5 6.500" stroke="#fff" stroke-width="1.700" opacity=".5" stroke-linecap="round"/>`;
  const BUYUM = {
    kurak: `<g transform="scale(.86)"><path d="M0-26V30" stroke="#a06a35" stroke-width="3.200" stroke-linecap="round"/><path d="M-5-27H5" stroke="#7c4f24" stroke-width="3.600" stroke-linecap="round"/><path d="M-8.500 27H8.500L7 43Q0 48-7 43Z" fill="#8fa6bd" stroke="#5e7690"/><path d="M-5.500 30V41" stroke="#d6e2ee" stroke-width="1.500" stroke-linecap="round"/><path data-n="1" d="M-9.500 44C-13 36-7 27 0 28C7 25 13 36 9 44C4 49-5 49-9.500 44Z" fill="#fff" stroke="#b7cdea"/></g>`,
    supurgi: `<path d="M0-27V20" stroke="#a06a35" stroke-width="3" stroke-linecap="round"/><path d="M-3.500 17H3.500L10 37Q0 41-10 37Z" fill="#e2b04a" stroke="#b98423" stroke-width=".9"/><path d="M-4 22L-6.500 37M0 21V38.500M4 22L6.500 37" stroke="#b98423" stroke-width=".9"/><path d="M-4 18.500H4M-4.800 21.800H4.800" stroke="#c8213f" stroke-width="1.700"/>`,
    leyka: `<path d="M-1-2C5-9 14-8 15.500-1" stroke="#0f6678" stroke-width="2.600" fill="none" stroke-linecap="round"/><path d="M20 9L31-3" stroke="#17859b" stroke-width="4" stroke-linecap="round"/><path d="M27.500-7.500L35.500 0" stroke="#0f6678" stroke-width="3" stroke-linecap="round"/><path d="M0-1H20L22 17Q10 20.500-2 17Z" fill="#22a0b8"/><path d="M0-1H20L20.300 1.800H-.3Z" fill="#0f6678"/><path d="M3 5L2 14" stroke="#fff" stroke-width="2" opacity=".5" stroke-linecap="round"/><path d="M8 11q3-5 6 0q-3 4-6 0Z" fill="#ffd95e"/>`,
    tarvuz: [`M-15-5L15-5L0-27Z`, `M-15-5L15-5L4.500-20.500A5 5 0 0 1-4-21Z`, `M-15-5L15-5L9.500-13A5 5 0 0 1 3-14.500A5 5 0 0 1-4.500-14A4.500 4.500 0 0 1-10-12.500Z`, `M-15-5L15-5L12-9A5 5 0 0 1 5-8A5 5 0 0 1-3-8A5 5 0 0 1-12-9Z`].map((d, i) => `<g data-n="${i}" transform="translate(-1 1) scale(.86)"><path d="${d}" fill="#ef4456"/><path d="M-15-5Q0 1 15-5L17-3.500Q0 5.500-17-3.500Z" fill="#2f8f46"/><path d="M-15-5Q0 1 15-5" stroke="#eaf7d5" stroke-width="1.700" fill="none"/>${i < 3 ? `<g fill="#2a1a1a"><circle cx="-5" cy="-8" r="1"/><circle cx="5.500" cy="-8.500" r="1"/>${i < 2 ? '<circle cx="0" cy="-13" r="1"/>' : ""}${i ? "" : '<circle cx="0" cy="-19" r=".9"/>'}</g>` : ""}</g>`).join(""),
    choy: `<g transform="translate(-1 0)"><path d="M-8.500-9.500H8.500C8-2.500 4.500 1 0 1S-8-2.500-8.500-9.500Z" fill="#fdfeff" stroke="#86a3cc" stroke-width=".9"/><path d="M-7.900-6.500C-6-3.500-4-3.500-2.600-6.500C-1-3.500 1-3.500 2.600-6.500C4-3.500 6-3.500 7.900-6.500" stroke="#1f5fc4" stroke-width="1.500" fill="none"/><ellipse cy="-9.500" rx="8.500" ry="2" fill="#c98a2b" stroke="#fff" stroke-width="1"/><path d="M-3.500 1H3.500L3 2.500H-3Z" fill="#1f5fc4"/></g>`,
    soyabon: `<path d="M0 9Q0 13-3.500 12.500" stroke="#7c4f24" stroke-width="2.600" fill="none" stroke-linecap="round"/><path d="M0 9V-94" stroke="#8b98a8" stroke-width="2"/><g transform="translate(0 -18) rotate(15 0 -78)"><path d="M-39-54C-36-86 36-86 39-54Q32-60 26-54Q19.500-60 13-54Q6.500-60 0-54Q-6.500-60-13-54Q-19.500-60-26-54Q-32-60-39-54Z" fill="#c8213f"/><path d="M-13-54C-12-68-6-77 0-78C6-77 12-68 13-54Q6.500-60 0-54Q-6.500-60-13-54Z" fill="#f7c531"/><path d="M-39-54C-36-75-19-78 0-78C-15-75-25-66-26-54Q-32-60-39-54ZM39-54C36-75 19-78 0-78C15-75 25-66 26-54Q32-60 39-54Z" fill="#17859b"/><path d="M-30-63C-25-71-18-74-12-75" stroke="#fff" stroke-width="2" opacity=".45" stroke-linecap="round" fill="none"/><circle cy="-79" r="1.800" fill="#7c4f24"/></g>`
  };
  const LOLA = (x, b, r) => `<g transform="translate(${x} 0)"><path d="M0 1C1-8-1-14 0-${b}" stroke="#3b8f3e" stroke-width="2" fill="none" stroke-linecap="round"/><path d="M0 0C-8-3-9-11-7-16C-2-12 0-7 0 0ZM0 0C7-2 9-8 8-13C3-10 0-6 0 0Z" fill="#4fab50"/><g transform="translate(0 -${b})"><path d="M-6-1C-7.500-7-6.500-11-5.500-14L-2.300-9.500L0-15L2.300-9.500L5.500-14C6.500-11 7.500-7 6-1C4 2.500-4 2.500-6-1Z" fill="${r}"/><path d="M-3.500-1.500C-4.500-5-4-7-3.500-9" stroke="#fff" stroke-width="1.300" opacity=".5" stroke-linecap="round" fill="none"/></g></g>`;
  const BARG = "M0-5C4-4 5 1 0 6C-5 1-4-4 0-5Z", BARG_RANG = ["#e8892b", "#d9532c", "#f2b632", "#b9742e", "#e8a02b"];
  // Yonidagi narsa: (0,0) — yerdagi o'rtasi
  const YONIDA = {
    kurak: u => `<path d="M-31 2C-27-9-19-10-13-19C-7-28 5-27 10-18C16-13 26-10 31 2Z" fill="${u("q")}" stroke="#b7cdea" stroke-width=".9"/><path d="M-12-14C-8-20 0-23 5-18" stroke="#fff" stroke-width="2.500" stroke-linecap="round" fill="none"/>`,
    supurgi: () => `<g>${Array.from({ length: 26 }, (_, i) => { const q = i / 25, k = (i * 37 % 26) / 25 - .5; return `<path transform="translate(${f(k * 54)} ${f(-1 - (1 - Math.abs(k) * 2) * 17 * (i % 5) / 4)}) rotate(${i * 67 % 180 - 90}) scale(1.150)" d="${BARG}" fill="${BARG_RANG[i % 5]}"/>`; }).join("")}</g>`,
    leyka: () => LOLA(-8, 22, "#e23b4e") + LOLA(31, 20, "#f2b632") + LOLA(12, 28, "#e85d8f"),
    tarvuz: () => `<path d="M-25-13C-25 3-13 5 0 5S25 3 25-13Z" fill="#2f8f46"/><path d="M-17-9C-17-2-14 2-12 3.500M-7-7C-7 0-6 3-5 4.500M7-7C7 0 6 3 5 4.500M17-9C17-2 14 2 12 3.500" stroke="#1f6b33" stroke-width="2.200" fill="none" stroke-linecap="round"/><ellipse cy="-13" rx="25" ry="7.500" fill="#eaf7d5"/><ellipse cy="-13" rx="22" ry="6" fill="#ef4456"/><g fill="#2a1a1a"><ellipse cx="-11" cy="-13" rx="1.300" ry=".9"/><ellipse cx="-3" cy="-15" rx="1.300" ry=".9"/><ellipse cx="4" cy="-11.500" rx="1.300" ry=".9"/><ellipse cx="12" cy="-13.500" rx="1.300" ry=".9"/></g>`,
    choy: () => `<path d="M-17-17C-26-17-26-4-16-5" stroke="#1f5fc4" stroke-width="3" fill="none" stroke-linecap="round"/><path d="M13-9C20-9 20-19 26-21" stroke="#1f5fc4" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M-11-24C-22-18-20-1-10 0H9C19-1 21-18 10-24Z" fill="#fdfeff" stroke="#86a3cc" stroke-width="1.1"/><path d="M-16.500-13C-13-7-9-7-5.500-13C-2-7 2-7 5.500-13C9-7 13-7 16.500-13L16-8C12-2.500 8.500-3 5.500-7C2-3-2-3-5.500-7C-8.500-3-12-2.500-16-8Z" fill="#1f5fc4"/><path d="M-10-24.500C-6-29.500 6-29.500 10-24.500Z" fill="#1f5fc4"/><circle cy="-29.500" r="2.300" fill="#ffd95e"/><path d="M-13-19C-15-15-15-11-14-8" stroke="#dfe9f7" stroke-width="2" fill="none" stroke-linecap="round"/>`,
    soyabon: () => `<ellipse cx="-20" cy="1.500" rx="31" ry="4.500" fill="#8fbde8" opacity=".75"/><ellipse cx="-25" cy=".5" rx="14" ry="1.600" fill="#fff" opacity=".6"/>`
  };
  const YERI = {
    qor: u => `<path d="M1 113C12 104.500 26 100 46 102.500S92 99 122 102.500S180 98.500 208 102S246 104 259 113Z" fill="${u("y")}"/><path d="M8 108.500C18 102.500 30 101 46 102.500S92 99 122 102.500S180 98.500 208 102S242 103.500 252 108.500" stroke="#c3d6ef" stroke-width="1.100" fill="none" stroke-linecap="round"/>`,
    ot: (r, r2) => `<path d="M2 113C14 105 28 101 48 102.500S92 100 122 102.500S180 99.500 208 102S246 105 258 113Z" fill="${r}"/><path d="${Array.from({ length: 22 }, (_, i) => { const x = 16 + i * 10.7, y = 104 - Math.min(2.500, Math.min(i, 21 - i)) + (i < 2 || i > 19 ? 3 : 0); return `M${f(x)} ${f(y)}q${i % 2 ? 1 : -1}-4 ${i % 3 - 1.500}-${5 + i % 3 * 1.500}M${f(x + 3)} ${f(y)}q1-3 2.500-${4 + i % 2}`; }).join("")}" stroke="${r2}" stroke-width="1.500" fill="none" stroke-linecap="round"/>`
  };
  const YOG = { qor: `<circle r="1.900" fill="#fff" stroke="#a9c5e8" stroke-width=".6"/>`, yomgir: `<path d="M1.200-5L-1.200 4" stroke="#5b9bdc" stroke-width="1.500" stroke-linecap="round"/>`, "": "" };
  const UCHGAN = { kurak: `<circle r="2.400" fill="#fff" stroke="#a9c5e8" stroke-width=".7"/>`, leyka: `<path d="M0-3C2 0 2.200 2.200 0 2.200S-2 0 0-3Z" fill="#4c9fe0"/>`, soyabon: `<circle r="1.700" fill="#6aa9e2"/>` };

  function rasm(h, id) {
    const T = TURLAR[h.tur], u = n => `url(#${id}${n})`, ish = h.ish, qish = h.yogin === "qor" || h.fasl === "qish", kurtka = h.kiyim === "sovuq", r = T.rang;
    const grad = (n, a, b, c) => `<linearGradient id="${id}${n}" x1=".1" y1="0" x2=".9" y2="1"><stop offset="0" stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></linearGradient>`;
    const barg = i => `<path d="${BARG}" fill="${BARG_RANG[i % 5]}"/>`;
    const son = (n, ichi, cls) => `<g data-p="${cls}">${Array.from({ length: n }, (_, i) => `<g opacity="0">${ichi(i)}</g>`).join("")}</g>`;
    const kiygan = `${kurtka ? KURTKA(u) : ""}`, qol = s => `<g data-p="${s < 0 ? "chap" : "ong"}">${T.qol(u, s)}${kurtka ? YENG(u, s) : ""}</g>`;
    return `<svg class="pv" viewBox="0 0 ${EN} ${BOY}" aria-hidden="true"><defs>${grad("t", ...r.tana)}${grad("d", "#2b3540", "#1c242d", "#0d1319")}${grad("k", ...T.kurtka)}
<radialGradient id="${id}o" cx=".42" cy=".3" r=".8"><stop offset="0" stop-color="${r.qorin[0]}"/><stop offset=".62" stop-color="${r.qorin[1]}"/><stop offset="1" stop-color="${r.qorin[2]}"/></radialGradient>
<linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb24a"/><stop offset="1" stop-color="#ef7d16"/></linearGradient>
<radialGradient id="${id}q" cx=".36" cy=".3" r=".82"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#f4f9ff"/><stop offset=".8" stop-color="#d9e7f9"/><stop offset="1" stop-color="#b6cdea"/></radialGradient>
<linearGradient id="${id}y" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#dce9f9"/></linearGradient></defs>
${qish ? YERI.qor(u) : YERI.ot(...({ bahor: ["#8fcf6a", "#5fae48"], yoz: ["#e3cf8e", "#a9b04f"], kuz: ["#c9b562", "#a68a3c"] }[h.fasl] || ["#8fcf6a", "#5fae48"]))}
<g transform="translate(${BX} ${YER})"><g data-p="uyum">${YONIDA[ish](u)}</g></g>
${ish === "choy" ? `<g data-p="bug1" stroke="#9fb4cc" stroke-width="2" fill="none" stroke-linecap="round"><path d="M0 0c-3-4 3-6 0-10"/></g>` : ""}
<ellipse data-p="soya" rx="24" ry="3.600" fill="#4f6a90" opacity=".3"/>
<g data-p="tan">${T.orqa ? T.orqa(u) : ""}<g data-p="oy1">${T.oyoq(u, -1)}</g><g data-p="oy2">${T.oyoq(u, 1)}</g>${qol(-1)}${T.tana(u)}${kiygan}
<g data-p="bosh">${T.bosh(u)}<g data-p="koz">${T.koz || '<circle cx="-7.200" r="3.500" fill="#17212e"/><circle cx="8.600" r="3.500" fill="#17212e"/><circle cx="-6" cy="-1.300" r="1.250" fill="#fff"/><circle cx="9.800" cy="-1.300" r="1.250" fill="#fff"/>'}</g>${T.yuz(u)}${h.kiyim === "issiq" && !h.yogin ? KOZOYNAK : ""}<g${T.doppi ? ` transform="${T.doppi}"` : ""}>${DOPPI(u)}</g></g>
${h.kiyim === "issiq" || (h.fasl === "yoz" && h.kiyim === "iliq") ? "" : `<g data-p="sharf">${SHARF_UCHI}</g>${SHARF}`}
<g data-p="buyum">${BUYUM[ish]}${ish === "choy" ? `<g data-p="bug2" stroke="#9fb4cc" stroke-width="1.700" fill="none" stroke-linecap="round"><path d="M-3 0c-2.500-3 2.500-5 0-8M3 0c-2.500-3 2.500-5 0-8"/></g>` : ""}</g>${qol(1)}</g>
${son(9, i => ish === "supurgi" ? barg(i) : UCHGAN[ish] || "", "uchgan")}${son(h.yogin ? 12 : h.tur === "tipratikan" ? 4 : 0, i => h.yogin ? YOG[h.yogin] : barg(i), "yog")}
<g data-p="belgi" fill="none" stroke="#f5a70a" stroke-width="2" stroke-linecap="round"><path d="M-31-78l-6-5M-34-68h-8M31-78l6-5M34-68h8"/></g></svg>`;
  }

  // joyla(nom, transform, shaffoflik): bitta qismni suradi; toplam(nom, [[x, y, shaffoflik, burilish]]): mayda bo'laklar
  function qoyPoza(p, joyla, toplam, raqam) {
    joyla("soya", `translate(${f(p.x)} ${YER + 1}) scale(${f(1 - (YER - p.y) * .018)} 1)`);
    joyla("tan", `translate(${f(p.x)} ${f(p.y)}) rotate(${f(p.ogish * p.yon)}) scale(${f(p.k * p.yon * (1 + p.ezil))} ${f(p.k * (1 - p.ezil))})`);
    joyla("oy1", `translate(0 ${f(-p.oy1)})`); joyla("oy2", `translate(0 ${f(-p.oy2)})`);
    joyla("chap", `translate(-22 -38) rotate(${f(p.chap)})`); joyla("ong", `translate(22 -38) rotate(${f(p.ong)})`);
    joyla("bosh", `rotate(${f(p.bosh)} 0 -42)`); joyla("koz", `translate(0 -55.5) scale(1 ${p.koz})`); joyla("sharf", `translate(-11 -35) rotate(${f(10 + p.sharf)})`);
    joyla("buyum", `translate(${f(p.buyum[0])} ${f(p.buyum[1])}) rotate(${f(p.buyum[2])})`);
    joyla("uyum", `scale(${f(.6 + .4 * p.uyum)} ${f(p.uyum)})`); joyla("belgi", `translate(${f(p.x)} ${f(p.y)}) scale(${p.k})`, p.belgi);
    if (p.bug) { const v = p.t * .7 % 1, w = (p.t * .7 + .5) % 1; joyla("bug1", `translate(${BX + 27} ${f(YER - 23 - v * 9)})`, Math.sin(v * Math.PI) * .8); joyla("bug2", `translate(-1 ${f(-12 - w * 6)})`, Math.sin(w * Math.PI) * .85 * p.bug); }
    toplam("uchgan", p.uchgan); toplam("yog", p.yog); raqam(p.n);
  }

  // ---------------------------------------------------------------- Sahifaga qo'yish
  let tartib = 0;
  function qoy(joy, boshi, rejim) {
    const jim = typeof matchMedia !== "undefined" && matchMedia("(prefers-reduced-motion: reduce)").matches, nv = navigator;
    const qadam = 1000 / ((nv.hardwareConcurrency || 4) <= 2 || (nv.deviceMemory || 4) <= 2 ? 14 : 30), DAM = DAVR * 5 + 4;   // ikki daqiqadan keyin dam oladi, bosilsa davom etadi
    const tugma = document.createElement("button"); tugma.type = "button"; tugma.className = "pv-tugma"; tugma.title = "Meni bosing";
    let h = null, svg = null, Q = {}, narsa = [], t = jim ? 4 : 0, amal = null, at = 0, navbat = 0, oldin = 0, kadr = 0, kor = true, tirik = true, tx = -1, oxN = -1;
    const joyla = (n, tr, k) => { const e = Q[n]; if (!e) return; e.setAttribute("transform", tr); if (k !== undefined) e.setAttribute("opacity", f(k)); };
    const toplam = (n, l) => { const e = Q[n]; if (e) for (let i = 0; i < e.children.length; i++) { const c = e.children[i], z = l[i]; c.setAttribute("opacity", z ? f(z[2]) : "0"); if (z) c.setAttribute("transform", `translate(${f(z[0])} ${f(z[1])}) rotate(${f(z[3])})`); } };
    const raqam = n => { if (n !== oxN) { oxN = n; narsa.forEach(e => e.setAttribute("opacity", e.dataset.n === String(n) ? "1" : "0")); } };
    const chiz = () => { const p = poza(h, t, amal, at); qoyPoza(p, joyla, toplam, raqam); const x = p.x / EN; if (Math.abs(x - tx) > .004) { tx = x; tugma.style.left = f(x * 100) + "%"; } };
    const yangila = m => {
      const s = holat(m, rejim);
      if (!TURLAR[s.tur]) throw new Error("jonzot-" + s.tur + ".js yuklanmagan");
      if (h && ["tur", "kiyim", "yogin", "ish"].every(k => h[k] === s[k])) return;
      h = s; if (svg) svg.remove(); joy.insertAdjacentHTML("afterbegin", rasm(h, "jz" + ++tartib)); svg = joy.firstElementChild;
      Q = {}; svg.querySelectorAll("[data-p]").forEach(e => { Q[e.dataset.p] = e; }); narsa = [...svg.querySelectorAll("[data-n]")]; oxN = -1;
      tugma.setAttribute("aria-label", TURLAR[h.tur].nom + ": bosilsa salom beradi yoki raqsga tushadi"); chiz(); bosh();
    };
    const yurit = v => {
      kadr = 0; if (!tirik || !kor) return;
      if (v - oldin >= qadam - 2) { const d = Math.min((v - oldin) / 1000, .1); oldin = v; if (amal) { at += d; if (at > MUDDAT[amal]) { amal = null; at = 0; } } else t += d; chiz(); }
      if (amal || t < DAM) kadr = requestAnimationFrame(davom);      // bosh() emas: u soatni qaytadan boshlaydi
    };
    const bosh = () => { if (!kadr && tirik && kor && !jim && (amal || t < DAM)) { oldin = performance.now(); kadr = requestAnimationFrame(davom); } };
    const davom = v => yurit(v);
    const bosildi = () => {
      amal = navbat++ % 2 ? "raqs" : "salom"; at = 0;
      if (jim) { at = .6; amal = "salom"; chiz(); setTimeout(() => { amal = null; if (tirik) chiz(); }, 1500); return; }
      if (t >= DAM) t = 4; bosh();
    };
    tugma.addEventListener("click", bosildi); joy.append(tugma);
    const kuzat = typeof IntersectionObserver === "undefined" ? null : new IntersectionObserver(e => { kor = e[e.length - 1].isIntersecting; bosh(); });
    yangila(boshi); if (kuzat) kuzat.observe(joy);
    const tozala = () => { tirik = false; cancelAnimationFrame(kadr); if (kuzat) kuzat.disconnect(); joy.replaceChildren(); };
    tozala.yangila = yangila;                                      // ob-havo o'zgarsa: tozala.yangila(muhit)
    return tozala;
  }

  const G = typeof window === "undefined" ? globalThis : window;
  G.Jonzot = { qoy, muhit, holat, fasl, FASL_TURI, qosh: (nom, t) => { TURLAR[nom] = t; }, bor: nom => !!TURLAR[nom], EN, BOY, _: { poza, rasm, qoyPoza, DAVR } };
})();
