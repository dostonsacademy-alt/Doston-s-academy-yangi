/* Ilova qobig'i: kirish, PIN qulfi, menyu, yo'naltirish (router), qidiruv */
(function () {
  const { esc, ic, toast, modal } = UI;
  const App = window.App = { men: null, sahifalar: {}, joriyYol: "" };

  // ---------------------------------------------------------------- Mavzu (tun / kun)
  const tema = () => document.documentElement.getAttribute("data-theme") || (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
  function temaQoy(t) { if (t) document.documentElement.setAttribute("data-theme", t); else document.documentElement.removeAttribute("data-theme"); API.LS.set("da_tema", t || null); }
  temaQoy(API.LS.get("da_tema"));
  App.temaAlmashtir = () => { temaQoy(tema() === "dark" ? "light" : "dark"); const b = document.getElementById("temaBtn"); if (b) b.innerHTML = ic(tema() === "dark" ? "sun" : "moon"); };

  // ---------------------------------------------------------------- Tanlangan oy (yuqorida)
  Object.defineProperty(App, "oy", { get() {
    const m = App.men, v = API.LS.get("da_oy");
    if (!m || !m.oylar) return v || "";
    return m.oylar.includes(v) ? v : m.joriy;
  } });
  // Kelajak edu oxirgi sinxron vaqti (yuqori panel) — sahifalar yangisini olganda yangilanadi
  App.kelajakVaqt = v => { if (!App.men || v === undefined) return; App.men.kelajakSinx = v; const c = document.querySelector("#kelajakChip span"); if (c) c.textContent = "Kelajak: " + (v ? UI.vaqtN(v) : "hali yo'q");
    const b = document.querySelector(".kelajak-bosh .kv"); if (b) b.textContent = "Kelajak edu: " + (v ? UI.vaqtN(v) : "hali yo'q"); };
  // ---------------------------------------------------------------- Qizil belgilar (66-qism)
  // j — bazadan: bildirishnoma (o'qilmagan xabarlar soni), qizil (ko'rilishi kerak bo'lgan bo'limlar: menyu nomi), sorovSoni.
  // «Xabarlar» o'qilmagan xabar bo'lsa, bo'lim esa unga oid eslatma kelib hali ochilmagan bo'lsa qizaradi. Telefonda menyu yopiq turadi: nuqta menyu tugmasida
  const xabarlimi = m => !m.kassir && !API.MINI && (!m.sifatida || m.sifatida === m.foy.ism);   // admin boshqa ustoz ko'rinishida bo'lsa — yo'q
  const bolimNomi = h => h === "#/" ? "bosh" : h.slice(2);
  const qizilmi = h => xabarlimi(App.men) && (h === "#/xabarlar" ? (App.men.bildirishnoma || 0) > 0 : (App.men.qizil || []).includes(bolimNomi(h)));
  // Xabarlar ichidagi bo'lim (filtr): shu turdagi xabar kelib, o'sha bo'limda hali ko'rilmagan. «Hammasi» qizarmaydi
  App.tabQizil = k => !!k && ((App.men && App.men.tablar) || []).some(t => t.startsWith(k));
  App.belgilar = j => {
    const m = App.men;
    if (!m || !j) return;
    ["bildirishnoma", "qizil", "tablar", "sorovSoni"].forEach(k => { if (j[k] !== undefined) m[k] = j[k]; });
    document.querySelectorAll("[data-tab]").forEach(a => a.classList.toggle("qiz", App.tabQizil(a.dataset.tab)));
    if (!xabarlimi(m)) return;
    const n = m.bildirishnoma || 0, b = document.querySelector("#qongiroq .nishon");
    if (b) { b.textContent = n > 99 ? "99+" : n || ""; b.hidden = !n; }
    let bor = false;
    document.querySelectorAll(".nav a[data-h]").forEach(a => {
      const h = a.dataset.h, q = qizilmi(h), son = h === "#/xabarlar" ? n : h === "#/sorovlar" ? m.sorovSoni || 0 : null;
      if (son !== null) { let c = a.querySelector(".cnt"); if (!c && son) { c = document.createElement("span"); c.className = "cnt"; a.appendChild(c); } if (c) { c.textContent = son || ""; c.hidden = !son; } }
      a.classList.toggle("qiz", q); bor = bor || q;
      if (q) a.title = h === "#/xabarlar" ? "O'qilmagan xabar bor" : "Ko'rib qo'yish kerak"; else a.removeAttribute("title");
    });
    const bg = document.getElementById("burger");
    if (bg) { bg.classList.toggle("qiz", bor); bg.setAttribute("aria-label", bor ? "Menyu: ko'rilmagan xabar yoki ish bor" : "Menyu"); }
  };
  let belgiV = 0;   // oxirgi marta qachon so'ralgani
  async function belgiSora(p) {
    const m = App.men;
    if (!m || !xabarlimi(m) || !document.getElementById("qongiroq")) return;
    belgiV = Date.now();
    try { const j = await API.soro("belgilar", p || {}, { jim: true }); if (App.men && App.men.foy.login === m.foy.login && (App.men.sifatida || "") === (m.sifatida || "")) App.belgilar(j); } catch (e) { /* jim: keyingi safar */ }
  }
  setInterval(() => { if (!document.hidden && !pinVada) belgiSora(); }, 180000);
  document.addEventListener("visibilitychange", () => { if (!document.hidden && !pinVada && Date.now() - belgiV > 60000) belgiSora(); });
  // Biror narsa saqlandi (davomat belgilandi, so'rov hal bo'ldi…): kutayotgan ish shu bilan bitgan bo'lsa, qizili darrov o'chsin
  let belgiT = 0;
  API.onSaqlandi = () => { const m = App.men; if (!m || !(m.bildirishnoma || (m.qizil || []).length)) return; clearTimeout(belgiT); belgiT = setTimeout(belgiSora, 1500); };
  // Bo'lim ochilib, ekranga chiqdi: qizili o'chadi. Boshqa o'tishlarda belgilar vaqti-vaqti bilan yangilanadi (masalan davomat belgilangach)
  function korildi(h) {
    const b = bolimNomi(h), q = (App.men && App.men.qizil) || [];
    if (h !== "#/xabarlar" && qizilmi(h)) { App.belgilar({ qizil: q.filter(x => x !== b) }); belgiSora({ korildi: b }); }
    else if (Date.now() - belgiV > 30000) belgiSora();
  }
  App.yopiqmi = oy => !!(App.men && (App.men.yopiq || []).includes(oy));
  App.oyQoy = v => {
    API.LS.set("da_oy", v && App.men && v !== App.men.joriy ? v : null);
    const s = document.getElementById("oyTanl"); if (s) { s.value = App.oy; s.closest(".oytanl").classList.toggle("on", App.oy !== App.men.joriy); }
    if (App.yol().q.oy) { const y = App.yol(); location.hash = y.h + (y.arg.length ? "/" + y.arg.map(encodeURIComponent).join("/") : ""); } else route();
  };
  const oyTanlov = m => m.kassir || !m.oylar ? "" : `<label class="sifat oytanl ${App.oy !== m.joriy ? "on" : ""}" title="Qaysi oy ma'lumotlari ko'rsatilsin">${ic("cal")}<select id="oyTanl">${m.oylar.slice().reverse().map(o => `<option value="${o}" ${o === App.oy ? "selected" : ""}>${UI.oyNomi(o)}${(m.yopiq || []).includes(o) ? " 🔒" : ""}</option>`).join("")}</select></label>`;

  const markaz = () => (App.men && App.men.markaz) || (window.DA_CONFIG || {}).MARKAZ || "Doston's Academy";
  const logo = katta => katta ? `<img class="logo katta" src="img/logo.png" alt="Doston's Academy">` : `<img class="logo" src="img/belgi.png" alt="Doston's Academy">`;

  // ---------------------------------------------------------------- Kirish
  function kirishEkran(xabar) {
    App.men = null; pinVada = null;   // ochiq turgan PIN oynasi ham yopiladi
    document.body.innerHTML = `<div class="auth"><form class="box" autocomplete="on">
      ${logo(1)}
      <h2>${esc(markaz())}</h2><p class="s">Boshqaruv paneliga kirish</p>
      <div id="otpJ"></div>
      <div class="stack">
        <div class="fld"><label for="l">Login</label><input class="inp" id="l" name="username" autocomplete="username" required autocapitalize="none"></div>
        <div class="fld"><label for="p">Parol</label><input class="inp" id="p" name="password" type="password" autocomplete="current-password" required></div>
        <div class="err-t" id="e">${esc(xabar || "")}</div>
        <button class="btn pri" style="width:100%;height:46px" type="submit">Kirish</button>
        <button class="btn pwa-ornat" style="width:100%;height:42px" type="button">${ic("download")} Ilovani o'rnatish</button>
      </div></form></div>`;
    const f = document.querySelector("form");
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button[type=submit]"), e = f.querySelector("#e");
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        const j = await API.kirish(f.l.value.trim(), f.p.value);
        if (j.pinOrnat) await pinEkran("PIN_ORNAT");
        await boshla();
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Kirish"; }
    };
    if (window.Otpechatka) Otpechatka.tugma(f.querySelector("#otpJ"), Otpechatka.NOMI + " bilan kirish", async j => { if (j.pinOrnat) await pinEkran("PIN_ORNAT"); await boshla(); }, m => { f.querySelector("#e").textContent = m; });
    if (API.LS.get("da_otp") !== "1") setTimeout(() => f.l.focus(), 50);   // tugma bor bo'lsa klaviatura uni yopib qo'ymasin
  }

  // ---------------------------------------------------------------- PIN qulfi
  let pinVada = null;
  function pinEkran(kod) {
    if (pinVada) return pinVada.p;
    let res;
    const p = new Promise(r => { res = r; });
    pinVada = { p };
    const ornat = kod === "PIN_ORNAT";
    const el = document.createElement("div");
    el.className = "auth";
    el.style.cssText = "position:fixed;inset:0;z-index:100";
    el.innerHTML = `<form class="box" autocomplete="off" style="text-align:center">
        <div style="display:flex;justify-content:center">${logo(1)}</div>
        <h2>${ornat ? "Yangi PIN o'rnating" : "PIN kodni kiriting"}</h2>
        <p class="s" style="margin:0 0 14px">${ornat ? "4–20 ta belgi: harf va raqam. Har safar kirishda shu PIN so'raladi" : `Xavfsizlik uchun har ${(App.men && App.men.pinDaqiqa) || 60} daqiqada so'raladi`}</p>
        <div id="otpP"></div>
        <div class="stack" style="text-align:left">
          <div class="fld"><label for="pin1">${ornat ? "Yangi PIN" : "PIN"}</label>
            <div style="position:relative"><input class="inp pin-inp" id="pin1" type="password" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" maxlength="20" required>
              <button type="button" class="ibtn" id="pinKoz" aria-label="Ko'rsatish" style="position:absolute;right:4px;top:50%;transform:translateY(-50%);width:36px;height:36px">${ic("eye")}</button></div></div>
          ${ornat ? `<div class="fld"><label for="pin2">PIN ni yana bir bor</label><input class="inp pin-inp" id="pin2" type="password" autocomplete="off" autocapitalize="none" autocorrect="off" spellcheck="false" maxlength="20" required></div>` : ""}
          <div class="err-t" id="pinX"></div>
          <button class="btn pri" type="submit" style="width:100%;height:46px">${ornat ? "O'rnatish" : "Kirish"}</button>
        </div>
        <p style="margin:18px 0 0"><a href="#" id="pinChiq">${App.men && App.men.foy ? esc(App.men.foy.ism) + " emasmisiz? " : ""}Chiqish</a></p></form>`;
    const f = el.querySelector("form"), i1 = el.querySelector("#pin1"), i2 = el.querySelector("#pin2"), x = el.querySelector("#pinX"), b = f.querySelector("button[type=submit]");
    const xato = m => { x.textContent = m || ""; if (m) { f.classList.remove("shake"); void f.offsetWidth; f.classList.add("shake"); } };
    const tugadi = () => { el.remove(); pinVada = null; res(); };
    el.querySelector("#pinKoz").onclick = () => { const t = i1.type === "password" ? "text" : "password"; i1.type = t; if (i2) i2.type = t; i1.focus(); };
    el.querySelector("#pinChiq").onclick = e => { e.preventDefault(); el.remove(); pinVada = null; API.chiqish(); };
    f.onsubmit = async e => {
      e.preventDefault();
      const pin = i1.value;
      if (!/^\S{4,20}$/.test(pin)) { xato("PIN 4 tadan 20 tagacha belgi bo'lsin (bo'sh joysiz)"); i1.focus(); return; }
      if (ornat && pin !== i2.value) { xato("PIN lar mos kelmadi"); i2.value = ""; i2.focus(); return; }
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; xato("");
      try {
        if (ornat) { await API.pinOrnat(pin); toast("PIN o'rnatildi", "ok"); } else await API.pin(pin);
        tugadi();
      } catch (err) {
        b.disabled = false; b.textContent = ornat ? "O'rnatish" : "Kirish";
        if (err.kod === "KIRISH") { el.remove(); pinVada = null; return; }   // kirish ekrani o'zi chiqadi
        if (err.kod === "PIN_ORNAT" && !ornat) { el.remove(); pinVada = null; pinEkran("PIN_ORNAT").then(res); return; }
        i1.value = ""; if (i2) i2.value = ""; xato(err.message); i1.focus();
      }
    };
    document.body.appendChild(el);
    // Barmoq izi — qulfni ochishning ikkinchi yo'li (yangi PIN o'rnatishda va muhim amallardagi PIN o'rnida emas)
    if (!ornat && window.Otpechatka) Otpechatka.tugma(el.querySelector("#otpP"), Otpechatka.NOMI + " bilan ochish", j => {
      if (j.boshqa) { location.hash = "#/"; location.reload(); return; }   // boshqa xodim kirdi: uning menyusi bilan boshidan ochiladi
      if (j.pinOrnat) { el.remove(); pinVada = null; pinEkran("PIN_ORNAT").then(res); return; }
      if (j.pinHam) { xato("Endi PIN kodni kiriting"); i1.focus(); return; }
      tugadi();
    }, xato);
    if (ornat || API.LS.get("da_otp") !== "1") setTimeout(() => i1.focus(), 50);
    return p;
  }
  App.pinEkran = pinEkran;
  API.pinKerak = kod => pinEkran(kod);
  API.onChiqdi = () => { App.esdaTozala(); kirishEkran(); };

  // Faolsiz turganda ham PIN muddati o'tsa — qulf
  setInterval(() => {
    if (API.MINI || !App.men || pinVada || !API.token) return;
    const m = (App.men.pinDaqiqa || 60) * 60000;
    if (Date.now() - API.pinVaqt() > m) pinEkran("PIN").then(() => route());
  }, 20000);

  // ---------------------------------------------------------------- Menyu
  function menyu() {
    const m = App.men, A = m.admin;
    if (m.kassir) return `<div class="nav-sec">Kassa</div><nav class="nav"><a href="#/tolovlar" data-h="#/tolovlar">${ic("wallet")}<span class="lbl">To'lovlar</span></a></nav>` +
      (API.MINI ? "" : `<div class="nav-sec">Hisob</div><nav class="nav"><a href="#/profil" data-h="#/profil">${ic("user")}<span class="lbl">Profil</span></a></nav>`);
    const s = [["Asosiy", [["#/", "home", "Bosh sahifa"]]]];
    if (A) {
      s.push(["Ma'lumotlar", [["#/guruhlar", "group", "Guruhlar"], ["#/davomat", "cal", "Davomat"], ["#/oquvchilar", "grad", "O'quvchilar"], ["#/reestr", "bank", "Reestr"],
        ["#/tolovlar", "wallet", "To'lovlar"], ["#/qarzdorlar", "alert", "Qarzdorlar"], ["#/hisobotlar", "chart", "Hisobotlar"]]]);
      s.push(["Boshqaruv", API.MINI ? [["#/oqituvchilar", "teacher", "O'qituvchilar"], ["#/sorovlar", "bell", "So'rovlar"]]
        : [["#/oqituvchilar", "teacher", "O'qituvchilar"], ["#/oyyopish", "lock", "Oyni yopish"], ["#/kelajak", "bank", "Kelajak edu"], ["#/xodimlar", "shield", "Xodimlar (login)"], ["#/xabarlar", "bell", "Xabarlar"], ["#/sorovlar", "users", "So'rovlar"], ["#/sozlamalar", "gear", "Sozlamalar"]]]);
      if (!API.MINI) s.push(["Hisob", [["#/profil", "user", "Profil"]]]);
    } else {
      s.push(["Ma'lumotlar", [["#/guruhlar", "group", "Guruhlarim"], ["#/davomat", "cal", "Davomat"], ["#/oquvchilar", "grad", "O'quvchilarim"], ["#/reestr", "bank", "Reestr"], ["#/qarzdorlar", "alert", "To'lov holati"]]]);
      s.push(["Hisob", API.MINI ? [["#/oyligim", "wallet", "Mening oyligim"]] : [["#/oyligim", "wallet", "Mening oyligim"], ["#/profil", "user", "Profil"]]]);
    }
    if (!API.MINI && !A && xabarlimi(m)) s[s.length - 1][1].unshift(["#/xabarlar", "bell", "Xabarlar"]);
    const son = { "#/sorovlar": m.sorovSoni || 0, "#/xabarlar": m.bildirishnoma || 0, "#/oyyopish": (m.oylar || []).filter(o => o !== m.joriy && !(m.yopiq || []).includes(o)).length };
    return s.map(([t, a]) => `<div class="nav-sec">${t}</div><nav class="nav">${a.map(([h, i, l]) => `<a href="${h}" data-h="${h}" class="${qizilmi(h) ? "qiz" : ""}">${ic(i)}<span class="lbl">${l}</span>${son[h] ? `<span class="cnt">${son[h]}</span>` : ""}</a>`).join("")}</nav>`).join("");
  }

  function qobiq() {
    const m = App.men, f = m.foy;
    const yig = API.LS.get("da_yig") === "1";
    document.body.innerHTML = `<div class="app ${yig ? "yigilgan" : ""}">
      <aside class="side">
        <div class="brand">${logo()}<div><b>${esc(markaz())}</b><small>Boshqaruv paneli</small></div></div>
        ${m.menOqt || (m.sifatida && m.sifatida === f.ism) ? `<div class="seg rolseg"><button data-rol="" class="${m.sifatida === f.ism ? "" : "on"}">${ic("shield")} Admin</button><button data-rol="${esc(f.ism)}" class="${m.sifatida === f.ism ? "on" : ""}">${ic("teacher")} O'qituvchi</button></div>` : ""}
        ${menyu()}
        <div class="side-foot">
          <div class="me-card"><span class="av">${esc(UI.bosh(f.ism))}</span><div style="flex:1;min-width:0"><b>${esc(f.ism)}</b><small>${f.rol === "admin" ? (m.sifatida === f.ism ? "O'qituvchi (o'z guruhlari)" : "Administrator") : f.rol === "kassir" ? "Kassir" : "O'qituvchi"}${m.sifatida && m.sifatida !== f.ism ? " · " + esc(m.sifatida) + " sifatida" : ""}</small></div></div>
          <nav class="nav" style="margin-top:8px">${API.MINI ? (App.miniRollar && App.miniRollar() > 1 ? `<a href="#" id="rolBtn">${ic("users")}<span class="lbl">Ota-ona bo'limi</span></a>` : "")
            : `<a href="#" class="pwa-ornat">${ic("download")}<span class="lbl">Ilovani o'rnatish</span></a><a href="#" id="yigBtn">${ic("collapse")}<span class="lbl">Yig'ish</span></a><a href="#" id="bezakBtn" hidden>${ic("star")}<span class="lbl">Bezaklarni o'chirish</span></a><a href="#" id="chiqBtn">${ic("out")}<span class="lbl">Chiqish</span></a>`}</nav>
        </div>
      </aside>
      <div class="scrim"></div>
      <div class="main">
        ${m.sifatida === f.ism ? `<div class="banner ok">${ic("teacher")} Siz <b>o'qituvchi</b> rolidasiz — faqat o'z guruhlaringiz. <a href="#" id="sifatChiq" style="margin-left:auto;font-weight:600">Admin roliga o'tish</a></div>`
          : m.sifatida ? `<div class="banner">${ic("eye")} Siz <b>${esc(m.sifatida)}</b> (o'qituvchi) ko'rinishidasiz. <a href="#" id="sifatChiq" style="margin-left:auto;font-weight:600">Admin ko'rinishiga qaytish</a></div>` : ""}
        <header class="top">
          <button class="ibtn burger" id="burger" aria-label="Menyu">${ic("menu")}</button>
          <div class="search ${m.kassir ? "hidden" : ""}" id="qidir" role="button" tabindex="0">${ic("search")}<span class="lbl">Qidirish: o'quvchi, guruh, sahifa…</span>${API.MINI ? "" : "<kbd>Ctrl K</kbd>"}</div>
          <div class="sp"></div>
          ${oyTanlov(m)}
          ${m.kelajakSinx !== undefined && m.admin ? `<a class="chip" id="kelajakChip" href="#/kelajak" title="Kelajak edu oxirgi yangilanishi (reestr davomati)">${ic("bank")}<span>Kelajak: ${m.kelajakSinx ? UI.vaqtN(m.kelajakSinx) : "hali yo'q"}</span></a>` : ""}
          <span class="chip" id="sinx" title="Ma'lumotlar Supabase bazasidan"><span class="dot"></span><span id="sinxT">Yangilandi</span></span>
          ${f.rol === "admin" ? `<label class="sifat ${m.sifatida ? "on" : ""}" title="O'qituvchi ko'rinishida tekshirish">${ic("eye")}<select id="sifat"><option value="">Admin</option>${m.oqituvchilar.map(o => `<option ${o === m.sifatida ? "selected" : ""}>${esc(o)}</option>`).join("")}</select></label>` : ""}
          ${xabarlimi(m) ? `<a class="ibtn qongiroq" id="qongiroq" href="#/xabarlar" title="Xabarlar" aria-label="Xabarlar">${ic("bell")}<span class="nishon" ${m.bildirishnoma ? "" : "hidden"}>${m.bildirishnoma > 99 ? "99+" : m.bildirishnoma || ""}</span></a>` : ""}
          <button class="ibtn" id="yanBtn" title="Yangilash" aria-label="Yangilash">${ic("refresh")}</button>
          <button class="ibtn hide-m" id="temaBtn" title="Tun / kun" aria-label="Mavzu">${ic(tema() === "dark" ? "sun" : "moon")}</button>
        </header>
        <main class="content" id="sahifa"></main>
      </div></div>`;
    const app = document.querySelector(".app");
    document.getElementById("burger").onclick = () => app.classList.toggle("menu");
    document.querySelector(".scrim").onclick = () => app.classList.remove("menu");
    const yb = document.getElementById("yigBtn"), cb = document.getElementById("chiqBtn"), rb = document.getElementById("rolBtn");
    if (yb) yb.onclick = e => { e.preventDefault(); app.classList.toggle("yigilgan"); API.LS.set("da_yig", app.classList.contains("yigilgan") ? "1" : null); };
    if (cb) cb.onclick = async e => { e.preventDefault(); if (await UI.tasdiq("Tizimdan chiqasizmi?", "Chiqish")) API.chiqish(); };
    if (rb) rb.onclick = e => { e.preventDefault(); App.miniRol("ota"); };
    document.getElementById("temaBtn").onclick = App.temaAlmashtir;
    document.getElementById("yanBtn").onclick = () => { API.keshTozala(); route(); };
    document.getElementById("qidir").onclick = palitra;
    const s = document.getElementById("sifat");
    if (s) s.onchange = () => sifatQoy(s.value);
    const ot = document.getElementById("oyTanl");
    if (ot) ot.onchange = () => App.oyQoy(ot.value);
    document.querySelectorAll("[data-rol]").forEach(b => b.onclick = () => sifatQoy(b.dataset.rol));
    const sc = document.getElementById("sifatChiq");
    if (sc) sc.onclick = e => { e.preventDefault(); sifatQoy(""); };
    App.belgilar({});
    // shu bo'limning o'zida turganda yangi eslatma kelsa — menyudan qayta bosish sahifani yangilaydi va qizilini o'chiradi
    document.querySelectorAll(".nav a[data-h]").forEach(a => a.addEventListener("click", () => { if (a.classList.contains("qiz") && location.hash === a.dataset.h) route(); }));
    sinxYoz();
    if (window.Obhavo) Obhavo.qobiq();
    if (window.Bayram) Bayram.qobiq();
    if (window.Push) Push.qobiq();
  }

  async function sifatQoy(v) {
    API.setSifatida(v);
    try { App.men = await API.soro("men"); } catch (e) { toast(e.message, "err"); API.setSifatida(""); App.men = await API.soro("men"); }
    qobiq(); location.hash = "#/"; route();
  }

  function sinxYoz(vaqt) {
    const t = document.getElementById("sinxT");
    if (!t) return;
    const v = vaqt || (App.men && App.men.yangilandi);
    if (!v) return;
    const d = Math.round((Date.now() - new Date(v).getTime()) / 60000);
    t.textContent = "Yangilandi: " + (d < 1 ? "hozirgina" : d < 60 ? d + " daqiqa oldin" : new Date(v).toLocaleTimeString("uz-UZ", { hour: "2-digit", minute: "2-digit" }));
  }
  App.sinxYoz = sinxYoz;

  // ---------------------------------------------------------------- Router
  function yol() {
    const h = location.hash.replace(/^#/, "") || "/";
    const [p, qs] = h.split("?");
    const q = {};
    (qs || "").split("&").filter(Boolean).forEach(x => { const [k, v] = x.split("="); q[decodeURIComponent(k)] = decodeURIComponent(v || ""); });
    const qism = p.split("/").filter(Boolean).map(decodeURIComponent);
    return { nom: qism[0] || "bosh", arg: qism.slice(1), q, h: "#/" + (qism[0] || "") };
  }
  // Filtr va joy eslab qolinadi (59-qism). Har tarix yozuvi («orqaga» / «oldinga», telefon tugmasi ham) o'z filtri va joyini saqlaydi,
  // menyudan qayta kirilganda esa sahifaning oxirgi filtri turadi. Filtr faqat foydalanuvchi o'zgartirsa yoki «Tozalash» ni bossa o'zgaradi.
  const ESDA = "da_yol", bosh0 = () => ({ e: {}, p: {} });
  let esda = bosh0(), joriyE = null, oldNom = "";
  try { esda = Object.assign(bosh0(), JSON.parse(sessionStorage.getItem(ESDA) || "{}")); } catch (e) { }
  const esdaYoz = () => { try {
    const k = Object.keys(esda.e); k.slice(0, Math.max(k.length - 60, 0)).forEach(x => { if (esda.e[x] !== joriyE) delete esda.e[x]; });
    sessionStorage.setItem(ESDA, JSON.stringify(esda)); } catch (e) { } };
  App.esdaTozala = () => { esda = bosh0(); joriyE = null; oldNom = ""; try { sessionStorage.removeItem(ESDA); } catch (e) { } };
  if ("scrollRestoration" in history) history.scrollRestoration = "manual";
  window.addEventListener("scroll", () => { if (joriyE && joriyE.kut === undefined) joriyE.y = Math.round(window.scrollY); }, { passive: true });
  window.addEventListener("pagehide", esdaYoz);
  document.addEventListener("visibilitychange", () => { if (document.hidden) esdaYoz(); });
  function yozuv(nom) {
    let s = history.state;
    if (!s || !s.k) { s = { k: Date.now().toString(36) + Math.random().toString(36).slice(2, 7), old: oldNom }; history.replaceState(s, "", location.href); }
    oldNom = nom;
    const e = esda.e[s.k] && esda.e[s.k].sf === API.sifatida ? esda.e[s.k] : { y: 0, oy: App.oy, sf: API.sifatida };
    esda.e[s.k] = e;
    return e;
  }
  // Sahifa filtri: bosh — boshlang'ich qiymatlar; havola — filtr havolaning o'zida kelgan (?g=…): u holda sahifaning oxirgi filtri qo'llanmaydi
  App.filtr = (bosh, havola, nom) => {
    const e = joriyE || {}, k = (nom || yol().nom) + "|" + API.sifatida, eski = e.f || (havola ? null : esda.p[k]), f = Object.assign({}, bosh, eski || {});
    if (eski && eski.oyT !== App.oy && "oy" in bosh) f.oy = bosh.oy;   // yuqoridagi oy almashgan
    f.oyT = App.oy; e.f = f; if (!havola) esda.p[k] = f;
    return f;
  };
  App.filtrUnut = () => { delete esda.p[yol().nom + "|" + API.sifatida]; };
  // Kartadagi «orqaga» havolasi: qaysi ro'yxatdan kelingan bo'lsa, o'shanga (filtri va joyi bilan)
  const ORQA = { oquvchilar: "O'quvchilar", qarzdorlar: "Qarzdorlar", tolovlar: "To'lovlar", oynarx: "Oylik narxlar", kelajak: "Kelajak edu", xabarlar: "Xabarlar", jurnal: "Jurnal", reestrjadval: "Reestr davomati", sorovlar: "So'rovlar" };
  App.orqaga = (h, matn) => { const o = ORQA[(history.state || {}).old]; return `<a href="${h}" class="small" ${o ? "data-orqa" : ""}>${ic("left")} ${o || matn}</a>`; };
  document.addEventListener("click", e => { const a = e.target.closest && e.target.closest("[data-orqa]"); if (a && !e.ctrlKey && !e.metaKey && !e.shiftKey) { e.preventDefault(); history.back(); } });

  async function route() {
    const el = document.getElementById("sahifa");
    if (!el || !App.men) return;
    const y = yol(), yz = yozuv(y.nom);
    App.qadam = (App.qadam || 0) + 1;   // har o'tishda oshadi: eski (sekin kelgan) javob yangi sahifa / oy ustiga chizilmasin
    App.joriyYol = location.hash;
    const menyuH = y.nom === "bosh" ? "#/" : y.nom === "jurnal" ? "#/davomat" : y.nom === "oquvchi" ? "#/oquvchilar" : y.h;
    document.querySelectorAll(".nav a[data-h]").forEach(a => a.classList.toggle("on", a.dataset.h === menyuH));
    document.querySelector(".app").classList.remove("menu");
    if (App.men.kassir && !["tolovlar", "profil"].includes(y.nom)) { location.replace("#/tolovlar"); return; }
    // havolada ?oy=... bo'lsa — yuqoridagi tanlov ham shu oyga o'tadi
    if (y.q.oy && (App.men.oylar || []).includes(y.q.oy) && y.q.oy !== App.oy) {
      API.LS.set("da_oy", y.q.oy !== App.men.joriy ? y.q.oy : null);
      const s = document.getElementById("oyTanl"); if (s) { s.value = App.oy; s.closest(".oytanl").classList.toggle("on", App.oy !== App.men.joriy); }
    }
    const f = App.sahifalar[y.nom];
    if (!f) { el.innerHTML = `<div class="empty">Sahifa topilmadi. <a href="#/">Bosh sahifa</a></div>`; return; }
    // qaytganda yoki saqlagandan keyin sahifa joyida qoladi; oy almashsa — boshidan
    const y0 = yz.oy === App.oy ? (yz.kut !== undefined ? yz.kut : yz.y) : 0;
    yz.oy = App.oy; yz.kut = y0; joriyE = yz; App.qaytdi = y0 > 0;
    window.scrollTo(0, 0); esdaYoz();
    const q0 = App.qadam, joyida = () => { window.scrollTo(0, y0); return Math.abs(window.scrollY - y0) < 3; };
    try {
      const ish = f(el, y.arg, y.q);
      if (joyida()) { delete yz.kut; yz.y = y0; }   // keshdan darhol chizildi
      await ish;
      if (q0 === App.qadam) korildi(menyuH);
      if (q0 === App.qadam && yz.kut !== undefined) { joyida(); delete yz.kut; yz.y = Math.round(window.scrollY); }
    } catch (e) {
      if (q0 === App.qadam) delete yz.kut;
      if (e.kod === "KIRISH") return;
      if (App.joriyYol !== location.hash || q0 !== App.qadam) return;
      el.innerHTML = `<div class="card"><div class="empty">${ic("alert")}<p><b>Xato:</b> ${esc(e.message)}</p><button class="btn" onclick="App.route()">Qayta urinish</button></div></div>`;
    }
  }
  App.route = route;
  // «?yangi=1» — oynani bir marta ochadi: saqlangach sahifa yangilanganda qayta ochilmasin
  App.yangiOlib = () => { const h = location.hash.replace(/([?&])yangi=1&?/, "$1").replace(/[?&]$/, ""); history.replaceState(history.state, "", h); App.joriyYol = location.hash; };
  App.qobiq = qobiq;
  App.yol = yol;
  window.addEventListener("hashchange", route);

  // Sahifa yuklash: keshda bo'lsa darhol ko'rsatadi, keyin yangisini oladi
  App.yukla = async (el, amal, p, chiz) => {
    p = Object.assign({}, p || {});
    if (p.oy === undefined || p.oy === "") p.oy = App.oy;
    const kalit = amal + JSON.stringify(p || {}) + API.sifatida, qadam = App.qadam;
    const k = API.kesh(kalit), vaqtsiz = x => JSON.stringify(Object.assign({}, x, { yangilandi: 0 }));   // faqat javob vaqti farq qilsa — qayta chizilmaydi
    if (k) chiz(k); else el.innerHTML = `<div class="loading"><span class="spin"></span> Yuklanmoqda…</div>`;
    const j = await API.soro(amal, p, { kesh: kalit });
    if (qadam !== App.qadam) return null;   // foydalanuvchi boshqa sahifaga yoki boshqa oyga o'tib ketgan
    if (!k || vaqtsiz(k) !== vaqtsiz(j)) chiz(j);
    if (j.yangilandi) sinxYoz(j.yangilandi);
    return j;
  };

  // ---------------------------------------------------------------- Qidiruv (Ctrl K)
  async function palitra() {
    const sah = Array.from(document.querySelectorAll(".nav a[data-h]")).map(a => ({ t: a.textContent.trim(), h: a.dataset.h, i: "chev" }));
    const m = modal({ cls: "cmd", html: `<input placeholder="O'quvchi, guruh yoki sahifa nomi…" autocomplete="off"><div class="res"></div>` });
    m.el.querySelector(".modal-b").style.padding = "0";
    const inp = m.el.querySelector("input"), res = m.el.querySelector(".res");
    let tal = [], gur = [], tanl = 0, nat = [];
    const chiz = () => {
      const s = inp.value.trim().toLowerCase().replace(/[ʻʼ'`‘’]/g, "");
      const mos = x => x.toLowerCase().replace(/[ʻʼ'`‘’]/g, "").includes(s);
      nat = sah.filter(x => !s || mos(x.t)).slice(0, s ? 5 : 20)
        .concat(s ? gur.filter(g => mos(g.guruh + " " + g.fan)).slice(0, 5).map(g => ({ t: `${g.guruh} · ${g.fan}`, h: `#/jurnal/${encodeURIComponent(g.fan)}/${encodeURIComponent(g.guruh)}`, i: "group" })) : [])
        .concat(s ? tal.filter(t => mos(t.ism + " " + t.id)).slice(0, 12).map(t => ({ t: `${t.ism} — ${t.fan}, ${t.guruh}${t.ketgan ? " (ketgan)" : ""}`, h: "#/oquvchi/" + encodeURIComponent(t.id), i: "grad" })) : []);
      tanl = Math.min(tanl, Math.max(nat.length - 1, 0));
      res.innerHTML = nat.map((x, i) => `<a href="${x.h}" class="${i === tanl ? "on" : ""}">${ic(x.i)}${esc(x.t)}</a>`).join("") || `<div class="empty">Topilmadi</div>`;
    };
    inp.oninput = () => { tanl = 0; chiz(); };
    inp.onkeydown = e => {
      if (e.key === "ArrowDown") { tanl = Math.min(tanl + 1, nat.length - 1); chiz(); e.preventDefault(); }
      if (e.key === "ArrowUp") { tanl = Math.max(tanl - 1, 0); chiz(); e.preventDefault(); }
      if (e.key === "Enter" && nat[tanl]) { location.hash = nat[tanl].h; m.yop(); }
    };
    res.onclick = e => { if (e.target.closest("a")) m.yop(); };
    chiz();
    try {
      const j = await API.soro("oquvchilar", {}, { kesh: "oquvchilar{}" + API.sifatida });
      tal = j.tal; gur = j.guruhlar; chiz();
    } catch (e) { }
  }
  document.addEventListener("keydown", e => { if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k" && App.men && !App.men.kassir) { e.preventDefault(); palitra(); } });

  // ---------------------------------------------------------------- Boshlash
  // Sahifalar (sahifa1.js, sahifa2.js) hali yuklanayotgan bo'lishi mumkin: kirish, PIN va «men» so'rovi ularni kutmaydi, faqat sahifa chizish kutadi
  const sahifalarTayyor = new Promise(r => { if (document.readyState === "complete") r(); else document.addEventListener("DOMContentLoaded", () => r()); });
  let tayyor = null;
  async function boshla() {
    if (API.MINI && App.miniBoshla) return App.miniBoshla();
    const eski = API.kirilgan() && API.menSaqlangan();
    if (!tayyor) tayyor = API.tayyor().catch(() => { });
    // PIN muddati o'tgani shu qurilmada ma'lum: serverdan «PIN kerak» javobini kutmasdan darhol so'raymiz
    if (eski && API.pinVaqt() && API.pinOtgan(eski)) { tayyor.then(() => { if (!API.token && pinVada) kirishEkran(); }); await pinEkran("PIN"); }
    await tayyor;
    if (!API.token) return kirishEkran();
    const s = API.menSaqlangan();
    if (s && !API.pinOtgan(s)) {   // oxirgi menyu bilan darhol ochamiz, «men» bilan sahifa so'rovi bir vaqtda ketadi
      App.men = s; qobiq(); document.getElementById("sahifa").innerHTML = `<div class="loading"><span class="spin"></span> Yuklanmoqda…</div>`;
      const yangi = menYangila(s);
      await sahifalarTayyor;
      if (App.men === s) route();
      return yangi;
    }
    if (!document.getElementById("och")) document.body.innerHTML = `<div class="loading" style="min-height:100vh"><span class="spin"></span> ${esc(markaz())}</div>`;
    try { App.men = await API.soro("men"); }
    catch (e) {
      if (e.kod === "KIRISH") return;
      if (e.kod === "RUXSAT" || /biriktirilmagan|sifatida/.test(e.message)) { API.setSifatida(""); try { App.men = await API.soro("men"); } catch (x) { return kirishEkran(x.message); } }
      else { document.body.innerHTML = `<div class="auth"><div class="box" style="text-align:center">${logo(1)}<h2>Ulanib bo'lmadi</h2><p class="s">${esc(e.message)}</p><button class="btn pri" onclick="location.reload()">Qayta urinish</button></div></div>`; return; }
    }
    qobiq();
    await sahifalarTayyor;
    route();
  }
  // Saqlangan menyu bilan ochilganda: huquq, oylar yoki boshqa muhim narsa o'zgargan bo'lsa — yangisi bilan qayta chiziladi, faqat sonlar o'zgargan bo'lsa — joyida yangilanadi
  async function menYangila(s) {
    let j;
    try { j = await API.soro("men", {}, { jim: true }); }
    catch (e) {
      if (e.kod === "KIRISH" || App.men !== s) return;
      if (e.kod === "RUXSAT" || /biriktirilmagan|sifatida/.test(e.message)) { API.setSifatida(""); API.LS.set("da_men", null); App.men = null; return boshla(); }
      return;   // internet xatosini sahifaning o'zi ko'rsatadi
    }
    if (App.men !== s) return;
    const asos = m => JSON.stringify(Object.assign({}, m, { yangilandi: 0, bildirishnoma: 0, qizil: 0, tablar: 0, sorovSoni: 0, kelajakSinx: 0, hisobQoldi: 0 }));
    if (asos(s) !== asos(j) || s.sorovSoni !== j.sorovSoni) { App.men = j; qobiq(); await sahifalarTayyor; route(); return; }
    Object.assign(App.men, j); App.belgilar(j); belgiV = Date.now(); if (j.kelajakSinx !== undefined) App.kelajakVaqt(j.kelajakSinx);
  }
  App.boshla = boshla;
  if (API.MINI) document.addEventListener("DOMContentLoaded", boshla); else boshla();
})();
