/* Yuqori paneldagi ob-havo: Urganch tumani (tuman markazi Qorovul, 41.557 / 60.591).
   Manba: MET Norway, api.met.no — kalitsiz, CC BY 4.0 (manba ko'rsatilishi shart: bosilganda chiqadigan oynada).
   Xizmatga faqat shu o'zgarmas nuqta yuboriladi, sayt ma'lumotidan hech narsa ketmaydi.
   Javob kelmasa yoki ma'lumot eskirsa — tugma yashirin turadi, sahifa o'zgarishsiz ishlayveradi. */
(function () {
  const JOY = "Urganch tumani", MANZIL = "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=41.557&lon=60.591";
  const KALIT = "da_obhavo", DAQ = 60000, SOAT = 60 * DAQ, ESKI = 6 * SOAT;
  const { LS } = API, { esc } = UI;
  let keyingi = 0, ketyapti = false;

  // ---------------------------------------------------------------- Belgi kodi (masalan «lightrainshowers_day») → so'z va rasm
  const NOM = { clearsky: ["Ochiq", "quyosh"], fair: ["Deyarli ochiq", "yarim"], partlycloudy: ["Biroz bulutli", "yarim"], cloudy: ["Bulutli", "bulut"], fog: ["Tuman", "tuman"] };
  const YOGIN = { rain: ["yomg'ir", "yomgir"], sleet: ["qor aralash yomg'ir", "aralash"], snow: ["qor", "qor"] };
  function holat(kod) {
    const [k, vaqt] = String(kod || "").split("_"), tun = vaqt === "night" || vaqt === "polartwilight";
    if (NOM[k]) return { matn: NOM[k][0], rasm: tun && NOM[k][1] === "quyosh" ? "oy" : tun && NOM[k][1] === "yarim" ? "yarimtun" : NOM[k][1] };
    const m = /^(light|heavy)?s?(rain|sleet|snow)(showers)?(andthunder)?$/.exec(k);
    if (!m) return { matn: "", rasm: "" };
    const s = (m[1] === "light" ? "yengil " : m[1] === "heavy" ? "kuchli " : "") + YOGIN[m[2]][0] + (m[4] ? ", momaqaldiroq" : "");
    return { matn: s[0].toUpperCase() + s.slice(1), rasm: m[4] ? "chaqmoq" : YOGIN[m[2]][1] };
  }
  const BULUT = '<path class="b" d="M7 18a4 4 0 0 1-.5-7.97 5.5 5.5 0 0 1 10.6 1A3.5 3.5 0 0 1 16.5 18z"/>', BULUT2 = '<path class="b" d="M7 14.5a4 4 0 0 1-.5-7.97 5.5 5.5 0 0 1 10.6 1 3.5 3.5 0 0 1-.6 6.97z"/>';
  const R = {
    quyosh: '<circle class="q t" cx="12" cy="12" r="4.2"/><path class="q" d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.55 1.55M17.15 17.15l1.55 1.55M5.3 18.7l1.55-1.55M17.15 6.85l1.55-1.55"/>',
    oy: '<path class="o t" d="M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z"/>',
    yarim: '<circle class="q t" cx="16" cy="8" r="3.2"/><path class="q" d="M16 1.8v1.4M22.2 8h-1.4M20.4 3.6l-1 1M11.6 3.6l1 1"/>' + BULUT.replace("M7 18", "M7 20").replace("16.5 18z", "16.5 20z"),
    yarimtun: '<path class="o t" d="M21.5 9.5A5.3 5.3 0 0 1 15 2.8a5.3 5.3 0 1 0 6.5 6.7z"/>' + BULUT.replace("M7 18", "M7 20").replace("16.5 18z", "16.5 20z"),
    bulut: BULUT,
    tuman: BULUT2 + '<path class="b" d="M5 18h14M8 21h8"/>',
    yomgir: BULUT2 + '<path class="y" d="M8 17.5l-1 3M12.5 17.5l-1 3M17 17.5l-1 3"/>',
    qor: BULUT2 + '<path class="k" d="M7.5 18.5v.01M12 18.5v.01M16.5 18.5v.01M9.7 21.5v.01M14.3 21.5v.01"/>',
    aralash: BULUT2 + '<path class="y" d="M8 17.5l-1 3M16.5 17.5l-1 3"/><path class="k" d="M12 18v.01M12 21.5v.01"/>',
    chaqmoq: BULUT2 + '<path class="q" d="M12.5 15.5 10 19h4l-2.5 3.5"/>'
  };
  const rasm = r => R[r] ? `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${R[r]}</svg>` : "";
  const daraja = t => { const n = Math.round(t) || 0; return (n > 0 ? "+" : n < 0 ? "−" : "") + Math.abs(n) + "°"; };

  // ---------------------------------------------------------------- Ma'lumot: { olindi, tugaydi, soat: [[vaqt, harorat, belgi], ...] }
  function saqlangan() { try { const j = JSON.parse(LS.get(KALIT) || "null"); return j && Array.isArray(j.soat) ? j : null; } catch (e) { return null; } }
  function hozir() {
    const j = saqlangan(), v = Date.now();
    if (!j || v - j.olindi > ESKI || v < j.olindi - SOAT) return null;
    let n = null;
    for (const x of j.soat) if (x[0] <= v + SOAT / 2) n = x;          // eng yaqin soat
    return n && v - n[0] < 2 * SOAT ? Object.assign({ t: daraja(n[1]), harorat: n[1], belgi: n[2] }, holat(n[2])) : null;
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
    if (j && v < j.tugaydi && v >= j.olindi) return;
    ketyapti = true; keyingi = v + 10 * DAQ;                          // javob bo'lmasa — 10 daqiqadan keyin yana bir urinish
    const ac = new AbortController(), t = setTimeout(() => ac.abort(), 10000);
    try {
      const r = await fetch(MANZIL, { signal: ac.signal, credentials: "omit" });
      if (r.status === 403 || r.status === 429) keyingi = v + SOAT;
      if (!r.ok) throw new Error(r.status);
      const soat = (await r.json()).properties.timeseries.slice(0, 12).map(x => {
        const d = x.data, k = d.next_1_hours || d.next_6_hours || {};
        return [Date.parse(x.time), d.instant.details.air_temperature, (k.summary || {}).symbol_code || ""];
      }).filter(x => x[0] && Number.isFinite(x[1]));
      if (soat.length) {
        const tug = Date.parse(r.headers.get("Expires") || "") || 0;  // xizmat talabi: Expires vaqtigacha qayta so'ralmaydi
        LS.set(KALIT, JSON.stringify({ olindi: v, tugaydi: Math.min(Math.max(tug, v + 30 * DAQ), v + 3 * SOAT), soat }));
        keyingi = 0;
      }
    } catch (e) { /* jim: ob-havo ko'rinmaydi, sahifa ishlayveradi */ }
    finally { clearTimeout(t); ketyapti = false; chiz(); }
  }

  function oyna() {
    const h = hozir(); if (!h) return;
    UI.modal({ sarl: JOY, html: `<div class="obh-oyna">${rasm(h.rasm)}<div><b>${h.t}</b><span>${esc(h.matn)}</span></div></div>
      <p class="obh-manba">Shu soat uchun prognoz. Manba: <a href="https://www.met.no/en" target="_blank" rel="noopener">MET Norway</a>, <a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noopener">CC BY 4.0</a></p>` });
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
