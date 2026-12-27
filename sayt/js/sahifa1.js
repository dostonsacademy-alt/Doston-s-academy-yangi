/* Sahifalar 1: Bosh sahifa, Guruhlar, Davomat, Jurnal, O'quvchilar, O'quvchi */
(function () {
  const { esc, ic, som, ming, oyNomi, sana, KUN, KUNQ, foiz, tolovPill, toast, modal, tasdiq, qiy, pul, amalKalit, pinMaydon, pinBilan, pinTasdiq, farq } = UI;
  const S = App.sahifalar;
  const admin = () => App.men && App.men.admin;
  const jurnalH = (fan, guruh) => `#/jurnal/${encodeURIComponent(fan)}/${encodeURIComponent(guruh)}`;
  const salom = () => { const s = new Date().getHours(); return s < 5 ? "Xayrli tun" : s < 12 ? "Xayrli tong" : s < 18 ? "Xayrli kun" : "Xayrli kech"; };
  const bugunMatn = () => { const d = new Date(); return `${d.getDate()}-${UI.OYLAR[d.getMonth()].toLowerCase()}, ${KUN[d.getDay()].toLowerCase()}`; };
  const DIQ = { zarar: ["wallet", "red"], davomat: ["cal", "amber"], xato: ["alert", "red"], guruh: ["teacher", "amber"], narx: ["wallet", "red"], tarix: ["log", "amber"], tolov: ["wallet", "red"], oqt: ["teacher", "amber"], takror: ["users", "blue"], oy: ["lock", "red"], jshshir: ["bank", "amber"], kelajak: ["bank", "amber"] };

  // ---------------------------------------------------------------- E'tiborsiz qoldirish (67-qism): ataylab shunday qoldirilgan holat (masalan tekin o'qiydigan bola) boshqa eslatilmaydi. Summalarga tegmaydi
  const ETUR = { narx: "Oylik narxi yozilmagan", ulush: "Ulush foizi yozilmagan", jshshir: "JSHSHIR yozilmagan", ustozsiz: "Ustozi biriktirilmagan guruh", takror: "Takror yozilgan o'quvchi" };
  const DIQ_ET = { narx: "narx", jshshir: "jshshir", guruh: "ustozsiz", oqt: "ulush", takror: "takror" };   // bosh sahifadagi tur -> bazadagi tur
  App.etiborTur = k => !!ETUR[k];
  // tur — bitta turi (hammasi ko'rinadi); bo'sh — faqat e'tiborsiz qoldirilganlari
  App.etiborsiz = async tur => {
    let d = await API.soro("etiborsiz", { amal: "royxat", tur }), tegildi = false;
    const boshida = new Set(d.qatorlar.filter(x => x.chet).map(x => x.tur + x.obyekt));
    const M = modal({ sarl: tur ? ETUR[tur] : "E'tiborsiz qoldirilganlar", cls: "etibor", fokussiz: true, html: `<div id="etR"></div>`, yopildi: () => { if (tegildi) { API.keshTozala(); App.route(); } } });
    const ch = () => {
      const r = d.qatorlar.filter(x => tur || x.chet || boshida.has(x.tur + x.obyekt));   // hozir qaytarilgani ham oyna yopilguncha ko'rinib turadi
      let old = "";
      M.el.querySelector("#etR").innerHTML = `<p class="small muted" style="margin:0 0 12px">${tur ? "Ataylab shunday bo'lsa, e'tiborsiz qoldiring: u haqida boshqa eslatilmaydi. Yangisi chiqsa, odatdagidek eslatiladi." : "Bular haqida eslatilmaydi. Qaytarsangiz, yana eslatiladi."} Summalar o'zgarmaydi.</p>
        ${r.map((x, i) => { const h = !tur && x.tur !== old ? `<h4>${ETUR[x.tur]}</h4>` : ""; old = x.tur;
          return `${h}<div class="et-q ${x.chet ? "chet" : ""}"><div class="tx"><b>${esc(x.nom)}</b><span>${esc(x.izoh)}</span>${x.chet ? `<span class="et-b">${ic("check")} E'tiborsiz qoldirilgan${x.vaqt ? " · " + UI.vaqtN(x.vaqt) : ""}</span>` : ""}</div>
            <button class="btn sm" data-et="${i}">${x.chet ? "Qaytarish" : "E'tiborsiz qoldirish"}</button></div>`; }).join("") || `<div class="empty">${tur ? "Bunday holat qolmagan" : "E'tiborsiz qoldirilgani yo'q"}</div>`}`;
      M.el.querySelectorAll("[data-et]").forEach(b => b.onclick = async () => {
        const x = r[+b.dataset.et]; M.el.querySelectorAll("[data-et]").forEach(z => z.disabled = true); b.innerHTML = `<span class="spin"></span>`;
        try { d = await API.soro("etiborsiz", { amal: x.chet ? "qaytar" : "qoy", tur: x.tur, obyekt: x.obyekt, faqat: tur || "" }); tegildi = true; App.belgilar(d); toast(x.chet ? "Qaytarildi: yana eslatiladi" : "E'tiborsiz qoldirildi", "ok"); }
        catch (e) { toast(e.message, "err"); try { d = await API.soro("etiborsiz", { amal: "royxat", tur }); } catch (_) { /* eski ro'yxat turaveradi */ } }
        ch();
      });
    };
    ch();
  };
  document.addEventListener("click", ev => { const b = ev.target.closest && ev.target.closest("[data-etibor]"); if (!b) return; ev.preventDefault(); if (b.disabled) return; b.disabled = true; App.etiborsiz(b.dataset.etibor || undefined).catch(e => toast(e.message, "err")).finally(() => { b.disabled = false; }); });
  const etTugma = t => `<button class="btn sm et" data-etibor="${t}">E'tiborsiz qoldirish</button>`;
  App.etTugma = etTugma;

  function diqqatHTML(d) {
    if (!d.length) return `<div class="list-item">${`<span class="ic green">${ic("check")}</span>`}<div class="tx"><b>Hammasi joyida</b><span>Hozircha e'tibor talab qiladigan narsa yo'q</span></div></div>`;
    return d.slice(0, 8).map(x => { const t = DIQ[x.tur] || ["alert", "amber"]; const tag = x.havola ? "a" : "div", et = admin() && DIQ_ET[x.tur];
      if (et) return `<div class="list-item"><span class="ic ${t[1]}">${ic(t[0])}</span><div class="tx">${x.havola ? `<a href="${x.havola}">` : ""}<b>${esc(x.sarl)}</b><span>${esc(x.matn)}</span>${x.havola ? "</a>" : ""}${etTugma(et)}</div>${x.havola ? `<a class="chev" href="${x.havola}" aria-label="Ochish">${ic("chev")}</a>` : ""}</div>`;
      return `<${tag} class="list-item" ${x.havola ? `href="${x.havola}"` : ""}><span class="ic ${t[1]}">${ic(t[0])}</span><div class="tx"><b>${esc(x.sarl)}</b><span>${esc(x.matn)}</span></div>${x.havola ? `<span class="chev">${ic("chev")}</span>` : ""}</${tag}>`; }).join("") +
      (d.length > 8 ? `<div class="list-item"><div class="tx"><span>Yana ${d.length - 8} ta…</span></div></div>` : "");
  }

  function reestrKarta(R, oy, havola) {
    if (!R || !R.soni) return `<div class="card hero"><div class="t">Reestr (davlat) · ${oyNomi(oy)}</div><div class="empty">Bu oyda reestr o'quvchi yo'q yoki davomat hali belgilanmagan</div></div>`;
    const mx = Math.max(R.maks, 1), saqla = Math.max(R.maks - R.prog, 0);
    return `<div class="card hero">
      <div style="display:flex;gap:10px;align-items:flex-start"><div style="flex:1"><div class="t">Bu oy kutilayotgan subsidiya · ${oyNomi(oy).split(" ")[0]}</div>
      <div class="s">${R.soni} ta reestr o'quvchi · davomat bo'yicha</div></div><span class="pill green">${ic("trend")} maksimalning ${Math.round(R.prog / mx * 100)}%</span></div>
      <div class="big num">${som(R.prog)}</div>
      <div class="bar" style="height:12px"><i style="width:${R.prog / mx * 100}%;background:var(--sky)"></i><i style="width:${R.ish / mx * 100}%;background:var(--green-2)"></i></div>
      <div class="legend3"><div><span class="dt" style="background:var(--green-2)"></span>Hozirgacha ishlangan<b class="num">${som(R.ish)}</b></div>
        <div><span class="dt" style="background:var(--sky)"></span>Prognoz<b class="num">${som(R.prog)}</b></div>
        <div style="text-align:right"><span class="dt" style="background:var(--line)"></span>Maksimal<b class="num">${som(R.maks)}</b></div></div>
      ${saqla > 0.5 ? `<div class="note" style="margin-top:16px"><span>${ic("piggy")}</span><div><b>Hali ${som(saqla)} saqlab qolish mumkin</b><p>Bu oy qoldirilgan darslar uchun ${som(R.yoq)} yo'qotildi. Davomatni oshirish — prognozni maksimalga yaqinlashtiradi.</p></div></div>` : ""}
      ${havola ? `<div style="margin-top:14px;text-align:right"><a href="#/reestr" class="bold">Batafsil ${ic("chev")}</a></div>` : ""}
    </div>`;
  }
  App.reestrKarta = reestrKarta;

  // ============================================================ BOSH SAHIFA
  S.bosh = async el => {
    await App.yukla(el, "bosh", {}, d => {
      const m = App.men, A = admin();
      const tez = A ? [["#/tolovlar?yangi=1", "wallet", "To'lov qabul qilish"], ["#/oquvchilar?yangi=1", "plus", "O'quvchi qo'shish"], ["#/davomat", "cal", "Davomat"], ["#/qarzdorlar", "alert", "Qarzdorlar"]]
        : [["#/davomat", "cal", "Davomat belgilash"], ["#/oquvchilar", "grad", "O'quvchilarim"], ["#/oyligim", "wallet", "Mening oyligim"]];
      const bugunlar = d.bugungi.length ? d.bugungi.map(g => `<a class="list-item" href="${jurnalH(g.fan, g.guruh)}"><span class="ic ${g.belgilandi ? "green" : "blue"}">${ic(g.belgilandi ? "check" : "clock")}</span>
          <div class="tx"><b>${esc(g.guruh)} · ${esc(g.fan)}</b><span>${esc(g.vaqt || "—")} · ${esc(g.oqt || "o'qituvchisiz")} · ${g.soni} o'quvchi${g.belgilandi ? " · davomat olindi" : g.reestrKeldi ? ` · <b style="color:var(--amber)">davomat olinmagan</b> (reestr: ${g.reestrKeldi} ta keldi)` : ""}</span></div><span class="chev">${ic("chev")}</span></a>`).join("")
        : `<div class="list-item"><div class="tx"><span>Bugun dars yo'q</span></div></div>`;
      let h = `<div class="card hero salom" style="margin-bottom:16px;background:linear-gradient(120deg,var(--blue-bg),var(--panel) 60%)">
        <h1 class="page" style="font-size:24px">${salom()}, ${esc((m.foy.ism || "").split(" ")[0])}!</h1>
        <p class="sub" style="margin-bottom:14px">${bugunMatn()}${m.sifatida ? ` · <b>${esc(m.sifatida)}</b> ko'rinishi` : ""}</p>
        ${A && m.kelajakSinx !== undefined ? `<a class="chip kelajak-bosh ${!m.kelajakSinx || Date.now() - new Date(m.kelajakSinx) > 864e5 ? "warn" : ""}" href="#/kelajak" style="margin:-4px 0 14px;display:inline-flex">${ic("bank")}<span class="kv">Kelajak edu: ${m.kelajakSinx ? UI.vaqtN(m.kelajakSinx) : "hali yo'q"}</span></a>` : ""}
        <div style="display:flex;gap:8px;flex-wrap:wrap">${tez.map(([hh, i, t]) => `<a class="btn" href="${hh}">${ic(i)}${t}</a>`).join("")}</div></div>`;
      if (d.oy !== m.joriy) h += `<div class="note ${d.yopiq ? "" : "blue"}" style="margin-bottom:16px">${ic(d.yopiq ? "lock" : "cal")}<div style="flex:1"><b>${oyNomi(d.oy)} ko'rsatilmoqda${d.yopiq ? " — oy yopilgan" : ""}</b><p>Summalar, reestr va «Diqqat talab qiladi» shu oy bo'yicha. Bugungi darslar va qarzdorlar — bugungi holat.</p></div><a href="#" class="btn sm" onclick="App.oyQoy(App.men.joriy);return false">Joriy oyga qaytish</a></div>`;
      if (A) {
        const M = d.moliya, k = Math.max(M.kutilma, 1), qol = Math.max(M.kutilma - M.tolandi, 0);
        h += `<div class="grid g-main" style="margin-bottom:16px">
          <div class="card hero">
            <div style="display:flex;gap:10px;align-items:flex-start"><div style="flex:1"><div class="t">To'lovlar · ${oyNomi(d.oy)}</div><div class="s">Oddiy o'quvchilar (reestrsiz) · ketganlar zarari ayirilgan${M.kut ? ` · <a href="#/qarzdorlar?b=kut" style="color:var(--amber)">tasdiq kutmoqda: ${som(M.kut)}</a>` : ""}</div></div>
            <span class="pill ${M.tolandi / k >= .8 ? "green" : M.tolandi / k >= .5 ? "amber" : "red"}">${Math.round(M.tolandi / k * 100)}% to'landi</span></div>
            <div class="big num">${som(M.tolandi)}</div>
            <div class="bar" style="height:12px"><i style="width:${Math.min(M.tolandi / k * 100, 100)}%;background:var(--green-2)"></i></div>
            <div class="legend3"><div><span class="dt" style="background:var(--green-2)"></span>To'landi<b class="num">${som(M.tolandi)}</b></div>
              <div><span class="dt" style="background:var(--red)"></span>To'lanmadi<b class="num">${som(qol)}</b></div>
              <div style="text-align:right"><span class="dt" style="background:var(--line)"></span>Kutilma<b class="num">${som(M.kutilma)}</b></div></div>
            <div style="margin-top:18px" class="small muted">Kunlik kassa (${oyNomi(d.oy)}): jami <b class="num" style="color:var(--text)">${som(M.kassa)}</b></div>
            ${UI.ustun(d.kunlikKassa, { fmt: v => som(v), aria: "Kunlik tushum" })}
          </div>
          <div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Diqqat talab qiladi</h3><p>Avval shularni hal qiling</p></div>${diqqatHTML(d.diqqat)}${d.etiborsiz ? `<button class="et-son" data-etibor="">E'tiborsiz qoldirilganlar: ${d.etiborsiz} ta</button>` : ""}</div>
        </div>
        <div class="grid g4 keep2" style="margin-bottom:16px">
          <div class="card kpi"><span class="ico">${ic("grad")}</span><div class="v num">${d.faol}<small>ta</small></div><div class="l">Faol o'quvchilar</div>
            <div class="d">${Object.keys(d.fanSoni).map(f => `${esc(f)}: <b>${d.fanSoni[f]}</b>`).join(" · ")}<br>Bu oy: <b>+${d.yangi}</b> keldi · <b>${d.ketdi}</b> ketdi</div></div>
          <a class="card kpi red" href="#/qarzdorlar" style="color:inherit"><span class="ico">${ic("alert")}</span><div class="v num">${d.qarzdor.soni}<small>ta</small></div><div class="l">Qarzdorlar</div>
            <div class="d">Jami qarz: <b>${som(d.qarzdor.summa)}</b></div></a>
          <div class="card kpi green"><span class="ico">${ic("wallet")}</span><div class="v num">${ming(Object.values(d.bugunKassa).reduce((a, x) => a + x, 0))}<small>so'm</small></div><div class="l">Bugungi tushum</div>
            <div class="d">${Object.keys(d.bugunKassa).map(u => `${esc(u)}: <b>${som(d.bugunKassa[u])}</b>`).join("<br>") || "Bugun to'lov yo'q"}<br>7 kunda: <b>${som(d.haftaKassa)}</b></div></div>
          <a class="card kpi amber" href="#/oqituvchilar" style="color:inherit"><span class="ico">${ic("teacher")}</span><div class="v num">${ming(d.oqtBerish)}<small>so'm</small></div><div class="l">O'qituvchilarga berilishi kerak</div>
            <div class="d">Bu oy ulush: <b>${som(M.ulush)}</b></div></a>
        </div>
        <div class="grid g-main" style="margin-bottom:16px">${reestrKarta(d.reestr, d.oy, true)}
          <div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Bugungi darslar</h3><p>${KUN[new Date().getDay()]}</p></div>${bugunlar}</div></div>
        ${d.qarzGuruh.length ? `<div class="card"><div class="card-h"><h3>Eng ko'p qarzi bor guruhlar</h3><p>Hozir o'qiyotgan oddiy o'quvchilar qarzi</p></div><div class="card-b tbl-wrap"><table class="tbl cards">
          <thead><tr><th>Guruh</th><th>O'qituvchi</th><th class="r">Qarzdorlar</th><th class="r">Qarz</th></tr></thead><tbody>
          ${d.qarzGuruh.map(g => `<tr class="click" onclick="location.hash='#/qarzdorlar?g=${encodeURIComponent(g.fan + "|" + g.guruh).replace(/'/g, "%27")}'"><td class="first">${esc(g.guruh)} · ${esc(g.fan)}</td><td data-l="O'qituvchi">${esc(g.oqt)}</td><td class="r" data-l="Qarzdorlar">${g.soni}</td><td class="r num bold" data-l="Qarz" style="color:var(--red)">${som(g.summa)}</td></tr>`).join("")}
          </tbody></table></div></div>` : ""}`;
      } else {
        const L = d.oqtHisob;
        h += `<div class="grid g4 keep2" style="margin-bottom:16px">
          <div class="card kpi"><span class="ico">${ic("grad")}</span><div class="v num">${d.faol}<small>ta</small></div><div class="l">O'quvchilarim</div><div class="d">${d.guruhSoni} ta guruh · bu oy +${d.yangi} / −${d.ketdi}</div></div>
          <a class="card kpi" href="#/qarzdorlar" style="color:inherit"><span class="ico">${ic("wallet")}</span><div class="v num">${d.toladiSoni}<small>/ ${d.toladiSoni + d.qarzSoni}</small></div><div class="l">To'laganlar</div><div class="d">Qarzi borlar: <b>${d.qarzSoni}</b> ta</div></a>
          <a class="card kpi" href="#/reestr" style="color:inherit"><span class="ico">${ic("bank")}</span><div class="v num">${d.reestr.foiz == null ? "—" : d.reestr.foiz + "%"}</div><div class="l">Reestr davomati</div><div class="d">${d.reestr.soni} ta reestr o'quvchi</div></a>
          <a class="card kpi ${L && L.qoldiq < 0 ? "red" : "green"}" href="#/oyligim" style="color:inherit"><span class="ico">${ic("wallet")}</span><div class="v num">${L && L.chet ? "—" : `${L ? ming(Math.abs(L.qoldiq)) : 0}<small>so'm</small>`}</div><div class="l">${L && L.chet ? `Hisob ${oyNomi(App.men.oqtOy)} oyidan` : L && L.qoldiq < 0 ? "Ortiqcha berilgan" : "Markaz berishi kerak"}</div><div class="d">Bu oy ulushingiz: <b>${L ? som(L.ulush) : "—"}</b></div></a>
        </div>
        <div class="grid g2"><div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Bugungi darslar</h3><p>${KUN[new Date().getDay()]}</p></div>${bugunlar}</div>
          <div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Diqqat talab qiladi</h3><p>Belgilanmagan darslar</p></div>${diqqatHTML(d.diqqat)}</div></div>`;
      }
      el.innerHTML = h;
      if (window.Bayram) Bayram.bosh(el);
      if (window.Push) Push.bosh(el);
    });
  };

  // ============================================================ GURUHLAR
  function guruhKarta(g, A) {
    const kun = (g.hafta || []).slice().sort((a, b) => ((a || 7) - (b || 7))).map(k => KUNQ[k]).join(", ");
    return `<div class="card" style="display:flex;flex-direction:column">
      <div class="card-h" style="display:flex;gap:10px;align-items:flex-start"><div style="flex:1;min-width:0"><h3>${esc(g.guruh)}</h3><p>${esc(g.oqt || "O'qituvchi yo'q")}</p></div><span class="pill blue">${esc(g.fan)}</span></div>
      <div class="card-b" style="flex:1">
        <div class="small muted" style="display:flex;gap:14px;flex-wrap:wrap;margin-bottom:12px"><span>${ic("cal")} ${esc(kun || g.kunlar)}</span><span>${ic("clock")} ${esc(g.vaqt || "—")}</span></div>
        <div style="display:flex;gap:18px;flex-wrap:wrap">
          <div><div class="bold num" style="font-size:20px">${g.soni}</div><div class="small muted">o'quvchi</div></div>
          <div><div class="bold num" style="font-size:20px">${g.reestr}</div><div class="small muted">reestr</div></div>
          <div><div class="bold num" style="font-size:20px">${g.otilgan}/${g.jami}</div><div class="small muted">dars o'tildi</div></div>
          ${A ? `<div><div class="bold num" style="font-size:20px;color:${g.qarz ? "var(--red)" : "inherit"}">${g.qarz}</div><div class="small muted">qarzdor</div></div>` : ""}
        </div>
        ${g.belgilanmagan ? `<div class="pill amber" style="margin-top:12px">${ic("alert")} ${g.belgilanmagan} ta dars belgilanmagan</div>` : ""}
      </div>
      <div style="display:flex;gap:8px;padding:0 20px 18px"><a class="btn pri sm" href="${jurnalH(g.fan, g.guruh)}">${ic("cal")} Jurnal</a>
        <a class="btn sm" href="#/oquvchilar?g=${encodeURIComponent(g.fan + "|" + g.guruh)}">${ic("users")} O'quvchilar</a>
        ${A ? `<button class="btn sm" data-tahrir="${esc(g.fan + "|" + g.guruh)}" aria-label="Tahrirlash">${ic("edit")}</button>` : ""}</div>
    </div>`;
  }

  function guruhModal(d, g) {
    const yangi = !g;
    g = g || { fan: d.fanlar[0], guruh: "", oqt: "", kunlar: "", vaqt: "" };
    const hafta = [1, 2, 3, 4, 5, 6, 0], tanl = new Set(g.hafta || []);
    modal({
      sarl: yangi ? "Yangi guruh" : `Guruh: ${g.guruh}`,
      html: `<div class="form">
        <div class="fld"><label>Fan</label><select class="inp" id="gf" ${yangi ? "" : "disabled"}>${d.fanlar.map(f => `<option ${f === g.fan ? "selected" : ""}>${esc(f)}</option>`).join("")}</select></div>
        <div class="fld"><label>Guruh nomi</label><input class="inp" id="gn" value="${esc(g.guruh)}" ${yangi ? "" : "disabled"} placeholder="Masalan: 3-guruh"></div>
        <div class="fld"><label>O'qituvchi</label><input class="inp" id="go" value="${esc(g.oqt)}" list="oqtList" placeholder="Ism"><datalist id="oqtList">${d.oqituvchilar.map(o => `<option>${esc(o)}</option>`).join("")}</datalist></div>
        <div class="fld"><label>Dars vaqti</label><input class="inp" id="gv" value="${esc(g.vaqt)}" placeholder="14:00"></div>
        <div class="fld full"><label>Dars kunlari</label><div style="display:flex;gap:6px;flex-wrap:wrap">${hafta.map(k => `<label class="chip check" style="cursor:pointer"><input type="checkbox" value="${k}" ${tanl.has(k) ? "checked" : ""}> ${KUNQ[k]}</label>`).join("")}</div></div>
      </div>
      ${yangi ? `<p class="small muted" style="margin:14px 0 0">Darslar dars kunlaridan avtomatik yaratiladi (joriy va keyingi oy). Nomini keyin o'zgartirib bo'lmaydi.</p>` : `<p class="small muted" style="margin:14px 0 0">O'qituvchi almashtirilsa — bundan keyingi oylar yangi o'qituvchiga yoziladi.</p>`}`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async m => {
        const kunlar = Array.from(m.querySelectorAll("input[type=checkbox]:checked")).map(x => ["Yak", "Du", "Se", "Chor", "Pay", "Ju", "Sha"][Number(x.value)]).join(", ");
        const r = await API.soro("guruhSaqla", { yangi, fan: yangi ? qiy(m, "#gf") : g.fan, guruh: yangi ? qiy(m, "#gn") : g.guruh, oqt: qiy(m, "#go"), kunlar, vaqt: qiy(m, "#gv") });
        API.keshTozala();
        toast("Saqlandi", "ok");
        App.route();
      } }]
    });
  }

  S.guruhlar = async el => {
    await App.yukla(el, "guruhlar", {}, d => {
      const fanlar = [...new Set(d.guruhlar.map(g => g.fan))];
      el.innerHTML = `<div class="head-row"><div><h1 class="page">${d.admin ? "Guruhlar" : "Guruhlarim"}</h1><p class="sub" style="margin:0">${d.guruhlar.length} ta guruh</p></div><div class="sp"></div>
        ${d.admin ? `<button class="btn pri" id="gYangi">${ic("plus")} Guruh qo'shish</button>` : ""}</div>
        ${fanlar.map(f => `<h3 style="margin:22px 0 12px">${esc(f)}</h3><div class="grid g3">${d.guruhlar.filter(g => g.fan === f).map(g => guruhKarta(g, d.admin)).join("")}</div>`).join("") || `<div class="card empty">Guruh yo'q</div>`}`;
      const y = el.querySelector("#gYangi");
      if (y) y.onclick = () => guruhModal(d);
      el.querySelectorAll("[data-tahrir]").forEach(b => b.onclick = () => guruhModal(d, d.guruhlar.find(g => g.fan + "|" + g.guruh === b.dataset.tahrir)));
    });
  };

  // ============================================================ DAVOMAT (bugungi va barcha guruhlar)
  S.davomat = async el => {
    await App.yukla(el, "guruhlar", {}, d => {
      const hk = new Date().getDay();
      const bugun = d.guruhlar.filter(g => (g.hafta || []).includes(hk)), qolgan = d.guruhlar.filter(g => !(g.hafta || []).includes(hk));
      const qator = g => `<a class="list-item" href="${jurnalH(g.fan, g.guruh)}"><span class="ic ${g.belgilanmagan ? "amber" : "blue"}">${ic(g.belgilanmagan ? "alert" : "cal")}</span>
        <div class="tx"><b>${esc(g.guruh)} · ${esc(g.fan)}</b><span>${esc(g.oqt || "—")} · ${esc(g.kunlar)} ${esc(g.vaqt)} · ${g.soni} o'quvchi${g.belgilanmagan ? ` · <b style="color:var(--amber)">${g.belgilanmagan} ta dars belgilanmagan</b>` : ""}</span></div><span class="chev">${ic("chev")}</span></a>`;
      el.innerHTML = `<h1 class="page">Davomat</h1><p class="sub">Guruhni tanlang — kelganlar va uyga vazifa qilganlarni belgilang. Dars kuni soat 07:00 dan belgilash mumkin.</p>
        <div class="grid g2"><div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Bugun (${KUN[hk]})</h3></div>${bugun.map(qator).join("") || `<div class="list-item"><div class="tx"><span>Bugun dars yo'q</span></div></div>`}</div>
        <div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Boshqa guruhlar</h3></div>${qolgan.map(qator).join("") || `<div class="list-item"><div class="tx"><span>—</span></div></div>`}</div></div>`;
    });
  };

  // ============================================================ JURNAL
  // Hali saqlanmagan belgilar (jurnal yopilgan bo'lsa ham): ilova fonga ketsa — darhol yuboriladi, internet tiklansa — qayta yuboriladi
  const saqlanmagan = new Set();
  const hammasiniSaqla = () => saqlanmagan.forEach(f => f());
  document.addEventListener("visibilitychange", () => { if (document.visibilityState === "hidden") hammasiniSaqla(); });
  window.addEventListener("online", hammasiniSaqla);
  window.addEventListener("beforeunload", e => { if (!saqlanmagan.size) return; hammasiniSaqla(); e.preventDefault(); e.returnValue = ""; });

  S.jurnal = async (el, arg, q) => {
    const fan = arg[0], guruh = arg[1];
    const f = App.filtr({ tab: q.tab || "dav" }, true);   // ochilgan bo'lim qaytganda ham o'sha
    let tab = f.tab, darsI = -1, d = null;
    const qadam = App.qadam, shuYerda = () => qadam === App.qadam;
    const tegildi = new Set();   // shu oynada belgi qo'yilgan darslar
    // Dars olinganmi (bazadagi dars_otildi bilan bir xil): ustoz oddiy o'quvchilardan kamida bittasini «Keldi» desa yoki «Hech kim kelmadi» ni bossa.
    // Kelajak edu'dan tushgan reestr belgisi yetarli emas — faqat guruhda oddiy o'quvchi bo'lmasa
    const otdiF = i => {
      const x = d.darslar[i]; if (!x || !x.ochiq) return false;
      if (!tegildi.has(i)) return !!x.otdi;
      let K = false, oddiy = false;
      for (const r of d.qatorlar) { const v = r.D[i]; if (kelajakR(r)) K = K || v === 1; else if (v === 1) return true; else if (v !== null) oddiy = true; }
      return !!x.olindi || (K && !oddiy);
    };
    const navbat = new Map();   // "id|c" → { id, c, v }
    let taymer = null, saqlanmoqda = false, uzildi = 0;
    const stEl = () => el.querySelector("#saveSt");
    const st = (t, rang) => { const s = stEl(); if (s) s.innerHTML = t ? `<span style="color:${rang || "var(--muted)"}">${t}</span>` : ""; };

    async function saqla() {
      if (saqlanmoqda || !navbat.size) return;
      saqlanmoqda = true; clearTimeout(taymer);
      const ozg = Array.from(navbat.values()); navbat.clear();
      st('<span class="spin" style="width:12px;height:12px"></span> Saqlanmoqda…');
      try { await API.soro("belgila", { fan, guruh, ozg }); uzildi = 0; st(`${ic("check")} Saqlandi`, "var(--green)"); API.keshTozala(); }
      catch (e) {
        if (e.kod === "TARMOQ") {
          // internet uzildi: belgilar yo'qolmaydi — navbatga qaytadi va o'zi qayta yuboriladi
          ozg.forEach(o => { const k = o.id + "|" + o.c; if (!navbat.has(k)) navbat.set(k, o); });
          if (!uzildi++) toast("Internet yo'q — belgilar saqlab turibdi, ulanish tiklangach o'zi yuboriladi. Sahifani yopmang", "err");
          st(`${ic("alert")} Saqlanmagan: ${navbat.size} ta — qayta urinilmoqda`, "var(--red)");
        } else {
          uzildi = 0; toast("Saqlanmadi: " + e.message, "err"); st("Saqlanmadi", "var(--red)");
          if (shuYerda()) try { await yukla(d && d.oy); } catch (x) { /* keyingi ochilishda yangilanadi */ }
        }
      }
      finally {
        saqlanmoqda = false;
        if (!navbat.size) saqlanmagan.delete(saqla);
        else if (uzildi) { clearTimeout(taymer); taymer = setTimeout(saqla, Math.min(5000 * uzildi, 30000)); }
        else saqla();
      }
    }
    const qoy = (id, c, v) => { navbat.set(id + "|" + c, { id, c, v }); saqlanmagan.add(saqla); st("O'zgarish bor…"); clearTimeout(taymer); taymer = setTimeout(saqla, 700); };

    async function yukla(oy) {
      if (!d) el.innerHTML = `<div class="loading"><span class="spin"></span> Jurnal yuklanmoqda…</div>`;
      const j = await API.soro("jurnal", { fan, guruh, oy });
      if (!shuYerda()) return;   // boshqa sahifa yoki oyga o'tib ketilgan
      d = j; tegildi.clear();
      if (darsI < 0 || oy) {
        const bugun = d.bugun;
        let i = d.darslar.findIndex(x => x.sana === bugun);
        if (i < 0) { i = -1; d.darslar.forEach((x, k) => { if (x.ochiq && x.sana <= bugun) i = k; }); }
        if (i < 0) i = d.darslar.findIndex(x => x.ochiq);
        darsI = Math.max(i, 0);
      }
      chiz();
    }

    const kelajakR = r => d.kelajak && r.reestr;   // bu oydan reestr davomati Kelajak edu'dan
    const oddiyF = i => d.qatorlar.filter(r => !kelajakR(r) && r.D[i] !== null);
    // Ikki qism alohida: ustoz davomati va Kelajak edu'dan tushgan reestr
    const holatMatn = i => {
      const x = d.darslar[i], a = oddiyF(i), k = d.qatorlar.filter(r => kelajakR(r) && r.D[i] !== null), kel = q => q.filter(r => r.D[i] === 1).length;
      const ustoz = !a.length ? "" : !otdiF(i) ? `<span class="pill amber">${ic("alert")} Davomat hali olinmagan</span>`
        : x.olindi && !kel(a) ? `<span class="pill green">${ic("check")} Davomat olindi: hech kim kelmadi</span>` : `<span class="pill green">${ic("check")} Davomat olindi: ${kel(a)} / ${a.length} keldi</span>`;
      const reestr = k.length ? `<span class="pill violet">Reestr (Kelajak edu): ${kel(k)} / ${k.length} keldi</span>` : "";
      return ustoz + reestr || "Hali hech kim belgilanmagan";
    };
    const kelajakT = r => `<button class="tg" disabled title="Reestr davomati Kelajak edu'dan olinadi">K ${r.K && r.K[1] ? `${r.K[0]}/${r.K[1]}` : "—"}</button>`;
    // reestr: Kelajak edu'dan ketma-ket tushgan belgi (o'zgartirib bo'lmaydi)
    const kelajakD = (qat, i) => { const v = qat.D[i];
      return v === 1 ? `<button class="tg on d kj" disabled title="Kelajak edu'dan: keldi">${ic("check")}<span class="tl"> Keldi</span><small>K</small></button>`
        : v === 0 ? `<button class="tg off d kj" disabled title="Kelajak edu'dan: kelmadi"><span class="tm">${ic("x")}</span><span class="tl">Kelmadi</span><small>K</small></button>`
        : `<button class="tg kj" disabled title="Kelajak edu'da hali belgilanmagan">K</button>`; };
    function holatD(qat, i, otdi) {
      if (kelajakR(qat)) return kelajakD(qat, i);
      const v = qat.D[i];
      if (v === null) return `<button class="tg" disabled title="Bu kuni guruhda emas">—</button>`;
      // telefonda faqat belgi (✓ / ✕ / bo'sh), kompyuterda yozuv bilan
      return v === 1 ? `<button class="tg on d" data-t="D" aria-label="Keldi">${ic("check")}<span class="tl"> Keldi</span></button>`
        : `<button class="tg ${otdi ? "off" : ""} d" data-t="D" aria-label="${otdi ? "Kelmadi" : "Keldi?"}">${otdi ? `<span class="tm">${ic("x")}</span>` : ""}<span class="tl">${otdi ? "Kelmadi" : "Keldi?"}</span></button>`;
    }
    function holatV(qat, i) {
      const v = qat.V[i];
      if (v === null) return `<button class="tg" disabled>—</button>`;
      return v === 1 ? `<button class="tg on v" data-t="V" aria-label="Vazifa qildi">${ic("check")}<span class="tl"> Vazifa</span></button>`
        : `<button class="tg v" data-t="V" aria-label="Vazifa"><span class="tl">Vazifa</span></button>`;
    }

    function chiz() {
      const tabs = [["dav", "Davomat va vazifa"], ["test", "Testlar"], ["nat", "Natijalar"], ["jad", "Jadval"]];
      let h = `<div class="head-row"><div><a href="#/davomat" class="small">${ic("left")} Davomat</a><h1 class="page" style="margin-top:6px">${esc(d.guruh)} · ${esc(d.fan)}</h1>
        <p class="sub" style="margin:0">${esc(d.oqt || "—")} · ${esc(d.kunlar)} ${esc(d.vaqt)}</p></div><div class="sp"></div>
        <span class="save-st" id="saveSt"></span>
        ${d.oylar.length > 1 ? `<select class="inp" id="oySel" style="width:auto">${d.oylar.map(o => `<option value="${o}" ${o === d.oy ? "selected" : ""}>${oyNomi(o)}</option>`).join("")}</select>` : ""}</div>
        <div class="tabs">${tabs.map(([k, t]) => `<button data-tab="${k}" class="${tab === k ? "on" : ""}">${t}</button>`).join("")}</div>
        ${d.kelajak && d.qatorlar.some(r => r.reestr) ? `<div class="note blue" style="margin-bottom:14px">${ic("bank")}<div><b>Reestr o'quvchilar davomati Kelajak edu'dan olinadi</b><p>Ularning «Keldi» belgisi Kelajak edu'dan ketma-ket tushadi (K): Kelajak'dagi 1-dars — guruhning 1-darsiga, 2-dars — 2-darsiga…, sanalar mos kelmasa ham. Saytda o'zgartirilmaydi. Vazifa va test ballari saytda belgilanadi.</p></div></div>` : ""}
        ${d.yopiq ? `<div class="note" style="margin-bottom:14px">${ic("lock")}<div><b>${oyNomi(d.oy)} yopilgan — faqat ko'rish</b><p>Davomat, vazifa va test ballarini o'zgartirib bo'lmaydi. Zarur bo'lsa admin «Oyni yopish» sahifasida oyni qayta ochadi.</p></div></div>` : ""}`;
      if (!d.darslar.length && !d.testlar.length) { el.innerHTML = h + `<div class="card empty">Bu oyda dars yo'q. Guruhning dars kunlari yozilganini tekshiring.</div>`; bog(); return; }
      if (tab === "dav") {
        const x = d.darslar[darsI] || {}, otdi = otdiF(darsI), dt = x.sana ? new Date(x.sana + "T00:00") : null;
        h += `<div class="dars-chips">${d.darslar.map((s, i) => { const dd = s.sana ? new Date(s.sana + "T00:00") : null;
          return `<button class="dchip ${i === darsI ? "on" : ""} ${s.ochiq ? "" : "yopiq"} ${otdiF(i) ? "otdi" : s.ochiq ? "olinmagan" : ""} ${s.sana === d.bugun ? "bugun" : ""}" data-dars="${i}"><b>${dd ? dd.getDate() : "?"}</b><small>${s.sana === d.bugun ? "bugun" : dd ? KUNQ[dd.getDay()] : ""}</small></button>`; }).join("")}</div>`;
        h += `<div class="card"><div class="card-h" style="display:flex;align-items:center;gap:10px;flex-wrap:wrap;padding-bottom:14px">
          <div style="flex:1"><h3>${dt ? `${dt.getDate()}-${UI.OYLAR[dt.getMonth()].toLowerCase()}, ${KUN[dt.getDay()].toLowerCase()}` : "Dars"}</h3>
          <div id="kelSoni" class="small muted" style="display:flex;gap:6px;flex-wrap:wrap;margin-top:6px">${x.ochiq ? holatMatn(darsI) : "Bu dars hali ochilmagan — dars kuni soat 07:00 da ochiladi"}</div></div>
          ${x.ochiq ? `<div style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn sm" id="hammaKeldi">${ic("check")} Hammasi keldi</button>${x.olindi ? `<button class="btn sm" id="hechKim" data-v="0">«Hech kim kelmadi» ni qaytarish</button>`
            : !otdi && oddiyF(darsI).length ? `<button class="btn sm" id="hechKim" data-v="1">${ic("x")} Hech kim kelmadi</button>` : ""}</div>` : ""}</div>
          ${x.ochiq ? `<div class="jbosh"><span>Keldi</span><span>Vazifa</span></div>` : ""}${x.ochiq ? d.qatorlar.map((r, k) => `<div class="jrow ${r.faol ? "" : "soya"}" data-id="${esc(r.id)}"><span class="n">${r.faol ? k + 1 : ""}</span><div class="nm"><b>${esc(r.ism)}</b>${r.reestr ? '<span class="pill violet" style="font-size:11px;padding:1px 7px">reestr</span> ' : ""}${!r.faol ? `<span class="small faint izoh">${esc(r.belgi || "ketgan")}</span>` : ""}</div>
            ${holatD(r, darsI, otdi)} ${holatV(r, darsI)}</div>`).join("") : `<div class="empty">${ic("lock")}<p>Dars ochilgach shu yerda belgilaysiz.</p></div>`}
        </div><p class="small muted" style="margin-top:10px">Davomat ustoz kamida bitta o'quvchini «Keldi» deb belgilaganda olingan hisoblanadi, shundan keyin qolganlar «Kelmadi» bo'ladi.${d.kelajak && d.qatorlar.some(r => r.reestr) ? " Kelajak edu'dan tushgan reestr belgisi (K) buni o'zgartirmaydi." : ""} Hech kim kelmagan bo'lsa, «Hech kim kelmadi» ni bosing. Boshqa guruhga o'tgan va ketganlar oy oxirigacha ro'yxat oxirida xira ko'rinadi, keyingi oydan chiqmaydi. «—» — o'quvchi o'sha kuni bu guruhda emas edi.</p>`;
      } else if (tab === "test") {
        const och = d.testlar.filter(t => t.max > 0 && t.ochiq !== false);
        h += `<div class="grid g-main"><div class="card"><div class="card-h"><h3>Test ballari</h3><p>${och.length ? "Ballni yozing — o'zi saqlanadi. Natija rasmi botga yuboriladi." : "Hali ochilgan test yo'q"}</p></div>
          <div class="card-b tbl-wrap">${och.length ? `<table class="tbl"><thead><tr><th>O'quvchi</th>${och.map(t => `<th class="c">${esc(t.nom)}<br><span class="faint">${t.max} ball</span></th>`).join("")}</tr></thead><tbody>
          ${d.qatorlar.map(r => `<tr data-id="${esc(r.id)}" class="${r.faol ? "" : "soya"}"><td>${esc(r.ism)}${!r.faol ? `<br><span class="faint small">${esc(r.belgi || "ketgan")}</span>` : ""}</td>${och.map(t => { const i = d.testlar.indexOf(t);
            return `<td class="c"><input class="inp ball num" type="number" inputmode="numeric" min="0" max="${t.max}" data-c="${t.c}" value="${r.T[i] === "" ? "" : esc(r.T[i])}"></td>`; }).join("")}</tr>`).join("")}
          </tbody></table>` : `<div class="empty">Test kuni kelganda ball kiritiladi. O'ngdagi forma orqali test sanasini yozing.</div>`}</div></div>
          <div class="card"><div class="card-h"><h3>Test qo'shish</h3><p>Test kuni ballar shu yerga kiritiladi</p></div><div class="card-b"><div class="stack">
            <div class="fld"><label>Sana</label><input class="inp" type="date" id="tSana" value="${d.bugun}"></div>
            <div class="fld"><label>Savollar soni (maksimal ball)</label><input class="inp" type="number" id="tSavol" min="1" inputmode="numeric" placeholder="15"></div>
            <button class="btn pri" id="tQosh">${ic("plus")} Qo'shish</button></div>
            <div id="tRoy" style="margin-top:16px"></div></div></div></div>`;
      } else if (tab === "nat") {
        h += `<div class="card"><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>O'quvchi</th>${d.natija.map(n => `<th class="r">${esc(n.nom)}</th>`).join("")}</tr></thead><tbody>
          ${d.qatorlar.map(r => `<tr class="${r.faol ? "" : "ketgan soya"}"><td class="first">${esc(r.ism)}${!r.faol ? `<br><span class="faint small">${esc(r.belgi || "ketgan")}</span>` : ""}${r.reestr ? ' <span class="pill violet" style="font-size:11px">reestr</span>' : ""}</td>${d.natija.map((n, i) => { const v = r.N[i];
            const rang = typeof v !== "number" ? "" : i === 4 ? (v > 0 ? "color:var(--green)" : v < 0 ? "color:var(--red)" : "") : v >= .85 ? "color:var(--green)" : v < .6 ? "color:var(--red)" : "";
            return `<td class="r num bold" data-l="${esc(n.nom)}" style="${rang}">${typeof v === "number" ? (i === 4 ? (v > 0 ? "+" : "") + Math.round(v * 100) + "%" : foiz(v)) : "—"}</td>`; }).join("")}</tr>`).join("")}
          </tbody></table></div></div><p class="small muted">Davomat va vazifa — o'tilgan darslar bo'yicha; reestr o'quvchida davomat oydagi barcha rejadagi darslarga nisbatan. Umumiy % — uchalasining o'rtachasi.</p>`;
      } else {
        h += `<div class="card"><div class="card-b tbl-wrap"><table class="grid-j"><thead><tr><th class="nm">O'quvchi</th>${d.darslar.map(s => `<th colspan="2" title="${sana(s.sana)}">${s.sana ? Number(s.sana.slice(8)) : "?"}</th>`).join("")}</tr>
          <tr><th class="nm"></th>${d.darslar.map(() => `<th class="faint">D</th><th class="faint">V</th>`).join("")}</tr></thead><tbody>
          ${d.qatorlar.map(r => `<tr data-id="${esc(r.id)}" class="${r.faol ? "" : "soya"}"><td class="nm">${esc(r.ism)}${!r.faol ? `<br><span class="faint small">${esc(r.belgi || "ketgan")}</span>` : ""}</td>${d.darslar.map((s, i) => {
            const a = r.D[i], b = r.V[i];
            return (kelajakR(r) ? (a === null ? `<td class="na" title="Kelajak edu'da hali yo'q">K</td>` : `<td class="cl t${a} kj" title="Kelajak edu'dan">${a ? "✓" : "✗"}</td>`) : a === null ? `<td class="na">·</td>` : `<td class="cl t${a}" data-c="${s.d}" data-k="D" data-i="${i}">${a ? "✓" : otdiF(i) ? "✗" : "○"}</td>`) +
              (b === null ? `<td class="na">·</td>` : `<td class="cl v${b}" data-c="${s.v}" data-k="V" data-i="${i}">${b ? "✓" : "○"}</td>`); }).join("")}</tr>`).join("")}
          </tbody></table></div></div><p class="small muted">D — davomat, V — uyga vazifa. Katakni bosing: belgi qo'yiladi / olinadi. Kulrang nuqta — o'sha kuni guruhda emas yoki dars hali ochilmagan.</p>`;
      }
      // belgi qo'yilganda sahifa joyida qolsin (telefonda ro'yxat tepaga sakramasin)
      const y = window.scrollY, gx = (el.querySelector(".tbl-wrap") || {}).scrollLeft || 0;
      el.innerHTML = h;
      bog();
      window.scrollTo(0, y);
      const tw = el.querySelector(".tbl-wrap"); if (tw && gx) tw.scrollLeft = gx;
      // sana tugmachalari faqat yonga suriladi (scrollIntoView butun sahifani siljitardi)
      const on = el.querySelector(".dchip.on");
      if (on && on.parentElement) { const w = on.parentElement; w.scrollLeft = on.offsetLeft - w.offsetLeft - (w.clientWidth - on.offsetWidth) / 2; }
    }

    function bog() {
      el.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { tab = f.tab = b.dataset.tab; chiz(); if (tab === "test") testRoy(); });
      const os = el.querySelector("#oySel");
      if (os) os.onchange = () => App.oyQoy(os.value);
      el.querySelectorAll("[data-dars]").forEach(b => b.onclick = () => { darsI = Number(b.dataset.dars); chiz(); });
      if (d.yopiq) { el.querySelectorAll(".jrow .tg, input.ball, #hammaKeldi, #tQosh, #tSana, #tSavol").forEach(x => { x.disabled = true; }); return; }   // yopilgan oy — faqat ko'rish
      // Belgi: faqat bosilgan tugma almashtiriladi (sahifa qayta chizilmaydi — telefonda ekran sakramaydi)
      const tgBos = b => {
        const row = b.closest(".jrow"), id = row.dataset.id, r = d.qatorlar.find(x => x.id === id), x = d.darslar[darsI], D = b.dataset.t === "D";
        const arr = D ? r.D : r.V, v = arr[darsI] === 1 ? 0 : 1, oldin = otdiF(darsI), hechEdi = !!x.olindi;
        arr[darsI] = v; tegildi.add(darsI); if (D && v === 1) x.olindi = false; qoy(id, D ? x.d : x.v, v === 1);
        if (otdiF(darsI) !== oldin || hechEdi !== !!x.olindi) { chiz(); st("O'zgarish bor…"); return; }   // dars "o'tilgan" bo'ldi/bo'lmadi — boshqa qatorlar ham o'zgaradi
        const t = document.createElement("div"); t.innerHTML = D ? holatD(r, darsI, otdiF(darsI)) : holatV(r, darsI);
        const nb = t.firstElementChild; b.replaceWith(nb); nb.onclick = () => tgBos(nb);
        const ks = el.querySelector("#kelSoni"); if (ks) ks.innerHTML = holatMatn(darsI);
      };
      el.querySelectorAll(".jrow .tg:not([disabled])").forEach(b => b.onclick = () => tgBos(b));
      const hk = el.querySelector("#hammaKeldi");
      if (hk) hk.onclick = () => { const x = d.darslar[darsI]; tegildi.add(darsI); x.olindi = false; d.qatorlar.forEach(r => { if (r.D[darsI] === 0 && r.faol && !kelajakR(r)) { r.D[darsI] = 1; qoy(r.id, x.d, true); } }); chiz(); if (navbat.size) st("O'zgarish bor…"); };
      const hech = el.querySelector("#hechKim");
      if (hech) hech.onclick = async () => {
        const x = d.darslar[darsI], v = hech.dataset.v === "1", n = oddiyF(darsI).length;
        if (v && !(await tasdiq(`Bu darsga oddiy o'quvchilardan <b>hech kim kelmadimi</b>?<br><span class="small muted">${n} ta o'quvchi «Kelmadi» bo'ladi va dars o'tilgan hisoblanadi.${x.sana === d.bugun ? " Botga ulangan ota-onalarga kechqurun xabar boradi." : ""}</span>`, "Ha, hech kim kelmadi"))) return;
        hech.disabled = true;
        try {
          await saqla();
          const j = await API.soro("davomatOlindi", { fan, guruh, dars: x.d, olindi: v });
          x.olindi = j.olindi; x.otdi = j.otdi; tegildi.delete(d.darslar.indexOf(x)); API.keshTozala();
          if (shuYerda()) { chiz(); st(`${ic("check")} Saqlandi`, "var(--green)"); }
        } catch (e) { hech.disabled = false; toast(e.message, "err"); }
      };
      el.querySelectorAll("td.cl:not(.kj)").forEach(c => c.onclick = () => {
        const id = c.closest("tr").dataset.id, r = d.qatorlar.find(x => x.id === id), i = Number(c.dataset.i), arr = c.dataset.k === "D" ? r.D : r.V;
        const oldin = otdiF(i); arr[i] = arr[i] === 1 ? 0 : 1; tegildi.add(i); if (c.dataset.k === "D" && arr[i] === 1) d.darslar[i].olindi = false; qoy(id, Number(c.dataset.c), arr[i] === 1);
        if (otdiF(i) !== oldin) { chiz(); st("O'zgarish bor…"); return; }
        const a = arr[i]; c.className = `cl ${c.dataset.k === "D" ? "t" + a : "v" + a}`; c.textContent = a ? "✓" : c.dataset.k === "D" && otdiF(i) ? "✗" : "○";
      });
      el.querySelectorAll("input.ball").forEach(inp => inp.onchange = () => {
        const id = inp.closest("tr").dataset.id, c = Number(inp.dataset.c), t = d.testlar.find(x => x.c === c), r = d.qatorlar.find(x => x.id === id);
        const v = inp.value === "" ? "" : Number(inp.value);
        if (v !== "" && (isNaN(v) || v < 0 || v > t.max)) { toast(`Ball 0 dan ${t.max} gacha`, "err"); inp.value = r.T[d.testlar.indexOf(t)]; return; }
        r.T[d.testlar.indexOf(t)] = v; qoy(id, c, v);
      });
      const tq = el.querySelector("#tQosh");
      if (tq) tq.onclick = async () => {
        tq.disabled = true;
        try { const r = await API.soro("testQosh", { fan, guruh, sana: el.querySelector("#tSana").value, savol: el.querySelector("#tSavol").value });
          toast("Test qo'shildi. Test kuni ballarni kiritasiz", "ok"); testRoy(); }
        catch (e) { toast(e.message, "err"); } finally { tq.disabled = false; }
      };
    }
    async function testRoy() {
      const w = el.querySelector("#tRoy");
      if (!w) return;
      try { const r = await API.soro("testlar", { fan, guruh });
        w.innerHTML = r.testlar.length ? `<div class="small muted" style="margin-bottom:6px">Yozilgan testlar</div>` + r.testlar.slice(0, 12).map(t => `<div style="display:flex;justify-content:space-between;padding:6px 0;border-top:1px solid var(--line2)"><span>${sana(t.sana)} · ${t.savol} savol</span><span class="small ${/^⚠️/.test(t.holat) ? "" : "muted"}">${esc(t.holat || "kutilmoqda")}</span></div>`).join("") : "";
      } catch (e) { w.textContent = e.message; }
    }
    await yukla(q.oy || App.oy);
    if (tab === "test") testRoy();
  };

  // ============================================================ O'QUVCHILAR
  const holatPill = t => t.och ? `<span class="pill gray">O'chirilgan</span>` : t.ketgan ? `<span class="pill gray">Ketgan${t.ketganSana ? " · " + sana(t.ketganSana) : ""}</span>` : `<span class="pill green">Faol</span>`;
  App.holatPill = holatPill;
  // 45-qism: ota-ona botga ulangan bo'lsa — telefon yonida Telegram belgisi
  const botB = t => t.bot > 0 ? ` <span class="pill blue" title="Ota-ona botga ulangan${t.bot > 1 ? " (" + t.bot + " kishi)" : ""}" style="padding:2px 6px;vertical-align:middle">${ic("bot")}${t.bot > 1 ? " " + t.bot : ""}</span>` : "";

  function oquvchiModal(d, t, tayyor) {
    const yangi = !t;
    t = t || { fan: d.fanlar[0] && d.fanlar[0].fan, guruh: "", ism: "", tel: "", narx0: "", reestr: false, holat: "Faol", qosh: UI.bugunK() };
    const gOpt = fan => d.guruhlar.filter(g => g.fan === fan).map(g => `<option ${g.guruh === t.guruh ? "selected" : ""}>${esc(g.guruh)}</option>`).join("");
    const m = modal({
      sarl: yangi ? "Yangi o'quvchi" : t.ism,
      html: `<div class="form">
        <div class="fld"><label>Fan</label><select class="inp" id="of" ${yangi ? "" : "disabled"}>${d.fanlar.map(f => `<option ${f.fan === t.fan ? "selected" : ""}>${esc(f.fan)}</option>`).join("")}</select></div>
        <div class="fld"><label>Guruh</label><select class="inp" id="og"><option value="">— tanlang —</option>${gOpt(t.fan)}</select></div>
        <div class="fld full"><label>FISH (familiya, ism)</label><input class="inp" id="oi" value="${esc(t.ism)}" placeholder="Masalan: Rahimov Sardor" autocomplete="off"></div>
        <div class="fld"><label>Ota-ona telefoni</label><input class="inp" id="ot" value="${esc(t.tel)}" inputmode="tel" placeholder="901234567"></div>
        <div class="fld"><label>Oylik narx (so'm)</label><input class="inp" id="on" value="${t.narx0 ? t.narx0 : ""}" inputmode="numeric" placeholder="200000" ${t.reestr || !yangi ? "disabled" : ""}><span class="small faint">${yangi ? "Bir marta yoziladi, keyingi o'zgarishlar «Moliya» bo'limida" : "Bu yerda o'zgarmaydi — narx o'quvchi sahifasidagi «Moliya» tugmasida yoziladi"}</span></div>
        <div class="fld"><label>Qo'shilgan sana</label><input class="inp" type="date" id="oq" value="${esc(t.qosh || UI.bugunK())}"></div>
        <div class="fld" style="justify-content:flex-end"><label class="check"><input type="checkbox" id="or" ${t.reestr ? "checked" : ""}> Reestr (davlat o'qitadi)</label></div>
        <div class="fld" id="ojW"><label>JSHSHIR (14 ta raqam)</label><input class="inp num" id="oj" inputmode="numeric" maxlength="20" value="${esc(t.jshshir || "")}" placeholder="12345678901234"><span class="small faint">Kelajak edu davomati shu orqali topiladi (ism mos kelmasa ham)</span></div>
        ${yangi ? "" : `<div class="fld"><label>Holat</label><select class="inp" id="oh"><option ${!t.ketgan ? "selected" : ""}>Faol</option><option ${t.ketgan ? "selected" : ""}>Ketgan</option></select></div>
        <div class="fld" id="okW"><label>Ketgan sana (oxirgi kuni)</label><input class="inp" type="date" id="ok" value="${esc(t.ketganSana || UI.bugunK())}"></div>
        <div class="fld" id="osW"><label>Guruhga o'tgan sana</label><input class="inp" type="date" id="os" value="${UI.bugunK()}"><span class="small faint">Faqat guruh o'zgarsa kerak</span></div>`}
      </div>
      ${yangi ? "" : `<p class="small muted" style="margin:14px 0 0">O'quvchi o'chirilmaydi: «Ketgan» qilinsa ro'yxat oxiriga tushadi, ketgan oyi kelgan darslariga qarab hisoblanadi. To'lanmagan puli qarzdorlardan chiqib, «Tasdiq kutmoqda» ga tushadi: admin tasdiqlagandagina zararga o'tadi. Darslari, to'lovlari va hisobi o'chmaydi.</p>`}`,
      tugmalar: [{ matn: "Bekor" }, { matn: yangi ? "Qo'shish" : "Saqlash", cls: "pri", f: async el => {
        const p = { fan: yangi ? qiy(el, "#of") : t.fan, id: yangi ? undefined : t.id, fish: qiy(el, "#oi"), guruh: qiy(el, "#og"), tel: qiy(el, "#ot"),
          narx: yangi && !qiy(el, "#or") ? pul(qiy(el, "#on")) : "", reestr: qiy(el, "#or"), qosh: qiy(el, "#oq"), jshshir: qiy(el, "#oj") };
        if (!yangi) { p.holat = qiy(el, "#oh"); p.ketgan = qiy(el, "#ok"); if (p.guruh !== t.guruh) p.otishSana = qiy(el, "#os"); }
        let r;
        for (let i = 0; i < 3 && !r; i++) {   // kerak bo'lsa so'raydi: bir xil ismli o'quvchi / bitta bolani birlashtirish
          try { r = await API.soro("oquvchiSaqla", p); }
          catch (e) {
            if (e.kod === "TAKROR" && !p.majbur) { if (!(await tasdiq(esc(e.message), "Ha, qo'shilsin"))) return false; p.majbur = true; continue; }
            if (e.kod === "BIRLASHTIR" && !p.birlashtir) {
              if (!(await tasdiq(`${esc(e.message)}<p class="small muted" style="margin:10px 0 0">Bitta bola bazada ikki marta yozilgan bo'lsa (masalan matematikada bir ism, ingliz tilida boshqacha) — bitta yozuvga birlashtiriladi. Ikkala fan, to'lovlar, davomat va guruhlar saqlanadi; hech narsa o'chirilmaydi.</p>`, "Ha, bitta bola — birlashtirish"))) return false;
              p.birlashtir = true; continue; }
            throw e;
          }
        }
        API.keshTozala();
        toast(`${yangi ? "Qo'shildi" : "Saqlandi"}: ${r.id}${r.ketdi && r.kut > 0 ? ` · ${som(r.kut)} qarzi tasdiq kutmoqda` : r.qaytdi && r.zarar > 0 ? ` · ${som(r.zarar)} zararligicha qoldi (To'lovlar'da «Zarar» bekor qilinsa, qarzga qaytadi)` : ""}`, "ok");
        if (tayyor) tayyor(r); else App.route();
      } }]
    });
    const el = m.el, fs = el.querySelector("#of"), rr = el.querySelector("#or"), oh = el.querySelector("#oh"), og = el.querySelector("#og");
    fs.onchange = () => { t.guruh = ""; og.innerHTML = `<option value="">— tanlang —</option>` + gOpt(fs.value); };
    const jw = () => { el.querySelector("#ojW").style.display = rr.checked ? "" : "none"; };
    rr.onchange = () => { el.querySelector("#on").disabled = rr.checked || !yangi; jw(); }; jw();
    const kor = () => { if (!oh) return; el.querySelector("#okW").style.display = oh.value === "Ketgan" ? "" : "none"; el.querySelector("#osW").style.display = og.value !== t.guruh && og.value ? "" : "none"; };
    if (oh) { oh.onchange = kor; og.addEventListener("change", kor); kor(); }
  }
  App.oquvchiModal = oquvchiModal;

  S.oquvchilar = async (el, arg, q) => {
    const f0 = { s: "", fan: q.g ? q.g.split("|")[0] : "", g: q.g || "", holat: "Faol", tolov: "", reestr: q.reestr || "", maxsus: q.f || "" }, f = App.filtr(f0, !!(q.g || q.f || q.reestr));
    const d = await App.yukla(el, "oquvchilar", {}, dd => chiz(dd));
    if (q.yangi && d && d.admin) { App.yangiOlib(); oquvchiModal(d); }
    function chiz(d) {
      if (!q.g && f.g && !d.guruhlar.some(g => g.fan + "|" + g.guruh === f.g)) f.g = "";   // eslab qolingan guruh endi yo'q
      const norm = s => String(s || "").toLowerCase().replace(/[ʻʼ'`‘’]/g, "");
      const tal = d.tal.filter(t => {
        if (f.maxsus === "narxsiz") return !t.ketgan && !t.reestr && !(Number((t.narx || {})[d.joriy]) > 0) && !(t.narx0 > 0);
        if (f.maxsus === "jshshirsiz") return !t.ketgan && t.reestr && !t.jshshir;
        if (f.maxsus === "tarix") return !t.ketgan && (t.tarix || []).some(e => !e[1]);
        if (f.s && !norm(t.ism + " " + t.id + " " + t.tel).includes(norm(f.s))) return false;
        if (f.fan && t.fan !== f.fan) return false;
        if (f.g && t.fan + "|" + t.guruh !== f.g) return false;
        if (f.holat === "Faol" && t.ketgan) return false;
        if (f.holat === "Ketgan" && !t.ketgan) return false;
        if (f.tolov && t.tolov !== f.tolov) return false;
        if (f.reestr === "1" && !t.reestr) return false;
        return true;
      }).sort((a, b) => (a.ketgan - b.ketgan) || a.fan.localeCompare(b.fan) || a.ism.localeCompare(b.ism));
      const faolS = d.tal.filter(t => !t.ketgan).length;
      const davK = t => { const v = (t.dav || {})[App.oy]; return typeof v === "number" ? Math.round(v * 100) + "%" : "—"; };
      el.innerHTML = `<div class="head-row"><div><h1 class="page">${d.admin ? "O'quvchilar" : "O'quvchilarim"}</h1><p class="sub" style="margin:0">Faol: ${faolS} · Ketgan: ${d.tal.length - faolS}</p></div><div class="sp"></div>
        ${d.admin ? `<button class="btn pri" id="oYangi">${ic("plus")} O'quvchi qo'shish</button>` : ""}</div>
        ${f.maxsus ? `<div class="note blue" style="margin-bottom:14px"><div style="flex:1"><b>${f.maxsus === "narxsiz" ? "Oylik narxi yozilmagan o'quvchilar" : f.maxsus === "jshshirsiz" ? "JSHSHIR yozilmagan reestr o'quvchilar" : "Guruh tarixida bo'sh guruh bor"}</b><p>${f.maxsus === "narxsiz" ? "O'quvchini oching → «Moliya» tugmasi orqali narx yozing" : f.maxsus === "jshshirsiz" ? "O'quvchini oching → «Tahrirlash» → JSHSHIR (14 raqam) → «Saqlash». Kelajak edu davomati shu orqali topiladi" : "O'quvchini oching → «Tahrirlash» → «Saqlash» — tarix tuzatiladi"}</p>${d.admin && f.maxsus !== "tarix" ? etTugma(f.maxsus === "narxsiz" ? "narx" : "jshshir") : ""}</div><a href="#/oquvchilar" class="btn sm">Filtrni olib tashlash</a></div>` : ""}
        <div class="filters"><input class="inp grow" id="fs" placeholder="Ism, ID yoki telefon…" value="${esc(f.s)}">
          <select class="inp" id="ff"><option value="">Barcha fanlar</option>${d.fanlar.map(x => `<option ${x.fan === f.fan ? "selected" : ""}>${esc(x.fan)}</option>`).join("")}</select>
          <select class="inp" id="fg"><option value="">Barcha guruhlar</option>${d.guruhlar.filter(g => !f.fan || g.fan === f.fan).map(g => `<option value="${esc(g.fan + "|" + g.guruh)}" ${g.fan + "|" + g.guruh === f.g ? "selected" : ""}>${esc(g.guruh)} · ${esc(g.fan)}</option>`).join("")}</select>
          <select class="inp" id="fh">${["Faol", "Ketgan", "Hammasi"].map(x => `<option ${x === f.holat ? "selected" : ""}>${x}</option>`).join("")}</select>
          <select class="inp" id="ft"><option value="">To'lov: hammasi</option><option value="toladi" ${f.tolov === "toladi" ? "selected" : ""}>To'lagan</option><option value="qarz" ${f.tolov === "qarz" ? "selected" : ""}>Qarzdor</option><option value="reestr" ${f.tolov === "reestr" ? "selected" : ""}>Reestr</option><option value="kut" ${f.tolov === "kut" ? "selected" : ""}>Ketgan: tasdiq kutmoqda</option><option value="zarar" ${f.tolov === "zarar" ? "selected" : ""}>Ketgan: zararga o'tgan</option></select>
          ${f.s || f.fan || f.g || f.tolov || f.reestr || f.holat !== "Faol" ? `<button class="btn" id="fToz">${ic("x")} Filtrni tozalash</button>` : ""}
        </div>
        <div class="card"><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>FISH</th><th>Fan · guruh</th><th>Holat</th><th>Telefon</th><th>To'lov</th>${d.admin ? `<th class="r">Qarz / avans</th>` : ""}<th class="r">Davomat (${UI.OYLAR[Number(App.oy.slice(5)) - 1].slice(0, 3)})</th></tr></thead><tbody>
        ${tal.map(t => `<tr class="click ${t.ketgan ? "ketgan" : ""}" data-id="${esc(t.id)}"><td class="first"><b>${esc(t.ism)}</b> <span class="faint small">${esc(t.id)}</span></td>
          <td data-l="Guruh">${esc(t.guruh)} · ${esc(t.fan)}</td><td data-l="Holat">${holatPill(t)}</td>
          <td data-l="Telefon">${t.tel ? `<a href="tel:${esc(t.tel)}" onclick="event.stopPropagation()">${esc(t.tel)}</a>` : "—"}${botB(t)}</td>
          <td data-l="To'lov">${tolovPill(t.tolov)}</td>
          ${d.admin ? `<td class="r num" data-l="Qarz / avans">${t.qarz > 0 ? `<b style="color:var(--red)">${som(t.qarz)}</b>` : t.kut > 0 ? `<b style="color:var(--amber)" title="Zarar tasdig'ini kutmoqda">${som(t.kut)}</b>` : t.avans > 0 ? `<span style="color:var(--green)">+${som(t.avans)}</span>` : "—"}</td>` : ""}
          <td class="r num" data-l="Davomat">${davK(t)}</td></tr>`).join("") || `<tr><td colspan="7" class="empty">Topilmadi</td></tr>`}
        </tbody></table></div></div>`;
      const fs = el.querySelector("#fs");
      fs.oninput = () => { f.s = fs.value; const p = fs.selectionStart; chiz(d); const n = el.querySelector("#fs"); n.focus(); n.setSelectionRange(p, p); };
      el.querySelector("#ff").onchange = e => { f.fan = e.target.value; f.g = ""; chiz(d); };
      el.querySelector("#fg").onchange = e => { f.g = e.target.value; chiz(d); };
      el.querySelector("#fh").onchange = e => { f.holat = e.target.value; chiz(d); };
      const tz = el.querySelector("#fToz"); if (tz) tz.onclick = () => { if (q.g || q.f || q.reestr) { App.filtrUnut(); location.hash = "#/oquvchilar"; return; } Object.assign(f, f0); chiz(d); };
      el.querySelector("#ft").onchange = e => { f.tolov = e.target.value; if ((f.tolov === "kut" || f.tolov === "zarar") && f.holat === "Faol") f.holat = "Ketgan"; chiz(d); };
      el.querySelectorAll("tr[data-id]").forEach(r => r.onclick = () => { location.hash = "#/oquvchi/" + encodeURIComponent(r.dataset.id); });
      const y = el.querySelector("#oYangi");
      if (y) y.onclick = () => oquvchiModal(d);
    }
  };

  // Oy hisobi yonidagi izoh: ketgan oyi qanday chiqqani, narx, yopilgan oy
  const hisobIzoh = (t, x) => x.oy === "ESKI" ? "tizimdan oldingi" : [x.jami ? `${x.kel} / ${x.jami} dars` : "", t.reestr ? "" : x.narx ? `narx\u00a0${ming(x.narx).replace(/\s/g, "\u00a0")}${Number(x.cheg) > 0 ? ` − ${Number(x.cheg)}%` : ""}` : "narx yozilmagan"].filter(Boolean).join(" · ");
  const qolganB = x => x.qoldi > 0 ? `<b style="color:var(--red)">${ming(x.qoldi)}</b>` : x.kut > 0 ? `<b style="color:var(--amber)">${ming(x.kut)}</b>` : x.zarar > 0 ? `<span class="muted">zarar ${ming(x.zarar)}</span>` : "—";
  App.hisobIzoh = hisobIzoh;

  // Ketganlar qarzini zararga o'tkazish — faqat admin tasdig'i bilan (bitta yoki bir nechta o'quvchi)
  App.zararTasdiq = async (tal, tayyor) => {
    const jami = tal.reduce((a, t) => a + t.kut, 0);
    const kim = tal.length === 1 ? `<b>${esc(tal[0].ism)}</b> qarzi <b>${som(jami)}</b>` : `<b>${tal.length} ta</b> ketgan o'quvchining jami <b>${som(jami)}</b> qarzi`;
    const r = await pinTasdiq({ ha: "Zararga o'tkazish", html: `<p style="margin:0">${kim} zararga o'tkazilsinmi?</p><p class="small muted" style="margin:10px 0 0">Hisobotlarda zarar bo'lib ko'rinadi. Keyin to'lasa, zarar o'zi kamayadi. Xato bo'lsa «Qarzdorlar» sahifasi pastidagi «Qaytarish» tugmasi bilan ortga olasiz.</p>`,
      yubor: async pin => { try { return await API.soro("zararTasdiq", { royxat: tal.map(t => ({ id: t.id, summa: t.kut })), pin }); } catch (e) { if (e.kod !== "ESKIRGAN") throw e; toast(e.message, "err"); return { eskirgan: true }; } } });
    if (!r) return;
    if (!r.eskirgan) toast(`Zararga o'tdi: ${som(r.summa)}`, "ok");
    API.keshTozala();
    if (tayyor) tayyor(); else App.route();
  };

  // ============================================================ O'QUVCHI (bitta)
  S.oquvchi = async (el, arg) => {
    const id = arg[0];
    await App.yukla(el, "oquvchi", { id }, d => {
      const t = d.t, A = !!d.tolovlar;
      let h = `${App.orqaga("#/oquvchilar", "O'quvchilar")}
        <div class="head-row" style="margin-top:8px"><span class="av" style="width:52px;height:52px;font-size:18px">${esc(UI.bosh(t.ism))}</span>
        <div><h1 class="page">${esc(t.ism)}</h1><div style="display:flex;gap:6px;flex-wrap:wrap">${holatPill(t)} <span class="pill blue">${esc(t.fan)} · ${esc(t.guruh)}</span> ${t.reestr ? '<span class="pill violet">Reestr</span>' : ""} ${tolovPill(t.tolov)}</div></div>
        <div class="sp"></div>${A ? `<button class="btn" id="tTah">${ic("edit")} Tahrirlash</button><button class="btn" id="tMol">${ic("wallet")} Moliya</button><button class="btn ok" id="tTol">${ic("plus")} To'lov</button>` : ""}</div>
        <div class="grid g2"><div class="card"><div class="card-h"><h3>Ma'lumot</h3></div><div class="card-b">
          <table class="tbl"><tbody>
          <tr><td class="muted">ID</td><td>${esc(t.id)}</td></tr><tr><td class="muted">Ota-ona telefoni</td><td>${t.tel ? `<a href="tel:${esc(t.tel)}">${ic("phone")} ${esc(t.tel)}</a>` : "—"}${botB(t)}</td></tr>
          <tr><td class="muted">Qo'shilgan</td><td>${sana(t.qosh)}</td></tr>${A && t.reestr ? `<tr><td class="muted">JSHSHIR</td><td>${t.jshshir ? esc(t.jshshir) : '<span style="color:var(--red)">yozilmagan</span>'}</td></tr>` : ""}${t.ketgan ? `<tr><td class="muted">Ketgan</td><td>${sana(t.ketganSana)}</td></tr>` : ""}
          ${A ? `<tr><td class="muted">Boshlang'ich narx</td><td>${t.reestr ? "Reestr — davomatga qarab" : som(t.narx0)}</td></tr><tr><td class="muted">Chegirma</td><td>${t.cheg === "" ? "—" : t.cheg + "%"}</td></tr>` : ""}
          </tbody></table>
          ${(t.tarix || []).length ? `<div class="small muted" style="margin:14px 0 6px;display:flex;align-items:center;gap:10px"><span>Guruh tarixi</span>${A && t.azolik ? `<button class="btn sm" id="tTar">${ic("edit")} Tuzatish</button>` : ""}</div>${t.tarix.slice().sort((x, y) => x[0] < y[0] ? -1 : x[0] > y[0] ? 1 : 0).map(e => `<div style="display:flex;gap:10px;padding:5px 0"><span class="pill ${e[2] === "Faol" ? "green" : "gray"}">${sana(e[0])}</span><span>${esc(e[1] || "(guruhsiz)")} — ${esc(e[2])}</span></div>`).join("")}` : ""}
        </div></div>
        <div class="card"><div class="card-h"><h3>Oylar bo'yicha</h3><p>${A ? "Hisob, to'langani va qolgani, so'mda" : "Davomat"}</p></div><div class="card-b tbl-wrap"><table class="tbl oy-t"><thead><tr><th>Oy</th>${A ? `<th class="r">Hisob</th><th class="r">To'langan</th><th class="r">Qolgan</th>` : ""}<th class="r">Davomat</th></tr></thead><tbody>
          ${A && t.oyHisob ? (t.oyHisob.map(x => `<tr><td>${x.oy === "ESKI" ? "Oldingi qarz" : oyNomi(x.oy)}${hisobIzoh(t, x) ? `<br><span class="small faint">${hisobIzoh(t, x)}</span>` : ""}</td>
              <td class="r num">${ming(x.hisob)}</td><td class="r num">${x.tol ? ming(x.tol) : "—"}</td><td class="r num">${qolganB(x)}</td>
              <td class="r num">${typeof (t.dav || {})[x.oy] === "number" ? foiz(t.dav[x.oy]) : "—"}</td></tr>`).join("") +
            (t.ketgan ? "" : d.oylar.filter(o => o > d.joriy).map(o => `<tr class="faint"><td>${oyNomi(o)}</td><td class="r num">${ming((t.ch || {})[o] || 0)}</td><td class="r">—</td><td class="r">—</td><td class="r">—</td></tr>`).join("")))
          : d.oylar.map(o => `<tr><td>${oyNomi(o)}</td>${A ? `<td class="r num">${som((t.ch || {})[o] || 0)}</td><td></td><td></td>` : ""}<td class="r num">${typeof (t.dav || {})[o] === "number" ? foiz(t.dav[o]) : "—"}</td></tr>`).join("")}
          </tbody>${A ? `<tfoot><tr><td>Jami</td><td class="r num">${ming(t.hisob + Math.max(t.oldingi, 0))}</td><td class="r num">${ming(t.tol)}</td><td class="r num">${ming(t.qarz + (t.kut || 0))}</td><td></td></tr></tfoot>` : ""}</table>
          ${A ? `<div class="grid g3 keep2" style="margin-top:14px"><div><div class="small muted">To'langan</div><b class="num">${som(t.tol)}</b></div>
            ${t.kut > 0 ? `<div><div class="small muted">Zarar tasdig'ini kutmoqda</div><b class="num" style="color:var(--amber)">${som(t.kut)}</b></div>`
              : `<div><div class="small muted">${t.qarz > 0 ? "Qarz" : "Avans"}</div><b class="num" style="color:${t.qarz > 0 ? "var(--red)" : "var(--green)"}">${som(t.qarz > 0 ? t.qarz : t.avans)}</b></div>`}
            ${t.zarar ? `<div><div class="small muted">Zarar</div><b class="num">${som(t.zarar)}</b></div>` : ""}</div>
            ${t.kut > 0 ? `<div class="note" style="margin-top:12px">${ic("alert")}<div style="flex:1"><b>Ketgan, ${som(t.kut)} to'lamagan</b><p>Qarzdorlar ro'yxatida emas. Zararga faqat siz tasdiqlasangiz o'tadi.</p></div><button class="btn sm" id="tZar" style="align-self:center;flex:none">Zararga o'tkazish</button></div>` : ""}
            ${t.qarz > 0 && t.qOylar.length ? `<p class="small muted">Qarz oylari: ${t.qOylar.map(o => o === "ESKI" ? "oldingi qarz" : oyNomi(o)).join(", ")}</p>` : ""}` :
            t.tolov === "qarz" && t.qOylar.length ? `<p class="small" style="color:var(--red)">To'lanmagan: ${t.qOylar.map(o => o === "ESKI" ? "oldingi qarz" : oyNomi(o)).join(", ")}</p>` : ""}
        </div></div></div>`;
      if (A) h += `<div class="card" style="margin-top:16px"><div class="card-h"><h3>To'lovlar</h3></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>Sana</th><th class="r">Summa</th><th>Usul</th><th>Taqsimot</th><th>Izoh</th></tr></thead><tbody>
        ${d.tolovlar.slice().reverse().map(p => `<tr><td class="first">${sana(p.sana)}</td><td class="r num bold" data-l="Summa">${som(p.summa)}</td><td data-l="Usul">${esc(p.usul)}${p.bekor ? ' <span class="pill gray">bekor</span>' : ""}</td><td data-l="Taqsimot" class="small">${esc(p.taq || "")}</td><td data-l="Izoh" class="small">${esc(p.izoh)}</td></tr>`).join("") || `<tr><td colspan="5" class="empty">To'lov yo'q</td></tr>`}
        </tbody></table></div></div>`;
      el.innerHTML = h;
      if (A) {
        el.querySelector("#tTol").onclick = () => App.tolovModal(t);
        el.querySelector("#tMol").onclick = () => moliyaModal(t, d);
        const tr = el.querySelector("#tTar"); if (tr) tr.onclick = async () => { const o = await API.soro("oquvchilar", {}, { kesh: "oquvchilar{}" + API.sifatida }); tarixModal(t, o.guruhlar.filter(g => g.fan === t.fan).map(g => g.guruh)); };
        const tz = el.querySelector("#tZar"); if (tz) tz.onclick = () => App.zararTasdiq([t]);
        el.querySelector("#tTah").onclick = async () => {
          const o = await API.soro("oquvchilar", {}, { kesh: "oquvchilar{}" + API.sifatida });
          oquvchiModal(o, t, () => App.route());
        };
      }
    });
  };

  // Oy narxini tuzatish: avval farq ko'rsatiladi, keyin PIN bilan saqlanadi. true — saqlandi
  App.narxKorish = async (oy, royxat, faqat) => {
    const r = await API.soro("oyNarxSaqla", { oy, royxat, faqat, tekshir: true }), J = App.men.joriy;
    const o = (x, k) => (x.oylar[k] || {});
    const jami = (f, q) => r.natija.reduce((a, x) => a + f(x[q]), 0), bir = r.natija.length === 1;
    const oylar = x => Object.keys(x.keyin.oylar).sort().filter(k => k === oy || o(x.oldin, k).hisob !== o(x.keyin, k).hisob);
    const ul = q => Object.keys(q.oylar).reduce((a, k) => a + Number(q.oylar[k].ulush || 0), 0);
    const kut = r.natija.some(x => x.oldin.kut || x.keyin.kut);
    const qator = (nom, x, e, y) => `<tr><td class="first">${nom}</td><td class="r num" data-l="Hisob">${x}</td>
      <td class="r num" data-l="Qarz">${farq(e.qarz, y.qarz, ming)}</td><td class="r num" data-l="Avans">${farq(e.avans, y.avans, ming)}</td>
      ${kut ? `<td class="r num" data-l="Tasdiq kutmoqda">${farq(e.kut, y.kut, ming)}</td>` : ""}<td class="r num" data-l="Ustoz ulushi">${farq(e.ul, y.ul, ming)}</td></tr>`;
    const son = q => ({ qarz: q.qarz, avans: q.avans, kut: q.kut, ul: ul(q) });
    const jm = q => ({ qarz: jami(x => x.qarz, q), avans: jami(x => x.avans, q), kut: jami(x => x.kut, q), ul: jami(ul, q) });
    return new Promise(res => {
      let ok = false;
      modal({
        sarl: `${oyNomi(oy)} narxi: tekshirib oling`, cls: "keng", yopildi: () => res(ok),
        html: `<div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>O'quvchi</th><th class="r">Hisob</th><th class="r">Qarz</th><th class="r">Avans</th>${kut ? `<th class="r">Tasdiq kutmoqda</th>` : ""}<th class="r">Ustoz ulushi</th></tr></thead><tbody>
          ${r.natija.map(x => qator(`${esc(x.ism)} <span class="small muted">${esc(x.id)}</span>`, `<span>${oylar(x).map(k => `<span style="display:block;white-space:nowrap"><span class="small muted">${oyNomi(k).split(" ")[0]}</span> ${farq(o(x.oldin, k).hisob, o(x.keyin, k).hisob, ming)}</span>`).join("")}</span>`, son(x.oldin), son(x.keyin))).join("")}
          ${bir ? "" : qator(`<b>Jami ${r.natija.length} ta</b>`, farq(jami(x => o(x, oy).hisob || 0, "oldin"), jami(x => o(x, oy).hisob || 0, "keyin"), ming), jm("oldin"), jm("keyin"))}</tbody></table></div>
          <p class="small muted" style="margin:12px 0 0">${r.yopiq ? `${oyNomi(oy)} yopiqligicha qoladi, faqat ${bir ? "shu o'quvchi" : "shu o'quvchilar"} qayta hisoblanadi. ` : ""}${faqat && oy !== J ? "Keyingi oylar narxi o'zgarmaydi." : faqat ? "" : "Narx shu oydan boshlab keyingi hamma oylarga yoziladi."}</p>
          ${r.yopiq ? pinMaydon() : ""}<div class="fld" style="margin-top:14px"><label for="nIz">Izoh (ixtiyoriy)</label><input class="inp" id="nIz" placeholder="Masalan: narx xato yozilgan"></div>`,
        tugmalar: [{ matn: "Orqaga" }, { matn: "Saqlash", cls: "pri", f: async m => {
          const yubor = pin => API.soro("oyNarxSaqla", { oy, royxat, faqat, sabab: qiy(m, "#nIz"), pin });
          const j = r.yopiq ? await pinBilan(m, yubor) : await yubor();
          if (!j) return false;
          ok = true; API.keshTozala(); toast(bir ? "Saqlandi" : `${j.natija.length} ta o'quvchi narxi tuzatildi`, "ok");
        } }]
      });
    });
  };

  // Guruh tarixini tuzatish (58-qism): xato sana, xato «ketdi / qaytdi» juftligi, guruh almashgan kun. Saqlashdan oldin summalar farqi, keyin PIN
  function tarixModal(t, guruhlar) {
    const G = [...new Set([...guruhlar, ...t.azolik.map(a => a.g)])], kun = (s, n) => { const d = new Date(s + "T00:00:00Z"); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); };
    let q = t.azolik.map(a => ({ id: a.id, g: a.g, b: a.b, t: a.t || "" }));
    const m = modal({
      sarl: `Guruh tarixi: ${t.ism}`, cls: "keng", fokussiz: true,
      html: `<p class="small muted" style="margin-top:0">Har qator — o'quvchi shu guruhda o'qigan davr. «Gacha» bo'sh bo'lsa, hozir ham o'qiyapti.</p><div id="tQ"></div><button type="button" class="btn sm" id="tQosh" style="margin-top:12px">${ic("plus")} Qator qo'shish</button>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Ko'rish va saqlash", cls: "pri", f: async () => {
        if (!(await tarixKorish(t, q.map(x => ({ id: x.id || "", g: x.g, b: x.b, t: x.t }))))) return false;
        App.route();
      } }]
    }).el;
    const chiz = () => {
      m.querySelector("#tQ").innerHTML = q.map((x, i) => {
        const k = q[i + 1], bosh = k && x.t && k.b && k.b > kun(x.t, 1);
        return `<div class="tarix-q" data-i="${i}">
          <div class="fld"><label for="tg${i}">Guruh</label><select class="inp" id="tg${i}" data-k="g">${x.g ? "" : `<option value="">Tanlang</option>`}${G.map(g => `<option ${g === x.g ? "selected" : ""}>${esc(g)}</option>`).join("")}</select></div>
          <div class="fld"><label for="tb${i}">Qaysi kundan</label><input class="inp" type="date" id="tb${i}" data-k="b" value="${x.b}"></div>
          <div class="fld"><label for="tt${i}">Gacha</label><input class="inp" type="date" id="tt${i}" data-k="t" value="${x.t}"></div>
          <button type="button" class="btn sm" data-del aria-label="${i + 1}-qatorni olib tashlash" style="height:42px" ${q.length < 2 ? "disabled" : ""}>${ic("x")}</button></div>
          ${bosh ? `<div class="note" style="margin-top:10px;align-items:center"><div style="flex:1"><b>${sana(kun(x.t, 1))} – ${sana(kun(k.b, -1))}</b><p>Bu kunlarda guruhda emas deb yozilgan</p></div><button type="button" class="btn sm" data-oraliq="${i}" style="flex:none">Oraliqni olib tashlash</button></div>` : ""}`;
      }).join("");
      m.querySelectorAll("[data-k]").forEach(e => e.onchange = () => { q[e.closest("[data-i]").dataset.i][e.dataset.k] = e.value; chiz(); });
      m.querySelectorAll("[data-del]").forEach(e => e.onclick = () => { q.splice(e.closest("[data-i]").dataset.i, 1); chiz(); });
      m.querySelectorAll("[data-oraliq]").forEach(e => e.onclick = () => {   // bitta guruh bo'lsa ikki qator birlashadi, boshqa guruh bo'lsa keyingisi darhol boshlanadi
        const i = Number(e.dataset.oraliq), k = q[i + 1];
        if (k.g === q[i].g) { q[i].t = k.t; q.splice(i + 1, 1); } else k.b = kun(q[i].t, 1);
        chiz();
      });
    };
    m.querySelector("#tQosh").onclick = () => { const o = q[q.length - 1]; q.push({ g: "", b: o.t ? kun(o.t, 1) : "", t: "" }); chiz(); };
    chiz();
  }
  async function tarixKorish(t, qator) {
    const so = q => API.soro("tarixSaqla", Object.assign({ id: t.id, belgi: t.azolik, qator }, q)), r = await so({ tekshir: true });
    const o = (x, k) => x.oylar[k] || {}, ul = x => Object.values(x.oylar).reduce((a, k) => a + Number(k.ulush || 0), 0);
    const oylar = [...new Set([...Object.keys(r.oldin.oylar), ...Object.keys(r.keyin.oylar)])].sort().filter(k => (o(r.oldin, k).hisob || 0) !== (o(r.keyin, k).hisob || 0));
    const satr = (nom, a, b) => `<tr><td>${nom}</td><td class="r num">${farq(a || 0, b || 0, ming)}</td></tr>`;
    const eslatma = [
      r.yopiq.length ? `${r.yopiq.map(oyNomi).join(", ")} yopiqligicha qoladi, faqat shu o'quvchining summasi qayta hisoblanadi.` : "",
      ...r.bosliq.map(b => `${sana(b.b)} – ${sana(b.t)}: guruhda emas, bu kunlar hisoblanmaydi.`),
      r.belgi ? `${r.belgi} ta darsda «Keldi» belgisi bor, lekin yozilgan sanalar bo'yicha o'sha kuni bu guruhda emas. Sanalarni tekshiring.` : "",
      r.ketgan ? `Saqlansa, o'quvchi ${sana(r.ketgan)} dan ketgan hisoblanadi.` : t.ketgan ? "Saqlansa, o'quvchi yana faol bo'ladi." : ""].filter(Boolean);
    return new Promise(res => {
      let ok = false;
      modal({
        sarl: "Tekshirib oling", yopildi: () => res(ok),
        html: `<table class="tbl"><tbody>${oylar.map(k => satr(`${oyNomi(k)} hisobi`, o(r.oldin, k).hisob, o(r.keyin, k).hisob)).join("") || `<tr><td colspan="2" class="muted">Oylik hisob o'zgarmaydi</td></tr>`}
          ${satr("Qarz", r.oldin.qarz, r.keyin.qarz)}${satr("Avans", r.oldin.avans, r.keyin.avans)}${r.oldin.kut || r.keyin.kut ? satr("Zarar tasdig'ini kutmoqda", r.oldin.kut, r.keyin.kut) : ""}${satr("Ustoz ulushi", ul(r.oldin), ul(r.keyin))}</tbody></table>
          ${eslatma.length ? `<div class="note" style="margin-top:14px">${ic("alert")}<div>${eslatma.map(x => `<p>${esc(x)}</p>`).join("")}</div></div>` : ""}
          ${pinMaydon()}<div class="fld" style="margin-top:14px"><label for="tIz">Izoh (ixtiyoriy)</label><input class="inp" id="tIz" placeholder="Masalan: ketgan sana xato yozilgan"></div>`,
        tugmalar: [{ matn: "Orqaga" }, { matn: "Saqlash", cls: "pri", f: async m => {
          if (!(await pinBilan(m, pin => so({ pin, izoh: qiy(m, "#tIz") })))) return false;
          ok = true; API.keshTozala(); toast("Guruh tarixi tuzatildi", "ok");
        } }]
      });
    });
  }

  function moliyaModal(t, d) {
    const mm = modal({
      sarl: `Moliya: ${t.ism}`,
      html: `<div class="form">
        <div class="fld"><label>Oylik narx (so'm)</label><input class="inp" id="mn" inputmode="numeric" placeholder="200000" ${t.reestr ? "disabled" : ""} value="${(t.narx || {})[d.joriy] ? t.narx[d.joriy] : ""}"></div>
        <div class="fld"><label>Qaysi oydan boshlab</label><select class="inp" id="mo">${d.oylar.map(o => `<option value="${o}" ${o === d.joriy ? "selected" : ""}>${oyNomi(o)}</option>`).join("")}</select></div>
        <div class="fld"><label>Chegirma %</label><input class="inp" id="mc" inputmode="numeric" value="${esc(t.cheg)}" placeholder="0"></div>
        <div class="fld"><label>Oldingi qarz (tizimdan oldin), so'm</label><input class="inp" id="mq" inputmode="numeric" value="${t.oldingi ? t.oldingi : ""}" placeholder="Avans bo'lsa minus: -200000"></div>
      </div><div class="note blue" id="mYop" style="margin-top:14px;display:none">${ic("lock")}<div><b></b><p>Oyni ochish shart emas: farqni ko'rasiz va PIN bilan saqlaysiz.</p><label class="check" style="margin-top:8px"><input type="checkbox" id="mf"> Faqat shu oyga, keyingi oylar eski narxida qolsin</label></div></div><p class="small muted" style="margin:14px 0 0">${t.reestr ? "Reestr o'quvchi narxi davomatdan hisoblanadi (Sozlamalar → REESTR_NARX)." : "Narx tanlangan oydan boshlab keyingi oylarga ham amal qiladi."}</p>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async m => {
        const narx = t.reestr ? "" : pul(qiy(m, "#mn")), cheg = qiy(m, "#mc").replace(",", ".").replace("%", ""), oldingi = pul(qiy(m, "#mq"));
        if (narx !== "" && narx < 0) throw new Error("Narx manfiy bo'lmaydi");
        if (cheg !== "" && !(Number(cheg) >= 0 && Number(cheg) <= 100)) throw new Error("Chegirma 0 dan 100 gacha");
        const p = { id: t.id, oy: qiy(m, "#mo") };
        if (oldingi !== (Number(t.oldingi) || "")) p.oldingi = oldingi;
        // narx / chegirma o'zgarmagan bo'lsa yuborilmaydi — keyingi oylarga yozilgan narx o'chib ketmasin
        const eskiN = (t.narx || {})[d.joriy], teng = narx === (eskiN ? Number(eskiN) : "") && Number(cheg || 0) === Number(t.cheg || 0);
        if (!t.reestr && !(teng && p.oy === d.joriy)) { p.narx = narx; p.cheg = cheg; }
        if (p.oldingi === undefined && p.cheg === undefined) { toast("O'zgarish yo'q"); return; }
        if (p.cheg !== undefined && App.yopiqmi(p.oy)) {   // yopiq oy: farq ko'rsatiladi, PIN so'raladi
          if (narx === "") throw new Error("Narxni yozing");
          if (!(await App.narxKorish(p.oy, [{ id: t.id, narx, cheg: Number(cheg || 0) }], m.querySelector("#mf").checked))) return false;
          delete p.narx; delete p.cheg; delete p.oy;
          if (p.oldingi === undefined) { App.route(); return; }
        }
        await API.soro("moliyaSaqla", p);
        API.keshTozala(); toast("Saqlandi", "ok"); App.route();
      } }]
    }).el;
    if (t.reestr) return;
    const so = mm.querySelector("#mo"), mn = mm.querySelector("#mn"), my = mm.querySelector("#mYop"), mc = mm.querySelector("#mc"); let yozdi = false, yozdiC = false;
    mn.oninput = () => { yozdi = true; }; mc.oninput = () => { yozdiC = true; };
    so.onchange = () => {
      if (!yozdi) mn.value = (t.narx || {})[so.value] || "";   // tanlangan oyning o'z narxi va chegirmasi
      const h = (t.oyHisob || []).find(x => x.oy === so.value);
      if (!yozdiC) mc.value = h && h.cheg !== undefined ? h.cheg : t.cheg;
      my.style.display = App.yopiqmi(so.value) ? "" : "none"; my.querySelector("b").textContent = oyNomi(so.value) + " yopilgan";
    };
  }

  // ============================================================ TO'LOV MODALI (hamma joydan)
  App.tolovModal = (t, tayyor) => {
    const K = App.men && App.men.kassir;   // kassir: faqat oddiy usullar va bugungi sana
    const USUL = K ? ["Naqd", "Karta", "Click", "Payme", "O'tkazma"] : ["Naqd", "Karta", "Click", "Payme", "O'tkazma", "Davlat", "Zarar"];
    const m = modal({
      sarl: "To'lov qabul qilish",
      html: `<div class="note blue" style="margin-bottom:16px"><div><b>${esc(t.ism)}</b><p>${esc(t.fan)} · ${esc(t.guruh)} · ${t.qarz > 0 ? `qarz: <b style="color:var(--red)">${som(t.qarz)}</b>` : t.kut > 0 ? `ketgan, to'lanmagani: <b style="color:var(--amber)">${som(t.kut)}</b>` : t.avans > 0 ? `avans: ${som(t.avans)}` : "qarzi yo'q"}${t.reestr ? " · reestr" : ""}</p></div></div>
        <div class="form"><div class="fld full"><label>Summa (so'm)</label><input class="inp num" id="ps" inputmode="numeric" style="font-size:20px;font-weight:700" placeholder="${t.qarz || t.kut || 200000}"><span class="small faint" id="psH"></span></div>
        <div class="fld full"><label>Usul</label><div class="seg" id="pu" style="flex-wrap:wrap">${USUL.map((u, i) => `<button type="button" class="${(t.reestr && !K ? u === "Davlat" : i === 0) ? "on" : ""}">${u}</button>`).join("")}</div></div>
        <div class="fld"><label>Sana</label><input class="inp" type="date" id="pd" value="${UI.bugunK()}" ${K ? "disabled" : ""}></div>
        <div class="fld"><label>Izoh</label><input class="inp" id="pi" placeholder="ixtiyoriy"></div></div>
        <p class="small muted" style="margin:14px 0 0">To'lov avval eng eski qarzni yopadi.${K ? "" : " «Zarar» — qarzni zararga chiqarish (summa bo'sh bo'lsa butun qarz)."}</p>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Qabul qilish", cls: "ok", f: async el => {
        const usul = el.querySelector("#pu .on").textContent, summa = pul(qiy(el, "#ps"));
        if (summa !== "" && !(summa > 0)) throw new Error("Summa noto'g'ri");
        if (summa === "" && usul !== "Zarar") throw new Error("Summani yozing");
        const p = amalKalit(m, { id: t.id, summa, usul, izoh: qiy(el, "#pi"), sana: qiy(el, "#pd") });
        let r;
        if (usul === "Zarar") {   // qarzni zararga chiqarish — PIN bilan
          r = await pinTasdiq({ ha: "Zararga o'tkazish", html: `<p style="margin:0"><b>${esc(t.ism)}</b>: ${summa === "" ? "butun qarzi" : `<b>${som(summa)}</b>`} zararga o'tkazilsinmi?</p>`, yubor: pin => API.soro("tolovQosh", Object.assign({ pin }, p)) });
          if (!r) return false;
        } else {
          if (!(await tasdiq(`<b>${esc(t.ism)}</b> dan <b>${som(summa)}</b> — ${esc(usul)}. Tasdiqlaysizmi?`, "Ha, yozilsin"))) return false;
          r = await API.soro("tolovQosh", p);
        }
        API.keshTozala();
        toast(`Qabul qilindi: ${som(r.summa)}${r.taq ? " → " + r.taq : ""}`, "ok");
        if (tayyor) tayyor(r); else App.route();
      } }]
    });
    const ps = m.el.querySelector("#ps"), h = m.el.querySelector("#psH");
    ps.oninput = () => { let n = 0; try { n = Number(pul(ps.value)); } catch (e) { h.textContent = "Faqat raqam bilan yozing"; return; } h.textContent = n > 0 ? `${ming(n)} so'm` + (n < 1000 ? " — so'mda yozing (200000)" : "") : ""; };
    m.el.querySelectorAll("#pu button").forEach(b => b.onclick = () => { m.el.querySelectorAll("#pu button").forEach(x => x.classList.toggle("on", x === b)); });
  };
})();
