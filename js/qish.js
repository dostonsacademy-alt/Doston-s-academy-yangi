/* Qish bezaklari: bosh sahifada kartalar ustiga sekin yig'iladigan qor (bosilganda to'kiladi) va qor bola yasaydigan pingvincha (js/pingvin.js).
   js/bayram.js qor yog'adigan bayramlarda (BAYRAMLAR: qish) o'zi yuklaydi; boshqa kunlari yoki bezak o'chirilgan bo'lsa bu fayl umuman olinmaydi.
   Faqat bosh sahifa: jadvalli kartalar, jurnal, davomat va to'lov oynalariga tegmaydi. */
(function () {
  const sekin = window.matchMedia ? matchMedia("(prefers-reduced-motion: reduce)") : { matches: false };
  const QADAM = 5000, TOLA = 16, BOSHI = 5;              // qor 16 qadamda to'ladi; sahifa ochilganda 5 qadamlik qor bo'ladi
  const B = 15, T = 7;                                   // uyum balandligi va karta chetidan osilib turadigan qismi (px)
  const NS = "http://www.w3.org/2000/svg";
  const holat = new Map();                               // karta tartibi → nechanchi qadam (boshqa sahifadan qaytilganda ham saqlanadi)
  const manba = (document.currentScript || {}).src || "js/qish.js";
  let ildiz = null, ro = null, taymer = 0, son = 0, pv = null;

  const tasodif = u => () => (u = (u * 16807) % 2147483647) / 2147483647;   // har kartaning qori doim bir xil shaklda
  const n1 = x => Math.round(x * 10) / 10;

  // Tepasi yumshoq do'nglar, pasti notekis; ikki uchi kartaning yumaloq burchagiga qarab pasayadi
  function shakl(w, urug) {
    const r = tasodif(urug), tepa = [], past = [], a = 3, z = w - 3, n = Math.max(6, Math.round(w / 30)), m = Math.max(4, Math.round(w / 17));
    for (let i = 0; i <= n; i++) { const x = a + (z - a) * i / n, chet = Math.min(1, Math.min(x - a, z - x) / 30); tepa.push([x, B + 4 - Math.pow(chet, .55) * (B * (.34 + .66 * r()) + 4)]); }
    tepa.splice(1, 1, [a + 1, B - 2], [a + 9, 6 + 3 * r()]); tepa.splice(-2, 1, [z - 9, 6 + 3 * r()], [z - 1, B - 2]);
    for (let i = 0; i <= m; i++) { const x = z - (z - a) * i / m, chet = Math.min(1, Math.min(x - a, z - x) / 24); past.push([x, B + 4 - 2.5 * chet + chet * (r() > .72 ? T * r() : 1.6 * r())]); }
    const egri = p => { let s = ""; for (let i = 1; i < p.length - 1; i++) s += `Q${n1(p[i][0])} ${n1(p[i][1])} ${n1((p[i][0] + p[i + 1][0]) / 2)} ${n1((p[i][1] + p[i + 1][1]) / 2)}`; const o = p[p.length - 1]; return s + `L${n1(o[0])} ${n1(o[1])}`; };
    return `M${n1(tepa[0][0])} ${n1(tepa[0][1])}${egri(tepa)}${egri(past)}Z`;
  }
  function chiz(q, w) {
    q._w = w; const id = "byqor" + (++son);
    q.innerHTML = `<svg xmlns="${NS}" width="${n1(w)}" height="${B + 4 + T}" viewBox="0 0 ${n1(w)} ${B + 4 + T}"><defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset=".3" stop-color="#fff"/><stop offset=".72" stop-color="#dbe8fb"/><stop offset="1" stop-color="#8fb2e6"/></linearGradient></defs><path d="${shakl(w, 7919 * (q._i + 3))}" fill="url(#${id})"/></svg>`;
    osish(q);
  }
  const osish = q => { const k = sekin.matches ? TOLA : holat.get(q._i); if (q.firstChild) q.firstChild.style.transform = `scaleY(${n1(k / TOLA * 100) / 100})`; q.classList.toggle("yoq", !k); };

  function qadam() {
    if (!ildiz || !ildiz.isConnected || !ildiz.querySelector(".by-qor")) return toxta();
    if (document.hidden || sekin.matches) return;
    ildiz.querySelectorAll(".by-qor").forEach(q => { const k = holat.get(q._i); if (k < TOLA) { holat.set(q._i, k + 1); osish(q); } });
  }
  function toxta() { clearInterval(taymer); taymer = 0; if (ro) ro.disconnect(); ro = null; if (pv) pv(); pv = null; }

  // Qorning to'kilishi: bo'laklar kartadan sirg'alib tushadi, bir soniyadan keyin iz qolmaydi
  function tokil(q) {
    if (!holat.get(q._i) || q.classList.contains("yoq")) return;
    const svg = q.firstChild, w = q._w, k = holat.get(q._i) / TOLA;
    holat.set(q._i, 0);
    if (sekin.matches || !svg.animate) { q.classList.add("yoq"); return; }
    const p = document.createElement("div"); p.className = "by-tokil"; p.style.width = w + "px";
    const n = Math.min(12, Math.max(4, Math.round(w / 85))), bol = w / n, r = Math.random;
    for (let i = 0; i < n; i++) {
      const b = document.createElement("i"); b.style.cssText = `left:${i * bol}px;width:${bol + .5}px;border-radius:${i ? 9 + r() * 9 : 0}px ${i < n - 1 ? 9 + r() * 9 : 0}px 14px 14px`;
      const c = svg.cloneNode(true); c.style.marginLeft = -i * bol + "px"; b.appendChild(c); p.appendChild(b);
      b.animate([{ transform: "none", opacity: 1 }, { transform: `translate(${(r() - .5) * 10}px, ${34 + r() * 26}px) rotate(${(r() - .5) * 14}deg)`, opacity: .9, offset: .7 }, { transform: `translate(${(r() - .5) * 18}px, ${62 + r() * 34}px) rotate(${(r() - .5) * 26}deg)`, opacity: 0 }], { duration: 620 + r() * 260, delay: r() * 130, easing: "cubic-bezier(.45,.05,.85,.6)", fill: "both" });
    }
    for (let i = 0; i < n * 2; i++) {
      const s = 2 + r() * 4 * k, b = document.createElement("b"); b.style.cssText = `left:${r() * w}px;width:${s}px;height:${s}px`; p.appendChild(b);
      b.animate([{ transform: "none", opacity: 1 }, { transform: `translate(${(r() - .5) * 40}px, ${50 + r() * 70}px)`, opacity: 0 }], { duration: 600 + r() * 400, delay: r() * 200, easing: "ease-in", fill: "both" });
    }
    q.after(p); osish(q); setTimeout(() => p.remove(), 1150);
  }

  function bosildi(e) {
    const t = e.target, k = t.closest && t.closest(".by-qorli"); if (!k || t.closest(".by-pingvin")) return;
    const q = k.querySelector(":scope > .by-qor"); if (!q) return;
    if (t.closest(".by-qor")) e.preventDefault();        // qorning o'zi bosilsa faqat to'kiladi, kartaning havolasi ochilmaydi
    tokil(q);
  }

  // ---------------------------------------------------------------- Pingvincha
  // Joyi har o'lchamda o'zi topiladi: salomlashuv kartasining pastida yozuv, tugma va qahramonlardan bo'sh qolgan eng keng joy.
  // Telefonda bo'sh joy bo'lmasa, keyingi kartaning qori ustida turadi va unga ozgina joy ochiladi
  let pvFayl = null;
  function pingvin(el, salom) {
    if (!window.Pingvin) {
      if (!pvFayl) { pvFayl = document.createElement("script"); pvFayl.src = manba.replace("qish.js", "pingvin.js"); document.head.appendChild(pvFayl); }
      pvFayl.addEventListener("load", () => { if (salom.isConnected && ildiz === el && !pv) pingvin(el, salom); }, { once: true });
      return;
    }
    const keyin = salom.nextElementSibling, j = document.createElement("div"), NIS = Pingvin.BOY / Pingvin.EN;
    j.className = "by-pingvin"; let bor = "";
    const joyla = () => {
      const H = salom.getBoundingClientRect(), quti = salom.querySelector(".by-quti"), keng = quti && getComputedStyle(quti).display !== "none";
      if (!H.width) return;
      const q = keng ? quti.getBoundingClientRect() : null, ong = keng ? q.left + q.width * .592 : H.right - 6, chap = H.left + 10, tag = keng ? H.bottom : H.bottom + 12;
      const tosiq = [...salom.querySelectorAll("h1, .sub, .by-matn > *, .chip, .btn")].map(x => { const g = document.createRange(); g.selectNodeContents(x); const b = x.matches(".chip, .btn") ? x.getBoundingClientRect() : g.getBoundingClientRect(); return b; }).filter(b => b.width);
      const kich = salom.querySelector(".by-kichik"), K = !keng && kich ? kich.getBoundingClientRect() : null;
      if (K && K.bottom > H.bottom - 20) tosiq.push(K);   // o'rtacha kenglik: sahna o'ng tomonda, pastgacha
      let top = null;
      for (let w = keng ? 260 : 230; w >= 150 && !top; w -= 10) {
        const h = w * NIS, usti = tag - h * .93, x2 = ong, x1 = Math.max(chap, ...tosiq.filter(b => b.bottom + 4 > usti && b.top < tag).map(b => b.right + 8));
        if (x2 - x1 >= w) top = [w, x2 - w];
      }
      const ichida = keng && top;                         // sahna ichida yoki keyingi karta ustida
      if (!ichida && !keyin) { j.remove(); return; }
      const ota = ichida ? salom : keyin, O = ota.getBoundingClientRect(), W = top ? top[0] : 200;
      if (j.parentNode !== ota) ota.appendChild(j);
      keyin && keyin.classList.toggle("by-yer", !ichida);
      const orta = !ichida && !top ? Math.round(W * NIS * .93 - 16) : 0;   // bo'sh joy topilmadi: kartalar orasi ochiladi
      salom.style.marginBottom = 16 + orta + "px";
      const st = `width:${Math.round(W)}px;left:${Math.round((top ? top[1] : O.right - W - 6) - O.left)}px;` + (ichida ? "bottom:0" : "bottom:calc(100% - 7px)");
      if (st !== bor) { bor = st; j.style.cssText = st; }
    };
    joyla(); if (!j.parentNode) return;
    const toz = Pingvin.qoy(j, "yasash"), kuz = window.ResizeObserver ? new ResizeObserver(joyla) : null;
    if (kuz) kuz.observe(salom);
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(() => { if (j.isConnected) joyla(); });
    pv = () => { if (kuz) kuz.disconnect(); toz(); j.remove(); salom.style.marginBottom = "16px"; if (keyin) keyin.classList.remove("by-yer"); };
  }

  // Bosh sahifa chizilganda chaqiriladi
  function bosh(el, pingvincha) {
    ochir();
    if (!el) return;
    ildiz = el;
    const kar = [...el.querySelectorAll(".card")].filter(k => !k.matches(".salom") && !k.querySelector("table") && !k.parentElement.closest(".card"));
    if (window.ResizeObserver) ro = new ResizeObserver(l => l.forEach(x => { const q = x.target.querySelector(":scope > .by-qor"), w = x.target.offsetWidth; if (q && w && Math.abs(w - q._w) > .5) chiz(q, w); }));
    kar.forEach((k, i) => {
      const q = document.createElement("div"); q.className = "by-qor"; q.setAttribute("aria-hidden", "true"); q._i = i;
      if (!holat.has(i)) holat.set(i, BOSHI);
      k.classList.add("by-qorli"); k.appendChild(q); chiz(q, k.offsetWidth);
      if (ro) ro.observe(k);
    });
    if (!sekin.matches) {
      const y = document.createElement("div"), r = tasodif(41); y.className = "by-yogin"; y.setAttribute("aria-hidden", "true");
      y.innerHTML = Array.from({ length: 16 }, (_, i) => { const s = 3 + r() * 4, d = 13 + r() * 12; return `<i style="left:${n1(i * 6.2 + r() * 5)}%;width:${n1(s)}px;height:${n1(s)}px;animation-duration:${n1(d)}s;animation-delay:-${n1(r() * d)}s"></i>`; }).join("");
      el.appendChild(y);
      taymer = setInterval(qadam, QADAM);
    }
    if (pingvincha) pingvin(el, el.querySelector(".salom"));
    if (!el._qor) { el._qor = true; el.addEventListener("click", bosildi); }
  }
  function ochir() {
    toxta();
    document.querySelectorAll(".by-qor, .by-tokil, .by-yogin").forEach(x => x.remove());
    document.querySelectorAll(".by-qorli").forEach(x => x.classList.remove("by-qorli"));
    ildiz = null;
  }

  window.Qish = { bosh, ochir, qadam, holat };
})();
