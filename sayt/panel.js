/* NAMUNA: pastdagi boshqaruv paneli (bayram, payt, kim ko'rayapti). Saytga chiqmaydi. */
if (window.top !== window && !window.DA_MINI) document.documentElement.classList.add("ichki");
(function () {
  const T = [["yangiyil", "Yangi yil", [2027, 1, 1], [2026, 12, 24], [2027, 1, 10]], ["vatan", "Vatan himoyachilari", [2027, 1, 14], [2027, 1, 11], [2027, 1, 18]], ["ayollar", "8-mart", [2027, 3, 8], [2027, 3, 3]], ["navroz", "Navro'z", [2027, 3, 21], [2027, 3, 16]],
    ["xotira", "Xotira va qadrlash", [2027, 5, 9], [2027, 5, 4]], ["mustaqil", "Mustaqillik", [2027, 9, 1], [2027, 8, 27]], ["ustoz", "Ustozlar kuni", [2027, 10, 1], [2027, 9, 26]], ["konst", "Konstitutsiya", [2027, 12, 8], [2027, 12, 3]], ["oddiy", "Oddiy kun", [2027, 2, 10], [2027, 2, 10]]];
  const S = { b: 0, payt: "oldin" };
  setInterval(() => document.querySelectorAll('input[type=password], .auth input, .auth button[type=submit]').forEach(x => { if (!x.disabled) { x.disabled = true; if (x.placeholder !== undefined) x.placeholder = 'namuna, yozilmaydi'; } }), 200);   // namunaga parol yozilmaydi
  API.pinVaqt = () => Date.now();   // namunada PIN so'ralmaydi
  const qoy = () => { const t = T[S.b], d = S.payt === "kuni" ? t[2] : t[3]; NAMUNA.ot(d[0], d[1], d[2], 9, 20); };
  const h = (location.hash.slice(1) || "").split("-"); if (h[0]) { const i = T.findIndex(t => t[0] === h[0]); if (i >= 0) S.b = i; if (h[1] === "kuni") S.payt = "kuni"; if (h[2]) NAMUNA.rol = h[2]; try { if (h[3] === "tun") localStorage.setItem("da_tema", "dark"); else localStorage.removeItem("da_tema"); } catch (e) { } try { history.replaceState(null, "", location.pathname + location.search); } catch (e) { } }
  qoy();
  const chiz = () => {
    let p = document.getElementById("npanel"); if (!p) { p = document.createElement("div"); p.id = "npanel"; document.documentElement.appendChild(p); }
    p.innerHTML = `<b>Namuna</b><select id="nb" aria-label="Bayram">${T.map((t, i) => `<option value="${i}" ${i === S.b ? "selected" : ""}>${t[1]}</option>`).join("")}</select>
      <span class="ng"><button data-p="oldin" aria-pressed="${S.payt === "oldin"}">Oldindan</button><button data-p="kuni" aria-pressed="${S.payt === "kuni"}">Bayram kuni</button></span>
      <select id="nr" aria-label="Kim ko'rayapti">${[["admin", "Admin"], ["oqituvchi", "O'qituvchi"], ["kassir", "Kassir"], ["ota", "Ota-ona (Telegram)"], ["kirish", "Kirish ekrani"]].map(r => `<option value="${r[0]}" ${NAMUNA.rol === r[0] ? "selected" : ""}>${r[1]}</option>`).join("")}</select>`;
    p.querySelector("#nb").onchange = e => { S.b = +e.target.value; yangila(); };
    p.querySelector("#nr").onchange = e => { NAMUNA.rol = e.target.value; yangila(); };
    p.querySelectorAll("[data-p]").forEach(b => b.onclick = () => { S.payt = b.dataset.p; yangila(); });
  };
  const ota = () => { let f = document.getElementById("nota"); if (NAMUNA.rol !== "ota") { if (f) f.remove(); return; } if (f) f.remove(); f = document.createElement("div"); f.id = "nota"; f.innerHTML = `<iframe title="Ota-ona bo'limi" src="ota.html#${T[S.b][0]}-${S.payt}"></iframe>`; document.documentElement.appendChild(f); };
  function yangila() { qoy(); API.keshTozala(); (window.Bayram&&Bayram.chiz()); chiz(); ota(); if (NAMUNA.rol !== "ota") App.boshla(); }
  API.keshTozala();
  if (NAMUNA.rol === "ota") ota();
  (window.Bayram&&Bayram.chiz()); chiz();
  // boshla() birinchi marta sessiyani o'qiydi, keyin rol almashsa ham qayta o'qilsin
  const eski = App.boshla; App.boshla = async () => { await API.tayyor(); return eski(); };
})();
