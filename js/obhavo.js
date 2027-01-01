/* Yuqori paneldagi ob-havo: Urganch (41.55 / 60.63). Kadrlar va PPS sayti bilan bir xil bo'lishi uchun manba, nuqta va
   so'zlar o'sha saytdagidek (u yerda src/lib/fasl.tsx): Open-Meteo «current» — hozirgi holat, kalitsiz, CC BY 4.0 (manba oynada ko'rsatiladi).
   Xizmatga faqat shu o'zgarmas nuqta yuboriladi, sayt ma'lumotidan hech narsa ketmaydi.
   Javob kelmasa yoki ma'lumot 3 soatdan eskirsa — tugma yashirin turadi, sahifa o'zgarishsiz ishlayveradi. */
(function () {
  const JOY = "Urganch", MANZIL = "https://api.open-meteo.com/v1/forecast?latitude=41.55&longitude=60.63&current=temperature_2m,weather_code,is_day&timezone=Asia%2FTashkent";
  const KALIT = "da_obhavo", DAQ = 60000, SOAT = 60 * DAQ, YANGI = 15 * DAQ, ESKI = 3 * SOAT;   // xizmat «current» ni 15 daqiqada yangilaydi
  const { LS } = API, { esc } = UI;
  let keyingi = 0, ketyapti = false;

  // ---------------------------------------------------------------- WMO kodi → tur (kadrlar saytidagi havoTuri bilan bir xil). belgi — jonzot (js/jonzot.js) uchun yog'in
  const TUR = { ochiq: ["Ochiq", "quyosh", ""], bulut: ["Bulutli", "bulut", ""], tuman: ["Tuman", "tuman", ""], yomgir: ["Yomg'ir", "yomgir", "rain"], qor: ["Qor", "qor", "snow"], momaqaldiroq: ["Momaqaldiroq", "chaqmoq", "rain"] };
  const turi = k => k <= 1 ? "ochiq" : k <= 3 ? "bulut" : k <= 48 ? "tuman" : k >= 95 ? "momaqaldiroq" : (k >= 71 && k <= 77) || k === 85 || k === 86 ? "qor" : "yomgir";
  function holat(kod, kun) {
    if (!Number.isFinite(kod) || kod < 0) return { matn: "", rasm: "", belgi: "" };
    const [matn, rasm, belgi] = TUR[turi(kod)];
    return { matn, rasm: rasm === "quyosh" && kun === false ? "oy" : rasm, belgi };
  }
  const BULUT = '<path class="b" d="M7 18a4 4 0 0 1-.5-7.97 5.5 5.5 0 0 1 10.6 1A3.5 3.5 0 0 1 16.5 18z"/>', BULUT2 = '<path class="b" d="M7 14.5a4 4 0 0 1-.5-7.97 5.5 5.5 0 0 1 10.6 1 3.5 3.5 0 0 1-.6 6.97z"/>';
  const R = {
    quyosh: '<circle class="q t" cx="12" cy="12" r="4.2"/><path class="q" d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.55 1.55M17.15 17.15l1.55 1.55M5.3 18.7l1.55-1.55M17.15 6.85l1.55-1.55"/>',
    oy: '<path class="o t" d="M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z"/>',
    bulut: BULUT,
    tuman: BULUT2 + '<path class="b" d="M5 18h14M8 21h8"/>',
    yomgir: BULUT2 + '<path class="y" d="M8 17.5l-1 3M12.5 17.5l-1 3M17 17.5l-1 3"/>',
    qor: BULUT2 + '<path class="k" d="M7.5 18.5v.01M12 18.5v.01M16.5 18.5v.01M9.7 21.5v.01M14.3 21.5v.01"/>',
    chaqmoq: BULUT2 + '<path class="q" d="M12.5 15.5 10 19h4l-2.5 3.5"/>'
  };
  const rasm = r => R[r] ? `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${R[r]}</svg>` : "";
  const daraja = t => { const n = Math.round(t) || 0; return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n) + "°"; };

  // ---------------------------------------------------------------- Ma'lumot: { t: harorat, kod: WMO kodi, kun: kunduzmi, vaqt: olingan vaqti }
  function saqlangan() { try { const j = JSON.parse(LS.get(KALIT) || "null"); return j && Number.isFinite(j.t) && j.vaqt <= Date.now() + DAQ ? j : null; } catch (e) { return null; } }
  function hozir() {
    const j = saqlangan();
    return j && Date.now() - j.vaqt < ESKI ? Object.assign({ t: daraja(j.t), harorat: j.t }, holat(j.kod, j.kun)) : null;
  }

  function chiz() {
    const b = document.getElementById("obhavo"); if (!b) return;
    const h = hozir();
    document.dispatchEvent(new CustomEvent("da:obhavo"));            // jonzot (js/jonzot-joy.js) shunga qarab kiyinadi
    b.hidden = !h; b.parentNode.classList.toggle("obh-bor", !!h); if (!h) return;
    b.innerHTML = `${rasm(h.rasm)}<b>${h.t}</b>${h.matn ? `<span>${esc(h.matn)}</span>` : ""}<small>${JOY}</small>`;
    b.title = `${JOY}: ${h.t}${h.matn ? ", " + h.matn.toLowerCase() : ""}`; b.setAttribute("aria-label", "Ob-havo. " + b.title);
  }

  async function yangila() {
    const v = Date.now(), j = saqlangan();
    if (ketyapti || v < keyingi || document.hidden || !document.getElementById("obhavo") || navigator.onLine === false) return;
    if (j && v - j.vaqt < YANGI) return;
    ketyapti = true; keyingi = v + 10 * DAQ;                          // javob bo'lmasa — 10 daqiqadan keyin yana bir urinish
    const ac = new AbortController(), t = setTimeout(() => ac.abort(), 10000);
    try {
      const r = await fetch(MANZIL, { signal: ac.signal, credentials: "omit" });
      if (r.status === 403 || r.status === 429) keyingi = v + SOAT;
      if (!r.ok) throw new Error(r.status);
      const c = (await r.json()).current;
      if (!Number.isFinite(c.temperature_2m)) throw new Error("bo'sh");
      LS.set(KALIT, JSON.stringify({ t: Math.round(c.temperature_2m), kod: c.weather_code, kun: c.is_day === 1, vaqt: v }));
      keyingi = 0;
    } catch (e) { /* jim: ob-havo ko'rinmaydi, sahifa ishlayveradi */ }
    finally { clearTimeout(t); ketyapti = false; chiz(); }
  }

  function oyna() {
    const h = hozir(); if (!h) return;
    UI.modal({ sarl: JOY, html: `<div class="obh-oyna">${rasm(h.rasm)}<div><b>${h.t}</b><span>${esc(h.matn)}</span></div></div>
      <p class="obh-manba">Hozirgi holat, model hisobi bo'yicha. Manba: <a href="https://open-meteo.com/" target="_blank" rel="noopener">Open-Meteo.com</a>, <a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noopener">CC BY 4.0</a></p>` });
  }

  // Yuqori panel chizilganda (App.qobiq) chaqiriladi
  function qobiq() {
    const sp = document.querySelector(".main > .top > .sp"); if (!sp) return;
    const b = document.createElement("button");
    b.type = "button"; b.id = "obhavo"; b.className = "obhavo"; b.hidden = true; b.onclick = oyna;
    sp.after(b); chiz(); yangila();
  }
  const tekshir = () => { if (!document.hidden) { chiz(); yangila(); } };
  setInterval(tekshir, 5 * DAQ);
  document.addEventListener("visibilitychange", tekshir);
  window.addEventListener("online", tekshir);

  window.Obhavo = { qobiq, holat, daraja, xom: hozir };
})();
