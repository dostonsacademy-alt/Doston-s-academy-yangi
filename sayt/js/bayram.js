/* Bayram bezaklari: sana bo'yicha o'zi yoqiladi va o'chadi (Toshkent vaqti), bazaga ulanmaydi.
   Yangi bayram qo'shish: BAYRAMLAR ga bitta qator + img/bayram/<k>-fon|kichik|etak.webp + css/bayram.css dagi ranglari.
   Rasmlar faqat o'z oynasi kelganda yuklanadi. O'chirish: menyu pasti yoki Profil (shu qurilmada saqlanadi: da_bezak = "0").
   Sayt bu faylni kutmaydi (async): fayl, uslubi yoki rasmi yuklanmasa sahifa bezaksiz, odatdagidek ochiladi. */
(function () {
  const LS = {
    get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } },
    set(k, v) { try { v === null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch (e) { } }
  };
  const manba = (document.currentScript || {}).src || "js/bayram.js";
  const VER = (manba.match(/[?&]v=(\w+)/) || [])[1] || "1";
  const rasm = n => new URL(`../img/bayram/${n}.webp?v=${VER}`, manba).href;
  const el = (cls, html) => { const d = document.createElement("div"); d.className = cls; d.setAttribute("aria-hidden", "true"); d.innerHTML = html || ""; return d; };
  const sekin = window.matchMedia ? matchMedia("(prefers-reduced-motion: reduce)") : { matches: false };

  // ---------------------------------------------------------------- Bayramlar
  // ong: sahna rasmida jonzotga bo'sh joyning o'ng cheti (0..1; bo'lmasa jonzot keyingi karta ustida), jonzot: false — xotira kunlari jonzot chiqmaydi
  // kun: [oy, kun]. oyna: [[oy, kun], [oy, kun]] bo'lmasa — 7 kun oldindan bayram kunining oxirigacha
  const BAYRAMLAR = [
    { k: "yangiyil", kun: [1, 1], oyna: [[12, 21], [1, 10]], sanoq: "Yangi yilga", soat: true, tabrik: y => `Yangi ${y}\u2011yil muborak!`, tilak: "Yangi yil uyingizga baraka, ishingizga omad olib kelsin.", zarra: "qor", chaqnoq: true, qish: true, ong: .592 },
    { k: "vatan", kun: [1, 14], oyna: [[1, 11], [1, 18]], sanoq: "Vatan himoyachilari kuniga", tabrik: () => "Vatan himoyachilari kuni muborak!", tilak: "Yurtimiz tinch, osmonimiz musaffo bo'lsin.", zarra: "qor", chaqnoq: true, qish: true, ong: .59 },
    { k: "ayollar", kun: [3, 8], sanoq: "Xotin-qizlar bayramiga", tabrik: () => "8\u2011mart muborak!", tilak: "Aziz opa-singillar, sizga sog'liq, mehr va baxt tilaymiz.", zarra: "gulbarg", chaqnoq: true, ong: .525 },
    { k: "navroz", kun: [3, 21], sanoq: "Navro'z bayramiga", tabrik: () => "Navro'z muborak!", tilak: "Bahor bilan birga xonadoningizga fayz va quvonch kirsin.", zarra: "gulbarg", chaqnoq: true, ong: .63 },
    { k: "xotira", kun: [5, 9], sanoq: "", oldin: "9\u2011may, Xotira va qadrlash kuni", tabrik: () => "Xotira va qadrlash kuni", tilak: "Inson xotirasi muqaddas, qadri ulug'.", zarra: "", jonzot: false },
    { k: "mustaqil", kun: [9, 1], sanoq: "Mustaqillik bayramiga", tabrik: y => `Mustaqillikning ${y - 1991} yilligi muborak!`, tilak: "Yurtimiz obod, xalqimiz farovon bo'lsin.", zarra: "mushak", chaqnoq: true, ong: .6 },
    { k: "ustoz", kun: [10, 1], sanoq: "O'qituvchi va murabbiylar kuniga", tabrik: () => "Ustozlar bayrami muborak!", tilak: "Aziz ustozlar, mehnatingiz va sabringiz uchun rahmat.", zarra: "barg", chaqnoq: true, ong: .48 },
    { k: "konst", kun: [12, 8], sanoq: "Konstitutsiya kuniga", tabrik: () => "Konstitutsiya kuni muborak!", tilak: "Qonun ustuvor, inson qadri baland bo'lsin.", zarra: "uchqun", chaqnoq: true }
  ];
  const KUN = 864e5, TOSHKENT = 5 * 36e5;   // O'zbekistonda yozgi vaqt yo'q: doim UTC+5
  const hozir = () => Date.now() + (Bayram.siljish || 0);

  // Berilgan vaqtda qaysi bayram ko'rinadi: { b, holat: oldin|kuni|keyin, y, qoldi (ms) } yoki null
  function top(ms) {
    const t = (ms === undefined ? hozir() : ms) + TOSHKENT, bugun = Math.floor(t / KUN) * KUN, yil = new Date(t).getUTCFullYear();
    for (const y of [yil, yil + 1]) for (const b of BAYRAMLAR) {
      const [oy, kun] = b.kun, D = Date.UTC(y, oy - 1, kun);
      let A = D - 7 * KUN, Z = D;
      if (b.oyna) {
        const [a, z] = b.oyna;
        A = Date.UTC(a[0] > oy ? y - 1 : y, a[0] - 1, a[1]);
        Z = Date.UTC(z[0] < oy ? y + 1 : y, z[0] - 1, z[1]);
      }
      if (bugun >= A && bugun <= Z) return { b, y, holat: bugun < D ? "oldin" : bugun === D ? "kuni" : "keyin", qoldi: Math.max(D - t, 0) };
    }
    return null;
  }

  function sanoqMatn(h) {
    const { b, holat, qoldi, y } = h;
    if (holat !== "oldin") return b.tabrik(y);
    if (!b.sanoq) return b.oldin;
    const kun = Math.floor(qoldi / KUN), soat = Math.floor(qoldi % KUN / 36e5), daq = Math.max(1, Math.floor(qoldi % 36e5 / 6e4));
    const n = b.soat ? (kun ? `${kun} kun${soat ? ` ${soat} soat` : ""}` : soat ? `${soat} soat ${daq} daqiqa` : `${daq} daqiqa`) : (Math.ceil(qoldi / KUN) > 1 ? `${Math.ceil(qoldi / KUN)} kun` : "1 kun");
    return `${b.sanoq} <b>${n}</b> qoldi`;
  }

  // ---------------------------------------------------------------- Holat
  const yoqiq = () => LS.get("da_bezak") !== "0";
  let joriy = null, kalit = "", uslub = false;            // uslub: css/bayram.css yuklangach true, ungacha hech narsa chizilmaydi
  const kalitOl = h => (h && yoqiq() ? h.b.k + h.holat + h.y : "") + (yoqiq() ? "" : "-");

  function belgila() {
    joriy = top();
    kalit = kalitOl(joriy);
    const R = document.documentElement, k = joriy && joriy.b.k;
    R.toggleAttribute("data-bayram-bor", !!joriy);
    if (faol()) {
      const nom = window.DA_MINI ? "data-bayram-mini" : "data-bayram";
      R.setAttribute(nom, k);
      for (const n of ["fon", "kichik", "etak", "kirish"]) R.style.setProperty("--by-" + n, `url("${rasm(k + "-" + n)}")`);
      if (!["xotira"].includes(k)) R.style.setProperty("--by-tasma", `url("${rasm("tasma-" + k)}")`); else R.style.removeProperty("--by-tasma");
      const bo = { yangiyil: "qor", vatan: "qor", navroz: "navroz", ayollar: "ayollar", ustoz: "ustoz" }[k];
      if (bo) R.style.setProperty("--by-bolim", `url("${rasm("bolim-" + bo)}")`); else R.style.removeProperty("--by-bolim");
    } else {
      R.removeAttribute("data-bayram"); R.removeAttribute("data-bayram-mini");
      for (const n of ["fon", "kichik", "etak", "kirish", "tasma", "bolim"]) R.style.removeProperty("--by-" + n);
    }
  }
  const faol = () => !!(joriy && uslub && yoqiq());

  // ---------------------------------------------------------------- Uchib yuruvchi zarralar (canvas): qor, gulbarg, barg, uchqun, mushak, konfetti
  // Faqat ekranda ko'rinib turganda ishlaydi, sekundiga ~30 kadr; «harakatni kamaytirish» yoqilgan bo'lsa — umuman ishlamaydi
  const RANG = ["#ffd45e", "#5fe3ff", "#ff7fb0", "#7dff9a", "#ffffff", "#ff9a5c"];
  function zarralar(joy, tur, zich, konfetti) {
    if (!tur || sekin.matches || !window.IntersectionObserver) return;
    const c = document.createElement("canvas"); c.className = "by-zarra"; c.setAttribute("aria-hidden", "true"); joy.appendChild(c);
    const g = c.getContext("2d"); if (!g) return;
    let W = 0, H = 0, z = [], portlash = [], raf = 0, oxir = 0, korinadi = false, keyingi = 0, vaqt = 0;
    const r = (a, b) => a + Math.random() * (b - a);
    const barglar = tur === "barg" ? [1, 2, 3, 4].map(i => { const im = new Image(); im.src = rasm("barg" + i); return im; }) : [];
    const yangi = tepa => {
      const p = { x: r(0, W), y: tepa ? r(-20, -4) : r(0, H), a: r(0, 6.3), v: r(-1, 1), f: r(0, 6.3) };
      if (tur === "qor") { p.s = r(.8, 2.6); p.t = 14 + p.s * 16; }
      else if (tur === "gulbarg") Object.assign(p, { s: r(4, 7.5), t: r(22, 40), c: ["#ffd3e1", "#ffb3cd", "#fff0f5", "#ff9cbf"][Math.random() * 4 | 0] });
      else if (tur === "barg") Object.assign(p, { s: r(14, 25), t: r(24, 42), i: Math.random() * 4 | 0 });
      else Object.assign(p, { s: r(.8, 2), t: -r(4, 11), y: tepa ? H + 4 : r(0, H) });
      return p;
    };
    const olcham = () => {
      const w = joy.clientWidth, h = joy.clientHeight, d = Math.min(window.devicePixelRatio || 1, 1.5);
      if (!w || !h || (w === W && h === H)) return;
      W = w; H = h; c.width = w * d; c.height = h * d; g.setTransform(d, 0, 0, d, 0, 0);
      z = tur === "mushak" ? [] : Array.from({ length: Math.min(Math.round(W * H / 1e4 * zich), 90) }, () => yangi(false));
    };
    const otish = (x, y, n, kuch, rang) => { for (let i = 0; i < n; i++) { const a = i / n * 6.283 + r(-.06, .06), k = kuch * (i % 3 ? r(.82, 1) : r(.4, .6)); portlash.push({ x, y, vx: Math.cos(a) * k, vy: Math.sin(a) * k, u: 1, c: rang, s: r(1, 2) }); } };
    if (konfetti) setTimeout(() => { if (!c.isConnected) return; for (let i = 0; i < 90; i++) portlash.push({ k: 1, x: W * r(.05, .95), y: r(-H * .7, -6), vx: r(-14, 14), vy: r(46, 100), u: 1.5, c: RANG[Math.random() * 6 | 0], s: r(3, 6), a: r(0, 6), v: r(-7, 7) }); yur(); }, 500);
    function kadr(t) {
      raf = 0;
      if (!c.isConnected) { io.disconnect(); if (ro) ro.disconnect(); return; }
      if (!korinadi || document.hidden) return;
      raf = requestAnimationFrame(kadr);
      if (t - oxir < 31) return;
      const dt = Math.min((t - oxir) / 1000, .06); oxir = t; vaqt += dt;
      g.clearRect(0, 0, W, H);
      for (let i = 0; i < z.length; i++) {
        const p = z[i]; p.y += p.t * dt; p.a += p.v * dt * 1.3; p.x += Math.sin(vaqt * .8 + p.f) * (tur === "qor" ? 7 : 15) * dt;
        if (p.y > H + 26 || p.y < -26) { z[i] = yangi(true); continue; }
        if (tur === "qor") { g.globalAlpha = .35 + p.s * .22; g.fillStyle = "#fff"; g.beginPath(); g.arc(p.x, p.y, p.s, 0, 6.3); g.fill(); }
        else if (tur === "uchqun") { g.globalAlpha = .35 + .5 * Math.abs(Math.sin(vaqt * 1.4 + p.f)); g.fillStyle = "#ffe9a8"; g.beginPath(); g.arc(p.x, p.y, p.s, 0, 6.3); g.fill(); }
        else {
          g.save(); g.translate(p.x, p.y); g.rotate(p.a); g.scale(1, .45 + .55 * Math.abs(Math.cos(vaqt * 1.1 + p.f))); g.globalAlpha = .92;
          if (tur === "barg") { const im = barglar[p.i]; if (im.complete && im.naturalWidth) g.drawImage(im, -p.s / 2, -p.s / 2, p.s, p.s); }
          else { const s = p.s; g.fillStyle = p.c; g.beginPath(); g.moveTo(0, -s); g.bezierCurveTo(s * .9, -s * .7, s * .7, s * .6, 0, s); g.bezierCurveTo(-s * .7, s * .6, -s * .9, -s * .7, 0, -s); g.fill(); }
          g.restore();
        }
      }
      if (tur === "mushak" && vaqt > keyingi) { keyingi = vaqt + r(.9, 1.9); otish(r(W * .38, W * .7), r(H * .12, H * .42), 46, r(45, 82), RANG[Math.random() * 6 | 0]); }
      for (let i = portlash.length - 1; i >= 0; i--) {
        const p = portlash[i];
        if (p.k) { p.x += (p.vx + Math.sin(vaqt * 3 + p.a) * 16) * dt; p.y += p.vy * dt; p.a += p.v * dt; if (p.y > H + 8) { portlash.splice(i, 1); continue; } g.save(); g.translate(p.x, p.y); g.rotate(p.a); g.globalAlpha = 1; g.fillStyle = p.c; g.fillRect(-p.s / 2, -p.s * .3, p.s, p.s * .6); g.restore(); continue; }
        const ox = p.x, oy = p.y; p.u -= dt * .62; if (p.u <= 0) { portlash.splice(i, 1); continue; }
        p.vx *= 1 - 1.5 * dt; p.vy = p.vy * (1 - 1.5 * dt) + 20 * dt; p.x += p.vx * dt; p.y += p.vy * dt;
        g.globalAlpha = Math.min(1, p.u * 1.5); g.strokeStyle = p.c; g.lineWidth = p.s; g.beginPath(); g.moveTo(ox - p.vx * .07, oy - p.vy * .07); g.lineTo(p.x, p.y); g.stroke();
      }
      g.globalAlpha = 1;
    }
    const yur = () => { if (!raf && korinadi && !document.hidden) { oxir = performance.now(); raf = requestAnimationFrame(kadr); } };
    const io = new IntersectionObserver(e => { korinadi = e[e.length - 1].isIntersecting; olcham(); yur(); }); io.observe(joy);
    const ro = window.ResizeObserver ? new ResizeObserver(olcham) : null; if (ro) ro.observe(joy);
    c._yur = yur;
  }
  document.addEventListener("visibilitychange", () => { if (!document.hidden) { tekshir(); document.querySelectorAll(".by-zarra").forEach(c => c._yur && c._yur()); } });

  // ---------------------------------------------------------------- Sahnalardagi harakatli qismlar (koordinatalar 2000×500 rasm bo'yicha)
  const joyla = (x, y, w, h) => `left:${x / 20}%;top:${y / 5}%;width:${w / 20}%;height:${h / 5}%`;
  const kadrli = (n, soni, sek, x, y, w, h) => `<div class="by-kadr" style="${joyla(x, y, w, h)}"><img src="${rasm(n)}" alt="" loading="lazy" style="height:${soni * 100}%;animation-duration:${sek}s;animation-timing-function:steps(${soni})"></div>`;
  const kap = (x, y, w, kech) => `<div class="by-kapalak" style="${joyla(x, y, w, w)};animation-delay:-${kech}s"><img src="${rasm("kapalak-qanot")}" alt="" loading="lazy"><img class="o" src="${rasm("kapalak-qanot")}" alt="" loading="lazy"><img class="t" src="${rasm("kapalak-tana")}" alt="" loading="lazy"></div>`;
  const qal = (x, y, w, kech) => `<img class="by-qush" src="${rasm("qaldirgoch")}" alt="" loading="lazy" style="${joyla(x, y, w, w)};animation-delay:-${kech}s">`;
  const QISM = {
    yangiyil: () => `<img class="by-chiroq" src="${rasm("archa-chiroq1")}" alt="" loading="lazy" style="${joyla(1650, -10, 300, 500)}"><img class="by-chiroq b" src="${rasm("archa-chiroq2")}" alt="" loading="lazy" style="${joyla(1650, -10, 300, 500)}">
      <img class="by-qol" src="${rasm("qorbobo-qol")}" alt="" loading="lazy" style="${joyla(1514.7, 189.2, 85.1, 115.2)}"><img src="${rasm("qorbobo")}" alt="" loading="lazy" style="${joyla(1381.4, 155, 233.2, 335.7)}"><i class="by-nur" style="${joyla(1347, 121, 140, 140)}"></i>`,
    vatan: () => `<img class="by-samolyot" src="${rasm("samolyot")}" alt="" loading="lazy" style="${joyla(430, 34, 560, 173)}">` + kadrli("bayroq", 12, 1.5, 1506, 72, 400, 264),
    ayollar: () => kap(1330, 90, 74, 0) + kap(1560, 40, 60, 3),
    navroz: () => `<i class="by-olov" style="${joyla(1330, 410, 150, 90)}"></i><i class="by-bug" style="${joyla(1350, 250, 80, 120)}"></i><i class="by-bug b" style="${joyla(1400, 250, 80, 120)}"></i>` + qal(1130, 100, 66, 0) + qal(1050, 70, 46, 2) + qal(985, 140, 38, 4) + `<img class="by-shox" src="${rasm("shox")}" alt="" loading="lazy" style="${joyla(1100, -20, 900, 420)}">`,
    xotira: () => `<img class="by-turna" src="${rasm("turnalar")}" alt="" loading="lazy" style="${joyla(630, 6, 760, 240)}">` + kadrli("alanga", 16, 1.35, 1470, 166, 180, 250),
    mustaqil: () => kadrli("bayroq", 12, 1.5, 1461, 60, 470, 310),
    ustoz: () => "",
    konst: () => kadrli("bayroq", 12, 1.5, 1726, 92, 262, 173)
  };

  // Jonzot (js/jonzot*.js): yil bo'yi, faslga qarab bittasi. Sahifa ochilib, brauzer bo'shagach yuklanadi, birinchi ochilishni kutdirmaydi
  const bosh_vaqt = f => { const g = () => window.requestIdleCallback ? requestIdleCallback(f, { timeout: 4000 }) : setTimeout(f, 600); document.readyState === "complete" ? g() : window.addEventListener("load", g, { once: true }); };
  let jonzotFayl = null;
  function jonzot(k) {
    if (!uslub || !yoqiq() || (joriy && joriy.b.jonzot === false)) { if (window.JonzotJoy) JonzotJoy.ochir(); return; }
    const s = { oy: new Date(hozir() + TOSHKENT).getUTCMonth() + 1, ong: joriy ? joriy.b.ong : 0 }, xato = e => console.warn("Jonzot:", e);
    if (window.JonzotJoy) { JonzotJoy.bosh(k, s).catch(xato); return; }
    if (jonzotFayl) return;                                          // yuklanyapti: tayyor bo'lgach sahifadagi kartani o'zi topadi
    jonzotFayl = document.createElement("script"); jonzotFayl.src = new URL("jonzot-joy.js?v=" + VER, manba).href;
    jonzotFayl.onload = () => { const q = document.querySelector(".salom"); if (q) jonzot(q); };
    bosh_vaqt(() => document.head.appendChild(jonzotFayl));
  }

  // Qish bezaklari (js/qish.js): kartalardagi qor. Fayl faqat kerak bo'lgan kunlari yuklanadi
  let qishFayl = null;
  function qish(k) {
    if (!(faol() && joriy.b.qish)) { if (window.Qish) Qish.ochir(); return; }
    const ild = k.parentElement;
    if (window.Qish) return Qish.bosh(ild);
    if (!qishFayl) { qishFayl = document.createElement("script"); qishFayl.src = new URL("qish.js?v=" + VER, manba).href; document.head.appendChild(qishFayl); }
    qishFayl.addEventListener("load", () => { if (k.isConnected) qish(k); }, { once: true });
  }

  // Bosh sahifadagi salomlashuv kartasi → bayram sahnasi
  function bosh(ild) {
    const k = (ild || document).querySelector(".salom");
    if (!k) return;
    k.querySelectorAll(".by-sahna, .by-matn").forEach(x => x.remove());
    k.classList.toggle("by-hero", faol());
    if (!faol()) { qish(k); return jonzot(k); }
    const s = el("by-sahna", `<div class="by-quti"><img class="by-fon" src="${rasm(joriy.b.k + "-fon")}" alt="" loading="lazy">${QISM[joriy.b.k]()}</div><img class="by-kichik" src="${rasm(joriy.b.k + "-kichik")}" alt="" loading="lazy">`);
    k.insertBefore(s, k.firstChild);
    const m = document.createElement("div"); m.className = "by-matn"; m.innerHTML = matnHTML(joriy);
    const sub = k.querySelector(".sub"); (sub || k.lastElementChild).after(m);
    // Sahna qutisi: rasm (4:1) kartani to'liq qoplaydi, o'ng va pastki chetga tayanadi
    const q = s.firstElementChild, moslash = () => { const w = Math.max(s.clientWidth, s.clientHeight * 4); if (w) { q.style.width = w + "px"; q.style.height = w / 4 + "px"; } };
    moslash(); if (window.ResizeObserver) new ResizeObserver(moslash).observe(s); else window.addEventListener("resize", moslash);
    zarralar(s, joriy.b.zarra, 1.7, joriy.holat === "kuni" && joriy.b.chaqnoq);
    qish(k); jonzot(k);
  }
  const matnHTML = h => h.holat === "oldin" ? `<span class="by-sanoq">${sanoqMatn(h)}</span>` : `<b class="by-tabrik">${sanoqMatn(h)}</b><span class="by-tilak">${h.b.tilak}</span>`;

  // Qobiq: yuqori panel naqshi, menyu tepasi, sahifa etagi, yoqish / o'chirish tugmasi
  function qobiq() {
    document.querySelectorAll(".by-tasma, .by-etak, .by-brend").forEach(x => x.remove());
    const t = document.getElementById("bezakBtn");
    if (t) { t.hidden = !uslub; t.querySelector(".lbl").textContent = yoqiq() ? "Bezaklarni o'chirish" : "Bezaklarni yoqish"; t.onclick = e => { e.preventDefault(); almashtir(); }; }
    if (!faol()) return;
    const top_ = document.querySelector(".main > .top"), main = document.querySelector(".main"), br = document.querySelector(".side .brand");
    if (top_) top_.appendChild(el("by-tasma", joriy.b.k === "yangiyil" ? `<i style="background-image:url('${rasm("tasma-yangiyil-nur1")}')"></i><i class="b" style="background-image:url('${rasm("tasma-yangiyil-nur2")}')"></i>` : ""));
    if (main) { const e = el("by-etak"); main.appendChild(e); zarralar(e, joriy.b.zarra === "mushak" ? "" : joriy.b.zarra, .9); }
    if (br) { const s = br.querySelector("div"); if (s) { const m = document.createElement("small"); m.className = "by-brend"; m.innerHTML = sanoqMatn(joriy); s.appendChild(m); } }
    aylan();
  }
  // Jadval ustini to'smasligi uchun naqsh sahifa pastga surilganda yashirinadi
  const aylan = () => document.documentElement.classList.toggle("by-surildi", (window.scrollY || 0) > 6);
  window.addEventListener("scroll", aylan, { passive: true });

  // Ota-onalar bo'limi (Telegram): yengil ko'rinish — bitta kichik rasm, harakatsiz
  function mini(ild) {
    ild.querySelectorAll(".by-mini").forEach(x => x.remove());
    if (!faol()) return;
    const s = document.createElement("section"); s.className = "by-mini"; s.innerHTML = `<div>${matnHTML(joriy)}</div>`;
    const h = ild.querySelector(".m-top"); if (h) h.after(s); else ild.prepend(s);
  }

  function chiz() {
    belgila(); qobiq(); bosh();
    const m = document.querySelector(".mini"); if (m && m.querySelector(".m-hero")) mini(m);
    document.querySelectorAll("[data-bezak-holat]").forEach(x => { x.textContent = yoqiq() ? "Bezaklar: yoqilgan" : "Bezaklar: o'chirilgan"; });
  }
  function almashtir(v) { LS.set("da_bezak", (v === undefined ? yoqiq() : !v) ? "0" : null); chiz(); }

  // Har daqiqada: yarim tunda bezak o'zi almashadi, sanoq yangilanadi
  function tekshir() {
    const h = top();
    if (kalitOl(h) !== kalit) return chiz();
    joriy = h;
    if (!faol()) return;
    document.querySelectorAll(".by-brend, .by-sanoq").forEach(x => { x.innerHTML = sanoqMatn(h); });
  }
  setInterval(() => xavfsiz(tekshir)(), 60000);

  // Bezakdagi xato saytning o'z ishini to'xtatmaydi
  const xavfsiz = f => (...a) => { try { return f(...a); } catch (e) { console.warn("Bayram bezagi:", e); } };
  const Bayram = window.Bayram = { siljish: window.BAYRAM_SILJISH || 0, BAYRAMLAR, top, faol, yoqiq, almashtir: xavfsiz(almashtir), qobiq: xavfsiz(qobiq), bosh: xavfsiz(bosh), mini: xavfsiz(mini), chiz: xavfsiz(chiz) };
  xavfsiz(belgila)();
  const css = document.createElement("link"); css.rel = "stylesheet"; css.href = new URL("../css/bayram.css?v=" + VER, manba).href;
  css.onload = () => { uslub = true; Bayram.chiz(); };    // sahifa bungacha chizilgan bo'lsa, bezak ustiga qo'shiladi
  document.head.appendChild(css);
})();
