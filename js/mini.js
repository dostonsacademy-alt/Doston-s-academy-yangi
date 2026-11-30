/* Telegram Mini App: ro'yxatdan o'tish, rollar (xodim / ota-ona), ota-ona ko'rinishi.
   Xodim bo'limi — saytning o'zi (App.qobiq + sahifalar), so'rovlar mini_soro orqali. */
(function () {
  const { esc, ic, som, oyNomi, sana, toast } = UI;
  const TG = API.TG;
  const M = { men: null, rol: "", farzand: null, oy: "" };
  const LS = API.LS;
  const logo = () => `<div class="logo">DA</div>`;
  const markaz = () => (M.men && M.men.markaz) || "Doston's Academy";
  const tasdiqlangan = () => ((M.men && M.men.farzandlar) || []).filter(f => f.holat === "tasdiqlangan");
  App.miniRollar = () => (M.men && M.men.xodim ? 1 : 0) + (tasdiqlangan().length ? 1 : 0);

  function haptic(t) { try { TG.HapticFeedback.notificationOccurred(t); } catch (e) { } }
  function orqa(f) {
    if (!TG || !TG.BackButton) return;
    TG.BackButton.offClick(orqa._f || (() => { }));
    if (f) { orqa._f = f; TG.BackButton.onClick(f); TG.BackButton.show(); } else TG.BackButton.hide();
  }
  const ekran = html => { App.men = null; orqa(null); document.body.innerHTML = `<div class="mini">${html}</div>`; window.scrollTo(0, 0); return document.querySelector(".mini"); };
  const yuklanmoqda = () => ekran(`<div class="loading" style="min-height:80vh"><span class="spin"></span> ${esc(markaz())}</div>`);
  const xatoEkran = (matn, qayta) => {
    const el = ekran(`<div class="auth"><div class="box" style="text-align:center"><div style="display:flex;justify-content:center">${logo()}</div>
      <h2>${esc(markaz())}</h2><p class="s">${esc(matn)}</p>${qayta ? `<button class="btn pri" id="qayta">Qayta urinish</button>` : ""}</div></div>`);
    const b = el.querySelector("#qayta"); if (b) b.onclick = () => boshla();
  };

  // ---------------------------------------------------------------- Boshlash
  async function boshla() {
    if (TG) {
      try { TG.ready(); TG.expand(); } catch (e) { }
      if (TG.colorScheme && !LS.get("da_tema")) document.documentElement.setAttribute("data-theme", TG.colorScheme);
    }
    if (!API.token) return xatoEkran("Bu sahifa Telegram ichida, bot menyusi orqali ochiladi.");
    yuklanmoqda();
    try { M.men = await API.mini("men"); }
    catch (e) { return xatoEkran(e.message, true); }
    const saqlangan = LS.get("da_mini_rol");
    if (M.men.xodim && tasdiqlangan().length) return rol(saqlangan === "ota" ? "ota" : "xodim");
    if (M.men.xodim) return rol("xodim");
    if (tasdiqlangan().length) return rol("ota");
    return royxat();
  }
  App.miniBoshla = boshla;
  API.onMiniKirish = () => setTimeout(boshla, 50);   // xodim huquqi olib tashlangan bo'lsa

  async function rol(r) {
    M.rol = r; LS.set("da_mini_rol", r);
    if (r === "xodim") {
      yuklanmoqda();
      try { App.men = await API.soro("men"); }
      catch (e) { return xatoEkran(e.message, true); }
      orqa(null);
      App.qobiq();
      if (!location.hash || location.hash.startsWith("#/f/")) location.hash = "#/";
      App.route();
      return;
    }
    App.men = null;
    if (/^#\/(?!f\/)/.test(location.hash)) history.replaceState(null, "", location.pathname);
    const f = tasdiqlangan();
    const tanl = f.find(x => String(x.oquvchi_id) === LS.get("da_mini_farzand")) || f[0];
    farzand(tanl.oquvchi_id, "");
  }
  App.miniRol = rol;

  // ---------------------------------------------------------------- Ro'yxatdan o'tish
  function royxat() {
    const m = M.men;
    const kut = (m.farzandlar || []).filter(f => f.holat === "kutilmoqda");
    const matn = (m.matnSorov || []).filter(s => s.holat === "kutilmoqda");
    if (!m.telefon_kerak && (kut.length || matn.length || m.xodimKutilmoqda)) return kutish(kut, matn);
    if (!m.telefon_kerak) return farzandYoz(true);
    const el = ekran(`<div class="auth"><div class="box">
      ${logo()}<h2>${esc(markaz())}</h2>
      <p class="s">Assalomu alaykum${m.tg && m.tg.ism ? ", " + esc(m.tg.ism) : ""}! Farzandingiz natijalarini ko'rish uchun telefon raqamingizni ulashing.
        Raqam markazda yozilgan raqamga mos kelsa — bo'lim darhol ochiladi. Login va parol kerak emas.</p>
      <button class="btn pri katta" id="tel">${ic("phone")} Telefon raqamni yuborish</button>
      <div class="err-t" id="e"></div>
      <p class="small muted" style="margin:18px 0 0">O'qituvchi yoki administratormisiz? <a href="#" id="xodim">Login va parol bilan kirish</a></p>
    </div></div>`);
    el.querySelector("#xodim").onclick = e => { e.preventDefault(); xodimKirish(); };
    const sora = () => {
      const e = el.querySelector("#e"); e.textContent = "";
      if (!TG || !TG.requestContact || !TG.isVersionAtLeast || !TG.isVersionAtLeast("6.9")) { e.textContent = "Telegram ilovangizni yangilang (raqam yuborish uchun)."; return; }
      TG.requestContact(async (ok, javob) => {
        if (!ok) { e.textContent = "Raqam yuborilmadi. Ro'yxatdan o'tish uchun raqam kerak."; return; }
        const imzoli = javob && javob.response;
        if (!imzoli) { e.textContent = "Telegram ilovangizni yangilang va qayta urinib ko'ring."; return; }
        yuklanmoqda();
        try {
          M.men = await API.mini("telefon", { p_kontakt: imzoli });
          haptic("success");
          if (M.men.xodim) return rol("xodim");
          if (tasdiqlangan().length) { toast("Xush kelibsiz! Farzandingiz ma'lumotlari ochildi", "ok"); return rol("ota"); }
          if (!M.men.topildi) return farzandYoz(true);
          royxat();
        } catch (x) { xatoEkran(x.message, true); }
      });
    };
    el.querySelector("#tel").onclick = sora;
    // birinchi ochilishda Telegram o'zi "raqamni ulashasizmi?" deb so'raydi — ota-ona faqat "Ulashish"ni bosadi
    if (!royxat.soraldi) { royxat.soraldi = true; setTimeout(sora, 400); }
  }

  function xodimKirish() {
    const el = ekran(`<div class="auth"><form class="box" autocomplete="on">
      ${logo()}<h2>Xodim sifatida kirish</h2><p class="s">Saytdagi login va parolingiz. Bir marta kiritasiz — keyin Telegram o'zi tanib oladi.</p>
      <div class="stack">
        <div class="fld"><label for="l">Login</label><input class="inp" id="l" name="username" autocomplete="username" required autocapitalize="none"></div>
        <div class="fld"><label for="p">Parol</label><input class="inp" id="p" name="password" type="password" autocomplete="current-password" required></div>
        <div class="err-t" id="e"></div>
        <button class="btn pri katta" type="submit">Kirish</button>
      </div></form></div>`);
    orqa(() => royxat());
    const f = el.querySelector("form");
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button"), e = f.querySelector("#e");
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        const j = await API.mini("xodim_kirish", { p_login: f.l.value.trim().toLowerCase(), p_parol: f.p.value });
        if (j.xato) throw new Error(j.xato);
        M.men = j; haptic("success"); rol("xodim");
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Kirish"; haptic("error"); }
    };
  }

  function farzandYoz(topilmadi) {
    const el = ekran(`<div class="auth"><form class="box">
      ${logo()}<h2>${topilmadi ? "Raqamingiz topilmadi" : "Farzand qo'shish"}</h2>
      <p class="s">${topilmadi ? "Markazda bu raqam bilan o'quvchi yozilmagan. " : ""}Farzandingizning familiyasi va ismini yozing (fanini ham yozsangiz bo'ladi) —
        administrator tekshirib, sizga biriktiradi.</p>
      <div class="stack">
        <div class="fld"><label for="m">Familiya, ism</label><textarea class="inp" id="m" rows="2" required placeholder="Masalan: Karimov Akmal, matematika"></textarea></div>
        <div class="err-t" id="e"></div>
        <button class="btn pri katta" type="submit">Yuborish</button>
      </div>
      ${topilmadi ? `<p class="small muted" style="margin:16px 0 0">O'qituvchimisiz? <a href="#" id="xodim">Login va parol bilan kirish</a></p>` : ""}
    </form></div>`);
    if (!topilmadi || tasdiqlangan().length) orqa(() => tasdiqlangan().length ? rol("ota") : royxat());
    const x = el.querySelector("#xodim"); if (x) x.onclick = e => { e.preventDefault(); xodimKirish(); };
    const f = el.querySelector("form");
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button"), e = f.querySelector("#e");
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        M.men = await API.mini("farzand_yoz", { p_matn: f.m.value.trim() });
        haptic("success"); toast("So'rov yuborildi", "ok");
        tasdiqlangan().length ? rol("ota") : royxat();
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Yuborish"; }
    };
  }

  function kutish(kut, matn) {
    const el = ekran(`<div class="auth"><div class="box">
      ${logo()}<h2>Tasdiq kutilmoqda</h2>
      <p class="s">So'rovingiz administratorga yuborildi. Tasdiqlangach botga xabar keladi va shu yerda o'z bo'limingiz ochiladi.</p>
      <div class="kut-list">
        ${M.men.xodimKutilmoqda ? `<div class="kut">${ic("teacher")}<div><b>Xodim sifatida ulanish</b><span>kutilmoqda</span></div></div>` : ""}
        ${kut.map(f => `<div class="kut">${ic("grad")}<div><b>${esc(f.fish)}</b><span>${esc((f.fanlar || []).join(", ") || "o'quvchi")} · kutilmoqda</span></div></div>`).join("")}
        ${matn.map(s => `<div class="kut">${ic("search")}<div><b>${esc(s.matn)}</b><span>qidirilmoqda · ${sana(s.vaqt)}</span></div></div>`).join("")}
      </div>
      <button class="btn pri katta" id="yan">${ic("refresh")} Yangilash</button>
      <p class="small muted" style="margin:16px 0 0"><a href="#" id="yana">Boshqa farzandni qo'shish</a> · <a href="#" id="xodim">Xodimman</a></p>
    </div></div>`);
    el.querySelector("#yan").onclick = () => boshla();
    el.querySelector("#yana").onclick = e => { e.preventDefault(); farzandYoz(false); };
    el.querySelector("#xodim").onclick = e => { e.preventDefault(); xodimKirish(); };
  }

  // ---------------------------------------------------------------- Ota-ona: farzand sahifasi
  async function farzand(id, oy) {
    M.oy = oy || "";
    LS.set("da_mini_farzand", String(id));
    const kalit = "mini_farzand" + id + "|" + M.oy;
    const k = API.kesh(kalit);
    if (k) chizFarzand(k); else yuklanmoqda();
    try {
      const j = await API.mini("farzand", { p_oquvchi: id, p_oy: M.oy || null });
      API.keshQoy(kalit, j);
      if (!k || JSON.stringify(k) !== JSON.stringify(j)) chizFarzand(j);
    } catch (e) { if (!k) xatoEkran(e.message, true); else toast(e.message, "err"); }
  }

  function dars(d) {
    const holat = d.keldi ? "ha" : d.otildi ? "yoq" : "bosh";
    const t = d.keldi ? "Keldi" : d.otildi ? "Kelmadi" : "Belgilanmagan";
    return `<div class="dk ${holat}" title="${sana(d.sana)}: ${t}${d.vazifa ? ", vazifa bajarildi" : ""}"><b>${Number(String(d.sana).slice(8, 10))}</b><i>${d.keldi ? "✓" : d.otildi ? "✕" : "·"}</i>${d.vazifa ? "<s></s>" : ""}</div>`;
  }
  function foizBar(f, rang) { return `<div class="bar"><i style="width:${Math.max(0, Math.min(100, f || 0))}%;background:${rang}"></i></div>`; }

  function fanKarta(f, oy) {
    const dav = f.otilgan ? Math.round(f.kel / f.otilgan * 100) : null;
    const t = f.tolov || {};
    const tolovQism = t.reestr
      ? `<div class="note blue">${ic("bank")}<div><b>Davlat hisobidan (reestr)</b><p>Bu fan uchun to'lov talab qilinmaydi.</p></div></div>`
      : `<div class="tol">
          <div class="tq"><span>${esc(oyNomi(oy))} uchun</span><b class="num">${t.hisob == null ? "—" : som(t.hisob)}</b></div>
          <div class="tq"><span>Shu oy uchun to'landi</span><b class="num">${som(t.tolandi || 0)}</b></div>
          ${t.qarz > 0 ? `<div class="tq qizil"><span>Jami qarz${(t.qarzOylar || []).length ? " (" + t.qarzOylar.map(q => q === "ESKI" ? "eski qarz" : oyNomi(q)).join(", ") + ")" : ""}</span><b class="num">${som(t.qarz)}</b></div>`
            : t.avans > 0 ? `<div class="tq yashil"><span>Oldindan to'langan (avans)</span><b class="num">${som(t.avans)}</b></div>`
            : `<div class="tq yashil"><span>Holat</span><b>✓ Qarz yo'q</b></div>`}
          ${t.narx ? `<div class="small muted">Oylik narx: ${som(t.narx)}${Number(t.cheg) > 0 ? ` · chegirma ${Number(t.cheg)}%` : ""}</div>` : ""}
          ${(t.oxirgi || []).length ? `<details><summary>Oxirgi to'lovlar</summary>${t.oxirgi.map(p => `<div class="tq"><span>${sana(p.sana)} · ${esc(p.usul)}</span><b class="num">${som(p.summa)}</b></div>`).join("")}</details>` : ""}
        </div>`;
    return `<section class="card fan">
      <div class="card-h"><div class="fan-t"><h3>${esc(f.fan)}</h3>${f.reestr ? '<span class="pill violet">Reestr</span>' : ""}${f.holat === "Ketgan" ? `<span class="pill gray">Ketgan · ${sana(f.ketganSana)}</span>` : ""}</div>
        <p>${esc(f.guruh || "—")}${f.oqituvchi && f.oqituvchi !== f.guruh ? " · " + esc(f.oqituvchi) : ""}${f.kunlar ? " · " + esc(f.kunlar) : ""}${f.vaqt ? " " + esc(f.vaqt) : ""}</p></div>
      <div class="card-b">
        <div class="kq">
          <div><span>Davomat</span><b class="num">${dav == null ? "—" : dav + "%"}</b><small>${f.kel}/${f.otilgan} dars</small>${foizBar(dav, "var(--green-2)")}</div>
          <div><span>Uy vazifasi</span><b class="num">${f.otilgan ? Math.round(f.vazifa / f.otilgan * 100) + "%" : "—"}</b><small>${f.vazifa}/${f.otilgan} dars</small>${foizBar(f.otilgan ? f.vazifa / f.otilgan * 100 : 0, "var(--blue)")}</div>
          <div><span>O'zlashtirish</span><b class="num">${f.ozlashtirish == null ? "—" : f.ozlashtirish + "%"}</b><small>testlar bo'yicha</small>${foizBar(f.ozlashtirish, "var(--violet)")}</div>
        </div>
        ${(f.darslar || []).length ? `<h4>Darslar</h4><div class="dlar">${f.darslar.map(dars).join("")}</div>
          <div class="izoh"><span><i class="ha"></i>keldi</span><span><i class="yoq"></i>kelmadi</span><span><i class="v"></i>vazifa bajarildi</span></div>` : `<p class="muted small">Bu oyda hali dars bo'lmagan.</p>`}
        ${(f.testlar || []).length ? `<h4>Testlar</h4>${f.testlar.map(x => `<div class="test">
            <div class="tt"><b>${esc(x.nom)}</b><span>${sana(x.sana)}</span></div>
            ${x.ball == null ? `<span class="pill gray">${x.soni ? "qatnashmagan" : "ball kiritilmagan"}</span>` : `<div class="tb"><b class="num">${Number(x.ball)}/${Number(x.max)}</b><span class="pill ${x.foiz >= 80 ? "green" : x.foiz >= 60 ? "amber" : "red"}">${x.foiz}%</span></div>`}
            <div class="small muted">${x.guruhFoiz != null ? `Guruh o'rtachasi ${x.guruhFoiz}%` : ""}${x.orin ? ` · ${x.orin}-o'rin (${x.soni} nafardan)` : ""}</div>
          </div>`).join("")}` : ""}
        <h4>To'lov</h4>${tolovQism}
      </div></section>`;
  }

  function chizFarzand(j) {
    M.farzand = j;
    const f = tasdiqlangan();
    const el = ekran(`
      <header class="m-top">
        <div class="brand">${logo()}<div><b>${esc(j.markaz)}</b><small>Ota-ona bo'limi</small></div></div>
        <div class="sp"></div>
        ${M.men.xodim ? `<button class="btn" id="xodimB">${ic("teacher")} Xodim</button>` : ""}
        <button class="ibtn" id="sozB" aria-label="Sozlamalar">${ic("gear")}</button>
      </header>
      ${f.length > 1 ? `<div class="chips">${f.map(x => `<button class="chipb ${x.oquvchi_id === j.id ? "on" : ""}" data-f="${x.oquvchi_id}">${esc(x.fish.split(" ").slice(0, 2).reverse().join(" "))}</button>`).join("")}</div>` : ""}
      <section class="card hero m-hero">
        <div class="av katta">${esc(UI.bosh(j.fish))}</div>
        <div style="min-width:0;flex:1"><div class="t">${esc(j.fish)}</div><div class="s">${(j.fanlar || []).map(x => esc(x.fan)).join(" · ") || "—"}</div></div>
        <select class="inp oy" id="oy">${(j.oylar || []).map(o => `<option value="${o}" ${o === j.oy ? "selected" : ""}>${esc(oyNomi(o))}</option>`).join("")}</select>
      </section>
      ${(j.fanlar || []).length ? j.fanlar.map(x => fanKarta(x, j.oy)).join("") : `<div class="card"><div class="empty">Bu oyda ma'lumot yo'q.</div></div>`}
      <p class="small muted m-foot">${j.markazTel ? `Savollar bo'lsa: <a href="tel:${esc(j.markazTel)}">${esc(j.markazTel)}</a> · ` : ""}<a href="#" id="yana">Farzand qo'shish</a></p>`);
    el.querySelectorAll("[data-f]").forEach(b => b.onclick = () => farzand(Number(b.dataset.f), ""));
    el.querySelector("#oy").onchange = e => farzand(j.id, e.target.value === j.joriy ? "" : e.target.value);
    el.querySelector("#sozB").onclick = sozlama;
    el.querySelector("#yana").onclick = e => { e.preventDefault(); farzandYoz(false); };
    const xb = el.querySelector("#xodimB"); if (xb) xb.onclick = () => rol("xodim");
  }

  // ---------------------------------------------------------------- Ota-ona: xabar sozlamalari
  const OBUNA = [["kelmadi", "Darsga kelmasa", "Shu kuni darsga kelmaganida xabar"], ["test", "Test natijasi", "Ball va guruhdagi o'rni"],
    ["oylik", "Oylik hisobot", "Oy yakunida davomat, vazifa, natijalar"], ["qarz", "To'lov eslatmasi", "Qarz bo'lsa oy boshida eslatma"], ["tolov", "To'lov cheki", "To'lov qabul qilinganda"]];
  function sozlama() {
    const o = M.men.obuna || {};
    const el = ekran(`
      <header class="m-top"><div class="brand">${logo()}<div><b>Xabarlar</b><small>Botga qaysi xabarlar kelsin</small></div></div></header>
      <section class="card"><div class="card-b">${OBUNA.map(([k, t, s]) => `<label class="sw-row"><div><b>${t}</b><span>${s}</span></div>
        <input type="checkbox" class="sw" data-k="${k}" ${o[k] !== false ? "checked" : ""}></label>`).join("")}</div></section>
      <section class="card"><div class="card-b small muted">Telegram: ${esc((M.men.tg && M.men.tg.ism) || "")}${M.men.tg && M.men.tg.telefon ? " · +" + esc(M.men.tg.telefon) : ""}</div></section>`);
    orqa(() => chizFarzand(M.farzand));
    el.querySelectorAll("[data-k]").forEach(c => c.onchange = async () => {
      try { M.men.obuna = await API.mini("obuna", { p_turi: c.dataset.k, p_yoq: c.checked }); haptic("success"); }
      catch (e) { c.checked = !c.checked; toast(e.message, "err"); }
    });
  }
})();
