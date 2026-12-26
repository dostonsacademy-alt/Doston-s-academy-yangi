/* Jonzotning bosh sahifadagi joyi (faqat shu sayt uchun): bayram.js bo'sh vaqtda yuklaydi, bu fayl esa jonzot.js va shu faslning o'z rasmini.
   Joyi har o'lchamda o'zi topiladi: salomlashuv kartasida yozuv, tugma va sahna qahramonlaridan bo'sh qolgan eng keng joy.
   Bo'sh joy bo'lmasa keyingi karta ustida turadi va kartalar orasi ochiladi. Kiyimi va ishi ob-havodan (js/obhavo.js), ob-havo bo'lmasa fasldan */
(function () {
  const manba = (document.currentScript || {}).src || "js/jonzot-joy.js", fayl = {};
  const yukla = n => fayl[n] || (fayl[n] = new Promise((ok, yoq) => { const s = document.createElement("script"); s.src = manba.replace("jonzot-joy.js", n); s.onload = ok; s.onerror = () => { delete fayl[n]; yoq(new Error(n)); }; document.head.appendChild(s); }));
  let j = null, toz = null, tur = "", kuz = null, salom = null, keyin = null, soz = {}, bor = "", navbat = 0;

  const muhit = () => { const o = window.Obhavo && Obhavo.xom ? Obhavo.xom() : null; return Jonzot.muhit({ oy: soz.oy, harorat: o ? o.harorat : null, belgi: o ? o.belgi : "" }); };

  function joyla() {
    if (!j || !salom || !salom.isConnected) return;
    const H = salom.getBoundingClientRect(), quti = salom.querySelector(".by-quti"), keng = quti && getComputedStyle(quti).display !== "none", NIS = Jonzot.BOY / Jonzot.EN;
    if (!H.width) return;
    const q = keng ? quti.getBoundingClientRect() : null, sahna = keng && soz.ong, ong = sahna ? q.left + q.width * soz.ong : H.right - 6, chap = H.left + 10, tag = sahna ? H.bottom : H.bottom + 12;
    const tosiq = [...salom.querySelectorAll("h1, .sub, .by-matn > *, .chip, .btn")].map(x => { if (x.matches(".chip, .btn")) return x.getBoundingClientRect(); const g = document.createRange(); g.selectNodeContents(x); return g.getBoundingClientRect(); }).filter(b => b.width);
    const kich = salom.querySelector(".by-kichik"), K = !keng && kich ? kich.getBoundingClientRect() : null;
    if (K && K.bottom > H.bottom - 20) tosiq.push(K);                // o'rtacha kenglik: sahna o'ng tomonda, pastgacha
    if (keng && !soz.ong) tosiq.push(q);                             // sahnada jonzotga joy yo'q (masalan bayroq bor)
    let top = null;
    for (let w = keng ? 260 : 230; w >= 150 && !top; w -= 10) {
      const h = w * NIS, usti = tag - h * .93, x1 = Math.max(chap, ...tosiq.filter(b => b.bottom + 4 > usti && b.top < tag).map(b => b.right + 8));
      if (ong - x1 >= w) top = [w, ong - w];
    }
    const ichida = sahna && top;
    if (!ichida && !keyin) { j.remove(); return; }
    const ota = ichida ? salom : keyin, O = ota.getBoundingClientRect(), W = top ? top[0] : 200;
    if (j.parentNode !== ota) ota.appendChild(j);
    if (keyin) keyin.classList.toggle("by-yer", !ichida);
    salom.style.marginBottom = 16 + (!ichida && !top ? Math.round(W * NIS * .93 - 16) : 0) + "px";
    const st = `width:${Math.round(W)}px;left:${Math.round((top ? top[1] : O.right - W - 6) - O.left)}px;` + (ichida ? "bottom:0" : "bottom:calc(100% - 7px)");
    if (st !== bor) { bor = st; j.style.cssText = st; }
  }

  // k — salomlashuv kartasi. s: { oy: 1..12, ong: sahnada bo'sh joyning o'ng cheti (0..1) }
  async function bosh(k, s) {
    const n = ++navbat; soz = s || {};
    await yukla("jonzot.js");
    const m = muhit(), T = Jonzot.FASL_TURI[m.fasl];
    await yukla(`jonzot-${T}.js`);
    if (n !== navbat || !k.isConnected) return;
    if (kuz) kuz.disconnect();
    if (salom && salom !== k) { salom.style.marginBottom = "16px"; if (keyin) keyin.classList.remove("by-yer"); }
    salom = k; keyin = k.nextElementSibling; if (keyin === j) keyin = null;
    if (!j) { j = document.createElement("div"); j.className = "by-pingvin"; }
    bor = ""; joyla();
    if (!j.parentNode) return;
    if (toz && tur === T) toz.yangila(muhit());                      // sahifa qayta chizilsa ham harakat uzilmaydi
    else { if (toz) toz(); toz = Jonzot.qoy(j, muhit(), "oddiy"); tur = T; }
    kuz = window.ResizeObserver ? new ResizeObserver(joyla) : null; if (kuz) kuz.observe(k);
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(joyla);
  }
  function ochir() {
    navbat++; if (kuz) kuz.disconnect(); kuz = null; if (toz) toz(); toz = null; if (j) j.remove(); j = null;
    if (salom) salom.style.marginBottom = "16px"; if (keyin) keyin.classList.remove("by-yer"); salom = keyin = null;
  }
  document.addEventListener("da:obhavo", () => { if (toz && Jonzot.bor(Jonzot.FASL_TURI[muhit().fasl])) toz.yangila(muhit()); });

  window.JonzotJoy = { bosh, ochir };
})();
