/* Pingvincha: Kadrlar sayti bilan bir xil rasm va kod (manba: bezak/pingvin/pingvin.ts). Bu faylni qo'lda tahrirlamang.
   Pingvin.qoy(joy, "yasash" | "ish") chizadi, harakatlantiradi va tozalash funksiyasini qaytaradi. CSS: .pv, .pv-tugma */
(function () {
"use strict";
// Pingvincha: do'ppi va atlas sharfli, qor bola yasaydi (rejim 'yasash') yoki kaska kiyib qor kuraydi (rejim 'ish').
// Hech qanday kutubxonaga bog'liq emas: pingvinQoy(joy, rejim) chizadi, harakatlantiradi va tozalash funksiyasini qaytaradi.
// Ko'rinmasa yoki sahifa orqada bo'lsa to'xtaydi; "harakatni kamaytirish" yoqilgan bo'lsa bitta tinch kadr turadi.

                                                                       // joyi, radiusi, burilishi, ko'rinishi

const EN = 260, BOY = 113, YER = 104;
const AYLANMA = 36, ISH = 3.2; // bir marta yasash va bir kurak qor, soniya
const kes = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const silliq = (t) => { t = kes(t); return t * t * (3 - 2 * t); };
const oraliq = (t, a, b) => kes((t - a) / (b - a));
const tola = (a, b, t) => a + (b - a) * t;

const BX = 208, R = [19, 13.5, 10]; // qor bolaning joyi va uch shari
const CHOQQI = [YER - R[0] + 2, YER - R[0] * 2 - R[1] + 7, YER - R[0] * 2 - R[1] * 2 - R[2] + 12];
const tinch = ()=> ({ x: 60, y: YER, yon: 1, ogish: 0, ezil: 0, chap: 14, ong: -14, oy1: 0, oy2: 0, bosh: 0, koz: 1, sharf: 0, sharlar: R.map(() => ({ x: 0, y: 0, r: 1, b: 0, k: 0 })), bezak: 0, belkurak: [0, 0, 0, 0], uyum: 0, zarra: [], belgi: 0 });
const yur = (p, t, kuch = 1) => { const s = Math.sin(t * 9); p.ogish += s * 5 * kuch; p.oy1 = Math.max(0, s) * 5 * kuch; p.oy2 = Math.max(0, -s) * 5 * kuch; p.y -= Math.abs(Math.cos(t * 9)) * 1.2 * kuch; };
const pirpira = (t) => (t % 3.7 > 3.55 ? 0.1 : 1);

// Qor bola yasash: uch sharni dumalatib keladi, ustma-ust qo'yadi, bezaydi va quvonadi
const BOSQICH = [
{ dan: 0, dum: 4.6, x0: 60, tik: false }, { dan: 6.4, dum: 4, x0: 63, tik: true }, { dan: 13.4, dum: 3.4, x0: 66, tik: true },
];
function yasash(t0){
  const t = t0 % AYLANMA, p = tinch();
  p.koz = pirpira(t); p.sharf = Math.sin(t * 2.2) * 6;
  const oxir = [BX, BX - R[0] - R[1] + 1, BX - R[0] - R[2] + 1]; // dumalash tugaydigan joylar
  let joy = 0;
  BOSQICH.forEach((b, i) => {
    const u = t - b.dan, q = p.sharlar[i];
    if (u < 0) return;
    joy = i;
    const d = silliq(u / b.dum), x = tola(b.x0, oxir[i], d), r = tola(3.5, R[i], Math.sqrt(kes(u / b.dum)));
    q.k = kes(u * 3); q.r = r; q.x = x; q.y = YER - r + 1; q.b = (x - b.x0) * 4.2;
    if (b.tik && u > b.dum) { // ko'tarib ustiga qo'yish
      const k = silliq((u - b.dum - 0.25) / 0.9);
      q.x = tola(oxir[i], BX, k); q.y = tola(YER - r + 1, CHOQQI[i], k) - Math.sin(k * Math.PI) * 13; q.b += k * 40;
    } else if (!b.tik) q.y = Math.min(q.y, CHOQQI[0]);
  });
  const b = BOSQICH[joy], u = t - b.dan, q = p.sharlar[joy], ish = b.dum + (b.tik ? 1.35 : 0.2);
  const keyingi = BOSQICH[joy + 1], orqa = (r, x) => x - r - 19;
  const tur = orqa(R[joy], oxir[joy]);
  if (u < b.dum) { p.x = orqa(q.r, q.x); p.ogish = 9; p.chap = 40; p.ong = -58; yur(p, t); if (u < 0.35) p.ogish += 6; }
  else if (u < ish) { const k = silliq((u - b.dum - 0.25) / 0.9); p.x = tur; p.y -= Math.sin(k * Math.PI) * 9; p.chap = tola(40, 150, k); p.ong = tola(-58, -150, k); p.ezil = u - b.dum < 0.25 ? 0.12 : 0; }
  else if (keyingi) { // ortga qaytib, yangi shar boshlaydi
    const k = silliq((u - ish) / (keyingi.dan - b.dan - ish)); p.x = tola(tur, orqa(3.5, keyingi.x0), k); p.yon = k < 0.97 ? -1 : 1; yur(p, t, k > 0 && k < 1 ? 1 : 0);
  } else {
    const s = t - b.dan - ish; p.x = tola(tur, 150, silliq(s / 0.5));
    p.bezak = oraliq(s, 0.5, 2.6);
    if (s < 0.5) yur(p, t);
    else if (s < 2.7) { p.ong = -118 + Math.sin(s * 9) * 14; p.bosh = -5; }
    else if (s < 6) { const h = Math.abs(Math.sin((s - 2.7) * 4.75)); p.y -= h * 11; p.chap = 128 + h * 26; p.ong = -128 - h * 26; p.ezil = h < 0.18 ? 0.1 : 0; p.belgi = kes((s - 2.9) * 2) * kes((6 - s) * 2); }
    else { p.bosh = Math.sin(s * 0.9) * 5; p.ogish = Math.sin(s * 0.9) * 2; p.ong = -16 - Math.max(0, Math.sin(s * 0.9)) * 24; }
    const er = oraliq(t, AYLANMA - 2.6, AYLANMA - 0.6); // qor bola erib, joyi bo'shaydi
    if (er > 0) {
      p.sharlar.forEach((h, i) => { h.y = tola(h.y, YER - h.r * 0.45, silliq(er * 1.2)); h.k = 1 - oraliq(er, 0.35 + (2 - i) * 0.1, 0.8 + (2 - i) * 0.1); h.r *= 1 - er * 0.25; });
      p.bezak *= 1 - oraliq(er, 0, 0.35); p.uyum = Math.sin(er * Math.PI) * 0.8;
      if (t > AYLANMA - 1.6) { const k = silliq((t - AYLANMA + 1.6) / 1.5); p.x = tola(150, orqa(3.5, BOSQICH[0].x0), k); p.yon = k < 0.97 ? -1 : 1; p.bosh = 0; yur(p, t); }
    }
  }
  return p;
}

// Ish rejimi: qor uyumini kuraydi, otilgan qor chapga sochiladi
// Kurakni ushlagan qanot burchagi: qo'l dastaning o'rtasidan sal pastda
const ushla = (p, x, y, a, qor = 0) => {
  const s = Math.sin((a * Math.PI) / 180), c = Math.cos((a * Math.PI) / 180);
  p.belkurak = [x, y, a, qor]; p.ong = (-Math.atan2(x + s * 7 - 22, y + c * 7 + 38) * 180) / Math.PI;
};
function ishla(t0){
  const n = Math.floor(t0 / ISH), t = (t0 % ISH) / ISH, p = tinch();
  p.x = 126; p.koz = pirpira(t0); p.sharf = Math.sin(t0 * 2.2) * 6; p.uyum = 1; p.chap = 30;
  if (n % 5 === 4) { ushla(p, 38, -39, 0); p.chap = 132 + Math.sin(t0 * 13) * 12; p.bosh = Math.sin(t0 * 4) * 3; return p; } // to'rt kurakdan keyin nafas rostlaydi
  const sanch = silliq(oraliq(t, 0.04, 0.26)), kotar = silliq(oraliq(t, 0.36, 0.56)), qayt = silliq(oraliq(t, 0.7, 0.96));
  p.ogish = 12 * sanch - 20 * kotar + 8 * qayt; p.x += 7 * sanch - 7 * qayt; p.chap = 30 + 40 * kotar * (1 - qayt);
  const u = oraliq(t, 0.5, 0.92);
  ushla(p, 19 + 5 * sanch - 5 * qayt, -25 + 2 * sanch - 9 * kotar + 7 * qayt, 54 + 8 * sanch + 66 * kotar - 74 * qayt, sanch > 0.9 && u === 0 ? 1 : 0);
  p.ezil = sanch * (1 - kotar) * 0.06; p.uyum = 1 - 0.14 * kotar * (1 - qayt);
  if (u > 0 && u < 1) for (let i = 0; i < 9; i++) { const v = u * (0.9 + (i % 4) * 0.05); p.zarra.push({ x: 176 + (i % 3) * 3 - v * (112 + ((i * 37) % 48)), y: 54 + (i % 2) * 4 - 208 * v + 228 * v * v, k: 1 - oraliq(u, 0.75, 1) }); }
  return p;
}

function poza(rejim, t, amal= null, at = 0){
  const p = rejim === 'ish' ? ishla(t) : yasash(t);
  if (!amal) return p;
  p.ogish = 0; p.ezil = 0; p.oy1 = p.oy2 = 0; p.bosh = 0; p.y = YER; p.yon = 1; p.koz = pirpira(at + 1);
  if (amal === 'salom') {
    p.ong = -132 + Math.sin(at * 11) * 22; p.chap = 16; p.bosh = Math.sin(at * 5) * 5; p.ogish = -3; p.y -= at < 0.4 ? Math.sin((at / 0.4) * Math.PI) * 8 : 0;
  } else { // raqs: yonga sakrash, qanot qoqish, aylanish
    const s = Math.sin(at * 7), h = Math.abs(s); p.y -= h * 8; p.x += Math.sin(at * 3.5) * 9; p.ogish = Math.sin(at * 7) * 11; p.ezil = h < 0.2 ? 0.11 : 0;
    p.chap = 80 + Math.sin(at * 14) * 45; p.ong = -80 + Math.sin(at * 14) * 45; p.bosh = Math.cos(at * 7) * 8; p.yon = at % 1.8 > 1.35 ? -1 : 1; p.belgi = kes(at * 3) * kes((MUDDAT.raqs - at) * 3);
  }
  if (rejim === 'ish') { p.zarra = []; p.yon = 1; if (amal === 'salom') p.chap = 132 - Math.sin(at * 11) * 22; ushla(p, 38, -39, 0); }
  return p;
}
const MUDDAT = { salom: 2.4, raqs: 5.4 };

// ---------- Rasm ----------
const NAQSH = (x, y, a) => `<path transform="translate(${x} ${y}) rotate(${a})" d="M0 3.4C-2.6 2.6-2.5-1.2 0-3.4C.4-1.6 2.6-1 2.2 1C2 2.600 1 3.300 0 3.400Z" fill="none" stroke="#fff" stroke-width=".95"/>`;
function rasm(id, rejim) {
  const u = (n) => `url(#${id}${n})`;
  const dog = [[-0.3, -0.5], [0.35, -0.35], [0.55, 0.2], [-0.1, 0.5], [-0.55, 0.1], [0.1, 0.02], [0.2, 0.7], [-0.4, 0.62]].map(([x, y], i) => `<circle cx="${x}" cy="${y}" r="${0.05 + (i % 3) * 0.025}"/>`).join('');
  const bosh = rejim === 'ish'
    ? `<path d="M-19.500-59C-19-75-9-81 0-81C9-81 19-75 19.500-59Z" fill="${u('k')}"/><path d="M-3.500-80.500C-4-74-4-66-3.700-59.500H3.700C4-66 4-74 3.500-80.500Z" fill="#ffd95e"/><path d="M-24-58.500C-14-62.500 14-62.500 24-58.500C24-55.500-24-55.500-24-58.500Z" fill="#e39a06"/><path d="M-14-73C-11-77-8-78.500-6-79" stroke="#fff" stroke-width="1.800" stroke-linecap="round" fill="none" opacity=".75"/>`
    : `<path d="M-17.500-62L-15.500-74C-9-79.500 9-79.500 15.500-74L17.500-62C9-66 -9-66 -17.500-62Z" fill="${u('d')}"/><path d="M-15.500-74C-7-71 7-71 15.500-74M0-78V-72" stroke="#fff" stroke-width=".7" opacity=".5" fill="none"/>${NAQSH(-9.5, -69, 14)}${NAQSH(0, -68.6, 0)}${NAQSH(9.5, -69, -14)}<path d="M-17.800-61.500C-9-65.500 9-65.500 17.800-61.500" stroke="#fff" stroke-width="1.700" fill="none" stroke-dasharray="1.700 1.500"/>`;
  const qanot = (s) => `<path d="M0-3C${s * 7}-1 ${s * 10} 9 ${s * 7.5} 21C${s * 6.5} 25 ${s * 2.5} 24.500 ${s * 0.5} 20C${-s * 2} 13 ${-s * 3} 3 0-3Z" fill="${u('t')}"/><path d="M${s * 2} 1C${s * 6} 5 ${s * 7} 12 ${s * 6} 19" stroke="#7ea6d8" stroke-width="1" fill="none" opacity=".55" stroke-linecap="round"/>`;
  const atlas = (x, y, en, a) => `<g transform="translate(${x} ${y}) rotate(${a})"><rect x="${-en / 2}" y="0" width="${en}" height="19" rx="2.600" fill="#c8213f"/><path d="M${-en / 2} 6l${en / 4}-3 ${en / 4} 3 ${en / 4}-3 ${en / 4} 3v3.400l${-en / 4}-3 ${-en / 4} 3 ${-en / 4}-3 ${-en / 4} 3Z" fill="#f7c531"/><path d="M${-en / 2} 12l${en / 4}-3 ${en / 4} 3 ${en / 4}-3 ${en / 4} 3v2.600l${-en / 4}-3 ${-en / 4} 3 ${-en / 4}-3 ${-en / 4} 3Z" fill="#17859b"/><path d="M${-en / 2 + 1.2} 19v3M${-en / 6} 19v3M${en / 6} 19v3M${en / 2 - 1.2} 19v3" stroke="#c8213f" stroke-width="1.300" stroke-linecap="round"/></g>`;
  return `<svg class="pv" viewBox="0 0 ${EN} ${BOY}" aria-hidden="true"><defs>
<linearGradient id="${id}t" x1=".1" y1="0" x2=".9" y2="1"><stop offset="0" stop-color="#4b74ac"/><stop offset=".5" stop-color="#2c4a7c"/><stop offset="1" stop-color="#1b2f55"/></linearGradient>
<radialGradient id="${id}o" cx=".42" cy=".3" r=".8"><stop offset="0" stop-color="#fff"/><stop offset=".62" stop-color="#f2f6fc"/><stop offset="1" stop-color="#c9d8ec"/></radialGradient>
<linearGradient id="${id}d" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2b3540"/><stop offset="1" stop-color="#0d1319"/></linearGradient>
<linearGradient id="${id}k" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffd34d"/><stop offset="1" stop-color="#ee9f0a"/></linearGradient>
<linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb24a"/><stop offset="1" stop-color="#ef7d16"/></linearGradient>
<radialGradient id="${id}q" cx=".36" cy=".3" r=".82"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#f4f9ff"/><stop offset=".8" stop-color="#d9e7f9"/><stop offset="1" stop-color="#b6cdea"/></radialGradient>
<linearGradient id="${id}y" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#dce9f9"/></linearGradient></defs>
<path d="M1 113C12 104.500 26 100 46 102.500S92 99 122 102.500S180 98.500 208 102S246 104 259 113Z" fill="${u('y')}"/><path d="M8 108.500C18 102.500 30 101 46 102.500S92 99 122 102.500S180 98.500 208 102S242 103.500 252 108.500" stroke="#c3d6ef" stroke-width="1.100" fill="none" stroke-linecap="round"/>
<g data-p="uyum"><path d="M-31 2C-27-9-19-10-13-19C-7-28 5-27 10-18C16-13 26-10 31 2Z" fill="${u('q')}" stroke="#b7cdea" stroke-width=".9"/><path d="M-12-14C-8-20 0-23 5-18" stroke="#fff" stroke-width="2.500" stroke-linecap="round" fill="none"/></g>
<g data-p="shox" stroke="#5a4334" stroke-width="2.600" fill="none" stroke-linecap="round"><path d="M${BX + 11} 60L${BX + 29} 47M${BX + 23} 51l6.500 1M${BX - 11} 61L${BX - 27} 53M${BX - 21} 56l-2-6.500"/></g>
${[0, 1, 2].map((i) => `<g data-p="s${i}"><circle r="1" fill="${u('q')}" stroke="#b7cdea" stroke-width=".05"/><g data-p="a${i}" fill="#a3c1e6" opacity=".8">${dog}</g><path d="M-.66-.36A.76.76 0 0 1-.1-.75" stroke="#fff" stroke-width=".13" fill="none" stroke-linecap="round"/></g>`).join('')}
<g data-p="yuz"><g fill="#2b3a4e"><circle cx="-3.400" cy="-2.500" r="1.450"/><circle cx="4" cy="-2.500" r="1.450"/><circle cx="0" cy="17" r="1.300"/><circle cx="0" cy="23" r="1.300"/></g><path d="M0-.8L10 1.300L0 2.600Z" fill="${u('s')}" transform="scale(-1 1)"/><path d="M-3.500 4.600Q.5 7 4.200 4.300" stroke="#2b3a4e" stroke-width="1.100" fill="none" stroke-linecap="round"/><path d="M-8.500-7.500L-6.500-19H7L9-7.500Q0-10.500-8.500-7.500Z" fill="#0f7a5f"/><path d="M-10.500-7Q0-11 11-7" stroke="#f4fbff" stroke-width="3" fill="none" stroke-linecap="round"/><circle cx="0" cy="-20.500" r="3" fill="#f4fbff"/></g>
<ellipse data-p="soya" rx="24" ry="3.600" fill="#6f8db8" opacity=".32"/>
<g data-p="tan">
<g data-p="oy1"><path d="M-17 0C-18-5-11-7.500-7-6C-3-4.500-3 0-5 .8H-15Z" fill="${u('s')}"/><path d="M-13.500 0v-2.500M-9.500 .3v-3" stroke="#c65f07" stroke-width="1" stroke-linecap="round"/></g><g data-p="oy2"><path d="M5 .8C3 0 3-4.500 7-6C11-7.500 18-5 17 0L15 .8Z" fill="${u('s')}"/><path d="M9.500 .3v-3M13.500 0v-2.500" stroke="#c65f07" stroke-width="1" stroke-linecap="round"/></g>
<g data-p="chap">${qanot(-1)}</g>
<path d="M0-58C18-58 25.500-42 26-25C26.500-8 16-2.500 0-2.500C-16-2.500-26.500-8-26-25C-25.500-42-18-58 0-58Z" fill="${u('t')}"/>
<path d="M0-41C12-41 19.500-31 19.500-21C19.500-9 11-4.200 0-4.200C-11-4.200-19.500-9-19.500-21C-19.500-31-12-41 0-41Z" fill="${u('o')}"/>
<g data-p="bosh"><path d="M0-78C14-78 23-68.500 23-56C23-43.500 13-37.500 0-37.500C-13-37.500-23-43.500-23-56C-23-68.500-14-78 0-78Z" fill="${u('t')}"/>
<path d="M0-62.500C3-67 17.500-67.500 18-54.500C18.300-44 9-39.800 0-39.800C-9-39.800-18.300-44-18-54.500C-17.500-67.500-3-67 0-62.500Z" fill="${u('o')}"/>
<ellipse cx="-12.500" cy="-48.500" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/><ellipse cx="13.500" cy="-48.500" rx="3.700" ry="2.500" fill="#ff8f8f" opacity=".55"/>
<g data-p="koz"><circle cx="-7.200" cy="0" r="3.500" fill="#17212e"/><circle cx="8.600" cy="0" r="3.500" fill="#17212e"/><circle cx="-6" cy="-1.300" r="1.250" fill="#fff"/><circle cx="9.800" cy="-1.300" r="1.250" fill="#fff"/></g>
<path d="M-4.500-50C-2-52.500 4-52.500 6.500-50C5-46.500 2.500-45 1-45C-.5-45-3-46.500-4.500-50Z" fill="${u('s')}"/><path d="M-4-49.700C-1-48.600 3-48.600 6-49.700" stroke="#b9530a" stroke-width=".8" fill="none"/><g${rejim === 'ish' ? ' transform="translate(0 -4.500)"' : ''}>${bosh}</g></g>
<g data-p="sharf">${atlas(0, 0, 10, 0)}</g><path d="M-21-43.500C-12-36.500 12-36.500 21-43.500C23-41 23-37.500 21-35.500C11-29.500-11-29.500-21-35.500C-23-37.500-23-41-21-43.500Z" fill="#c8213f"/><path d="M-17.500-40.500l4 5.600 4.500-3.700 4.500 5 4.500-5 4.500 5 4.500-5 4.500 3.700 4-5.600" stroke="#f7c531" stroke-width="1.700" fill="none" stroke-linejoin="round"/><path d="M-19-37.200C-10-31-5-31 0-31S10-31 19-37.200" stroke="#17859b" stroke-width="1.300" fill="none"/>
<g data-p="kurak">${rejim === 'ish' ? `<path d="M0-26V30" stroke="#a06a35" stroke-width="3.200" stroke-linecap="round"/><path d="M-5-27H5" stroke="#7c4f24" stroke-width="3.600" stroke-linecap="round"/><path d="M-8.500 27H8.500L7 43Q0 48-7 43Z" fill="#8fa6bd" stroke="#5e7690" stroke-width="1"/><path d="M-5.500 30V41" stroke="#d6e2ee" stroke-width="1.500" stroke-linecap="round"/><path data-p="lup" d="M-9.500 44C-13 36-7 27 0 28C7 25 13 36 9 44C4 49-5 49-9.500 44Z" fill="#fff" stroke="#b7cdea" stroke-width="1"/>` : ''}</g>
<g data-p="ong">${qanot(1)}</g>
</g>
<g data-p="zarra" fill="#fff" stroke="#a9c5e8" stroke-width=".7">${'<circle r="2.4"/>'.repeat(9)}</g>
<g data-p="belgi" fill="none" stroke="#f5a70a" stroke-width="2" stroke-linecap="round"><path d="M-31-78l-6-5M-34-68h-8M31-78l6-5M34-68h8"/></g></svg>`;
}

function qoyPoza(svg, p) {
  const o = (n) => svg.querySelector            (`[data-p="${n}"]`) ;
  const joy = (n, tr, k) => { const e = o(n); e.setAttribute('transform', tr); if (k !== undefined) e.setAttribute('opacity', k.toFixed(2)); };
  const f = (v) => v.toFixed(2);
  joy('soya', `translate(${f(p.x)} ${YER + 1}) scale(${f(1 - (YER - p.y) * 0.018)} 1)`);
  joy('tan', `translate(${f(p.x)} ${f(p.y)}) rotate(${f(p.ogish * p.yon)}) scale(${f(p.yon * (1 + p.ezil))} ${f(1 - p.ezil)})`);
  joy('oy1', `translate(0 ${f(-p.oy1)})`); joy('oy2', `translate(0 ${f(-p.oy2)})`);
  joy('chap', `translate(-22 -38) rotate(${f(p.chap)})`); joy('ong', `translate(22 -38) rotate(${f(p.ong)})`);
  joy('bosh', `rotate(${f(p.bosh)} 0 -42)`); joy('koz', `translate(0 -55.5) scale(1 ${p.koz})`);
  joy('sharf', `translate(-11 -35) rotate(${f(10 + p.sharf)})`);
  const [kx, ky, ka, kq] = p.belkurak;
  joy('kurak', `translate(${f(kx)} ${f(ky)}) rotate(${f(-ka)}) scale(.86)`); svg.querySelector('[data-p="lup"]')?.setAttribute('opacity', String(kq));
  p.sharlar.forEach((s, i) => { joy('s' + i, `translate(${f(s.x)} ${f(s.y)}) scale(${f(s.r)})`, s.k); joy('a' + i, `rotate(${f(s.b)})`); });
  const b = p.sharlar[2];
  joy('yuz', `translate(${f(b.x)} ${f(b.y)}) scale(${f(tola(0.6, 1, silliq(p.bezak * 1.6)))})`, kes(p.bezak * 2)); joy('shox', '', kes(p.bezak * 2 - 0.6));
  joy('uyum', `translate(${p.belkurak[0] ? 190 : BX} ${YER}) scale(1 ${f(Math.max(0.01, p.uyum))})`, p.uyum > 0.02 ? 1 : 0);
  [...o('zarra').children].forEach((e, i) => { const z = p.zarra[i]; e.setAttribute('opacity', z ? f(z.k) : '0'); if (z) { e.setAttribute('cx', f(z.x)); e.setAttribute('cy', f(z.y)); } });
  joy('belgi', `translate(${f(p.x)} ${f(p.y)})`, p.belgi);
}

let tartib = 0;
function pingvinQoy(joy, rejim= 'yasash'){
  joy.innerHTML = rasm('pv' + ++tartib, rejim);
  const svg = joy.firstElementChild;
  const tugma = document.createElement('button');
  tugma.type = 'button'; tugma.className = 'pv-tugma'; tugma.title = 'Meni bosing'; tugma.setAttribute('aria-label', "Pingvincha: bosilsa salom beradi yoki raqsga tushadi");
  joy.append(tugma);
  const jim = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const n = navigator;
  const qadam = 1000 / ((n.hardwareConcurrency || 4) <= 2 || (n.deviceMemory ?? 4) <= 2 ? 14 : 30);
  let t = jim ? (rejim === 'ish' ? 0.2 : 26) : 0, amal= null, at = 0, navbat = 0, oldin = 0, kadr = 0, kor = true, tirik = true, tx = 0;
  const chiz = () => {
    const p = poza(rejim, t, amal, at);
    qoyPoza(svg, p);
    const x = p.x / EN; if (Math.abs(x - tx) > 0.004) { tx = x; tugma.style.left = (x * 100).toFixed(1) + '%'; }
  };
  const yurit = (h) => {
    kadr = 0;
    if (!tirik || !kor) return;
    if (h - oldin >= qadam - 2) {
      const d = Math.min((h - oldin) / 1000, 0.1); oldin = h;
      if (amal) { at += d; if (at > MUDDAT[amal]) { amal = null; at = 0; } } else t += d;
      chiz();
    }
    // Uch marta yasagach qor bolasi yonida dam oladi (protsessor bo'sh), bosilsa yana boshlaydi
    if (!amal && rejim === 'yasash' && t > AYLANMA * 2 + 26) return;
    bosh();
  };
  const bosh = () => { if (!kadr && tirik && kor && !jim) kadr = requestAnimationFrame(yurit); };
  const bosildi = () => {
    amal = navbat++ % 2 ? 'raqs' : 'salom'; at = 0;
    if (jim) { at = 0.6; amal = 'salom'; chiz(); setTimeout(() => { amal = null; if (tirik) chiz(); }, 1500); return; }
    if (t > AYLANMA * 2 + 26) t = 26;
    oldin = performance.now(); bosh();
  };
  tugma.addEventListener('click', bosildi);
  const kuzat = typeof IntersectionObserver === 'undefined' ? null : new IntersectionObserver((e) => { kor = e[e.length - 1].isIntersecting; oldin = performance.now(); bosh(); });
  kuzat?.observe(joy);
  chiz(); oldin = performance.now(); bosh();
  return () => { tirik = false; cancelAnimationFrame(kadr); kuzat?.disconnect(); joy.replaceChildren(); };
}

window.Pingvin = { qoy: pingvinQoy, EN, BOY };
})();
