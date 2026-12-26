/* UI yordamchilari: belgilar, format, modal, xabar, diagramma */
(function () {
  const esc = s => String(s == null ? "" : s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const P = {
    home: '<path d="M3 10.5 12 3l9 7.5"/><path d="M5 9.5V21h14V9.5"/><path d="M9.5 21v-6h5v6"/>',
    users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c.8-3.6 3.4-5.5 6.5-5.5s5.7 1.9 6.5 5.5"/><path d="M16 4.6a3.5 3.5 0 0 1 0 6.8"/><path d="M18 14.8c1.9.7 3.1 2.4 3.5 5.2"/>',
    group: '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="M8 10h8M8 14h5"/>',
    cal: '<rect x="3" y="4.5" width="18" height="16.5" rx="3"/><path d="M8 2.5v4M16 2.5v4M3 10h18"/><path d="m9 15 2 2 4-4"/>',
    grad: '<path d="m2 9 10-5 10 5-10 5z"/><path d="M6 11v5c3 2.5 9 2.5 12 0v-5"/>',
    bank: '<path d="M3 9 12 4l9 5"/><path d="M5 10v8M9.5 10v8M14.5 10v8M19 10v8M3 21h18"/>',
    wallet: '<rect x="3" y="6" width="18" height="14" rx="3"/><path d="M3 10h18M16 15h2"/><path d="M6 6V4.5h11V6"/>',
    alert: '<path d="M12 3 2 20h20z"/><path d="M12 10v4M12 17.5v.01"/>',
    chart: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    teacher: '<circle cx="12" cy="7.5" r="3.5"/><path d="M5 21c.8-4 3.6-6.5 7-6.5s6.2 2.5 7 6.5"/>',
    shield: '<path d="M12 3 4 6v6c0 4.5 3.4 8 8 9 4.6-1 8-4.5 8-9V6z"/><path d="m9 12 2 2 4-4"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M4.2 4.2l2.1 2.1M17.7 17.7l2.1 2.1M2 12h3M19 12h3M4.2 19.8l2.1-2.1M17.7 6.3l2.1-2.1"/>',
    log: '<path d="M7 3h8l4 4v14H7z"/><path d="M15 3v4h4M10 12h6M10 16h6"/>',
    user: '<circle cx="12" cy="8" r="4"/><path d="M4 21c1-4.5 4.2-7 8-7s7 2.5 8 7"/>',
    search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
    refresh: '<path d="M20 11a8 8 0 1 0-2.3 5.7"/><path d="M20 4v7h-7"/>',
    moon: '<path d="M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5 19 19M5 19l1.5-1.5M17.5 6.5 19 5"/>',
    menu: '<path d="M4 7h16M4 12h16M4 17h16"/>',
    x: '<path d="M6 6l12 12M18 6 6 18"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    chev: '<path d="m9 6 6 6-6 6"/>',
    left: '<path d="m15 6-6 6 6 6"/>',
    down: '<path d="m6 9 6 6 6-6"/>',
    trend: '<path d="m3 7 6 6 4-4 8 8"/><path d="M21 12v5h-5"/>',
    up: '<path d="m3 17 6-6 4 4 8-8"/><path d="M21 12V7h-5"/>',
    check: '<path d="m5 12 5 5 9-10"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    phone: '<path d="M5 3h4l2 5-2.5 1.5a11 11 0 0 0 6 6L16 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 5a2 2 0 0 1 2-2z"/>',
    out: '<path d="M15 4h4v16h-4"/><path d="M10 8l-4 4 4 4M6 12h10"/>',
    lock: '<rect x="4" y="10" width="16" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>',
    piggy: '<path d="M4 12a7 6 0 0 1 13-3h2l-1 3 2 1v3h-2a7 7 0 0 1-3 3v2h-3v-1.5a8 8 0 0 1-2 0V21H7v-2.5A6 6 0 0 1 4 12z"/><circle cx="15" cy="11" r=".5"/>',
    edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
    test: '<path d="M8 3h8v4H8z"/><path d="M6 5H4v16h16V5h-2"/><path d="m8 14 2 2 5-5"/>',
    barmoq: '<path d="M6.5 5.2A9 9 0 0 1 21 12c0 1.5-.1 3-.4 4.4"/><path d="M3.3 9.5A9 9 0 0 0 3 12c0 1.2-.2 2.3-.6 3.4"/><path d="M12 11.5c0 3.6-.8 6.7-2.5 9.5"/><path d="M8.4 13.5a3.7 3.7 0 0 1-.1-1.5 3.75 3.75 0 0 1 7.5 0c0 1.2-.1 2.4-.2 3.5"/><path d="M5.6 19.5c1-1.9 1.5-3.8 1.7-6"/><path d="M14.8 19c-.2.9-.5 1.7-.9 2.5"/><path d="M18.9 19.5c-.1.5-.2.9-.4 1.3"/>',
    eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    collapse: '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="M9 4v16M15 10l-2 2 2 2"/>',
    bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
    download: '<path d="M12 3v12"/><path d="m7 10 5 5 5-5"/><path d="M4 17v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2"/>',
    star: '<path d="m12 3 2.7 5.6 6.1.8-4.5 4.2 1.1 6.1L12 16.8l-5.4 2.9 1.1-6.1L3.2 9.4l6.1-.8z"/>',
    rocket: '<path d="M5 15c-1.5 1.5-2 4-2 6 2 0 4.5-.5 6-2"/><path d="M14 4c3-1 6-1 6-1s0 3-1 6l-7 7-5-5z"/><circle cx="15" cy="9" r="1.5"/>',
    bot: '<path d="M21 4 3 11l6 2.5L11 20l3.5-4.5L19 19z"/><path d="m9 13.5 7-5"/>'
  };
  const ic = (n, cls) => `<svg class="i ${cls || ""}" viewBox="0 0 24 24" aria-hidden="true">${P[n] || ""}</svg>`;

  // Summalar jadvalda MING so'mda: 200 → "200 000 so'm"
  const ming = n => Math.round(Number(n) || 0).toLocaleString("ru-RU").replace(/ |,/g, " ");
  const som = (n, birlik) => `${ming(Number(n) || 0)}${birlik === false ? "" : " so'm"}`;
  const OYLAR = ["Yanvar", "Fevral", "Mart", "Aprel", "May", "Iyun", "Iyul", "Avgust", "Sentabr", "Oktabr", "Noyabr", "Dekabr"];
  const oyNomi = k => { if (!k) return ""; const [y, m] = String(k).split("-"); return `${OYLAR[Number(m) - 1] || m} ${y}`; };
  const sana = k => { if (!k) return ""; const s = String(k).slice(0, 10).split("-"); return s.length === 3 ? `${s[2]}.${s[1]}.${s[0]}` : String(k); };
  const KUN = ["Yakshanba", "Dushanba", "Seshanba", "Chorshanba", "Payshanba", "Juma", "Shanba"];
  const KUNQ = ["Ya", "Du", "Se", "Ch", "Pa", "Ju", "Sh"];
  const foiz = x => typeof x === "number" ? Math.round(x * 100) + "%" : "—";
  const bosh = s => String(s || "?").trim().split(/\s+/).slice(0, 2).map(x => x[0] || "").join("").toUpperCase();
  const bugunK = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; };
  const TOLOV = { toladi: ['green', "To'ladi"], qarz: ['red', "Qarz"], reestr: ['violet', "Reestr"], kut: ['amber', "Qarzi tasdiq kutmoqda"], zarar: ['gray', "Zararga o'tgan"] };
  const tolovPill = t => { const x = TOLOV[t] || ['gray', t]; return `<span class="pill ${x[0]}">${x[1]}</span>`; };

  function toast(matn, tur) {
    let w = document.querySelector(".toasts");
    if (!w) { w = document.createElement("div"); w.className = "toasts"; document.body.appendChild(w); }
    const t = document.createElement("div");
    t.className = "toast " + (tur || "");
    t.textContent = matn;
    w.appendChild(t);
    setTimeout(() => t.remove(), tur === "err" ? 6000 : 3200);
  }

  // modal({ sarl, html, tugmalar: [{ matn, cls, f }] }) → { el, yop }
  function modal(o) {
    const bg = document.createElement("div");
    bg.className = "modal-bg";
    bg.innerHTML = `<div class="modal ${o.cls || ""}" role="dialog" aria-modal="true">
      ${o.sarl ? `<div class="modal-h"><h3>${esc(o.sarl)}</h3><button class="ibtn" data-yop aria-label="Yopish">${ic("x")}</button></div>` : ""}
      <div class="modal-b">${o.html || ""}</div>
      ${o.tugmalar ? `<div class="modal-f">${o.tugmalar.map((b, i) => `<button class="btn ${b.cls || ""}" data-b="${i}">${b.matn}</button>`).join("")}</div>` : ""}
    </div>`;
    const yop = () => { bg.remove(); document.removeEventListener("keydown", esc_); if (o.yopildi) o.yopildi(); };
    const esc_ = e => { if (e.key === "Escape") yop(); };
    bg.addEventListener("mousedown", e => { if (e.target === bg) yop(); });
    bg.querySelectorAll("[data-yop]").forEach(b => b.onclick = yop);
    (o.tugmalar || []).forEach((b, i) => {
      const el = bg.querySelector(`[data-b="${i}"]`);
      el.onclick = async () => {
        if (!b.f) return yop();
        el.disabled = true; const eski = el.innerHTML; el.innerHTML = `<span class="spin"></span>`;
        try { const r = await b.f(bg); if (r !== false) yop(); }
        catch (e) { toast(e.message, "err"); }
        finally { el.disabled = false; el.innerHTML = eski; }
      };
    });
    document.addEventListener("keydown", esc_);
    document.body.appendChild(bg);
    const pn = bg.querySelector("#amPin"), f = bg.querySelector("input, select, textarea");
    if (pn) pn.onkeydown = e => { const b = bg.querySelector(".modal-f .pri"); if (e.key === "Enter" && b && !b.disabled) b.click(); };
    if (f && !o.fokussiz) setTimeout(() => f.focus(), 30);
    return { el: bg, yop };
  }
  // Muhim amalda PIN qayta so'raladi: maydon va uni yuborish (xato bo'lsa — maydon ostida yoziladi, oyna yopilmaydi)
  const pinMaydon = () => `<div class="fld" style="margin-top:14px;max-width:260px"><label for="amPin">PIN kodingiz</label><input class="inp pin-inp" id="amPin" type="password" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" maxlength="20"><span class="small" id="amPinX" style="color:var(--red)"></span></div>`;
  async function pinBilan(m, yubor) {
    const i = m.querySelector("#amPin"), x = m.querySelector("#amPinX");
    x.textContent = "";
    if (!/^\S{4,20}$/.test(i.value)) { x.textContent = "PIN kodni yozing"; i.focus(); return null; }
    try { return await yubor(i.value); }
    catch (e) { if (e.kod !== "PIN_XATO") throw e; i.value = ""; x.textContent = e.message; i.focus(); return null; }
  }
  // Tasdiqlash oynasi PIN bilan: yubor(pin, oyna) muvaffaqiyatli tugasa javobi qaytadi, yopilsa — null
  const pinTasdiq = o => new Promise(res => {
    let r = null;
    modal({ sarl: o.sarl || "Tasdiqlang", html: o.html + pinMaydon(), yopildi: () => res(r),
      tugmalar: [{ matn: "Yopish" }, { matn: o.ha || "Tasdiqlash", cls: "pri", f: async m => { if (o.tekshir) o.tekshir(m); r = await pinBilan(m, pin => o.yubor(pin, m)); return !!r; } }] });
  });
  const farq = (a, b, f) => a === b ? `<span class="muted">${f(a)}</span>` : `<span style="white-space:nowrap"><span class="muted" style="text-decoration:line-through">${f(a)}</span> <b>${f(b)}</b></span>`;   // eski → yangi
  function tasdiq(matn, ha) {
    return new Promise(res => modal({ sarl: "Tasdiqlang", html: `<p style="margin:0">${matn}</p>`, tugmalar: [{ matn: "Bekor" , f: () => res(false) }, { matn: ha || "Ha", cls: "pri", f: () => res(true) }], yopildi: () => res(false) }));
  }
  // Yozilgan summa → butun son: "200 000", "200.000", "200,000" ham 200000. Tushunarsiz bo'lsa — xato (jim 0 / 200 bo'lib ketmaydi)
  const pul = v => {
    const s = String(v == null ? "" : v).replace(/[\s\u00a0\u202f]/g, "");
    if (s === "") return "";
    if (/^-?\d{1,3}([.,]\d{3})+$/.test(s)) return Number(s.replace(/[.,]/g, ""));
    if (/^-?\d+$/.test(s)) return Number(s);
    throw new Error(`Summa tushunarsiz: «${v}». Faqat raqam bilan yozing, masalan 200000`);
  };
  // Pul yoziladigan so'rovga takrorlanmas kalit: internet uzilib qayta bosilsa, baza ikkinchi marta yozmaydi (52-qism).
  // Bitta oynada shu ma'lumot — shu kalit; summa yoki boshqa maydon o'zgarsa — yangi kalit
  const amalKalit = (oyna, p) => {
    if (!oyna.kalit) oyna.kalit = window.crypto && crypto.randomUUID ? crypto.randomUUID() : Date.now().toString(36) + Math.random().toString(36).slice(2, 12);
    let h = 5381; for (const c of JSON.stringify(p)) h = ((h << 5) + h + c.charCodeAt(0)) >>> 0;
    return Object.assign({}, p, { amalKalit: oyna.kalit + "-" + h.toString(36) });
  };
  const qiy = (el, sel) => { const x = el.querySelector(sel); return x ? (x.type === "checkbox" ? x.checked : x.value.trim()) : ""; };

  // Chiziqli diagramma: seriyalar [{ nom, rang, nuqta: [{x, y}], uzuq }]
  function chiziq(o) {
    const W = 760, H = o.h || 240, pl = 8, pr = 8, pt = 12, pb = 26;
    const maxX = o.maxX || 1, all = o.seriya.flatMap(s => s.nuqta.map(n => n.y));
    const maxY = Math.max(1, ...all) * 1.08, minY = 0;
    const X = x => pl + (x - 1) / Math.max(maxX - 1, 1) * (W - pl - pr), Y = y => pt + (1 - (y - minY) / (maxY - minY)) * (H - pt - pb);
    const set = [];
    for (let i = 0; i <= 4; i++) { const y = pt + i * (H - pt - pb) / 4; set.push(`<line x1="${pl}" x2="${W - pr}" y1="${y}" y2="${y}" stroke="var(--line2)"/>`); }
    const xt = (o.xBelgi || []).map(x => `<text x="${X(x)}" y="${H - 6}" text-anchor="middle">${x}</text>`).join("");
    const yo = o.seriya.map(s => {
      if (!s.nuqta.length) return "";
      const d = s.nuqta.map((n, i) => `${i ? "L" : "M"}${X(n.x).toFixed(1)},${Y(n.y).toFixed(1)}`).join(" ");
      const ox = s.nuqta[s.nuqta.length - 1];
      return `<path d="${d}" fill="none" stroke="${s.rang}" stroke-width="2.4" ${s.uzuq ? 'stroke-dasharray="5 5"' : ""} stroke-linejoin="round"/>` +
        `<circle cx="${X(ox.x)}" cy="${Y(ox.y)}" r="4" fill="${s.rang}"><title>${esc(s.nom)}: ${esc(o.fmt ? o.fmt(ox.y) : ox.y)}</title></circle>`;
    }).join("");
    return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(o.aria || "Diagramma")}">${set.join("")}${xt}${yo}</svg>`;
  }
  // Ustunli diagramma (kunlik tushum)
  function ustun(qiymat, o) {
    o = o || {};
    const W = 760, H = o.h || 160, pb = 22, pt = 8, n = qiymat.length, mx = Math.max(1, ...qiymat);
    const w = (W - 8) / n;
    const b = qiymat.map((v, i) => {
      const h = v / mx * (H - pt - pb);
      return `<rect x="${4 + i * w + w * .18}" y="${H - pb - h}" width="${w * .64}" height="${Math.max(h, v ? 2 : 0)}" rx="3" fill="${o.rang || "var(--blue)"}"><title>${i + 1}: ${esc(o.fmt ? o.fmt(v) : v)}</title></rect>`;
    }).join("");
    const t = qiymat.map((v, i) => (i + 1) % 5 === 0 || i === 0 ? `<text x="${4 + i * w + w / 2}" y="${H - 6}" text-anchor="middle">${i + 1}</text>` : "").join("");
    return `<svg class="chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(o.aria || "Ustunli diagramma")}"><line x1="0" x2="${W}" y1="${H - pb}" y2="${H - pb}" stroke="var(--line)"/>${b}${t}</svg>`;
  }

  // nisbiy vaqt: bugun 14:35 · kecha 14:35 · 28.11.2026 14:35
  const vaqtN = v => {
    if (!v) return "";
    const t = new Date(v), h = new Date(), hm = t.toLocaleTimeString("uz-UZ", { hour: "2-digit", minute: "2-digit" });
    const kun = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime(), farq = Math.round((kun(h) - kun(t)) / 864e5);
    return farq === 0 ? "bugun " + hm : farq === 1 ? "kecha " + hm : `${String(t.getDate()).padStart(2, "0")}.${String(t.getMonth() + 1).padStart(2, "0")}.${t.getFullYear()} ${hm}`;
  };
  // Yuklanish belgisi: so'rov 0,25 soniyadan uzoq kutilsa yuqorida chiziq, saqlashda «Saqlanmoqda…» yozuvi ham chiqadi; 8 soniyadan oshsa sababi yoziladi.
  // Hech narsani to'smaydi (bosib bo'lmaydi) va API.onKutish ro'yxati bo'shashi bilan o'zi yo'qoladi
  let yukT = 0;
  function yuklanish(q) {
    clearTimeout(yukT);
    let b = document.getElementById("yuk");
    if (!q.size) { if (b) b.className = "yuk"; return; }
    const eng = Math.min(...Array.from(q, x => x.t)), o = Date.now() - eng;
    if (o < 250) { yukT = setTimeout(() => yuklanish(q), 255 - o); return; }
    if (!b) { b = document.createElement("div"); b.id = "yuk"; b.setAttribute("role", "status"); b.innerHTML = `<i></i><span><b class="spin"></b><em></em></span>`; document.documentElement.appendChild(b); void b.offsetWidth; }
    const tur = Array.from(q, x => x.tur).find(Boolean), sekin = o > 8000;
    b.querySelector("em").textContent = (tur === "saqlash" ? "Saqlanmoqda…" : tur === "hisob" ? "Hisoblanmoqda…" : "Yuklanmoqda…") + (sekin ? " Internet sekin, kutib turing" : "");
    b.className = "yuk on" + (tur || sekin ? " yozuv" : "");
    if (!sekin) yukT = setTimeout(() => yuklanish(q), 8050 - o);
  }
  if (window.API) API.onKutish = yuklanish;

  window.UI = { pul, amalKalit, vaqtN, esc, ic, som, ming, oyNomi, sana, KUN, KUNQ, OYLAR, foiz, bosh, bugunK, tolovPill, toast, pinMaydon, pinBilan, pinTasdiq, farq, modal, tasdiq, qiy, chiziq, ustun };
})();
