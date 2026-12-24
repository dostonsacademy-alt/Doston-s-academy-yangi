/* Telegram Mini App: ro'yxatdan o'tish, rollar (xodim / ota-ona), ota-ona ko'rinishi.
   Xodim botda faqat ro'yxatdan o'tadi — bildirishnomalar keladi; ish saytda (Mini App ichida sayt ochilmaydi). */
(function () {
  const { esc, ic, som, oyNomi, sana, toast } = UI;
  const TG = API.TG;
  const M = { men: null, rol: "", farzand: null, oy: "" };
  const LS = API.LS;
  const logo = katta => katta ? `<img class="logo katta" src="../img/logo.png" alt="Doston's Academy">` : `<img class="logo" src="../img/belgi.png" alt="Doston's Academy">`;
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
    const el = ekran(`<div class="auth"><div class="box" style="text-align:center"><div style="display:flex;justify-content:center">${logo(1)}</div>
      <h2>${esc(markaz())}</h2><p class="s">${esc(matn)}</p>${qayta ? `<button class="btn pri" id="qayta">Qayta urinish</button>` : ""}</div></div>`);
    const b = el.querySelector("#qayta"); if (b) b.onclick = () => boshla();
  };

  // ---------------------------------------------------------------- Boshlash
  // Tartib: raqam → (xodim bo'lsa) sayt paroli → (ota-ona bo'lsa) "Farzandingiz shumi?" → o'z bo'limi
  async function boshla() {
    if (TG) {
      try { TG.ready(); TG.expand(); } catch (e) { }
      if (TG.colorScheme && !LS.get("da_tema")) document.documentElement.setAttribute("data-theme", TG.colorScheme);
    }
    if (!API.token) return xatoEkran("Bu sahifa Telegram ichida, bot menyusi orqali ochiladi.");
    yuklanmoqda();
    try { M.men = await API.mini("men"); }
    catch (e) { return xatoEkran(e.message, true); }
    keyingi();
  }
  App.miniBoshla = boshla;
  API.onMiniKirish = () => setTimeout(boshla, 50);   // xodim huquqi olib tashlangan bo'lsa

  function keyingi() {
    const m = M.men;
    if (m.telefon_kerak && !m.xodim && !tasdiqlangan().length) return raqamSora();
    if (m.xodimNomzod && !m.xodim && !keyingi.xodimOtkaz) return parolSora();
    if ((m.nomzodlar || []).length) return farzandTasdiq();
    const saqlangan = LS.get("da_mini_rol");
    if (m.xodim && tasdiqlangan().length) return rol(saqlangan === "ota" ? "ota" : "xodim");
    if (m.xodim) return rol("xodim");
    if (tasdiqlangan().length) return rol("ota");
    const kut = (m.farzandlar || []).filter(f => f.holat === "kutilmoqda");
    const matn = (m.matnSorov || []).filter(s => s.holat === "kutilmoqda");
    const kurs = (m.kursAriza || []).filter(a => a.holat === "kutilmoqda");
    if (kut.length || matn.length || kurs.length) return kutish(kut, matn, kurs);
    return tanlov(true);
  }

  async function rol(r) {
    M.rol = r; LS.set("da_mini_rol", r);
    if (r === "xodim") return xodimEkran();
    App.men = null;
    if (/^#\/(?!f\/)/.test(location.hash)) history.replaceState(null, "", location.pathname);
    const f = tasdiqlangan();
    const tanl = f.find(x => String(x.oquvchi_id) === LS.get("da_mini_farzand")) || f[0];
    farzand(tanl.oquvchi_id, "");
  }
  App.miniRol = rol;

  // Xodim: bot — faqat bildirishnomalar uchun; ish saytda
  function xodimEkran() {
    const x = M.men.xodim, sayt = location.origin + location.pathname.replace(/mini\/?(index\.html)?$/, "");
    const admin = x.rol === "superadmin";
    const el = ekran(`
      <header class="m-top"><div class="brand">${logo(0)}<div><b>${esc(markaz())}</b><small>${admin ? "Administrator" : x.rol === "kassir" ? "Kassir" : "O'qituvchi"}</small></div></div></header>
      <section class="card hero m-hero"><div class="av katta">${esc(UI.bosh(x.ism))}</div>
        <div style="min-width:0;flex:1"><div class="t">${esc(x.ism)}</div><div class="s">Bot ulangan — bildirishnomalar shu yerga keladi</div></div></section>
      <section class="card"><div class="card-b">
        <p style="margin-top:0"><b>Ish — saytda.</b> Davomat, to'lovlar, hisobotlar saytda yuritiladi; bot faqat xabar beradi.</p>
        <button class="btn pri" id="saytB" style="width:100%;height:46px">${ic("home")} Saytni ochish</button></div></section>
      <section class="card"><div class="card-h"><h3>Qaysi xabarlar keladi</h3></div><div class="card-b small">
        <ul style="margin:0;padding-left:18px;line-height:1.8">${(admin ? ["Har kuni kechqurun — kun xulosasi: tushum, darslar, belgilanmaganlar, kelmaganlar",
          "Ota-ona botga ulanmoqchi bo'lsa — darhol", "Oy yopilmagan, Kelajak edu yangilanmagan bo'lsa — eslatma", "Haftalik zaxira nusxa (fayl)"]
          : ["Har kuni kechqurun — guruhlaringiz: dars belgilandimi, kim kelmadi, ketma-ket 2 dars qoldirganlar", "Oylik berilganda — hisob-kitob bilan"]).map(t => `<li>${esc(t)}</li>`).join("")}</ul></div></section>
      ${tasdiqlangan().length ? `<button class="btn" id="otaB" style="width:100%">${ic("users")} Ota-ona bo'limi</button>` : ""}`);
    el.querySelector("#saytB").onclick = () => { try { TG.openLink(sayt); } catch (e) { location.href = sayt; } };
    const ob = el.querySelector("#otaB"); if (ob) ob.onclick = () => rol("ota");
  }

  // ---------------------------------------------------------------- 1) Raqam
  function raqamSora() {
    const m = M.men;
    const el = ekran(`<div class="auth"><div class="box">
      ${logo(1)}<h2>${esc(markaz())}</h2>
      <p class="s">Assalomu alaykum${m.tg && m.tg.ism ? ", " + esc(m.tg.ism) : ""}! Kirish uchun telefon raqamingizni ulashing —
        markazda yozilgan raqam bo'yicha sizni tanib olamiz.</p>
      <button class="btn pri katta" id="tel">${ic("phone")} Raqamni ulashish</button>
      <div class="err-t" id="e"></div>
    </div></div>`);
    const sora = () => {
      const e = el.querySelector("#e"); e.textContent = "";
      if (!TG || !TG.requestContact || !TG.isVersionAtLeast || !TG.isVersionAtLeast("6.9")) { e.textContent = "Telegram ilovangizni yangilang (raqam ulashish uchun)."; return; }
      TG.requestContact(async (ok, javob) => {
        if (!ok) { e.textContent = "Raqam ulashilmadi. Kirish uchun «Raqamni ulashish» tugmasini bosing."; return; }
        const imzoli = javob && javob.response;
        if (!imzoli) { e.textContent = "Telegram ilovangizni yangilang va qayta urinib ko'ring."; return; }
        yuklanmoqda();
        try { M.men = await API.mini("telefon", { p_kontakt: imzoli }); haptic("success"); keyingi(); }
        catch (x) { xatoEkran(x.message, true); }
      });
    };
    el.querySelector("#tel").onclick = sora;
    // Telegram o'zi "raqamni ulashasizmi?" deb so'raydi — faqat "Ulashish"ni bosish kifoya
    if (!raqamSora.soraldi) { raqamSora.soraldi = true; setTimeout(sora, 400); }
  }

  // ---------------------------------------------------------------- 2) Xodim: sayt paroli bilan tasdiq
  function parolSora() {
    const x = M.men.xodimNomzod;
    const el = ekran(`<div class="auth"><form class="box" autocomplete="on">
      ${logo(1)}<h2>${esc(x.ism)}</h2>
      <p class="s">Raqamingiz ${x.rol === "superadmin" ? "administrator" : x.rol === "kassir" ? "kassir" : "o'qituvchi"} sifatida topildi. Tasdiqlash uchun saytga kiradigan parolingizni yozing —
        faqat bir marta, keyin Telegram o'zi taniydi.</p>
      <div class="stack">
        <div class="fld"><label for="p">Sayt paroli</label><input class="inp" id="p" name="password" type="password" autocomplete="current-password" required></div>
        <div class="err-t" id="e"></div>
        <button class="btn pri katta" type="submit">Tasdiqlash</button>
      </div>
      ${(M.men.nomzodlar || []).length ? `<p class="small muted" style="margin:16px 0 0"><a href="#" id="otaB">Men bu yerga ota-ona sifatida kirdim</a></p>` : ""}
    </form></div>`);
    const ob = el.querySelector("#otaB"); if (ob) ob.onclick = e => { e.preventDefault(); keyingi.xodimOtkaz = true; keyingi(); };
    const f = el.querySelector("form");
    setTimeout(() => f.p.focus(), 100);
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button"), e = f.querySelector("#e");
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        const j = await API.mini("xodim_tasdiq", { p_parol: f.p.value });
        if (j.xato) throw new Error(j.xato);
        M.men = j; haptic("success"); toast("Tasdiqlandi", "ok"); keyingi();
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Tasdiqlash"; haptic("error"); f.p.select(); }
    };
  }

  // ---------------------------------------------------------------- 3) Ota-ona: "Farzandingiz shumi?"
  function farzandTasdiq() {
    const nz = M.men.nomzodlar;
    const bitta = nz.length === 1;
    const el = ekran(`<div class="auth"><div class="box">
      ${logo(1)}<h2>${bitta ? "Farzandingiz shumi?" : "Farzandlaringiz shularmi?"}</h2>
      <p class="s">Raqamingiz bo'yicha markazda ${bitta ? "quyidagi o'quvchi" : "quyidagi o'quvchilar"} topildi${bitta ? "" : " — o'zingiznikini belgilang"}.</p>
      <div class="kut-list">${nz.map(n => `<label class="kut tanla">${bitta ? ic("grad") : `<input type="checkbox" data-o="${n.oquvchi_id}" checked>`}
        <div><b>${esc(n.fish)}</b><span>${esc((n.fanlar || []).join(", ") || "o'quvchi")}</span></div></label>`).join("")}</div>
      <div class="err-t" id="e"></div>
      <button class="btn pri katta" id="ha">${ic("check")} ${bitta ? "Ha, mening farzandim" : "Tasdiqlash"}</button>
      <button class="btn katta" id="yoq" style="margin-top:10px">${bitta ? "Yo'q, bu emas" : "Hech biri emas"}</button>
    </div></div>`);
    const yubor = async tanlangan => {
      const e = el.querySelector("#e"); e.textContent = "";
      el.querySelectorAll("button").forEach(b => b.disabled = true);
      try {
        M.men = await API.mini("farzand_tasdiq", { p_oquvchilar: tanlangan });
        haptic("success");
        if (!tanlangan.length && !M.men.xodim && !tasdiqlangan().length) return tanlov(true);
        if (tasdiqlangan().length && tanlangan.length) toast("Xush kelibsiz! Farzandingiz ma'lumotlari ochildi", "ok");
        keyingi();
      } catch (x) { e.textContent = x.message; el.querySelectorAll("button").forEach(b => b.disabled = false); }
    };
    el.querySelector("#ha").onclick = () => yubor(bitta ? [nz[0].oquvchi_id] : Array.from(el.querySelectorAll("[data-o]:checked")).map(c => Number(c.dataset.o)));
    el.querySelector("#yoq").onclick = () => yubor([]);
  }

  // ---------------------------------------------------------------- Raqam topilmadi — 2 tanlov: raqamni biriktirish yoki kursga yozilish
  function tanlov(topilmadi) {
    const javob = ((M.men && M.men.kursAriza) || []).filter(a => a.holat !== "kutilmoqda" && a.javob).slice(0, 3);
    const el = ekran(`<div class="auth"><div class="box">
      ${logo(1)}<h2>${topilmadi ? "Raqamingiz topilmadi" : "Farzand qo'shish"}</h2>
      <p class="s">${topilmadi ? "Markazda bu raqam bilan o'quvchi yozilmagan. " : ""}Nima qilmoqchisiz?</p>
      ${javob.length ? `<div class="kut-list">${javob.map(a => `<div class="kut">${ic(a.holat === "qabul" ? "check" : "bell")}<div><b>${esc(a.fish)} · ${esc(a.fan)} — ${a.holat === "qabul" ? "qabul qilindi" : "javob"}</b><span>${esc(a.javob)}</span></div></div>`).join("")}</div>` : ""}
      <div class="stack">
        <button class="btn katta" id="biri" style="white-space:normal;height:auto;min-height:48px;padding:10px 14px">${ic("user")} Farzandim markazda o'qiydi — biriktirish</button>
        <button class="btn pri katta" id="kurs">${ic("grad")} Kursga yozilish</button>
      </div>
    </div></div>`);
    if (!topilmadi || tasdiqlangan().length) orqa(() => tasdiqlangan().length ? rol("ota") : keyingi());
    el.querySelector("#biri").onclick = () => farzandYoz(topilmadi);
    el.querySelector("#kurs").onclick = () => kursYoz(topilmadi);
  }

  // ---------------------------------------------------------------- Kursga yozilish arizasi (admin qabul qiladi, javob xat bilan keladi)
  function kursYoz(topilmadi) {
    const kurslar = (M.men && M.men.kurslar) || [];
    const yil = new Date().getFullYear();
    const el = ekran(`<div class="auth"><form class="box">
      ${logo(1)}<h2>Kursga yozilish</h2>
      <p class="s">Arizani administrator ko'rib chiqadi va javobni shu botga yuboradi.</p>
      <div class="stack">
        <div class="fld"><label for="fi">Farzandingizning familiyasi va ismi</label><input class="inp" id="fi" required autocomplete="off" placeholder="Masalan: Karimov Akmal"></div>
        <div class="fld"><label for="yi">Tug'ilgan yili <span class="faint">(ixtiyoriy)</span></label><input class="inp" id="yi" type="number" inputmode="numeric" min="${yil - 25}" max="${yil - 3}" placeholder="${yil - 10}"></div>
        <div class="fld"><label>Kurs</label><div class="kut-list" style="margin:0">
          ${kurslar.map((k, i) => `<label class="kut tanla"><input type="radio" name="kr" value="${k.id}" ${i === 0 ? "checked" : ""}><div><b>${esc(k.nom)}</b><span>${k.narx ? som(k.narx) + " / oy" : "narxini administrator aytadi"}</span></div></label>`).join("") || `<p class="small muted">Hozircha kurslar yo'q</p>`}
        </div></div>
        <label class="kut tanla"><input type="checkbox" id="re"><div><b>Farzandim reestrda turadi</b><span>Reestrda turgan bo'lsangiz — tekin o'qitamiz (davlat hisobidan). Hujjatlar qabulda tekshiriladi.</span></div></label>
        <div class="fld"><label for="iz">Izoh <span class="faint">(ixtiyoriy)</span></label><textarea class="inp" id="iz" rows="2" maxlength="300" placeholder="Masalan: maktabdan keyin, 15:00 dan so'ng"></textarea></div>
        <div class="err-t" id="e"></div>
        <button class="btn pri katta" type="submit" ${kurslar.length ? "" : "disabled"}>Ariza yuborish</button>
      </div>
    </form></div>`);
    orqa(() => tasdiqlangan().length && topilmadi === undefined ? rol("ota") : tanlov(!!topilmadi));
    const f = el.querySelector("form");
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button[type=submit]"), e = f.querySelector("#e"), kr = f.querySelector("[name=kr]:checked");
      if (!kr) { e.textContent = "Kursni tanlang"; return; }
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        M.men = await API.mini("kurs_ariza", { p_fish: f.fi.value.trim(), p_fan: Number(kr.value), p_yil: f.yi.value ? Number(f.yi.value) : null,
                                              p_reestr: f.re.checked, p_izoh: f.iz.value.trim() || null });
        haptic("success"); toast("Ariza yuborildi — javob botga keladi", "ok");
        tasdiqlangan().length ? rol("ota") : keyingi();
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Ariza yuborish"; }
    };
  }

  // ---------------------------------------------------------------- Raqam topilmadi — farzand ismini yozadi (admin tasdiqlaydi)
  function farzandYoz(topilmadi) {
    const el = ekran(`<div class="auth"><form class="box">
      ${logo(1)}<h2>${topilmadi ? "Raqamingiz topilmadi" : "Farzand qo'shish"}</h2>
      <p class="s">${topilmadi ? "Markazda bu raqam bilan o'quvchi yozilmagan. " : ""}Farzandingizning familiyasi va ismini yozing (fanini ham yozsangiz bo'ladi) —
        administrator tekshirib, sizga biriktiradi.</p>
      <div class="stack">
        <div class="fld"><label for="m">Familiya, ism</label><textarea class="inp" id="m" rows="2" required placeholder="Masalan: Karimov Akmal, matematika"></textarea></div>
        <div class="err-t" id="e"></div>
        <button class="btn pri katta" type="submit">Yuborish</button>
      </div>
    </form></div>`);
    orqa(() => tanlov(topilmadi));
    const f = el.querySelector("form");
    f.onsubmit = async ev => {
      ev.preventDefault();
      const b = f.querySelector("button"), e = f.querySelector("#e");
      b.disabled = true; b.innerHTML = '<span class="spin"></span>'; e.textContent = "";
      try {
        M.men = await API.mini("farzand_yoz", { p_matn: f.m.value.trim() });
        haptic("success"); toast("So'rov yuborildi", "ok");
        tasdiqlangan().length ? rol("ota") : keyingi();
      } catch (x) { e.textContent = x.message; b.disabled = false; b.textContent = "Yuborish"; }
    };
  }

  function kutish(kut, matn, kurs) {
    const el = ekran(`<div class="auth"><div class="box">
      ${logo(1)}<h2>Tasdiq kutilmoqda</h2>
      <p class="s">So'rovingiz administratorga yuborildi. Tasdiqlangach botga xabar keladi va shu yerda bo'limingiz ochiladi.</p>
      <div class="kut-list">
        ${kut.map(f => `<div class="kut">${ic("grad")}<div><b>${esc(f.fish)}</b><span>${esc((f.fanlar || []).join(", ") || "o'quvchi")} · kutilmoqda</span></div></div>`).join("")}
        ${matn.map(s => `<div class="kut">${ic("search")}<div><b>${esc(s.matn)}</b><span>qidirilmoqda · ${sana(s.vaqt)}</span></div></div>`).join("")}
        ${(kurs || []).map(a => `<div class="kut">${ic("test")}<div><b>${esc(a.fish)}</b><span>${esc(a.fan)} kursiga ariza · ${sana(a.vaqt)}</span></div></div>`).join("")}
      </div>
      <button class="btn pri katta" id="yan">${ic("refresh")} Yangilash</button>
      <p class="small muted" style="margin:16px 0 0"><a href="#" id="yana">Boshqa farzandni qo'shish yoki kursga yozilish</a></p>
    </div></div>`);
    el.querySelector("#yan").onclick = () => boshla();
    el.querySelector("#yana").onclick = e => { e.preventDefault(); tanlov(false); };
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
        <div class="brand">${logo(0)}<div><b>${esc(j.markaz)}</b><small>Ota-ona bo'limi</small></div></div>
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
      <p class="small muted m-foot">${j.markazTel ? `Savollar bo'lsa: <a href="tel:${esc(j.markazTel)}">${esc(j.markazTel)}</a> · ` : ""}<a href="#" id="yana">Farzand qo'shish</a> · <a href="#" id="kursY">Kursga yozilish</a></p>`);
    if (window.Bayram) Bayram.mini(el);
    el.querySelectorAll("[data-f]").forEach(b => b.onclick = () => farzand(Number(b.dataset.f), ""));
    el.querySelector("#oy").onchange = e => farzand(j.id, e.target.value === j.joriy ? "" : e.target.value);
    el.querySelector("#sozB").onclick = sozlama;
    el.querySelector("#yana").onclick = e => { e.preventDefault(); tanlov(false); };
    el.querySelector("#kursY").onclick = e => { e.preventDefault(); kursYoz(); };
    const xb = el.querySelector("#xodimB"); if (xb) xb.onclick = () => rol("xodim");
  }

  // ---------------------------------------------------------------- Ota-ona: xabar sozlamalari
  const OBUNA = [["kelmadi", "Darsga kelmasa", "Shu kuni darsga kelmaganida xabar"], ["test", "Test natijasi", "Ball va guruhdagi o'rni"],
    ["oylik", "Oylik hisobot", "Oy yakunida davomat, vazifa, natijalar"], ["qarz", "To'lov eslatmasi", "Qarz bo'lsa oy boshida eslatma"]];   // to'lov cheki har doim keladi
  function sozlama() {
    const o = M.men.obuna || {};
    const el = ekran(`
      <header class="m-top"><div class="brand">${logo(0)}<div><b>Xabarlar</b><small>Botga qaysi xabarlar kelsin</small></div></div></header>
      <section class="card"><div class="card-b">${OBUNA.map(([k, t, s]) => `<label class="sw-row"><div><b>${t}</b><span>${s}</span></div>
        <input type="checkbox" class="sw" data-k="${k}" ${o[k] !== false ? "checked" : ""}></label>`).join("")}</div></section>
      ${window.Bayram ? `<section class="card"><div class="card-b"><label class="sw-row"><div><b>Bayram bezagi</b><span>Bayramlarda sahifa tepasidagi rasm</span></div><input type="checkbox" class="sw" id="bzk" ${Bayram.yoqiq() ? "checked" : ""}></label></div></section>` : ""}
      <section class="card"><div class="card-b small muted">Telegram: ${esc((M.men.tg && M.men.tg.ism) || "")}${M.men.tg && M.men.tg.telefon ? " · +" + esc(M.men.tg.telefon) : ""}</div></section>`);
    orqa(() => chizFarzand(M.farzand));
    const bz = el.querySelector("#bzk"); if (bz) bz.onchange = () => Bayram.almashtir(bz.checked);
    el.querySelectorAll("[data-k]").forEach(c => c.onchange = async () => {
      try { M.men.obuna = await API.mini("obuna", { p_turi: c.dataset.k, p_yoq: c.checked }); haptic("success"); }
      catch (e) { c.checked = !c.checked; toast(e.message, "err"); }
    });
  }
})();
