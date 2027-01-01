/* Sahifalar 2: Reestr, To'lovlar, Qarzdorlar, Hisobotlar, O'qituvchilar, Oyligim, Xodimlar, Sozlamalar, Amallar, Profil */
(function () {
  const { esc, ic, som, ming, oyNomi, sana, foiz, tolovPill, toast, modal, tasdiq, qiy, pul, amalKalit } = UI;
  const S = App.sahifalar;
  const oySel = (oylar, oy, id) => `<select class="inp" id="${id || "oySel"}" style="width:auto">${oylar.slice().reverse().map(o => `<option value="${o}" ${o === oy ? "selected" : ""}>${oyNomi(o)}</option>`).join("")}</select>`;
  // Ustozlar hisobi boshlanishidan oldingi oy (61-qism): tarixda ko'rinadi, qoldiqqa kirmaydi
  App.chetmi = oy => !!(App.men && App.men.oqtOy && oy < App.men.oqtOy);
  const chetIzoh = () => App.men.oylar[0] < App.men.oqtOy ? `Hisob ${oyNomi(App.men.oqtOy)} oyidan boshlanadi, oldingi oylar qoldiqqa kirmaydi.` : "";
  // Ustozga ulushdan tashqari qo'shimcha haq (60-qism): hisobiga yoziladi, keyin «Oylik berish» bilan beriladi. Yopiq oyga — PIN bilan
  App.qoshimchaModal = (oqt, oylar, b, tayyor) => {
    b = b || {};
    const m = modal({ sarl: "Ustozga qo'shimcha haq", html: `<div class="form">
        <div class="fld full"><label for="qI">O'qituvchi</label><select class="inp" id="qI">${b.ism ? "" : `<option value="">— tanlang —</option>`}${oqt.map(o => `<option ${o.ism === b.ism ? "selected" : ""}>${esc(o.ism)}</option>`).join("")}</select></div>
        <div class="fld"><label for="qS">Summa (so'm)</label><input class="inp num" id="qS" inputmode="numeric" placeholder="500000"></div>
        <div class="fld"><label for="qO">Qaysi oy uchun</label><select class="inp" id="qO">${oylar.filter(o => o <= App.men.joriy).reverse().map(o => `<option value="${o}" ${o === (b.oy || App.oy) ? "selected" : ""}>${oyNomi(o)}${App.yopiqmi(o) ? " 🔒" : ""}</option>`).join("")}</select></div>
        <div class="fld full"><label for="qN">Nima uchun</label><input class="inp" id="qN" placeholder="Masalan: guruhga qaragani uchun"></div></div>
        <div class="note blue" id="qH" style="margin-top:14px;display:none"></div>
        <div id="qPin" style="display:none">${UI.pinMaydon()}<p class="small muted" style="margin:8px 0 0">Bu oy yopilgan, shuning uchun PIN kerak. Oy yopiqligicha qoladi.</p></div>
        <p class="small muted" id="qT" style="margin:14px 0 0"></p>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Yozish", cls: "pri", f: async el => {
        const ism = el.querySelector("#qI").value, s = pul(qiy(el, "#qS")), oy = el.querySelector("#qO").value;
        if (!ism) throw new Error("O'qituvchini tanlang");
        if (!(s > 0)) throw new Error("Summani yozing");
        if (qiy(el, "#qN").length < 3) throw new Error("Nima uchun berilishini yozing");
        const p = amalKalit(m, { ism, oy, summa: s, izoh: qiy(el, "#qN") });
        const r = App.yopiqmi(oy) ? await UI.pinBilan(el, pin => API.soro("qoshimchaQosh", Object.assign({ pin }, p))) : await API.soro("qoshimchaQosh", p);
        if (!r) return false;
        API.keshTozala(); toast(App.chetmi(oy) ? `Yozildi: ${som(r.summa)}. ${oyNomi(oy)} foydasidan ayirildi` : `Yozildi: ${som(r.summa)}. ${r.qoldiq < 0 ? "Ortiqcha berilgan" : "Markaz berishi kerak"}: ${som(Math.abs(r.qoldiq))}`, "ok");
        if (tayyor) tayyor(); else App.route(); } }] });
    const e = m.el, qayta = () => {
      e.querySelector("#qPin").style.display = App.yopiqmi(e.querySelector("#qO").value) ? "" : "none";
      const chet = App.chetmi(e.querySelector("#qO").value);
      e.querySelector("#qT").textContent = chet ? `Bu oy ustoz hisobiga kirmaydi: summa faqat shu oy foydasidan ayiriladi, «Markaz berishi kerak» o'zgarmaydi. ${chetIzoh()}` : "Shu oy foydasidan ayiriladi. Pulni keyin «Oylik berish» bilan berasiz, o'shanda ikkinchi marta ayirilmaydi.";
      const o = oqt.find(x => x.ism === e.querySelector("#qI").value), h = e.querySelector("#qH"); let s = 0; try { s = Number(pul(e.querySelector("#qS").value)) || 0; } catch (x) { }
      h.style.display = !chet && o && o.qoldiq !== undefined && s > 0 ? "" : "none";
      const nom = q => q < 0 ? `ortiqcha berilgan <b>${som(-q)}</b>` : `berish kerak <b>${som(q)}</b>`;
      if (o && o.qoldiq !== undefined) h.innerHTML = `<div>Hozir: ${nom(o.qoldiq)}<br>Yozilgach: ${nom(o.qoldiq + s)}</div>`;
    };
    ["#qI", "#qO"].forEach(k => { e.querySelector(k).onchange = qayta; }); e.querySelector("#qS").oninput = qayta; qayta();
  };
  // Qo'shimcha haqni bekor qilish: yopiq oyda PIN bilan
  const qoshBekor = async (x, tayyor) => {
    const html = `<p style="margin-top:0"><b>${esc(x.ism)}</b> · ${som(x.summa)} (${oyNomi(x.oy)}). Yozuv o'chirilmaydi, «bekor» deb belgilanadi va ustoz hisobidan chiqadi.</p><div class="fld"><label for="qbs">Sababi</label><input class="inp" id="qbs"></div>`,
      tekshir = m => { if (qiy(m, "#qbs").length < 3) throw new Error("Sababini yozing"); }, yubor = (pin, m) => API.soro("xarajatBekor", Object.assign({ id: x.id, sabab: qiy(m, "#qbs") }, pin ? { pin } : {}));
    const tugadi = () => { API.keshTozala(); toast("Bekor qilindi", "ok"); if (tayyor) tayyor(); else App.route(); };
    if (App.yopiqmi(x.oy)) { if (await UI.pinTasdiq({ sarl: "Qo'shimcha haqni bekor qilish", ha: "Bekor qilish", html, tekshir, yubor })) tugadi(); return; }
    modal({ sarl: "Qo'shimcha haqni bekor qilish", html, tugmalar: [{ matn: "Yopish" }, { matn: "Bekor qilish", cls: "pri", f: async m => { tekshir(m); await yubor("", m); tugadi(); } }] });
  };
  const oyBog = el => { const s = el.querySelector("#oySel"); if (s) s.onchange = () => App.oyQoy(s.value); };   // sahifadagi oy = yuqoridagi tanlov

  // ============================================================ REESTR
  S.reestr = async (el, arg, q) => {
    await App.yukla(el, "reestr", { oy: q.oy }, d => {
      const tl = d.talaba;
      let h = `<div class="head-row"><div><h1 class="page">Reestr (davlat) o'quvchilar</h1><p class="sub" style="margin:0">Alohida yuritiladi · davomat jurnaldan olinadi</p></div><div class="sp"></div>
        ${d.admin ? `<button class="btn ok" id="davlatB">${ic("bank")} Davlat to'lovini yozish</button>` : ""}<a class="btn pri" href="#/reestrjadval?oy=${d.oy}">${ic("cal")} Davomat jadvali</a>${oySel(d.oylar, d.oy)}</div>`;
      App.kelajakVaqt(d.kelajakSinx);
      if (d.admin && d.kelajakSinx !== undefined) h += `<p class="small muted" style="margin:-6px 0 12px">${ic("bank")} Kelajak edu oxirgi yangilanishi: <b>${d.kelajakSinx ? UI.vaqtN(d.kelajakSinx) : "hali yo'q"}</b> · <a href="#/kelajak">Kelajak edu</a></p>`;
      if (d.admin && d.kelajak) { const o = Number(d.R.ortiq) || 0, n = d.R.ortiqSoni || 0;
        h += `<div class="card" style="margin-bottom:16px"><div class="note blue" style="border:0;border-radius:0;background:none">${ic("bank")}<div style="flex:1"><b>${oyNomi(d.oy)}: pul Kelajak edu hisobi bo'yicha</b>
          <p>Har guruh alohida: tarif × kelgan ÷ shu guruhning oydagi darslari, keyin qo'shiladi. To'garaklar jami: <a href="#/kelajak?oy=${d.oy}">Kelajak edu</a>.</p></div>${d.yopiq ? `<span class="pill gray">${ic("lock")} yopilgan</span>` : ""}</div>
          <label class="list-item push-q" style="border-top:1px solid var(--line)"><div class="tx"><b>Chegaradan oshgan darslar hisoblansin</b><span>${d.oshgan ? (n ? `Hozir pulga qo'shilgan: ${n} ta bola, ${som(o)}` : "Hozir hisoblanadi. Bu oyda oshgani yo'q") : (n ? `Ajratilgan, pulga qo'shilmagan: ${n} ta bola, ${som(o)}` : "Hozir ajratiladi. Bu oyda oshgani yo'q")}. Chegara: bir bolaga oyiga to'liq tarif.${d.yopiq ? " Bu oy yopilgan, tugma ochiq oyda ishlaydi." : ""}</span></div>
            <input type="checkbox" class="yoqgich" role="switch" id="chegT" ${d.oshgan ? "checked" : ""} ${d.yopiq ? "disabled" : ""}></label></div>`; }
      else if (d.admin) h += `<div class="note blue" style="margin-bottom:16px">${ic("bank")}<div style="flex:1"><b>${oyNomi(d.oy)}: davlat ${d.darsSoni} ta dars uchun to'laydi</b>
          <p>O'quvchi puli = tarif × keldi ÷ ${d.darsSoni}. Oyda darslar kam bo'lsa ham shu songa bo'linadi (masalan 12 dars bo'lsa — 12/${d.darsSoni}). ${d.darsSoniOz ? "Shu oy uchun alohida yozilgan." : "Umumiy sozlama (har oy uchun alohida o'zgartirsa bo'ladi)."}</p></div>
          ${d.yopiq ? `<span class="pill gray">${ic("lock")} yopilgan</span>` : `<button class="btn sm" id="rDars">${ic("edit")} O'zgartirish</button>`}</div>`;
      if (d.admin) {
        const R = d.R, gl = d.guruh.slice().sort((a, b) => b.r.yoq - a.r.yoq);
        h += `<div class="grid g-main" style="margin-bottom:16px"><div>${App.reestrKarta(R, d.oy, false)}
          ${d.seriya.length ? `<div class="card" style="margin-top:16px"><div class="card-h"><h3>Oy davomida prognoz</h3><p>Har kungi holat bo'yicha qayta hisoblangan</p></div><div class="card-b">
            <div class="legend"><span><i style="border-color:var(--green-2)"></i>Hozirgacha ishlangan</span><span><i style="border-color:var(--blue)"></i>Prognoz</span><span><i style="border-color:var(--faint);border-top-style:dashed"></i>Maksimal</span></div>
            ${UI.chiziq({ maxX: d.kunlar, xBelgi: [1, 8, 15, 22, d.kunlar], fmt: v => som(v), aria: "Reestr prognozi", seriya: [
              { nom: "Maksimal", rang: "var(--faint)", uzuq: true, nuqta: d.seriya.map(s => ({ x: s.kun, y: s.maks })) },
              { nom: "Prognoz", rang: "var(--blue)", nuqta: d.seriya.map(s => ({ x: s.kun, y: s.prog })) },
              { nom: "Ishlangan", rang: "var(--green-2)", nuqta: d.seriya.map(s => ({ x: s.kun, y: s.ish })) }] })}
          </div></div>` : ""}</div>
          <div class="stack"><div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Diqqat talab qiladi</h3><p>Belgilanmagan darslar — pul yo'qolishi mumkin</p></div>
            ${d.guruh.filter(g => g.belgilanmagan.length).map(g => `<a class="list-item" href="#/jurnal/${encodeURIComponent(g.fan)}/${encodeURIComponent(g.guruh)}"><span class="ic amber">${ic("cal")}</span><div class="tx"><b>${esc(g.guruh)} · ${esc(g.fan)}</b><span>${g.belgilanmagan.length} ta dars belgilanmagan: ${g.belgilanmagan.map(s => s.slice(8)).join(", ")}</span></div><span class="chev">${ic("chev")}</span></a>`).join("") ||
              `<div class="list-item"><span class="ic green">${ic("check")}</span><div class="tx"><b>Hammasi belgilangan</b></div></div>`}
            ${gl.filter(g => g.r.yoq > 0).slice(0, 4).map(g => `<div class="list-item"><span class="ic red">${ic("trend")}</span><div class="tx"><b>${esc(g.guruh)} · ${esc(g.fan)}</b><span>Bu oy yo'qotildi: ${som(g.r.yoq)}</span></div></div>`).join("")}</div>
            <div class="card kpi"><div class="v num">${ming(d.davlat.tolangan)}<small>so'm</small></div><div class="l">Davlatdan tushgan (${oyNomi(d.oy)} uchun)</div>
              <div class="d">Hisoblangan: <b>${som(d.davlat.kutilgan)}</b> · Kutilmoqda: <b>${som(Math.max(d.davlat.kutilgan - d.davlat.tolangan - d.davlat.zarar, 0))}</b><br>O'qituvchi ulushi: <b>${d.ulush}%</b> · To'liq oylik: <b>${som(d.narx)}</b></div></div>
          </div></div>
          <div class="card" style="margin-bottom:16px"><div class="card-h"><h3>Guruhlar bo'yicha</h3><p>Eng ko'p yo'qotayotganlar tepada</p></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>Guruh</th><th class="r">O'quvchi</th><th class="r">Dars o'tildi</th><th class="r">Ishlangan</th><th class="r">Yo'qotilgan</th><th class="r">Prognoz</th><th class="r">Maksimal</th></tr></thead><tbody>
          ${gl.map(g => `<tr><td class="first">${esc(g.guruh)} · ${esc(g.fan)}</td><td class="r" data-l="O'quvchi">${g.r.soni}</td><td class="r" data-l="Dars o'tildi">${g.otilgan}/${g.jami}</td><td class="r num" data-l="Ishlangan">${som(g.r.ish)}</td><td class="r num" data-l="Yo'qotilgan" style="color:var(--red)">${som(g.r.yoq)}</td><td class="r num bold" data-l="Prognoz">${som(g.r.prog)}</td><td class="r num" data-l="Maksimal">${som(g.r.maks)}</td></tr>`).join("") || `<tr><td colspan="7" class="empty">Ma'lumot yo'q</td></tr>`}
          </tbody></table></div></div>`;
      }
      h += `<div class="card"><div class="card-h"><h3>O'quvchilar</h3><p>${tl.length} ta · bosing — davomati jadvalda ochiladi</p></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>FISH</th><th>Guruh</th><th class="r">Keldi</th><th class="r">Qoldirdi</th><th class="r">Kelgusi</th><th class="r">Davomat</th>${d.admin ? `<th class="r">Ishlangan</th><th class="r">Prognoz</th>` : ""}</tr></thead><tbody>
        ${tl.map(t => `<tr class="click" onclick="location.hash='#/reestrjadval?oy=${d.oy}&id=${encodeURIComponent(t.id)}'" title="Davomatini ko'rish va o'zgartirish"><td class="first">${esc(t.ism)}</td><td data-l="Guruh">${esc(t.guruh)} · ${esc(t.fan)}</td><td class="r" data-l="Keldi">${t.kel}/${t.jami}</td><td class="r" data-l="Qoldirdi" style="color:${t.yoq ? "var(--red)" : "inherit"}">${t.yoq}</td><td class="r" data-l="Kelgusi">${t.kelgusi}</td>
          <td class="r bold" data-l="Davomat" style="color:${t.foiz == null ? "inherit" : t.foiz >= 85 ? "var(--green)" : t.foiz < 60 ? "var(--red)" : "var(--amber)"}">${t.foiz == null ? "—" : t.foiz + "%"}</td>
          ${d.admin ? `<td class="r num" data-l="Ishlangan">${som(t.ish)}${t.ortiq > 0 ? `<br><span class="small" style="color:var(${d.oshgan ? "--violet" : "--amber"})">${d.oshgan ? "shundan oshgani" : "oshgani ajratildi"}: ${ming(t.ortiq)}</span>` : ""}</td><td class="r num bold" data-l="Prognoz">${som(t.prog)}</td>` : ""}</tr>`).join("") || `<tr><td colspan="8" class="empty">Bu oyda reestr o'quvchi yo'q</td></tr>`}
        </tbody></table></div></div>
        <details class="card" style="margin-top:16px"><summary class="card-h" style="padding-bottom:16px;cursor:pointer;color:var(--blue);font-weight:600">${ic("eye")} Qanday hisoblanadi?</summary><div class="card-b small" style="padding-top:0">
          ${d.kelajak ? `<p>Kelajak edu har guruhni alohida hisoblaydi: <b>o'quvchi tarifi</b> × <b>kelgan darslar</b> ÷ <b>shu guruhning oydagi darslari</b> (13 yoki 14). Bola bir nechta guruhda yozilgan bo'lsa, summalar qo'shiladi va to'liq tarifdan oshishi mumkin.</p>
          <p><b>Chegaradan oshgan darslar:</b> yoqilgan bo'lsa oshgani ham hisoblanadi. O'chirilsa bir bolaga oyiga to'liq tarifdan ko'p yozilmaydi, oshgani alohida ko'rinadi. O'zgarish tanlangan oydan boshlab ishlaydi, yopilgan oylarga tegmaydi.</p>` : `<p>Reestr o'quvchining oylik summasi = <b>o'quvchi tarifi</b> × <b>kelgan darslar</b> ÷ <b>davlat shu oy to'laydigan darslar soni</b> (odatda 13; yuqorida har oy uchun o'zgartiriladi). Barcha ${d.darsSoni || 13} darsga kelsa — to'liq tarif.</p>`}
          <p><b>Ishlangan</b> — hozirgacha kelgan darslar uchun. <b>Prognoz</b> — qolgan darslarga hozirgi davomat foizi bilan kelsa. <b>Maksimal</b> — barcha darslarga kelsa.</p>
          <p>Davlat puli keyingi oy «Davlat» usulida yoziladi. ${d.kelajak ? "Bu oydan davomat <b>Kelajak edu'dan</b> olinadi." : "Bu oyda davomat jurnaldagi belgilar bo'yicha."}</p></div></details>`;
      el.innerHTML = h;
      oyBog(el);
      const db = el.querySelector("#davlatB"); if (db) db.onclick = () => App.davlatTolov();
      const ct = el.querySelector("#chegT");
      if (ct) ct.onchange = async () => { const ha = ct.checked;
        const j = await UI.pinTasdiq({ sarl: ha ? "Oshgan darslar hisoblansinmi?" : "Oshgan darslar ajratilsinmi?", ha: ha ? "Hisoblansin" : "Ajratilsin",
          html: `<p style="margin-top:0">${ha ? "To'liq tarifdan oshgani ham pulga qo'shiladi." : "Bir bolaga oyiga to'liq tarifdan ko'p yozilmaydi, oshgani alohida ko'rinadi."} <b>${oyNomi(d.oy)}</b> oyidan boshlab, yopilgan oylar o'zgarmaydi. Balanslar darhol qayta hisoblanadi.</p>`,
          yubor: pin => API.soro("reestrChegara", { oy: d.oy, hisobla: ha, pin }) });
        if (!j) { ct.checked = !ha; return; }
        API.keshTozala(); toast(`${j.hisobla ? "Oshgani ham hisoblanadi" : "Oshgani ajratildi"} · reestr jami ${som(j.summa)}`, "ok"); App.route(); };
      const rd = el.querySelector("#rDars");
      if (rd) rd.onclick = () => modal({ sarl: `${oyNomi(d.oy)}: davlat necha dars uchun to'laydi?`, html: `<div class="fld"><label>Darslar soni</label><input class="inp num" id="rdS" inputmode="numeric" value="${d.darsSoni}"></div>
          <p class="small muted" style="margin:12px 0 0">Shu oydagi barcha reestr o'quvchilar puli qayta hisoblanadi: tarif × keldi ÷ shu son.</p>`,
        tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async m => {
          const j = await API.soro("reestrDars", { oy: d.oy, soni: qiy(m, "#rdS") });
          API.keshTozala(); toast(`${oyNomi(j.oy)}: ${j.soni} dars · reestr jami ${som(j.summa)}`, "ok"); App.route(); } }] });
    });
  };

  // ============================================================ DAVLAT TO'LOVI: bitta umumiy summa → har reestr bolaga (tasdiqlashdan oldin o'zgartiriladi)
  const butun = v => Math.round(Number(String(v || "").replace(/[\s\u00a0\u202f]/g, "").replace(/[.,](\d{1,2})$/, "~$1").replace(/[^\d~]/g, "").replace("~", ".")) || 0);   // «16 309 274,40» → 16309274
  App.davlatTolov = async oy0 => {
    const oldingi = () => { const [y, m] = App.men.joriy.split("-").map(Number); return m === 1 ? `${y - 1}-12` : `${y}-${String(m - 1).padStart(2, "0")}`; };
    const m = modal({ cls: "keng", sarl: "Davlat to'lovi (reestr)", html: `<div class="loading"><span class="spin"></span> Yuklanmoqda…</div>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Tasdiqlash", cls: "ok", f: async el => {
        const qat = [...el.querySelectorAll("[data-dk]")].map(i => ({ kod: i.dataset.dk, summa: i.value.replace(/\D/g, "") })).filter(x => Number(x.summa) > 0);
        const jami = qat.reduce((s, x) => s + Number(x.summa), 0), bank = butun(el.querySelector("#dBank").value);
        if (!qat.length) throw new Error("Hech kimga summa yozilmagan");
        if (!(await tasdiq(`<b>${oyNomi(d.oy)}</b> uchun ${qat.length} ta bolaga jami <b>${som(jami)}</b> «Davlat» to'lovi yoziladi.${bank ? `<br>Bankka tushgan: <b>${som(bank)}</b> · farq: <b style="color:${bank - jami ? "var(--red)" : "var(--green)"}">${som(bank - jami)}</b>` : ""}`, "Ha, yozilsin"))) return false;
        const j = await API.soro("davlatTolov", amalKalit(m, { oy: d.oy, sana: el.querySelector("#dSana").value, bank: bank || "", izoh: el.querySelector("#dIzoh").value, qatorlar: qat }));
        API.keshTozala(); toast(`Yozildi: ${j.soni} ta bola · ${som(j.jami)}`, "ok"); App.route(); } }] });
    let d;
    const yukla = async oy => {
      d = await API.soro("davlat", { oy });
      const b = m.el.querySelector(".modal-b");
      b.innerHTML = `<div class="form" style="margin-bottom:12px">
          <div class="fld"><label>Qaysi oy uchun</label><select class="inp" id="dOy">${d.oylar.slice().reverse().map(o => `<option value="${o}" ${o === d.oy ? "selected" : ""}>${oyNomi(o)}</option>`).join("")}</select></div>
          <div class="fld"><label>Bankka tushgan kun</label><input class="inp" type="date" id="dSana" value="${d.bugun}"></div>
          <div class="fld"><label>Bankka tushgan summa (solishtirish uchun)</label><input class="inp num" id="dBank" inputmode="numeric" placeholder="masalan 9 500 000"></div>
          <div class="fld"><label>Izoh</label><input class="inp" id="dIzoh" placeholder="ixtiyoriy"></div></div>
        <div style="display:flex;gap:8px;flex-wrap:wrap;margin-bottom:8px"><button class="btn sm" id="dTold">Qolganini to'ldirish</button><button class="btn sm" id="dToz">Hammasini tozalash</button>
          <span class="sp" style="flex:1"></span><span class="small muted">Summa — bolaning shu oy uchun qolgan puli (Kelajak edu / davomat bo'yicha). O'zgartirsa bo'ladi.</span></div>
        <div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>Bola</th><th>Guruh</th><th class="r">Asos</th><th class="r">Hisob</th><th class="r">To'langan</th><th class="r">Summa</th></tr></thead><tbody>
          ${d.qatorlar.map(x => `<tr><td class="first"><b>${esc(x.ism)}</b><br><span class="small faint">${esc(x.fan)} · ${esc(x.kod)}</span></td><td data-l="Guruh">${esc(x.guruh)}</td>
            <td class="r" data-l="Asos">${x.jami ? `${x.kel} / ${x.jami}` : "—"}</td><td class="r num" data-l="Hisob">${som(x.hisob)}</td><td class="r num" data-l="To'langan">${som(x.tolangan)}</td>
            <td class="r" data-l="Summa"><input class="inp num" data-dk="${esc(x.kod)}" data-q="${x.qoldi}" value="${x.qoldi || ""}" inputmode="numeric" style="width:130px;text-align:right"></td></tr>`).join("") || `<tr><td colspan="6" class="empty">Bu oyda reestr bola yo'q</td></tr>`}
        </tbody></table></div>
        <div id="dJami" style="margin-top:12px;padding:12px 14px;border-radius:12px;background:var(--blue-bg)"></div>
        ${d.tarix.length ? `<details style="margin-top:12px"><summary class="small" style="cursor:pointer;color:var(--blue)">Oldingi davlat to'lovlari (${d.tarix.length})</summary>
          ${d.tarix.map(t => `<div class="list-item ${t.bekor ? "soya" : ""}"><div class="tx"><b>${oyNomi(t.oy)} uchun · ${som(t.jami)}</b><span>${sana(t.sana)} · ${t.soni} ta bola${t.bank ? ` · bank: ${som(t.bank)} (farq ${som(t.bank - t.jami)})` : ""}${t.izoh ? " · " + esc(t.izoh) : ""}${t.bekor ? " · bekor qilingan" : ""}</span></div>
            ${t.bekor ? "" : `<button class="btn sm danger" data-dbek="${t.id}" title="Bekor qilish">✕</button>`}</div>`).join("")}</details>` : ""}`;
      const jamiYoz = () => { const j = [...b.querySelectorAll("[data-dk]")].reduce((s, i) => s + (Number(i.value.replace(/\D/g, "")) || 0), 0), bank = butun(b.querySelector("#dBank").value);
        b.querySelector("#dJami").innerHTML = `<div><b>Jami: ${som(j)}</b> · ${[...b.querySelectorAll("[data-dk]")].filter(i => Number(i.value.replace(/\D/g, "")) > 0).length} ta bola${bank ? ` · bankka tushgan: <b>${som(bank)}</b> · farq: <b style="color:${bank - j ? "var(--red)" : "var(--green)"}">${som(bank - j)}</b>` : " · bank summasini yozsangiz farqi ko'rinadi"}</div>`; };
      b.querySelectorAll("[data-dk], #dBank").forEach(i => i.oninput = jamiYoz); jamiYoz();
      b.querySelector("#dTold").onclick = () => { b.querySelectorAll("[data-dk]").forEach(i => { i.value = i.dataset.q > 0 ? i.dataset.q : ""; }); jamiYoz(); };
      b.querySelector("#dToz").onclick = () => { b.querySelectorAll("[data-dk]").forEach(i => { i.value = ""; }); jamiYoz(); };
      b.querySelector("#dOy").onchange = e => yukla(e.target.value);
      b.querySelectorAll("[data-dbek]").forEach(x => x.onclick = async () => {
        const r = await UI.pinTasdiq({ sarl: "Davlat to'lovini bekor qilish", ha: "Bekor qilish", html: `<p style="margin-top:0">Shu partiyaning hamma to'lovlari bekor bo'ladi.</p><div class="fld"><label for="dbs">Sababi</label><input class="inp" id="dbs"></div>`,
          tekshir: m => { if (qiy(m, "#dbs").length < 3) throw new Error("Sababini yozing"); }, yubor: (pin, m) => API.soro("davlatBekor", { id: Number(x.dataset.dbek), sabab: qiy(m, "#dbs"), pin }) });
        if (!r) return;
        API.keshTozala(); toast("Bekor qilindi", "ok"); try { await yukla(d.oy); } catch (e) { toast(e.message, "err"); } });
    };
    try { await yukla(oy0 || oldingi()); } catch (e) { m.el.querySelector(".modal-b").innerHTML = `<div class="empty">${esc(e.message)}</div>`; }
  };

  // ============================================================ REESTR DAVOMAT JADVALI (Excel kabi)
  // Katak: ✓ keldi · ✕ kelmadi · ○ hali belgilanmagan · bo'sh — dars yo'q. Bosilsa almashadi, pul o'zi qayta hisoblanadi.
  S.reestrjadval = async (el, arg, q) => {
    const f = App.filtr({ g: q.g || "" }, !!q.g);
    let d = null, guruhF = f.g, tanl = q.id || "";
    const KQ = ["Ya", "Du", "Se", "Ch", "Pa", "Ju", "Sh"], kunQ = k => String(k || "").split("").map(x => KQ[x % 7]).join(", ");
    const qadam = App.qadam;
    const yukla = async () => { const j = await API.soro("reestrJadval", { oy: q.oy || App.oy }); if (qadam !== App.qadam) return; d = j; chiz(); if (tanl) { const r = d.qatorlar.find(x => x.id === tanl); if (r) setTimeout(() => batafsil(r), 50); tanl = ""; } };
    // 1 keldi, 0 kelmadi, 2 hali belgilanmagan. Kelajak edu oylarida — faqat Kelajak'dan tushgan belgi; kelajak kunlarda ✕ chiqmaydi
    const holat = (r, k) => { const c = r.k[k]; if (!c) return null; const kel = `${d.oy}-${String(k).padStart(2, "0")}` > d.bugun;
      return c[0] === true ? 1 : c[0] === false ? 0 : !d.kelajak && !kel && c[1] ? 0 : 2; };
    const katak = (r, k) => { const h = holat(r, k); if (h === null) return `<td class="na"></td>`;
      const kel = `${d.oy}-${String(k).padStart(2, "0")}` > d.bugun;
      return `<td class="cl ${h === 1 ? "t1" : h === 0 ? "t0" : "t2"} ${kel || d.yopiq || d.kelajak ? "qulf" : ""}" data-k="${k}">${h === 1 ? "✓" : h === 0 ? "✕" : "○"}</td>`; };
    function chiz() {
      const gr = [...new Set(d.qatorlar.map(r => r.guruh + " · " + r.fan))];
      if (guruhF && !gr.includes(guruhF)) gr.unshift(guruhF);   // bu oyda reestr bolasi yo'q guruh ham tanlovda ko'rinib tursin
      const qat = d.qatorlar.filter(r => !guruhF || r.guruh + " · " + r.fan === guruhF);
      const kunlar = []; for (let k = 1; k <= d.kunlar; k++) if (qat.some(r => r.k[k])) kunlar.push(k);
      const jamiS = qat.reduce((s, r) => s + (r.summa || 0), 0);
      el.innerHTML = `<div class="head-row"><div><a href="#/reestr?oy=${d.oy}" class="small">${ic("left")} Reestr</a><h1 class="page" style="margin-top:6px">Reestr davomati · ${oyNomi(d.oy)}</h1>
          <p class="sub" style="margin:0">Kelajak edu'dagi davomatga moslang: katakni bosing — ✓ keldi / ✕ kelmadi. Jurnal va pul o'zi yangilanadi.</p></div><div class="sp"></div>
          <span class="save-st" id="saveSt"></span>
          <select class="inp" id="gSel" style="width:auto"><option value="">Barcha guruhlar</option>${gr.map(g => `<option ${g === guruhF ? "selected" : ""}>${esc(g)}</option>`).join("")}</select>${oySel(d.oylar, d.oy)}</div>
        ${d.yopiq ? `<div class="note" style="margin-bottom:14px">${ic("lock")}<div><b>Bu oy yopilgan</b><p>Davomat va summalar muzlatilgan — o'zgartirib bo'lmaydi.</p></div></div>` : ""}
        ${d.kelajak ? `<div class="note blue" style="margin-bottom:14px">${ic("bank")}<div style="flex:1"><b>Bu oydan reestr davomati Kelajak edu'dan olinadi</b><p>Bu jadval — saytdagi belgilar (faqat ko'rish). Kelajak edu'dagi davomat, kelgan / umumiy darslar va summa — «Kelajak edu» sahifasida.</p></div><a class="btn sm" href="#/kelajak">Kelajak edu</a></div>` : ""}
        <div class="card"><div class="card-b tbl-wrap rj"><table class="grid-j"><thead><tr><th class="nm">O'quvchi</th>
          ${kunlar.map(k => { const dt = new Date(`${d.oy}-${String(k).padStart(2, "0")}T00:00`); return `<th class="${`${d.oy}-${String(k).padStart(2, "0")}` === d.bugun ? "bugun" : ""}">${k}<br><span class="faint">${KQ[dt.getDay()]}</span></th>`; }).join("")}
          <th class="r">Keldi</th>${d.admin ? `<th class="r">Summa</th>` : ""}</tr></thead><tbody>
          ${qat.map(r => `<tr data-id="${esc(r.id)}" class="${r.ketgan ? "soya" : ""}"><td class="nm"><a href="#" data-b="${esc(r.id)}"><b>${esc(r.ism)}</b></a><br><span class="faint small">${esc(r.guruh)} · ${esc(r.fan)}${r.ketgan ? " · ketgan" : ""}${d.admin && r.tarif ? ` · <span style="color:${r.tarif !== d.narx ? "var(--violet)" : "inherit"};white-space:nowrap">${ming(r.tarif)}</span>` : ""}</span>${d.admin && r.izoh ? `<span class="rj-iz" title="${esc(r.izoh)}">${esc(r.izoh)}</span>` : ""}</td>
            ${kunlar.map(k => katak(r, k)).join("")}<td class="r num bold jk">${r.kel}/${r.jami}</td>${d.admin ? `<td class="r num bold js">${r.summa == null ? "—" : ming(r.summa)}${r.ortiq > 0 ? `<br><span class="small" style="font-weight:400;color:var(${d.oshgan ? "--violet" : "--amber"})" title="To'liq tarifdan oshgani">${d.oshgan ? "oshgani" : "ajratildi"} ${ming(r.ortiq)}</span>` : ""}</td>` : ""}</tr>`).join("") ||
            `<tr><td class="empty" colspan="${kunlar.length + 3}">Bu oyda reestr o'quvchi yo'q</td></tr>`}
          </tbody>${d.admin && qat.length ? `<tfoot><tr><td class="nm"><b>Jami</b></td>${kunlar.map(() => "<td></td>").join("")}<td></td><td class="r num bold">${ming(jamiS)}</td></tr></tfoot>` : ""}</table></div></div>
        <p class="small muted">✓ keldi · ✕ kelmadi · ○ dars bor, hali belgilanmagan · bo'sh — o'sha kuni guruhda dars yo'q yoki o'quvchi guruhda emas. Kelgusi kunlar o'zgarmaydi.
          ${d.admin ? `${d.kelajak ? "Summa Kelajak edu kabi: har guruhda tarif × kelgan ÷ shu guruh darslari, keyin qo'shiladi." : "Summa = o'quvchi tarifi × keldi ÷ oydagi barcha darslar (1000 ga yaxlitlanadi)."} Tarif va izohi ism ostida, <span style="color:var(--violet)">rangli</span> — umumiy tarifdan (${ming(d.narx || 0)}) farq qilsa.` : ""} Ismni bosing — batafsil va tarifni o'zgartirish.</p>`;
      el.querySelector("#gSel").onchange = e => { guruhF = f.g = e.target.value; chiz(); };
      oyBog(el);
      el.querySelectorAll("td.cl:not(.qulf)").forEach(c => c.onclick = () => bos(c));
      el.querySelectorAll("[data-b]").forEach(a => a.onclick = e => { e.preventDefault(); batafsil(d.qatorlar.find(x => x.id === a.dataset.b)); });
    }
    const st = (t, rang) => { const s = el.querySelector("#saveSt"); if (s) s.innerHTML = t ? `<span style="color:${rang || "var(--muted)"}">${t}</span>` : ""; };
    async function bos(c) {
      const tr = c.closest("tr"), r = d.qatorlar.find(x => x.id === tr.dataset.id), k = Number(c.dataset.k), eski = r.k[k].slice();
      const yangi = holat(r, k) !== 1;   // keldi emas → keldi; keldi → kelmadi
      r.k[k] = [yangi, true]; c.className = `cl ${yangi ? "t1" : "t0"}`; c.textContent = yangi ? "✓" : "✕";
      st('<span class="spin" style="width:12px;height:12px"></span> Saqlanmoqda…');
      try {
        const j = await API.soro("reestrBelgila", { id: r.id, sana: `${d.oy}-${String(k).padStart(2, "0")}`, keldi: yangi });
        r.kel = j.kel; r.jami = j.jami; if (d.admin) r.summa = j.summa;
        tr.querySelector(".jk").textContent = `${j.kel}/${j.jami}`; const js = tr.querySelector(".js"); if (js) js.textContent = j.summa == null ? "—" : ming(j.summa);
        const ft = el.querySelector("tfoot .num"); if (ft) ft.textContent = ming(d.qatorlar.filter(x => !guruhF || x.guruh + " · " + x.fan === guruhF).reduce((s, x) => s + (x.summa || 0), 0));
        st(`${ic("check")} Saqlandi`, "var(--green)"); API.keshTozala();
      } catch (e) { r.k[k] = eski; toast(e.message, "err"); st("Saqlanmadi", "var(--red)"); chiz(); }
    }
    function batafsil(r) {
      const kunlar = Object.keys(r.k).map(Number).sort((a, b) => a - b);
      const mm = modal({ sarl: r.ism, html: `<p class="muted" style="margin:0 0 12px">${esc(r.guruh)} · ${esc(r.fan)}${r.oqt ? " · " + esc(r.oqt) : ""} · ${oyNomi(d.oy)}</p>
        <div class="grid g3 keep2" style="gap:10px;margin-bottom:14px"><div class="card kpi"><div class="v num">${r.kel}<small>/ ${r.jami}</small></div><div class="l">Keldi</div></div>
          <div class="card kpi"><div class="v num">${r.jami ? Math.min(100, Math.round(r.kel / r.jami * 100)) : 0}<small>%</small></div><div class="l">Davomat</div></div>
          ${d.admin ? `<div class="card kpi"><div class="v num">${ming(r.summa || 0)}<small>so'm</small></div><div class="l">Davlatdan</div></div>` : ""}</div>
        ${d.admin ? `<div class="note blue" style="margin-bottom:12px"><div><b>Qanday hisoblandi</b>${d.kelajak && r.qism ? `${r.qism.map(x => `<p style="margin:2px 0">${esc(x[0])} <span class="faint">(${kunQ(x[1])})</span>: ${som(r.tarif || 0)} × ${x[2]} ÷ ${x[3]} = <span class="bold">${som(x[4])}</span></p>`).join("")}
              <p>Jami: <span class="bold">${som(r.summa || 0)}</span>${r.ortiq > 0 ? (d.oshgan ? ` · shundan to'liq tarifdan oshgani: ${som(r.ortiq)}` : ` · oshgani ajratildi, qo'shilmagan: ${som(r.ortiq)}`) : ""}</p>${d.yopiq ? '<p class="faint">Oy yopilgan: jami o\'sha paytdagi hisob.</p>' : ""}`
              : `<p>${som(r.tarif || 0)} × ${r.kel} ÷ ${r.jami} = ${som(r.jami ? Math.round((r.tarif || 0) * r.kel / r.jami) : 0)} → yaxlitlangan: <b>${som(r.summa || 0)}</b></p>`}</div></div>
          <div class="form" style="margin-bottom:14px"><div class="fld"><label>Oylik tarif</label><select class="inp" id="rtS">
            <option value="" ${!r.oz ? "selected" : ""}>Umumiy — ${som(d.narx || 0)}</option>
            <option value="${d.yangiTarif}" ${r.oz && r.tarif === d.yangiTarif ? "selected" : ""}>Yangi — ${som(d.yangiTarif || 0)}</option>
            <option value="boshqa" ${r.oz && r.tarif !== d.yangiTarif ? "selected" : ""}>Boshqa summa…</option></select></div>
            <div class="fld" id="rtW" style="${r.oz && r.tarif !== d.yangiTarif ? "" : "display:none"}"><label>Summa (so'm)</label><input class="inp" id="rtI" inputmode="numeric" value="${r.oz ? r.tarif : ""}"></div>
            <div class="fld full"><label for="rtZ">Izoh: nega shu tarif</label><input class="inp" id="rtZ" maxlength="200" value="${esc(r.izoh || "")}" placeholder="masalan: Fizika to'garagi tarifi"></div>
            <div class="fld" style="justify-content:flex-end"><button class="btn pri" id="rtB">Tarif va izohni saqlash</button></div></div>` : ""}
        <div class="tbl-wrap"><table class="tbl"><thead><tr><th>Sana</th><th>Holat</th></tr></thead><tbody>
          ${kunlar.map(k => { const h = holat(r, k), dt = new Date(`${d.oy}-${String(k).padStart(2, "0")}T00:00`);
            return `<tr><td>${String(k).padStart(2, "0")}.${d.oy.slice(5)} · ${UI.KUN[dt.getDay()]}</td><td>${h === 1 ? '<span class="pill green">✓ Keldi</span>' : h === 0 ? '<span class="pill red">✕ Kelmadi</span>' : '<span class="pill gray">belgilanmagan</span>'}</td></tr>`; }).join("")}
        </tbody></table></div><p class="small muted" style="margin:10px 0 0">O'zgartirish uchun jadvaldagi katakni bosing. Tarif o'zgarsa — yopilmagan oylar puli qayta hisoblanadi.</p>` });
      const sel = mm.el.querySelector("#rtS");
      if (sel) {
        sel.onchange = () => { mm.el.querySelector("#rtW").style.display = sel.value === "boshqa" ? "" : "none"; };
        mm.el.querySelector("#rtB").onclick = async e => {
          const b = e.currentTarget, v = sel.value === "boshqa" ? (() => { try { return pul(mm.el.querySelector("#rtI").value); } catch (x) { return ""; } })() : sel.value;
          if (sel.value === "boshqa" && !(Number(v) >= 10000)) return toast("Summani so'mda yozing (masalan 560000)", "err");
          b.disabled = true;
          try { const j = await API.soro("reestrTarif", { id: r.id, tarif: v, izoh: mm.el.querySelector("#rtZ").value.trim() }); API.keshTozala(); toast(`Tarif: ${som(j.tarif)} · bu oy: ${som(j.summa || 0)}`, "ok"); mm.yop(); tanl = r.id; await yukla(); tanl = ""; }
          catch (x) { toast(x.message, "err"); b.disabled = false; }
        };
      }
    }
    el.innerHTML = `<div class="loading"><span class="spin"></span> Yuklanmoqda…</div>`;
    await yukla();
  };

  // ============================================================ O'QITUVCHI ULUSHI TAFSILOTI (o'qituvchi ham, admin ham)
  App.ulushTafsil = async (ism, oy) => {
    const m = modal({ cls: "keng", sarl: "Ulush tafsiloti", html: `<div class="loading"><span class="spin"></span> Yuklanmoqda…</div>` });
    try {
      const d = await API.soro("ulushTafsil", { ism: ism || "", oy });
      const jami = d.qatorlar.reduce((s, x) => s + x.ulush, 0), kut = d.kutilmoqda.reduce((s, x) => s + x.kutilganUlush, 0);
      const uchun = u => u === "avans" ? "avans" : u === "eski" ? "eski qarz" : oyNomi(u);
      const jad = (ro, sarl) => ro.length ? `<h4 style="margin:16px 0 6px">${sarl}</h4><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>O'quvchi</th><th>To'lov</th><th>Qaysi oy uchun</th><th class="r">To'langan</th><th class="r">%</th><th class="r">Ulush</th></tr></thead><tbody>
        ${ro.map(x => `<tr><td class="first"><b>${esc(x.ism)}</b><br><span class="small faint">${esc(x.fan)} · ${esc(x.kod)}</span></td><td data-l="To'lov">${sana(x.sana)} · ${esc(x.usul || "")}</td><td data-l="Qaysi oy uchun">${uchun(x.uchun)}</td>
          <td class="r num" data-l="To'langan">${som(x.summa)}</td><td class="r" data-l="%">${x.foiz}%</td><td class="r num bold" data-l="Ulush">${som(x.ulush)}</td></tr>`).join("")}
        <tr><td class="first"><b>Jami</b></td><td></td><td></td><td class="r num" data-l="To'langan">${som(ro.reduce((s, x) => s + x.summa, 0))}</td><td></td><td class="r num bold" data-l="Ulush">${som(ro.reduce((s, x) => s + x.ulush, 0))}</td></tr></tbody></table></div>` : "";
      m.el.querySelector(".modal-h h3").textContent = `${d.ism} · ${oyNomi(d.oy)}`;
      m.el.querySelector(".modal-b").innerHTML = `
        <div class="grid g2 keep2" style="gap:10px"><div class="card kpi green"><div class="v num">${ming(jami)}<small>so'm</small></div><div class="l">Shu oy ulushi</div><div class="d">Oddiy ${d.foiz}% · reestr ${d.rFoiz}%</div></div>
          <div class="card kpi"><div class="v num">${ming(kut)}<small>so'm</small></div><div class="l">Yana kutilmoqda</div><div class="d">to'lanmagan ${d.kutilmoqda.length} ta o'quvchidan</div></div></div>
        <p class="small muted" style="margin:12px 0 0">Ulush faqat <b>tushgan puldan</b> hisoblanadi: to'lov × foiz (1000 ga yaxlitlanadi). Kech to'langan bo'lsa ham ulush <b>to'lov qaysi oy uchun bo'lsa</b> o'sha oy hisobiga yoziladi.</p>
        ${jad(d.qatorlar.filter(x => !x.reestr), "Oddiy o'quvchilar")}${jad(d.qatorlar.filter(x => x.reestr), "Reestr (davlat to'lagan)")}
        ${!d.qatorlar.length ? `<div class="empty">Bu oyda hali to'lov tushmagan</div>` : ""}
        ${d.kutilmoqda.length ? `<h4 style="margin:16px 0 6px">Hali to'lamaganlar — to'lasa ulush qo'shiladi</h4><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>O'quvchi</th><th class="r">Hisob</th><th class="r">To'landi</th><th class="r">Qoldi</th><th class="r">Kutilgan ulush</th></tr></thead><tbody>
          ${d.kutilmoqda.map(x => `<tr><td class="first">${esc(x.ism)}${x.reestr ? ' <span class="pill violet" style="font-size:11px">reestr</span>' : ""}<br><span class="small faint">${esc(x.fan)}</span></td><td class="r num" data-l="Hisob">${som(x.hisob)}</td><td class="r num" data-l="To'landi">${som(x.tolandi)}</td><td class="r num" data-l="Qoldi" style="color:var(--red)">${som(x.qoldi)}</td><td class="r num bold" data-l="Kutilgan ulush">${som(x.kutilganUlush)}</td></tr>`).join("")}</tbody></table></div>` : ""}`;
    } catch (e) { m.el.querySelector(".modal-b").innerHTML = `<div class="empty">${esc(e.message)}</div>`; }
  };

  // ============================================================ TO'LOVLAR
  S.tolovlar = async (el, arg, q) => {
    const f0 = { s: "", oy: q.oy || App.oy }, f = App.filtr(f0, !!q.oy);
    const d0 = await App.yukla(el, "tolovlar", {}, d => chiz(d));
    if (q.yangi && d0) { App.yangiOlib(); tanlaVaTol(); }
    function chiz(d) {
      const bugun = UI.bugunK(), bk = d.kassa[bugun] || {}, jamiB = Object.values(bk).reduce((a, x) => a + x, 0);
      const oy = f.oy || d.joriy, oyK = {};
      Object.keys(d.kassa).filter(k => k.slice(0, 7) === oy).forEach(k => Object.keys(d.kassa[k]).forEach(u => { oyK[u] = (oyK[u] || 0) + d.kassa[k][u]; }));
      const norm = s => String(s || "").toLowerCase().replace(/[ʻʼ'`‘’]/g, "");
      const t = d.tolovlar.filter(x => (!f.oy || x.sana.slice(0, 7) === f.oy) && (!f.s || norm(x.oq + " " + x.izoh + " " + x.usul).includes(norm(f.s))));
      const K = d.kassir;
      el.innerHTML = `<div class="head-row"><div><h1 class="page">To'lovlar</h1><p class="sub" style="margin:0">Avval eng eski qarz yopiladi, ortgani avans bo'ladi</p></div><div class="sp"></div><button class="btn ok" id="yTol">${ic("plus")} To'lov qabul qilish</button></div>
        <div class="grid g3 keep2" style="margin-bottom:16px">
          <div class="card kpi green"><div class="v num">${ming(jamiB)}<small>so'm</small></div><div class="l">Bugungi tushum</div><div class="d">${Object.keys(bk).map(u => `${esc(u)}: <b>${som(bk[u])}</b>`).join(" · ") || "Hali to'lov yo'q"}</div></div>
          <div class="card kpi"><div class="v num">${ming(Object.values(oyK).reduce((a, x) => a + x, 0))}<small>so'm</small></div><div class="l">${oyNomi(oy)} kassasi</div><div class="d">${Object.keys(oyK).map(u => `${esc(u)}: <b>${som(oyK[u])}</b>`).join("<br>") || "—"}</div></div>
          ${K ? `<a class="card kpi green" href="#" id="yTol2" style="color:inherit"><div class="v">${ic("plus")}</div><div class="l">To'lov qabul qilish</div><div class="d">O'quvchini ismi bo'yicha toping</div></a>`
            : `<a class="card kpi red" href="#/qarzdorlar" style="color:inherit"><div class="v">${ic("alert")}</div><div class="l">Qarzdorlar ro'yxati</div><div class="d">Qarzdorni tanlab, bir bosishda to'lov yozing</div></a>`}
        </div>
        <div class="filters"><input class="inp grow" id="ts" placeholder="O'quvchi, izoh, usul…" value="${esc(f.s)}">
          <select class="inp" id="to"><option value="">Barcha oylar</option>${d.oylar.slice().reverse().map(o => `<option value="${o}" ${o === f.oy ? "selected" : ""}>${oyNomi(o)}</option>`).join("")}</select>${f.s || f.oy !== App.oy ? `<button class="btn" id="tToz">${ic("x")} Filtrni tozalash</button>` : ""}</div>
        <div class="card"><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>Sana</th><th>O'quvchi</th><th class="r">Summa</th><th>Usul</th><th>O'qituvchi</th><th>Taqsimot</th><th>Izoh</th><th></th></tr></thead><tbody>
        ${t.slice(0, 300).map(x => `<tr><td class="first">${sana(x.sana)}<span class="show-m"> · ${esc(x.oq)}</span></td><td data-l="O'quvchi" class="hide-m">${esc(x.oq)}${!x.id ? ' <span class="pill red">aniqlanmagan</span>' : ""}</td>
          <td class="r num bold" data-l="Summa" style="color:${x.usul === "Zarar" ? "var(--red)" : "inherit"}">${som(x.summa)}</td><td data-l="Usul">${esc(x.usul)}</td><td data-l="O'qituvchi">${esc(x.oqt)}</td><td data-l="Taqsimot" class="small">${esc(x.taq)}</td><td data-l="Izoh" class="small">${esc(x.izoh)}${x.qabul ? `<br><span class="faint">qabul: ${esc(x.qabul)}</span>` : ""}</td>
          <td>${x.bekor ? '<span class="pill gray">bekor</span>' : K ? "" : `<button class="btn sm danger" data-bekor="${x.q}" title="Bekor qilish">✕</button>`}</td></tr>`).join("") || `<tr><td colspan="8" class="empty">To'lov yo'q</td></tr>`}
        </tbody></table></div></div><p class="small muted">${K ? "Xato yozilgan to'lovni administrator bekor qiladi — unga ayting." : "To'lovlar o'chirilmaydi. Xato yozilgan bo'lsa — «Bekor qilish» (sababi bilan), keyin to'g'risini qayta yozing."}</p>`;
      const ts = el.querySelector("#ts");
      ts.oninput = () => { f.s = ts.value; const p = ts.selectionStart; chiz(d); const n = el.querySelector("#ts"); n.focus(); n.setSelectionRange(p, p); };
      const tz = el.querySelector("#tToz"); if (tz) tz.onclick = () => { f.s = ""; f.oy = App.oy; chiz(d); };
      el.querySelector("#to").onchange = e => { f.oy = e.target.value; chiz(d); };
      el.querySelector("#yTol").onclick = tanlaVaTol;
      const y2 = el.querySelector("#yTol2"); if (y2) y2.onclick = e => { e.preventDefault(); tanlaVaTol(); };
      el.querySelectorAll("[data-bekor]").forEach(b => b.onclick = async () => { const r = await UI.pinTasdiq({ sarl: "To'lovni bekor qilish", ha: "Bekor qilish", html: `<p style="margin-top:0">To'lov o'chirilmaydi — «bekor» deb belgilanadi va hisobdan chiqadi.</p><div class="fld"><label>Sababi</label><input class="inp" id="bs" placeholder="Masalan: summa xato yozilgan"></div>`,
        tekshir: m => { if (qiy(m, "#bs").length < 3) throw new Error("Bekor qilish sababini yozing"); },
        yubor: (pin, m) => API.soro("tolovBekor", { q: Number(b.dataset.bekor), sabab: qiy(m, "#bs"), pin }) });
        if (r) { API.keshTozala(); toast("Bekor qilindi", "ok"); App.route(); } });
    }
    async function tanlaVaTol() {
      const o = App.men && App.men.kassir ? await API.soro("kassaOquvchilar", {}, { kesh: "kassaOquvchilar" }) : await API.soro("oquvchilar", {}, { kesh: "oquvchilar{}" + API.sifatida });
      const m = modal({ sarl: "Kimdan to'lov?", html: `<input class="inp" id="qs" placeholder="Ism yoki ID ning bir qismi…" autocomplete="off"><div id="qr" style="margin-top:10px;max-height:50vh;overflow-y:auto"></div>` });
      const inp = m.el.querySelector("#qs"), r = m.el.querySelector("#qr");
      const norm = s => String(s || "").toLowerCase().replace(/[ʻʼ'`‘’]/g, "");
      const chizR = () => {
        const s = norm(inp.value).split(" ").filter(Boolean);
        const top = o.tal.filter(t => s.every(w => norm(`${t.ism} ${t.id} ${t.guruh} ${t.fan}`).includes(w))).sort((a, b) => (a.ketgan - b.ketgan) || (b.qarz + (b.kut || 0) - a.qarz - (a.kut || 0))).slice(0, 30);
        r.innerHTML = top.map(t => `<a class="list-item" href="#" data-id="${esc(t.id)}" style="padding:10px 6px"><span class="av" style="width:32px;height:32px;font-size:11px">${esc(UI.bosh(t.ism))}</span><div class="tx"><b>${esc(t.ism)}</b><span>${esc(t.fan)} · ${esc(t.guruh)} · ${esc(t.id)}${t.ketgan ? " · ketgan" : ""}</span></div>${t.qarz > 0 ? `<span class="pill red">${som(t.qarz)}</span>` : t.kut > 0 ? `<span class="pill amber">${som(t.kut)}</span>` : tolovPill(t.tolov)}</a>`).join("") || `<div class="empty">Topilmadi</div>`;
      };
      inp.oninput = chizR; chizR();
      r.onclick = e => { const a = e.target.closest("[data-id]"); if (!a) return; e.preventDefault(); m.yop(); App.tolovModal(o.tal.find(t => t.id === a.dataset.id)); };
    }
  };

  // ============================================================ QARZDORLAR / TO'LOV HOLATI
  S.qarzdorlar = async (el, arg, q) => {
    const f = App.filtr({ och: false }, true);   // «Zararga o'tkazilganlar» ochiq turgani esda qoladi
    await App.yukla(el, "qarzdorlar", {}, d => {
      const oyF = App.oy !== d.joriy ? App.oy : "";   // o'tgan oy tanlangan — faqat shu oy uchun qarzi borlar
      const tal = d.tal.filter(t => (!q.g || t.fan + "|" + t.guruh === q.g) && (!oyF || (t.qOylar || []).includes(oyF)));
      const gur = {};
      tal.forEach(t => { (gur[t.fan + "|" + t.guruh] = gur[t.fan + "|" + t.guruh] || []).push(t); });
      const oyl = t => (t.qOylar || []).map(o => o === "ESKI" ? "oldingi qarz" : UI.OYLAR[Number(o.slice(5)) - 1]).join(", ");
      let h;
      if (d.admin) {
        const oddiy = tal.filter(t => !t.reestr && !t.ketgan), rs = tal.filter(t => t.reestr);
        const jOld = oddiy.reduce((a, t) => a + t.qOld, 0), jShu = oddiy.reduce((a, t) => a + t.qJor, 0);
        h = `<div class="head-row"><div><h1 class="page">Qarzdorlar</h1><p class="sub" style="margin:0">${oyF ? `<b>${oyNomi(oyF)}</b> uchun to'lamaganlar · ` : ""}${q.g ? esc(q.g.replace("|", " · ")) + " · <a href='#/qarzdorlar'>hammasi</a>" : "Faqat qarzi borlar"}</p></div></div>
        <div class="grid g3 keep2" style="margin-bottom:16px"><div class="card kpi red"><div class="v num">${oddiy.length}<small>ta</small></div><div class="l">Qarzdor o'quvchi</div><div class="d">Jami: <b>${som(jOld + jShu)}</b></div></div>
          <div class="card kpi"><div class="v num">${ming(jShu)}<small>so'm</small></div><div class="l">${oyNomi(d.joriy)} uchun</div><div class="d">Oldingi oylardan: <b>${som(jOld)}</b></div></div>
          <div class="card kpi"><div class="v num">${rs.length}<small>ta</small></div><div class="l">Reestr (davlatdan kutilmoqda)</div><div class="d">${som(rs.reduce((a, t) => a + t.qarz, 0))}</div></div></div>`;
        h += Object.keys(gur).sort((a, b) => a.localeCompare(b, undefined, { numeric: true })).map(k => {
          const a = gur[k].filter(t => !t.ketgan || t.reestr).sort((x, y) => (x.reestr - y.reestr) || (y.qarz - x.qarz));
          if (!a.length) return "";
          return `<div class="card" style="margin-bottom:14px"><div class="card-h" style="display:flex;gap:10px"><div style="flex:1"><h3>${esc(k.replace("|", " · "))}</h3><p>${esc(a[0].oqt || "—")} · ${a.length} ta · ${som(a.reduce((s, t) => s + (t.reestr ? 0 : t.qarz), 0))}</p></div></div>
            ${a.map(t => `<div class="list-item"><div class="tx"><b><a href="#/oquvchi/${encodeURIComponent(t.id)}" style="color:inherit">${esc(t.ism)}</a> ${t.reestr ? '<span class="pill violet">reestr</span>' : ""}</b><span>${t.ketgan ? "ketgan · " : ""}${oyl(t)}${t.tel ? ` · <a href="tel:${esc(t.tel)}">${esc(t.tel)}</a>` : ""}</span></div>
              <b class="num" style="color:var(--red)">${som(t.qarz)}</b>${t.reestr ? "" : `<button class="btn ok sm" data-tol="${esc(t.id)}">${ic("plus")}</button>`}</div>`).join("")}</div>`;
        }).join("") || `<div class="card empty">${ic("check")} Qarzdor yo'q!</div>`;
        const kut = (d.kut || []).filter(t => !q.g || t.fan + "|" + t.guruh === q.g), kj = kut.reduce((a, t) => a + t.kut, 0);
        if (kut.length || (d.zararlar || []).length) h += `<div class="head-row" id="kutB" style="margin-top:26px"><div><h2 style="margin:0;font-size:19px">${kut.length ? "Ketganlar: zarar tasdig'ini kutmoqda" : "Ketganlar"}</h2><p class="sub" style="margin:4px 0 0">${kut.length ? "Yuqoridagi qarzga kirmaydi. Ketgan oyi: oylik narx × kelgan darslari ÷ oydagi darslar. Tasdiqlamaguningizcha zarar hisoblanmaydi." : "Tasdiq kutayotgan qarz yo'q."}</p></div><div class="sp"></div>
            ${kut.length > 1 ? `<button class="btn" id="kutHam">Hammasini zararga o'tkazish</button>` : ""}</div>`;
        if (kut.length) h += `<div class="card" style="margin-bottom:14px"><div class="card-h"><h3>${kut.length} ta o'quvchi · ${som(kj)}</h3></div>
            ${kut.map(t => `<div class="list-item kut-q"><div class="tx"><b><a href="#/oquvchi/${encodeURIComponent(t.id)}" style="color:inherit">${esc(t.ism)}</a> <span class="faint small">${esc(t.id)}</span></b>
              <span>${esc(t.guruh)} · ${esc(t.fan)} · ketgan ${sana(t.ketganSana)}${t.tel ? ` · <a href="tel:${esc(t.tel)}">${esc(t.tel)}</a>` : ""}</span>
              ${t.oyHisob.filter(x => x.kut > 0).map(x => `<span class="kut-h">${x.oy === "ESKI" ? "Oldingi qarz" : oyNomi(x.oy)}: <b>${som(x.kut)}</b> <i>${[App.hisobIzoh(t, x), x.tol ? `to'langan ${ming(x.tol)}` : ""].filter(Boolean).join(" · ")}</i></span>`).join("")}</div>
              <div class="kut-t"><b class="num" style="color:var(--amber)">${som(t.kut)}</b><div><button class="btn ok sm" data-ktol="${esc(t.id)}">${ic("plus")} To'lov</button><button class="btn sm" data-zar="${esc(t.id)}">Zararga</button></div></div></div>`).join("")}</div>`;
        if ((d.zararlar || []).length) h += `<details class="card" id="zarB" style="margin-bottom:14px" ${f.och ? "open" : ""}><summary class="card-h" style="cursor:pointer"><b>Zararga o'tkazilganlar · ${d.zararlar.length} ta</b></summary>
            ${d.zararlar.map(z => `<div class="list-item"><div class="tx"><b><a href="#/oquvchi/${encodeURIComponent(z.id)}" style="color:inherit">${esc(z.ism)}</a></b><span>${sana(z.sana)}${z.kim ? " · " + esc(z.kim) : ""}${z.amalda < z.summa ? ` · keyin to'langani ayirilib, zarar ${som(z.amalda)}` : ""}</span></div><b class="num">${som(z.summa)}</b><button class="btn sm" data-zqayt="${z.q}" data-ism="${esc(z.ism)}">Qaytarish</button></div>`).join("")}</details>`;
      } else {
        h = `<h1 class="page">To'lov holati</h1><p class="sub">${oyF ? `<b>${oyNomi(oyF)}</b> uchun to'lamaganlar` : "Guruhlaringizdagi to'lamagan o'quvchilar"} (summalar ko'rsatilmaydi)</p>` +
          (Object.keys(gur).map(k => `<div class="card" style="margin-bottom:14px"><div class="card-h"><h3>${esc(k.replace("|", " · "))}</h3><p>${gur[k].length} ta</p></div>
            ${gur[k].map(t => `<div class="list-item"><div class="tx"><b>${esc(t.ism)}</b><span>${oyl(t) || "—"}${t.tel ? ` · <a href="tel:${esc(t.tel)}">${esc(t.tel)}</a>` : ""}</span></div>${tolovPill(t.tolov)}</div>`).join("")}</div>`).join("") || `<div class="card empty">${ic("check")} Hamma to'lagan!</div>`);
      }
      el.innerHTML = h;
      el.querySelectorAll("[data-tol]").forEach(b => b.onclick = () => App.tolovModal(d.tal.find(t => t.id === b.dataset.tol)));
      el.querySelectorAll("[data-ktol]").forEach(b => b.onclick = () => App.tolovModal(d.kut.find(t => t.id === b.dataset.ktol)));
      el.querySelectorAll("[data-zar]").forEach(b => b.onclick = () => App.zararTasdiq(d.kut.filter(t => t.id === b.dataset.zar)));
      const kh = el.querySelector("#kutHam"); if (kh) kh.onclick = () => App.zararTasdiq(d.kut.filter(t => !q.g || t.fan + "|" + t.guruh === q.g));
      el.querySelectorAll("[data-zqayt]").forEach(b => b.onclick = async () => {
        const r = await UI.pinTasdiq({ ha: "Qaytarish", html: `<p style="margin:0"><b>${esc(b.dataset.ism)}</b> qarzi zarardan qaytarilsinmi? Yana «Tasdiq kutmoqda» ga tushadi (o'quvchi qaytib kelgan bo'lsa — qarzdorlarga).</p>`,
          yubor: pin => API.soro("tolovBekor", { q: Number(b.dataset.zqayt), sabab: "zarar tasdig'i qaytarildi", pin }) });
        if (!r) return;
        toast("Qaytarildi", "ok"); API.keshTozala(); App.route();
      });
      const zb = el.querySelector("#zarB"); if (zb) zb.ontoggle = () => { f.och = zb.open; };
      if (q.b === "kut" && !App.qaytdi) { const k = el.querySelector("#kutB"); if (k) k.scrollIntoView({ block: "start" }); }
    });
  };

  // ============================================================ HISOBOTLAR (statistika)
  S.hisobotlar = async (el, arg, q) => {
    await App.yukla(el, "statistika", { oy: q.oy }, d => {
      const J = d.jami, mx = Math.max(1, ...d.dinamika.map(x => Math.max(x.kutilma, x.tolandi)));
      el.innerHTML = `<div class="head-row"><div><h1 class="page">Hisobotlar</h1><p class="sub" style="margin:0">Oylar bo'yicha moliya va o'qituvchilar hisob-kitobi</p></div><div class="sp"></div>${oySel(d.oylar, d.oy)}<button class="btn" onclick="print()">Chop etish</button></div>
        <div id="foyda" style="margin-bottom:16px"><div class="card"><div class="loading"><span class="spin"></span> Foyda va zarar…</div></div></div>
        <h3 style="margin:22px 0 12px">Oddiy o'quvchilar to'lovi · ${oyNomi(d.oy)}</h3>
        <div class="grid g4 keep2" style="margin-bottom:16px">
          <div class="card kpi"><div class="v num">${ming(J.kutilma)}<small>so'm</small></div><div class="l">Kutilma</div><div class="d">Ketganlar zarari ayirilgan</div></div>
          <div class="card kpi green"><div class="v num">${ming(J.tolandi)}<small>so'm</small></div><div class="l">To'landi</div><div class="d">${J.foiz == null ? "—" : J.foiz + "%"}</div></div>
          <div class="card kpi red"><div class="v num">${ming(J.tolanmadi)}<small>so'm</small></div><div class="l">To'lanmadi</div><div class="d">Zarar (tasdiqlangan): <b>${som(d.J.zarar)}</b>${d.J.kut ? `<br><a href="#/qarzdorlar?b=kut">To'lanmaganining tasdiq kutayotgani: <b>${som(d.J.kut)}</b></a>` : ""}</div></div>
          <div class="card kpi"><div class="v num">${ming(d.J.kassa)}<small>so'm</small></div><div class="l">Kassaga jami tushum</div><div class="d">Eski qarzdan: <b>${som(d.J.eski)}</b><br>${Object.keys(d.usul).map(u => `${esc(u)}: <b>${som(d.usul[u])}</b>`).join(" · ")}</div></div></div>
        <div class="grid g2" style="margin-bottom:16px"><div class="card"><div class="card-h"><h3>O'qituvchilar bo'yicha · ${oyNomi(d.oy)}</h3></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>O'qituvchi</th><th class="r">Kutilma</th><th class="r">To'landi</th><th class="r">To'lanmadi</th><th class="r">%</th></tr></thead><tbody>
          ${d.oqt.map(r => `<tr><td class="first">${esc(r.nm)}</td><td class="r num" data-l="Kutilma">${som(r.kutilma)}</td><td class="r num" data-l="To'landi">${som(r.tolandi)}</td><td class="r num" data-l="To'lanmadi" style="color:var(--red)">${som(r.tolanmadi)}</td><td class="r bold" data-l="%">${r.foiz == null ? "—" : r.foiz + "%"}</td></tr>`).join("")}
          </tbody><tfoot><tr><td>UMUMIY</td><td class="r num">${som(J.kutilma)}</td><td class="r num">${som(J.tolandi)}</td><td class="r num">${som(J.tolanmadi)}</td><td class="r">${J.foiz == null ? "—" : J.foiz + "%"}</td></tr></tfoot></table></div></div>
          <div class="card"><div class="card-h"><h3>Fanlar bo'yicha</h3></div><div class="card-b tbl-wrap"><table class="tbl"><thead><tr><th>Fan</th><th class="r">Faol</th><th class="r">Reestr</th><th class="r">Keldi</th><th class="r">Ketdi</th></tr></thead><tbody>
          ${d.fanlar.map(f => `<tr><td>${esc(f.fan)}</td><td class="r">${f.faol}</td><td class="r">${f.reestr}</td><td class="r" style="color:var(--green)">+${f.yangi}</td><td class="r" style="color:var(--red)">${f.ketdi}</td></tr>`).join("")}</tbody></table>
          <div class="small muted" style="margin:16px 0 8px">Oylar bo'yicha: to'landi / kutilma</div>
          ${d.dinamika.map(x => `<div style="display:flex;align-items:center;gap:10px;margin:6px 0"><span style="width:90px" class="small">${oyNomi(x.oy)}</span><div class="bar" style="flex:1"><i style="width:${x.kutilma / mx * 100}%;background:var(--line)"></i><i style="width:${x.tolandi / mx * 100}%;background:var(--green-2)"></i></div><span class="small num" style="width:110px;text-align:right">${som(x.tolandi)}</span></div>`).join("")}
          </div></div></div>
        <div class="card"><div class="card-h"><h3>O'qituvchilar bilan hisob-kitob · ${oyNomi(d.oy)}</h3><p>${App.chetmi(d.oy) ? `Bu oy ustozlar qoldig'iga kirmaydi. ${chetIzoh()}` : "Markaz berishi kerak = oldingi qoldiq + ulushlar + qo'shimcha − berildi. Minus — ortiqcha berilgan."}</p></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>O'qituvchi</th><th class="r">Oldingi qoldiq</th><th class="r">Ulush (oddiy)</th><th class="r">Ulush (reestr)</th><th class="r">shundan eski qarzdan</th>${d.ledger.some(r => r.qosh > 0) ? `<th class="r">Qo'shimcha</th>` : ""}<th class="r">Berildi</th><th class="r">Berishi kerak</th></tr></thead><tbody>
          ${d.ledger.map(r => `<tr class="click" data-taf="${d.oy}" data-ism="${esc(r.nm)}" title="Qaysi o'quvchilardan — bosing"><td class="first">${esc(r.nm)} <span class="small" style="color:var(--blue)">${ic("chev")}</span></td><td class="r num" data-l="Oldingi qoldiq">${r.chet ? "—" : som(r.oldingi)}</td><td class="r num" data-l="Ulush (oddiy)">${som(r.uO)}</td><td class="r num" data-l="Ulush (reestr, ${d.rUlush}%)">${som(r.uR)}</td><td class="r num" data-l="Eski qarzdan">${som(r.kO + r.kR)}</td>${d.ledger.some(z => z.qosh > 0) ? `<td class="r num" data-l="Qo'shimcha">${som(r.qosh)}</td>` : ""}<td class="r num" data-l="Berildi">${som(r.berildi)}</td><td class="r num bold" data-l="Berishi kerak" style="color:${r.chet ? "inherit" : r.qoldiq < 0 ? "var(--red)" : "var(--green)"}">${r.chet ? "—" : som(r.qoldiq)}</td></tr>`).join("")}
          </tbody></table></div></div>`;
      oyBog(el); tafBog(el);
      foydaChiz(el.querySelector("#foyda"), d.oy);
    });
  };

  // ============================================================ FOYDA VA ZARAR (Hisobotlar ichida)
  async function foydaChiz(w, oy) {
    if (!w) return;
    let f;
    try { f = await API.soro("foyda", { oy }); } catch (e) { w.innerHTML = `<div class="card empty">${esc(e.message)}</div>`; return; }
    if (!document.body.contains(w)) return;
    const O = f.oddiy, R = f.reestr, joriy = App.men && oy === App.men.joriy;
    const qator = (nom, k, a, izoh, cls) => `<tr class="${cls || ""}"><td class="first">${nom}${izoh ? `<br><span class="small faint">${izoh}</span>` : ""}</td><td class="r num" data-l="Kutilma">${som(k)}</td><td class="r num" data-l="Amalda">${som(a)}</td><td class="r num" data-l="Farq" style="color:${k - a > 0 ? "var(--red)" : "inherit"}">${som(k - a)}</td></tr>`;
    const tushK = O.kutilma + R.kutilma, tushA = O.tushgan + R.tushgan, ulK = O.ulushK + R.ulushK, ulA = O.ulushA + R.ulushA;
    const turlar = {}; f.xarajatlar.filter(x => !x.bekor).forEach(x => { turlar[x.turi] = (turlar[x.turi] || 0) + x.summa; });
    const K = f.kassa, mx = Math.max(1, ...f.dinamika.map(x => Math.max(x.foydaK, x.foydaA, 0)));
    w.innerHTML = `<div class="grid g-main">
      <div class="card"><div class="card-h"><h3>Foyda va zarar · ${oyNomi(f.oy)} ${f.yopiq ? `<span class="pill gray">${ic("lock")} yopilgan</span>` : ""}</h3>
        <p><b>Kutilma</b> — shu oy uchun hisoblangan (narx, davomat). <b>Amalda</b> — shu oy uchun hozirgacha tushgan pul: oy tugagach kelgan to'lovlar va keyin tushadigan reestr puli ham shu oyga qo'shilib boradi.</p></div>
        <div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th></th><th class="r">Kutilma</th><th class="r">Amalda</th><th class="r">Farq (kutilmoqda)</th></tr></thead><tbody>
          ${qator("Tushum — oddiy o'quvchilar", O.kutilma, O.tushgan, [O.zarar ? `ketganlar zarari ayirilgan: ${som(O.zarar)}` : "", O.kut ? `ketganlar qarzi, tasdiq kutmoqda: ${som(O.kut)}` : ""].filter(Boolean).join("<br>"))}
          ${qator("Tushum — reestr (davlat)", R.kutilma, R.tushgan, joriy ? `oy davomida o'sadi · prognoz: ${som(f.reestrProg)}` : "davlat puli odatda keyingi oy tushadi")}
          ${qator("<b>Jami tushum</b>", tushK, tushA, "", "bold")}
          ${qator("O'qituvchilar ulushi", ulK, ulA, "ulush faqat tushgan puldan beriladi")}
          ${qator("Boshqa xarajatlar", f.xarajat, f.xarajat, Object.keys(turlar).map(t => `${esc(t)}: ${som(turlar[t])}`).join(" · "))}
          <tr class="bold"><td class="first"><b>Foyda</b></td><td class="r num" data-l="Kutilma" style="color:${f.foydaK < 0 ? "var(--red)" : "var(--green)"}">${som(f.foydaK)}</td><td class="r num" data-l="Amalda" style="color:${f.foydaA < 0 ? "var(--red)" : "var(--green)"}">${som(f.foydaA)}</td><td class="r num" data-l="Farq">${som(f.foydaK - f.foydaA)}</td></tr>
        </tbody></table>
        <div class="small muted" style="margin:16px 0 8px">Oylar bo'yicha foyda: kutilma (kulrang) / amalda (yashil)</div>
        ${f.dinamika.map(x => `<div style="display:flex;align-items:center;gap:10px;margin:6px 0"><span style="width:90px" class="small">${oyNomi(x.oy)}</span><div class="bar" style="flex:1"><i style="width:${Math.max(x.foydaK, 0) / mx * 100}%;background:var(--line)"></i><i style="width:${Math.max(x.foydaA, 0) / mx * 100}%;background:var(--green-2)"></i></div><span class="small num" style="width:110px;text-align:right">${som(x.foydaA)}</span></div>`).join("")}
        </div></div>
      <div class="stack">
        <div class="card"><div class="card-h" style="display:flex;gap:10px;align-items:center"><div style="flex:1"><h3>Xarajatlar · ${oyNomi(f.oy)}</h3><p>Ijara, kommunal va boshqalar</p></div>
          <button class="btn sm" id="xUst">${ic("teacher")} Ustozga</button>${f.yopiq ? "" : `<button class="btn ok sm" id="xQosh">${ic("plus")} Qo'shish</button>`}</div>
          ${f.xarajatlar.map(x => `<div class="list-item ${x.bekor ? "soya" : ""}"><span class="ic ${x.bekor ? "" : "red"}">${ic("wallet")}</span><div class="tx"><b>${x.oqt ? `${esc(x.oqt)}ga qo'shimcha` : esc(x.turi)} · ${som(x.summa)}</b><span>${sana(x.sana)}${x.izoh ? " · " + esc(x.izoh) : ""}${x.kim ? " · " + esc(x.kim) : ""}${x.bekor ? " · bekor: " + esc(x.sabab) : ""}</span></div>
            ${x.bekor ? "" : x.oqt ? `<button class="btn sm danger" data-xq="${x.id}" title="Bekor qilish">✕</button>` : f.yopiq ? "" : `<button class="btn sm danger" data-xb="${x.id}" title="Bekor qilish">✕</button>`}</div>`).join("") || `<div class="list-item"><div class="tx"><span>Hali xarajat yozilmagan</span></div></div>`}</div>
        <div class="card kpi"><div class="v num">${ming(K.kirim - K.oyliklar - K.xarajat)}<small>so'm</small></div><div class="l">Kassa: ${oyNomi(f.oy)} ichida sof pul oqimi</div>
          <div class="d">Kirdi (to'lovlar): <b>${som(K.kirim)}</b><br>O'qituvchilarga berildi: <b>${som(K.oyliklar)}</b><br>Xarajatlar: <b>${som(K.xarajat)}</b></div></div>
      </div></div>`;
    w.querySelector("#xUst").onclick = () => App.qoshimchaModal(App.men.oqituvchilar.map(ism => ({ ism })), App.men.oylar.slice(), { oy: f.oy }, () => App.route());
    w.querySelectorAll("[data-xq]").forEach(b => b.onclick = () => { const x = f.xarajatlar.find(z => z.id === Number(b.dataset.xq)); qoshBekor({ id: x.id, ism: x.oqt, summa: x.summa, oy: f.oy }, () => App.route()); });
    const xq = w.querySelector("#xQosh");
    if (xq) xq.onclick = () => modal({ sarl: `Xarajat · ${oyNomi(f.oy)}`, html: `<div class="form">
        <div class="fld"><label>Turi</label><select class="inp" id="xt">${f.turlar.map(t => `<option>${t}</option>`).join("")}</select></div>
        <div class="fld"><label>Summa (so'm)</label><input class="inp num" id="xs" inputmode="numeric" placeholder="3000000"></div>
        <div class="fld full"><label>Izoh</label><input class="inp" id="xi" placeholder="Masalan: noyabr ijarasi"></div></div>`,
      tugmalar: [{ matn: "Bekor" }, { matn: "Yozish", cls: "ok", f: async m => {
        await API.soro("xarajatQosh", amalKalit(m, { oy: f.oy, turi: qiy(m, "#xt"), summa: pul(qiy(m, "#xs")), izoh: qiy(m, "#xi") }));
        API.keshTozala(); toast("Xarajat yozildi", "ok"); foydaChiz(w, oy); } }] });
    w.querySelectorAll("[data-xb]").forEach(b => b.onclick = () => modal({ sarl: "Xarajatni bekor qilish", html: `<p style="margin-top:0">Xarajat o'chirilmaydi — «bekor» deb belgilanadi.</p><div class="fld"><label>Sababi</label><input class="inp" id="xbs"></div>`,
      tugmalar: [{ matn: "Yopish" }, { matn: "Bekor qilish", cls: "pri", f: async m => { await API.soro("xarajatBekor", { id: Number(b.dataset.xb), sabab: qiy(m, "#xbs") }); API.keshTozala(); toast("Bekor qilindi", "ok"); foydaChiz(w, oy); } }] }));
  }

  // ============================================================ O'QITUVCHILAR
  S.oqituvchilar = async el => {
    await App.yukla(el, "oqituvchilar", {}, d => {
      el.innerHTML = `<div class="head-row"><div><h1 class="page">O'qituvchilar</h1><p class="sub" style="margin:0">Guruhlarga biriktirilgan o'qituvchilar; ulush %, oylik va hisob-kitob. ${chetIzoh()}</p></div></div>
        <div class="grid g3" style="margin-bottom:16px">${d.oqt.map(o => `<div class="card"><div class="card-h" style="display:flex;gap:12px;align-items:center"><span class="av">${esc(UI.bosh(o.ism))}</span><div style="flex:1;min-width:0"><h3>${esc(o.ism)}</h3><p>${esc(o.fan || "—")} · ulush ${o.ulush}%</p></div></div>
          <div class="card-b"><div class="small muted">${o.guruhlar.length ? esc(o.guruhlar.join(", ")) : "Guruhi yo'q"}</div>
          <div style="margin:12px 0"><div class="small muted">${o.qoldiq < 0 ? "Ortiqcha berilgan" : "Markaz berishi kerak"}</div><div class="bold num" style="font-size:22px;color:${o.qoldiq < 0 ? "var(--red)" : "var(--green)"}">${som(Math.abs(o.qoldiq))}</div></div>
          <div class="small muted">${o.tel ? `${ic("phone")} ${esc(o.tel)} · ` : ""}Telegram: ${o.tg ? "✅" : "yo'q"} · Login: ${o.login ? esc(o.login) : '<a href="#/xodimlar">berilmagan</a>'}</div></div>
          <div style="display:flex;gap:8px;padding:0 20px 18px;flex-wrap:wrap"><button class="btn ok sm" data-oy="${esc(o.ism)}">${ic("wallet")} Oylik berish</button><button class="btn sm" data-qosh="${esc(o.ism)}" title="Ulushdan tashqari">${ic("plus")} Qo'shimcha haq</button><button class="btn sm" data-tah="${esc(o.ism)}">${ic("edit")}</button><button class="btn sm" data-led="${esc(o.ism)}">Hisob tarixi</button><button class="btn sm" data-uls="${esc(o.ism)}" title="Bu oy ulushi qaysi o'quvchilardan">${ic("log")} Kimlardan</button><button class="btn sm" data-sif="${esc(o.ism)}" title="O'qituvchi ko'rinishida">${ic("eye")}</button></div></div>`).join("")}</div>
        ${(d.qoshimcha || []).length ? `<div class="card" style="margin-bottom:16px"><div class="card-h"><h3>Qo'shimcha haqlar</h3><p>Ulushdan tashqari yozilgan, «Markaz berishi kerak» ga qo'shilgan</p></div>
          ${d.qoshimcha.map(x => `<div class="list-item"><span class="ic amber">${ic("plus")}</span><div class="tx"><b>${esc(x.ism)} · ${som(x.summa)}</b><span>${oyNomi(x.oy)} uchun${App.chetmi(x.oy) ? " (qoldiqqa kirmaydi)" : ""} · ${esc(x.izoh)} · ${sana(x.sana)}</span></div><button class="btn sm danger" data-qb="${x.id}" title="Bekor qilish">✕</button></div>`).join("")}</div>` : ""}
        <div class="card"><div class="card-h"><h3>Berilgan oyliklar</h3></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>Sana</th><th>O'qituvchi</th><th>Qaysi oy uchun</th><th class="r">Summa</th><th>Izoh</th><th>Xabar</th></tr></thead><tbody>
        ${d.oyliklar.map(x => `<tr><td class="first">${sana(x.sana)}<span class="show-m"> · ${esc(x.ism)}</span></td><td data-l="O'qituvchi" class="hide-m">${esc(x.ism)}</td><td data-l="Oy">${oyNomi(x.oy)}</td><td class="r num bold" data-l="Summa">${som(x.summa)}</td><td data-l="Izoh">${esc(x.izoh)}</td><td data-l="Xabar" class="small">${esc(x.xabar)}</td></tr>`).join("") || `<tr><td colspan="6" class="empty">Hali oylik berilmagan</td></tr>`}
        </tbody></table></div></div>`;
      const top = n => d.oqt.find(o => o.ism === n);
      el.querySelectorAll("[data-qosh]").forEach(b => b.onclick = () => App.qoshimchaModal(d.oqt, d.oylar.slice(), { ism: b.dataset.qosh }));
      el.querySelectorAll("[data-qb]").forEach(b => b.onclick = () => qoshBekor(d.qoshimcha.find(x => x.id === Number(b.dataset.qb))));
      el.querySelectorAll("[data-oy]").forEach(b => b.onclick = () => { const o = top(b.dataset.oy);
        modal({ sarl: `Oylik berish: ${o.ism}`, html: `<div class="note blue" style="margin-bottom:14px"><div><b>${o.qoldiq < 0 ? "Ortiqcha berilgan" : "Markaz berishi kerak"}: ${som(Math.abs(o.qoldiq))}</b><p>Yozilgach o'qituvchiga Telegram orqali xabar boradi</p></div></div>
          <div class="form"><div class="fld"><label>Summa (so'm)</label><input class="inp" id="os" inputmode="numeric" value="${o.qoldiq > 0 ? o.qoldiq : ""}"></div>
          <div class="fld"><label>Qaysi oy uchun</label>${oySel(d.oylar.filter(x => !App.chetmi(x)), App.oy, "oo")}</div><div class="fld full"><label>Izoh</label><input class="inp" id="oi"></div></div>`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Berildi", cls: "ok", f: async m => {
            const s = pul(qiy(m, "#os"));
            if (!(s > 0)) throw new Error("Summani yozing");
            if (!(await tasdiq(`${esc(o.ism)} ga <b>${som(s)}</b> oylik berildi — yozilsinmi?`))) return false;
            const r = await API.soro("oylikBer", amalKalit(m, { ism: o.ism, summa: s, oy: qiy(m, "#oo"), izoh: qiy(m, "#oi") }));
            API.keshTozala(); toast("Yozildi. " + (r.xabar || ""), "ok"); App.route(); } }] }); });
      el.querySelectorAll("[data-tah]").forEach(b => b.onclick = () => { const o = top(b.dataset.tah);
        modal({ sarl: o.ism, html: `<div class="form"><div class="fld"><label>Ulush %</label><input class="inp" id="ou" inputmode="numeric" value="${o.ulush}"></div><div class="fld"><label>Telefon</label><input class="inp" id="ot" value="${esc(o.tel)}"></div>
          <div class="fld full"><label>Telegram ID (bo'sh qoldirsangiz o'zgarmaydi)</label><input class="inp" id="og" placeholder="${o.tg ? "kiritilgan" : "@userinfobot dan"}"></div></div>`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async m => { await API.soro("oqituvchiSaqla", { ism: o.ism, ulush: qiy(m, "#ou"), tel: qiy(m, "#ot"), tg: qiy(m, "#og") }); API.keshTozala(); toast("Saqlandi", "ok"); App.route(); } }] }); });
      el.querySelectorAll("[data-led]").forEach(b => b.onclick = () => { const o = top(b.dataset.led);
        const mm = modal({ sarl: `Hisob tarixi: ${o.ism}`, html: ledgerJadval(o.ledger, o.ism) + `<p class="small muted" style="margin:10px 0 0">Oyni bosing — ulush qaysi o'quvchilardan kelgani chiqadi.</p>` });
        tafBog(mm.el); });
      el.querySelectorAll("[data-sif]").forEach(b => b.onclick = async () => { API.setSifatida(b.dataset.sif); App.men = await API.soro("men"); App.boshla(); });
      el.querySelectorAll("[data-uls]").forEach(b => b.onclick = () => App.ulushTafsil(b.dataset.uls, App.oy));
    });
  };
  function ledgerJadval(l, ism) {
    const Q = l.some(x => x.qosh > 0);   // qo'shimcha haq bo'lsagina ustun chiqadi
    return `<div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>Oy</th><th class="r">Oldingi</th><th class="r">Ulush</th>${Q ? `<th class="r">Qo'shimcha</th>` : ""}<th class="r">Berildi</th><th class="r">Qoldiq</th></tr></thead><tbody>
      ${l.slice().reverse().map(x => `<tr class="click" data-taf="${x.oy}" data-ism="${esc(ism || "")}" title="Qaysi o'quvchilardan — bosing"><td class="first">${oyNomi(x.oy)} <span class="small" style="color:var(--blue)">${ic("chev")}</span></td><td class="r num" data-l="Oldingi">${x.chet ? "—" : som(x.oldingi)}</td><td class="r num" data-l="Ulush">${som(x.ulush)}${x.uR ? `<br><span class="small faint">reestr: ${som(x.uR)}</span>` : ""}</td>${Q ? `<td class="r num" data-l="Qo'shimcha">${som(x.qosh)}</td>` : ""}<td class="r num" data-l="Berildi">${som(x.berildi)}</td><td class="r num bold" data-l="Qoldiq" style="color:${x.chet ? "inherit" : x.qoldiq < 0 ? "var(--red)" : "var(--green)"}">${x.chet ? `<span class="small faint">hisobga kirmaydi</span>` : som(x.qoldiq)}</td></tr>`).join("") || `<tr><td colspan="6" class="empty">—</td></tr>`}
      </tbody></table></div>`;
  }

  const tafBog = w => w.querySelectorAll("[data-taf]").forEach(t => t.onclick = () => App.ulushTafsil(t.dataset.ism, t.dataset.taf));

  // ============================================================ MENING OYLIGIM (o'qituvchi)
  S.oyligim = async el => {
    await App.yukla(el, "oyligim", {}, d => {
      const ox = d.ledger.find(x => x.oy === App.oy) || d.ledger[d.ledger.length - 1] || { qoldiq: 0, ulush: 0 }, qx = ox.chet ? d.ledger[d.ledger.length - 1] : ox;   // chet oyda — hozirgi qoldiq
      el.innerHTML = `<h1 class="page">Mening oyligim</h1><p class="sub">Ulush: ${d.ulush}% (oddiy) · ${d.rUlush}% (reestr). Ulush faqat tushgan puldan hisoblanadi. ${chetIzoh()}</p>
        <div class="grid g3 keep2" style="margin-bottom:16px"><div class="card kpi ${qx.qoldiq < 0 ? "red" : "green"}"><div class="v num">${ming(Math.abs(qx.qoldiq))}<small>so'm</small></div><div class="l">${qx.qoldiq < 0 ? "Ortiqcha berilgan (keyingi oydan ushlanadi)" : "Markaz berishi kerak"}</div></div>
          <div class="card kpi"><div class="v num">${ming(ox.ulush)}<small>so'm</small></div><div class="l">${oyNomi(ox.oy)} ulushingiz</div><div class="d">shundan eski qarzdan: <b>${som((ox.kO || 0) + (ox.kR || 0))}</b>${ox.qosh ? `<br>ulushdan tashqari qo'shimcha: <b>${som(ox.qosh)}</b>` : ""}</div></div>
          <div class="card kpi"><div class="v num">${ming((ox.berildi || 0))}<small>so'm</small></div><div class="l">${oyNomi(ox.oy)} uchun berildi</div></div></div>
        <div style="margin-bottom:16px"><button class="btn pri" id="ulT">${ic("log")} ${oyNomi(ox.oy)} ulushim qaysi o'quvchilardan?</button></div>
        <div class="grid g2"><div class="card"><div class="card-h"><h3>Oylar bo'yicha</h3><p>Oyni bosing — qaysi o'quvchining qaysi to'lovidan qancha ulush tushgani chiqadi</p></div><div class="card-b">${ledgerJadval(d.ledger)}</div></div>
        ${(d.qoshimcha || []).length ? `<div class="card"><div class="card-h"><h3>Qo'shimcha haqlar</h3><p>Ulushdan tashqari</p></div>${d.qoshimcha.map(x => `<div class="list-item"><span class="ic amber">${ic("plus")}</span><div class="tx"><b>${som(x.summa)}</b><span>${oyNomi(x.oy)} uchun · ${esc(x.izoh)}</span></div></div>`).join("")}</div>` : ""}
        <div class="card"><div class="card-h"><h3>Berilgan oyliklar</h3></div>${d.oyliklar.map(x => `<div class="list-item"><span class="ic green">${ic("wallet")}</span><div class="tx"><b>${som(x.summa)}</b><span>${sana(x.sana)} · ${oyNomi(x.oy)} uchun${x.izoh ? " · " + esc(x.izoh) : ""}</span></div></div>`).join("") || `<div class="empty">Hali yo'q</div>`}</div></div>`;
      tafBog(el); el.querySelector("#ulT").onclick = () => App.ulushTafsil("", ox.oy);
    });
  };

  // ============================================================ XODIMLAR (login va rollar)
  S.xodimlar = async el => {
    await App.yukla(el, "foydalanuvchilar", {}, d => {
      el.innerHTML = `<div class="head-row"><div><h1 class="page">Xodimlar</h1><p class="sub" style="margin:0">Saytga kirish: login, parol va PIN. O'qituvchi faqat o'z guruhlarini ko'radi.</p></div><div class="sp"></div><button class="btn pri" id="fy">${ic("plus")} Xodim qo'shish</button></div>
        <div class="card"><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>Login</th><th>Ism</th><th>Rol</th><th>O'qituvchi</th><th>Holat</th><th>PIN</th><th>Oxirgi kirish</th><th></th></tr></thead><tbody>
        ${d.foy.map(u => `<tr class="${u.faol ? "" : "ketgan"}"><td class="first"><b>${esc(u.login)}</b></td><td data-l="Ism">${esc(u.ism)}</td><td data-l="Rol">${u.rol === "admin" ? '<span class="pill blue">Admin</span>' : u.rol === "kassir" ? '<span class="pill amber">Kassir</span>' : '<span class="pill gray">O\'qituvchi</span>'}</td><td data-l="O'qituvchi">${esc(u.oqituvchi || "—")}${u.bogliq ? ` <span class="pill blue" title="Bu login ${esc(u.bogliq)} guruhlarini o'qituvchi huquqi bilan ko'radi; oylik va ulush — asl xodimniki">${esc(u.bogliq)} guruhlari</span>` : ""}</td>
          <td data-l="Holat">${u.faol ? '<span class="pill green">Faol</span>' : '<span class="pill gray">O\'chirilgan</span>'}${u.parol ? "" : ' <span class="pill red">parol yo\'q</span>'}</td><td data-l="PIN">${u.pin ? "✅" : "—"}</td><td data-l="Oxirgi kirish" class="small">${u.oxirgi ? new Date(u.oxirgi).toLocaleString("uz-UZ") : "—"}</td>
          <td><button class="btn sm" data-u="${esc(u.login)}">${ic("edit")}</button></td></tr>`).join("")}
        </tbody></table></div></div>
        <p class="small muted">Xodim o'chirilmaydi — «Faol» belgisi olinadi. Parol esdan chiqsa — shu yerda yangi parol bering. Telegram Mini App'ga ulanganlar «TG» belgisi bilan.</p><div class="card" id="otpA" hidden></div>`;
      if (window.Otpechatka) Otpechatka.adminKarta(el.querySelector("#otpA"));
      const ochModal = u => {
        const yangi = !u;
        u = u || { login: "", ism: "", rol: "oqituvchi", oqituvchi: "", faol: true };
        const m = modal({ sarl: yangi ? "Yangi xodim" : u.login, html: `<div class="form">
          <div class="fld"><label>Login</label><input class="inp" id="ul" value="${esc(u.login)}" ${yangi ? "" : "disabled"} autocapitalize="none" placeholder="masalan: bobur"></div>
          <div class="fld"><label>Ism</label><input class="inp" id="ui" value="${esc(u.ism)}"></div>
          <div class="fld"><label>Rol</label><select class="inp" id="ur"><option value="oqituvchi" ${u.rol === "oqituvchi" ? "selected" : ""}>O'qituvchi</option><option value="kassir" ${u.rol === "kassir" ? "selected" : ""}>Kassir (faqat to'lov qabul qiladi)</option><option value="admin" ${u.rol === "admin" ? "selected" : ""}>Admin</option></select></div>
          <div class="fld"><label>Telefon (botga kirish uchun)</label><input class="inp" id="utel" inputmode="tel" placeholder="${yangi ? "901234567" : "o'zgarmasa bo'sh qoldiring"}"></div>
          <div class="fld" id="uoW"><label>O'qituvchi (guruhlardagi ism)</label><span class="small faint">Admin o'zi ham dars bersa — adminning ismini tanlang: bu login admin guruhlarini faqat o'qituvchi sifatida ko'radi (oylik, ulush — adminniki)</span><select class="inp" id="uo"><option value="">— tanlang —</option>${d.oqituvchilar.map(o => `<option ${o === u.oqituvchi ? "selected" : ""}>${esc(o)}</option>`).join("")}</select></div>
          <div class="fld"><label>${yangi ? "Parol" : "Yangi parol (o'zgartirish uchun)"}</label><input class="inp" id="up" type="text" autocomplete="new-password" placeholder="kamida 6 belgi"></div>
          <div class="fld" style="justify-content:flex-end;gap:10px"><label class="check"><input type="checkbox" id="uf" ${u.faol ? "checked" : ""}> Faol</label>${yangi ? "" : `<label class="check"><input type="checkbox" id="upin"> PIN ni tozalash</label>`}</div></div>`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async el => {
            const fj = await API.soro("foySaqla", { yangi, login: qiy(el, "#ul"), ism: qiy(el, "#ui"), rol: qiy(el, "#ur"), oqituvchi: qiy(el, "#ur") === "oqituvchi" ? qiy(el, "#uo") : "", tel: qiy(el, "#utel"), parol: qiy(el, "#up"), faol: qiy(el, "#uf"), pinTozala: qiy(el, "#upin") || false });
            API.keshTozala(); toast((fj && fj.xabar) || "Saqlandi", "ok"); App.route(); } }] });
        const r = m.el.querySelector("#ur"), w = m.el.querySelector("#uoW");
        const k = () => { w.style.display = r.value === "oqituvchi" ? "" : "none"; };
        r.onchange = k; k();
      };
      el.querySelector("#fy").onclick = () => ochModal();
      el.querySelectorAll("[data-u]").forEach(b => b.onclick = () => ochModal(d.foy.find(u => u.login === b.dataset.u)));
    });
  };

  // ============================================================ SOZLAMALAR
  S.sozlamalar = async el => {
    await App.yukla(el, "sozlamalar", {}, d => {
      const s = d.soz;
      const f = (k, l, iz, tur) => `<div class="fld"><label>${l}</label><input class="inp" data-k="${k}" value="${esc(s[k])}" ${tur ? `inputmode="${tur}"` : ""}><span class="small faint">${iz}</span></div>`;
      el.innerHTML = `<h1 class="page">Sozlamalar</h1><p class="sub">Supabase bazasidagi sozlamalar · <a href="#/amallar">Amallar jurnali</a> (kim nimani o'zgartirgani — hisobot uchun)</p>
        <div class="grid g2"><div class="card"><div class="card-h"><h3>Xavfsizlik va darslar</h3></div><div class="card-b"><div class="form">
          ${f("SAYT_PIN_DAQIQA", "PIN so'rash muddati (daqiqa)", "Har shuncha daqiqada PIN so'raladi (5–1440)", "numeric")}
          ${f("DARS_OCHILISH_SOATI", "Dars ochilish vaqti", "Dars kuni shu soatdan belgilash mumkin (07:00)")}</div></div></div>
        <div class="card"><div class="card-h"><h3>Reestr</h3></div><div class="card-b"><div class="form">
          ${f("REESTR_NARX", "Eski tarif — to'liq oylik (so'm)", "Hozirgi (oldin qo'shilgan) reestr o'quvchilar uchun; shu oydan boshlab", "numeric")}${f("REESTR_NARX_YANGI", "Yangi qo'shilganlar tarifi (so'm)", "Reestr belgilangan yangi o'quvchiga avtomatik qo'yiladi; har birini Reestr → Davomat jadvalida o'zgartirsa bo'ladi", "numeric")}${f("REESTR_ULUSH", "O'qituvchi ulushi, %", "Davlatdan tushgan puldan", "numeric")}</div></div></div>
        <div class="card"><div class="card-h"><h3>Markaz</h3></div><div class="card-b"><div class="form">
          ${f("MARKAZ_NOMI", "Markaz nomi", "")}${f("MARKAZ_TELEFON", "Telefon", "Hisobotlar va botda ko'rsatiladi")}</div></div></div>
        <div class="card"><div class="card-h"><h3>Telegram bot</h3></div><div class="card-b"><div class="form">
          <div class="fld"><label>Ota-onani ulash</label><select class="inp" data-k="OTA_ONA_AVTO_TASDIQ">
            <option value="true" ${String(s.OTA_ONA_AVTO_TASDIQ) !== "false" ? "selected" : ""}>Raqami mos kelsa — darhol ulanadi</option>
            <option value="false" ${String(s.OTA_ONA_AVTO_TASDIQ) === "false" ? "selected" : ""}>Har birini admin tasdiqlaydi</option></select>
            <span class="small faint">Telegram tasdiqlagan raqam o'quvchining ota-ona raqamiga mos kelsa</span></div>
          ${f("QARZ_ESLATMA_KUNLARI", "Qarz eslatma kunlari", "Masalan: 10, 20, 30")}${f("KUNLIK_SOAT", "Kechki xabarlar soati", "Toshkent vaqti, 0–23 (kelmadi, test, kun xulosasi)", "numeric")}</div></div></div>
        <div class="card"><div class="card-h"><h3>Bot orqali kursga yozilish</h3><p>Ota-ona botda kursni tanlaganda shu oylik narx ko'rinadi; qabulda o'quvchiga qo'yiladi (o'zgartirsa bo'ladi). Reestrdagilar — tekin</p></div><div class="card-b"><div class="form">
          ${d.fanlar.map(x => f("KURS_NARX_" + x.id, esc(x.fan) + " — oylik narx (so'm)", "", "numeric")).join("")}</div></div></div></div>
        <div style="margin:16px 0"><button class="btn pri" id="sSaqla">Saqlash</button></div>
        <div class="grid g2"><div class="card"><div class="card-h"><h3>Fanlar</h3></div>${d.fanlar.map(x => `<div class="list-item"><span class="ic green">${ic("check")}</span><div class="tx"><b>${esc(x.fan)}</b><span>O'quvchi kodi: ${esc(x.harf)}-1001…</span></div></div>`).join("")}
          ${d.fanHolat.filter(x => !/^✅/.test(x.holat)).map(x => `<div class="list-item"><span class="ic red">${ic("alert")}</span><div class="tx"><b>${esc(x.holat)}</b><span>${esc(x.link.slice(0, 60))}</span></div></div>`).join("")}
          <div class="list-item"><div class="tx"><span>API versiyasi: ${esc(d.versiya)}</span></div><button class="btn sm" id="sYan">${ic("refresh")} Hammasini qayta hisoblash</button></div></div>
        <div class="card"><div class="card-h"><h3>Zaxira nusxa</h3><p>Har yakshanba 22:00 da adminning Telegram'iga fayl bo'lib keladi</p></div><div id="zaxira"><div class="card-b"><span class="spin"></span></div></div></div></div>`;
      el.querySelector("#sSaqla").onclick = async () => {
        const o = {};
        el.querySelectorAll("[data-k]").forEach(i => { if (String(s[i.dataset.k]) !== i.value.trim()) o[i.dataset.k] = i.value.trim(); });
        if (!Object.keys(o).length) return toast("O'zgarish yo'q");
        try { await API.soro("sozSaqla", { soz: o }); API.keshTozala(); toast("Saqlandi", "ok"); if (o.SAYT_PIN_DAQIQA) App.men.pinDaqiqa = Number(o.SAYT_PIN_DAQIQA); App.route(); } catch (e) { toast(e.message, "err"); }
      };
      zaxiraKarta(el.querySelector("#zaxira"));
      el.querySelector("#sYan").onclick = async e => { const b = e.currentTarget; b.disabled = true; b.innerHTML = '<span class="spin"></span> Hisoblanmoqda…';
        try { const r = await API.qismlab("yangila", {}, (n, j) => { b.innerHTML = `<span class="spin"></span> Hisoblanmoqda: ${n} / ${j}`; }); API.keshTozala(); toast(r.orqada ? "Qolgan summalar bir-ikki daqiqada hisoblanib bo'ladi" : "Yangilandi", "ok"); App.route(); } catch (x) { toast(x.message, "err"); b.disabled = false; } };
    });
  };

  // Zaxira nusxa: oxirgi yuborishlar, «Hozir Telegram'ga yuborish», «Kompyuterga yuklab olish»
  async function zaxiraKarta(w, d) {
    if (!w) return;
    try { d = d || await API.soro("zaxira"); } catch (e) { w.innerHTML = `<div class="card-b"><div class="err-t">${esc(e.message)}</div></div>`; return; }
    const HOL = { yuborildi: ["green", "check", "Yuborildi"], xato: ["red", "alert", "Xato"], boshlandi: ["amber", "clock", "Tayyorlanmoqda…"], tayyorlanmoqda: ["amber", "clock", "Tayyorlanmoqda…"] };
    const kb = n => n ? (n < 1048576 ? Math.max(1, Math.round(n / 1024)) + " KB" : (n / 1048576).toFixed(1) + " MB") : "";
    w.innerHTML = `${d.adminlar ? "" : `<div class="card-b"><div class="note"><span>${ic("alert")}</span><div><b>Botga ulangan admin yo'q</b><p>Zaxira Telegram'ga yuborilishi uchun admin botda ro'yxatdan o'tgan bo'lishi kerak.</p></div></div></div>`}
      ${d.jurnal.length ? d.jurnal.slice(0, 6).map(z => { const h = HOL[z.holat] || HOL.xato; return `<div class="list-item"><span class="ic ${h[0]}">${ic(h[1])}</span><div class="tx"><b>${h[2]} · ${esc(UI.vaqtN(z.vaqt))}</b><span>${esc(z.kim)}${z.qator ? " · " + UI.ming(z.qator) + " qator" : ""}${z.hajm ? " · " + kb(z.hajm) : ""}${z.xato ? " · " + esc(z.xato) : ""}</span></div></div>`; }).join("")
        : `<div class="card-b small muted">Hali zaxira olinmagan</div>`}
      <div class="card-b" style="display:flex;gap:8px;flex-wrap:wrap"><button class="btn pri sm" id="zYubor" ${d.adminlar ? "" : "disabled"}>${ic("rocket")} Hozir Telegram'ga yuborish</button>
        <button class="btn sm" id="zYukla">${ic("download")} Kompyuterga yuklab olish</button></div>`;
    w.querySelector("#zYubor").onclick = async e => {
      const b = e.currentTarget; b.disabled = true; b.innerHTML = '<span class="spin"></span> Yuborilmoqda…';
      try {
        let r = await API.soro("zaxira", { amal: "yubor" });
        zaxiraKarta(w, r);
        for (let i = 0; i < 12 && r.jurnal[0] && /boshlandi|tayyorlanmoqda/.test(r.jurnal[0].holat); i++) {
          await new Promise(s => setTimeout(s, 2500));
          r = await API.soro("zaxira"); zaxiraKarta(w, r);
        }
        if (r.jurnal[0] && r.jurnal[0].holat === "yuborildi") toast("Zaxira Telegram'ga yuborildi", "ok");
        else if (r.jurnal[0] && r.jurnal[0].holat === "xato") toast("Zaxira yuborilmadi: " + (r.jurnal[0].xato || ""), "err");
      } catch (x) { toast(x.message, "err"); b.disabled = false; b.innerHTML = `${ic("rocket")} Hozir Telegram'ga yuborish`; }
    };
    w.querySelector("#zYukla").onclick = async e => {
      const b = e.currentTarget; b.disabled = true; const eski = b.innerHTML; b.innerHTML = '<span class="spin"></span> Tayyorlanmoqda…';
      try {
        const j = await API.soro("zaxirayukla");
        let blob = new Blob([JSON.stringify(j)], { type: "application/json" }), kengaytma = ".json";
        if (window.CompressionStream) { blob = await new Response(blob.stream().pipeThrough(new CompressionStream("gzip"))).blob(); kengaytma = ".json.gz"; }
        const a = document.createElement("a");
        a.href = URL.createObjectURL(blob);
        a.download = "doston-zaxira-" + new Date().toISOString().slice(0, 16).replace("T", "_").replace(":", "-") + kengaytma;
        document.body.appendChild(a); a.click(); a.remove();
        setTimeout(() => URL.revokeObjectURL(a.href), 5000);
      } catch (x) { toast(x.message, "err"); }
      b.disabled = false; b.innerHTML = eski;
    };
  }

  // ============================================================ SO'ROVLAR (Mini App orqali ulanish)
  // Kursga yozilish arizasi: qabul (guruh, reestr / oddiy, narx, xat → o'quvchi yaratiladi) yoki rad (xat)
  function kursHal(x, ha, d) {
    const fanG = (d.guruhlar || []).filter(g => g.fan === x.fanId);
    const shablon = ha ? `Assalomu alaykum! ${x.fish} ${x.fan} kursiga qabul qilindi. Darslar: ` : `Assalomu alaykum! Afsuski, hozircha ${x.fan} kursida joy yo'q. `;
    const m = modal({
      sarl: (ha ? "Qabul qilish — " : "Rad etish — ") + x.fish,
      html: `<div class="form">
        ${ha ? `<div class="fld full"><label>FISH (familiya, ism)</label><input class="inp" id="kf" value="${esc(x.fish)}" autocomplete="off"></div>
        <div class="fld full"><label>Guruh (${esc(x.fan)})</label><select class="inp" id="kg"><option value="">— tanlang —</option>${fanG.map(g => `<option value="${g.id}">${esc(g.nom)}${g.kunlar ? " · " + esc(g.kunlar) : ""}${g.vaqt ? " " + esc(g.vaqt) : ""}${g.oqt ? " · " + esc(g.oqt) : ""} · ${g.soni} o'quvchi</option>`).join("")}</select>
          ${fanG.length ? "" : `<span class="small" style="color:var(--red)">Bu fanda faol guruh yo'q — avval guruh oching</span>`}</div>
        <div class="fld"><label>Turi</label><select class="inp" id="kr"><option value="0" ${x.reestr ? "" : "selected"}>Oddiy (pullik)</option><option value="1" ${x.reestr ? "selected" : ""}>Reestr (davlat o'qitadi)</option></select>
          <span class="small faint">${x.reestr ? "Ota-ona «reestrda turadi» deb belgilagan — hujjatini tekshiring" : "Ota-ona reestr belgisini qo'ymagan"}</span></div>
        <div class="fld" id="knW"><label>Oylik narx (so'm)</label><input class="inp" id="kn" inputmode="numeric" value="${x.narx || ""}" placeholder="200000"></div>
        <div class="fld" id="kjW"><label>JSHSHIR (14 ta raqam)</label><input class="inp num" id="kj" inputmode="numeric" maxlength="20" placeholder="12345678901234"></div>
        <div class="fld"><label>Qo'shilgan sana</label><input class="inp" type="date" id="kq" value="${UI.bugunK()}"></div>` : ""}
        <div class="fld full"><label>Ota-onaga xat (Telegram'ga boradi)</label><textarea class="inp" id="kx" rows="4" maxlength="3500">${esc(shablon)}</textarea>
          <span class="small faint">${ha ? "Guruh, kunlar va vaqt xatga avtomatik qo'shiladi" : "Bir martalik javob — ariza yopiladi"}</span></div>
      </div>`,
      tugmalar: [{ matn: "Bekor" }, { matn: ha ? "Qabul qilish va yuborish" : "Rad etish va yuborish", cls: ha ? "ok" : "danger", f: async el => {
        const p = { id: x.id, ha, xat: qiy(el, "#kx") };
        if (ha) Object.assign(p, { fish: qiy(el, "#kf"), guruh: qiy(el, "#kg"), reestr: qiy(el, "#kr") === "1",
          narx: qiy(el, "#kr") === "1" ? "" : pul(qiy(el, "#kn")), jshshir: qiy(el, "#kj"), qosh: qiy(el, "#kq") });
        let r;
        for (let i = 0; i < 3 && !r; i++) {   // bir xil ismli o'quvchi / bitta bolani birlashtirish — so'raydi
          try { r = await API.soro("kursHal", p); }
          catch (e) {
            if (e.kod === "TAKROR" && !p.majbur) { if (!(await tasdiq(esc(e.message), "Ha, qo'shilsin"))) return false; p.majbur = true; continue; }
            if (e.kod === "BIRLASHTIR" && !p.birlashtir) { if (!(await tasdiq(esc(e.message), "Ha, bitta bola — birlashtirish"))) return false; p.birlashtir = true; continue; }
            throw e;
          }
        }
        API.keshTozala();
        toast(ha ? `Qabul qilindi: ${r.kod || ""} — xat yuborildi` : "Rad etildi — xat yuborildi", "ok");
        App.route();
      } }]
    });
    if (!ha) return;
    const el = m.el, kr = el.querySelector("#kr");
    const kor = () => { const re = kr.value === "1"; el.querySelector("#knW").style.display = re ? "none" : ""; el.querySelector("#kjW").style.display = re ? "" : "none"; };
    kr.onchange = kor; kor();
  }

  S.sorovlar = async el => {
    await App.yukla(el, "sorovlar", {}, d => {
      const v = x => new Date(x).toLocaleString("uz-UZ");
      const qator = (t, x, sarl, iz) => `<div class="list-item"><div class="tx"><b>${sarl}</b><span>${iz} · ${v(x.vaqt)}</span></div>
        <button class="btn sm ok" data-t="${t}" data-id="${x.id}" data-ha="1">${ic("check")} Tasdiqlash</button><button class="btn sm danger" data-t="${t}" data-id="${x.id}" data-ha="0">Rad etish</button></div>`;
      const kurs = d.kurs || [];
      const n = d.xodim.length + d.ota_ona.length + d.matn.length + kurs.length;
      el.innerHTML = `<h1 class="page">So'rovlar</h1><p class="sub">Telegram Mini App orqali ulanmoqchi bo'lganlar. Tasdiqlangandan keyin o'z bo'limi ochiladi va unga xabar boradi.</p>
        ${!n ? `<div class="card empty">${ic("check")} Kutilayotgan so'rov yo'q</div>` : ""}
        ${kurs.length ? `<div class="card" style="margin-bottom:14px"><div class="card-h"><h3>Kursga yozilish arizalari</h3><p>Bot orqali. Qabul qilinsa o'quvchi yaratiladi va ota-ona ulanadi; javob xatingiz ota-onaga boradi</p></div>
          ${kurs.map(x => `<div class="list-item"><div class="tx"><b>${esc(x.fish)}${x.yil ? ` <span class="faint">(${x.yil})</span>` : ""} — ${esc(x.fan)}</b>
            <span>${x.reestr ? `<span class="pill violet" style="font-size:11px;padding:0 7px">reestrda (ota-ona belgisi)</span> · ` : ""}${x.narx ? som(x.narx) + " · " : ""}Telegram: ${esc(x.tg_ism || "—")}, +${esc(x.telefon || "")} · ${v(x.vaqt)}${x.izoh ? `<br>Izoh: ${esc(x.izoh)}` : ""}</span></div>
            <button class="btn sm ok" data-k="${x.id}" data-ha="1">${ic("check")} Qabul qilish</button><button class="btn sm danger" data-k="${x.id}" data-ha="0">Rad etish</button></div>`).join("")}</div>` : ""}
        ${d.xodim.length ? `<div class="card" style="margin-bottom:14px"><div class="card-h"><h3>Xodimlar</h3></div>${d.xodim.map(x => qator("xodim", x, `${esc(x.xodim)} (${x.rol === "oqituvchi" ? "o'qituvchi" : esc(x.rol)})`, `Telegram: ${esc(x.tg_ism || "—")}, +${esc(x.telefon || "")}`)).join("")}</div>` : ""}
        ${d.ota_ona.length ? `<div class="card" style="margin-bottom:14px"><div class="card-h"><h3>Ota-onalar</h3><p>Telefon raqami bazadagi ota-ona raqamiga mos kelgan</p></div>${d.ota_ona.map(x => qator("ota_ona", x, `${esc(x.fish)} ning ota-onasi`, `${esc(x.guruh || "—")} · Telegram: ${esc(x.tg_ism || "—")}, +${esc(x.telefon || "")}`)).join("")}</div>` : ""}
        ${d.matn.length ? `<div class="card"><div class="card-h"><h3>Raqami topilmagan ota-onalar</h3><p>Farzandini o'zi yozgan — tasdiqlashda o'quvchini tanlang</p></div>${d.matn.map(x => qator("matn", x, `"${esc(x.matn)}"`, `Telegram: ${esc(x.tg_ism || "—")}, +${esc(x.telefon || "")}`)).join("")}</div>` : ""}`;
      el.querySelectorAll("[data-t]").forEach(b => b.onclick = async () => {
        const turi = b.dataset.t, id = Number(b.dataset.id), ha = b.dataset.ha === "1";
        let oquvchi = null;
        if (turi === "matn" && ha) {
          const o = await API.soro("oquvchilar", {}, { kesh: App.kalit ? App.kalit("oquvchilar") : "oquvchilar{}" });
          oquvchi = await new Promise(res => {
            const m = modal({ sarl: "Qaysi o'quvchi?", html: `<input class="inp" id="qs" placeholder="Ism…"><div id="qr" style="margin-top:10px;max-height:50vh;overflow-y:auto"></div>`, yopildi: () => res(null) });
            const inp = m.el.querySelector("#qs"), r = m.el.querySelector("#qr");
            const ch = () => { const s = inp.value.toLowerCase(); r.innerHTML = o.tal.filter(t => !t.ketgan && t.ism.toLowerCase().includes(s)).slice(0, 30)
              .map(t => `<a class="list-item" href="#" data-oid="${esc(t.id)}" style="padding:10px 6px"><div class="tx"><b>${esc(t.ism)}</b><span>${esc(t.fan)} · ${esc(t.guruh)} · ${esc(t.id)}</span></div></a>`).join(""); };
            inp.oninput = ch; ch();
            r.onclick = e => { const a = e.target.closest("[data-oid]"); if (!a) return; e.preventDefault(); res(a.dataset.oid); m.yop(); };
          });
          if (!oquvchi) return;
        }
        // tasdiq / rad — xohlasa xat yozadi (Telegram'ga boradi)
        modal({ sarl: ha ? "Tasdiqlash" : "Rad etish", html: `<p style="margin:0 0 10px">${ha ? "Tasdiqlaysizmi? Shundan keyin u ma'lumotlarni ko'ra boshlaydi." : "Rad etasizmi?"}</p>
            <div class="fld"><label>Xat <span class="faint">(ixtiyoriy — Telegram'ga boradi)</span></label><textarea class="inp" id="xt" rows="3" maxlength="3500"></textarea></div>`,
          tugmalar: [{ matn: "Bekor" }, { matn: ha ? "Tasdiqlash" : "Rad etish", cls: ha ? "ok" : "danger", f: async m => {
            await API.soro("sorovHal", { turi, id, ha, oquvchiKod: oquvchi, xat: qiy(m, "#xt") });
            toast(ha ? "Tasdiqlandi" : "Rad etildi", "ok"); API.keshTozala(); App.route();
          } }] });
      });
      el.querySelectorAll("[data-k]").forEach(b => b.onclick = () => kursHal(kurs.find(x => x.id === Number(b.dataset.k)), b.dataset.ha === "1", d));
    });
  };

  // ============================================================ XABARLAR (qo'ng'iroqcha)
  // Reestr xabarlari (ertalab — bugun darsi borlar, kechqurun — kelmaganlar) va boshqa bildirishnomalar
  const XAB_TUR = { reestr_ertalab: ["cal", "blue", "Reestr · ertalab"], reestr_kechki: ["alert", "red", "Reestr · kechqurun"], reestr_toldi: ["check", "green", "Reestr · oylik reja"],
    ota_ona_sorov: ["users", "amber", "So'rov"], xodim_sorov: ["users", "amber", "So'rov"], ota_ona_matn: ["users", "amber", "So'rov"],
    ota_ona_ulandi: ["check", "green", "Ota-ona"], xodim_ulandi: ["check", "green", "Xodim"],
    ota_ona_uzildi: ["alert", "amber", "Ota-ona"], kurs_ariza: ["grad", "blue", "Kurs arizasi"],
    eslatma_davomat: ["cal", "red", "Eslatma"], eslatma_admin_davomat: ["cal", "red", "Eslatma"], eslatma_eski: ["cal", "amber", "Eslatma"], eslatma_ishlar: ["alert", "amber", "Eslatma"] };
  S.xabarlar = async (el, arg, q) => {
    const A = App.men.admin, filtr = A ? q.f || "" : "";
    await App.yukla(el, "bildirishnomalar", { turi: filtr || undefined, oy: "-" }, d => {
      const vaqt = x => { const d = new Date(x), z = n => String(n).padStart(2, "0"); return `${z(d.getDate())}.${z(d.getMonth() + 1)} ${z(d.getHours())}:${z(d.getMinutes())}`; };
      const telA = t => t ? `<a class="t" href="tel:${esc(t.replace(/\s/g, ""))}">${esc(t)}</a>` : `<span class="t faint">tel. yo'q</span>`;
      const qator = (r, qosh) => `<div class="xab-q"><span class="v">${esc(r.vaqt || "—")}</span>
          <div>${r.kod ? `<a href="#/oquvchi/${encodeURIComponent(r.kod)}"><b>${esc(r.ism)}</b></a>` : `<b>${esc(r.ism)}</b>`}${r.reja ? ` <span class="pill ${r.keldi >= r.reja ? "green" : "gray"}" style="font-size:11px;padding:0 7px" title="Hisobga / oylik reja">${r.keldi} / ${r.reja}</span>` : ""}
            <div class="g">${r.guruh ? `${esc(r.guruh)} · ${r.togarak ? `${esc(r.togarak)} (${esc(r.fan || "")})` : esc(r.fan || "")}` :`${esc(r.togarak || "")} — <span style="color:var(--amber)">bizda biriktirilmagan</span>`}${qosh ? " · " + qosh : ""}</div></div>
          <div>${telA(r.tel)}${r.tel2 ? `<br>${telA(r.tel2)}` : ""}</div></div>`;
      const bolim = (sarl, ro, rang, qosh) => ro && ro.length ? `<h4 style="color:var(--${rang})">${sarl} — ${ro.length} ta</h4>${ro.map(r => qator(r, qosh && qosh(r))).join("")}` : "";
      const tana = x => {
        const m = x.malumot;
        if (!m || !m.tur) return x.matn ? `<div class="matn">${esc(x.matn)}</div>` : "";
        if (m.tur === "eslatma") return `<div class="matn">${esc(x.matn)}</div>`;
        if (m.tur === "ishlar") return `${x.matn ? `<div class="matn">${esc(x.matn)}</div>` : ""}<div class="xab-bo">${m.qatorlar.map(r => { const bor = (m.ochiq || []).includes(r.kalit), chet = (m.chet || []).includes(r.kalit);
          return `<div class="xab-ish ${bor ? "" : "hal"}"><a href="${esc(r.havola)}">${ic(bor ? "chev" : "check")}<span>${esc(r.sarlavha)}</span>${bor ? "" : `<b>${chet ? "e'tiborsiz" : "bajarildi"}</b>`}</a>${A && bor && App.etiborTur(r.kalit) ? App.etTugma(r.kalit) : ""}</div>`; }).join("")}</div>`;
        if (m.tur === "toldi") return `<div class="xab-bo">${bolim(m.oshgan ? "Oylik reja bajarildi, keyingi darslar ham pulga qo'shiladi" : "Oylik reja bajarildi — keyingi darslar pulga qo'shilmaydi", m.qatorlar, "green", r => (r.ortiq ? `ortiqcha: ${r.ortiq} dars` : "") + (r.imkon ? `${r.ortiq ? " · " : ""}oyda yana ${r.imkon} dars bor` : ""))}</div>`;
        if (m.tur === "ertalab") return m.qatorlar && m.qatorlar.length ? `<div class="xab-bo">${m.qatorlar.map(r => qator(r)).join("")}</div>` : `<div class="matn">${esc(x.matn)}</div>`;
        const kun = m.kun ? String(m.kun).slice(8, 10) + "." + String(m.kun).slice(5, 7) : "";
        return `<div class="xab-bo">${m.ogoh ? `<div class="note" style="margin-bottom:8px">${ic("alert")}<div><b>${esc(m.ogoh)}</b></div></div>` : ""}
          ${m.yangilandi ? `<div class="note" style="margin-bottom:8px;background:var(--green-bg);border-color:transparent">${ic("check")}<div><b style="color:var(--green)">Kelajak edu yangilangach qayta hisoblandi · ${vaqt(m.yangilandi)}</b></div></div>` : ""}
          <div class="small muted">Keldi: <b>${m.keldi} / ${m.jami}</b>${m.sinx ? ` · Kelajak edu: ${vaqt(m.sinx)}` : ""}</div>
          ${bolim(kun ? `${kun} kuni kelmadi` : "Kelmadi", m.kelmadi, "red")}
          ${bolim("Kelajak edu'da hali belgilanmagan", m.belgilanmagan, "amber")}
          ${bolim("Ketma-ket 2 va undan ko'p dars kelmagan", m.ketma, "red", r => `<b style="color:var(--red)">${r.soni} dars</b>: ${esc(r.sanalar || "")}`)}
          ${bolim("Oylik rejani to'ldira olmaydi", m.yetmaydi, "red", r => `<b style="color:var(--red)">${r.yetmaydi} dars yetmaydi</b> (kerak ${r.qoldi}, oyda ${r.imkon} dars qoldi)`)}</div>`;
      };
      const yangimi = x => !x.oqildi || (filtr && !x.tabOqildi);   // bo'lim ichida: shu bo'limda birinchi marta ko'rilayotgani ham «yangi»
      const F = [["", "Hammasi"], ["eslatma", "Eslatmalar"], ["reestr", "Reestr"], ["reestr_kechki", "Kelmaganlar"], ["reestr_toldi", "Reja to'ldi"], ["ota_ona", "Ota-onalar"]];
      el.innerHTML = `<div class="head-row"><div><h1 class="page">Xabarlar</h1><p class="sub" style="margin:0">${A ? "Eslatmalar: davomat kechiksa yoki ish kutib qolsa (telefonga keladigani shu yerga ham tushadi). Reestr: ertalab — bugun darsi borlar, kechqurun (Kelajak edu sinxronidan keyin) — kelmaganlar va oylik reja holati, reja to'lganda — darhol." : "Darsingizning davomati belgilanmay qolsa, eslatma shu yerga ham tushadi. Faqat o'z guruhlaringiz haqida."} Oxirgi 4 kunligi turadi, eskilari o'zi o'chadi.</p></div>
          ${A && d.etiborsiz ? `<button class="btn" data-etibor="">E'tiborsiz: ${d.etiborsiz}</button>` : ""}${A ? `<a class="btn" href="#/sorovlar">${ic("users")} So'rovlar${App.men.sorovSoni ? ` <span class="pill red" style="padding:0 7px">${App.men.sorovSoni}</span>` : ""}</a>` : ""}</div>
        ${!A ? "" : `<div class="seg tablar">${F.map(([k, l]) => `<a class="${k === filtr ? "on" : ""} ${App.tabQizil(k) ? "qiz" : ""}" data-tab="${k}" href="#/xabarlar${k ? "?f=" + k : ""}">${l}</a>`).join("")}</div>`}
        <div class="card">${d.royxat.filter(x => !filtr || String(x.turi || "").startsWith(filtr)).map(x => { const t = XAB_TUR[x.turi] || ["bell", "gray", "Xabar"];
            return `<div class="xab ${yangimi(x) ? "yangi" : ""}"><div class="xab-h"><span class="ic ${t[1]}">${ic(t[0])}</span>
              <div class="tx"><b>${esc(x.sarlavha)}</b><span>${t[2]} · ${vaqt(x.vaqt)}${x.hal ? ` · <b style="display:inline;color:var(--green)">${((x.malumot || {}).chet || []).length ? "yopildi" : "bajarildi"}</b>` : yangimi(x) ? ' · <b style="display:inline;color:var(--red)">yangi</b>' : ""}</span></div>
              ${x.havola && !x.hal ? `<a class="btn sm" href="${esc(x.havola)}">Ochish</a>` : ""}</div>${tana(x)}</div>`; }).join("") || `<div class="empty">${ic("bell")} Xabar yo'q</div>`}</div>`;
      // faqat ekranga chiqqanlari o'qilgan bo'ladi: boshqa filtrdagisi va shu orada kelgani «yangi»ligicha qoladi. Bo'lim (filtr) qizili faqat o'sha bo'lim ochilganda o'chadi
      const yangi = d.royxat.filter(yangimi);
      if (yangi.length) API.soro("bildirishnomalar", { oqildi: true, oqilganTuri: filtr, gacha: d.royxat[0].id, turi: "-" }, { jim: true }).then(App.belgilar).catch(() => {});
      else App.belgilar(d);
    });
  };

  // ============================================================ AMALLAR JURNALI
  S.amallar = async el => {
    await App.yukla(el, "jurnalLog", { soni: 300 }, d => {
      el.innerHTML = `<h1 class="page">Amallar jurnali</h1><p class="sub">Saytda kim, qachon, nima qildi (oxirgi 300 ta)</p>
        <div class="card"><div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>Vaqt</th><th>Login</th><th>Amal</th><th>Tafsilot</th></tr></thead><tbody>
        ${d.qatorlar.map(r => `<tr><td class="first small">${new Date(r[0]).toLocaleString("uz-UZ")}</td><td data-l="Login">${esc(r[1])}</td><td data-l="Amal"><b>${esc(r[2])}</b></td><td data-l="Tafsilot" class="small">${esc(r[3])}</td></tr>`).join("") || `<tr><td colspan="4" class="empty">Bo'sh</td></tr>`}
        </tbody></table></div></div>`;
    });
  };

  // ============================================================ PROFIL
  S.profil = async el => {
    const m = App.men, f = m.foy;
    el.innerHTML = `<h1 class="page">Profil</h1><p class="sub">${esc(f.ism)} · ${f.rol === "admin" ? "Administrator" : f.rol === "kassir" ? "Kassir" : "O'qituvchi (" + esc(f.oqituvchi) + ")"} · login: ${esc(f.login)}</p>
      <div class="grid g2">${window.Push && !m.kassir && !API.MINI ? `<div class="card"><div class="card-h" style="padding-bottom:12px"><h3>Telefonga eslatma</h3><p>Davomat kechiksa${m.foy.rol === "admin" ? " yoki ishlar kutib qolsa" : ""}, hazil aralash turtib qo'yadi</p></div><div id="pushK"><div class="card-b"><span class="spin"></span></div></div></div>` : ""}
      <div class="card"><div class="card-h"><h3>Parolni o'zgartirish</h3></div><div class="card-b"><div class="stack">
        <div class="fld"><label>Joriy parol</label><input class="inp" type="password" id="pe" autocomplete="current-password"></div>
        <div class="fld"><label>Yangi parol</label><input class="inp" type="password" id="py" autocomplete="new-password" placeholder="kamida 6 belgi"></div>
        <button class="btn pri" id="pB">O'zgartirish</button></div></div></div>
      <div class="card"><div class="card-h"><h3>PIN kod</h3><p>Har ${m.pinDaqiqa} daqiqada so'raladi</p></div><div class="card-b"><div class="stack">
        <div class="fld"><label>Joriy parol</label><input class="inp" type="password" id="ne" autocomplete="current-password"></div>
        <div class="fld"><label>Yangi PIN (4–20 belgi: harf va raqam)</label><input class="inp" type="password" id="ny" autocomplete="off" autocapitalize="none" maxlength="20"></div>
        <button class="btn pri" id="nB">PIN ni o'zgartirish</button></div></div></div>
      <div class="card" id="otpC" hidden></div>
      <div class="card"><div class="card-h"><h3>Ko'rinish</h3></div><div class="card-b" style="display:flex;gap:10px;flex-wrap:wrap"><button class="btn" onclick="App.temaAlmashtir()">${ic("moon")} Tun / kun rejimi</button>${window.Bayram ? `<button class="btn" id="bzk">${ic("star")} <span data-bezak-holat>Bezaklar: ${Bayram.yoqiq() ? "yoqilgan" : "o'chirilgan"}</span></button>` : ""}<button class="btn" onclick="App.pinEkran('PIN').then(()=>App.route())">${ic("lock")} Hozir qulflash</button><button class="btn danger" id="chq">${ic("out")} Chiqish</button></div></div></div>`;
    if (window.Push) Push.karta(el.querySelector("#pushK"));
    el.querySelector("#pB").onclick = async () => { try { await API.soro("parolOzgartir", { eski: el.querySelector("#pe").value, yangi: el.querySelector("#py").value }); toast("Parol o'zgardi. Boshqa qurilmalardan chiqarildingiz", "ok"); el.querySelector("#pe").value = el.querySelector("#py").value = ""; } catch (e) { toast(e.message, "err"); } };
    el.querySelector("#nB").onclick = async () => { try { await API.pinOrnat(el.querySelector("#ny").value, el.querySelector("#ne").value); toast("PIN o'zgardi", "ok"); el.querySelector("#ny").value = el.querySelector("#ne").value = ""; } catch (e) { toast(e.message, "err"); } };
    if (window.Otpechatka) Otpechatka.profilKarta(el.querySelector("#otpC"));
    const bz = el.querySelector("#bzk"); if (bz) bz.onclick = () => Bayram.almashtir();
    el.querySelector("#chq").onclick = () => API.chiqish();
  };
  // ============================================================ OYNI YOPISH (admin)
  // Bir oyning narxlari: bir nechta o'quvchini ketma-ket tuzatish (yopiq oy yopiqligicha qoladi, PIN bilan)
  S.oynarx = async (el, arg, q) => {
    const oz = new Map(), f = App.filtr({ s: "", g: "", q: false }); let faqat = true;
    await App.yukla(el, "oyNarx", { oy: q.oy }, d => {
      oz.clear();
      const guruhlar = [...new Set(d.royxat.map(x => x.fan + "|" + x.guruh))], oy = d.oy, boshqaOy = oy !== d.joriy;
      el.innerHTML = `<a href="#/oyyopish?oy=${oy}" class="small">${ic("left")} Oyni yopish</a>
        <div class="head-row" style="margin-top:8px"><div><h1 class="page">Oylik narxlar</h1><p class="sub" style="margin:0">${d.yopiq ? `${esc(d.nom)} yopiqligicha qoladi, faqat tuzatilgan o'quvchilar qayta hisoblanadi` : esc(d.nom)}</p></div><div class="sp"></div>${oySel(App.men.oylar, oy)}</div>
        <div class="card"><div class="card-b" style="display:flex;gap:10px;flex-wrap:wrap"><input class="inp" id="nS" placeholder="Ism yoki ID" style="flex:1;min-width:180px">
          <select class="inp" id="nG" style="width:auto"><option value="">Hamma guruh</option>${guruhlar.map(g => `<option value="${esc(g)}">${esc(g.split("|")[1])} · ${esc(g.split("|")[0])}</option>`).join("")}</select>
          <label class="check"><input type="checkbox" id="nQ"> Faqat qarzi borlar</label></div>
        <div class="tbl-wrap"><table class="tbl cards"><thead><tr><th>O'quvchi</th><th>Guruh</th><th class="r">Narx</th><th class="r">Chegirma, %</th><th class="r">Hisob</th><th class="r">To'langan</th><th class="r">Qarz</th>${boshqaOy ? `<th class="r">${oyNomi(d.joriy).split(" ")[0]} narxi</th>` : ""}</tr></thead><tbody>
          ${d.royxat.map((x, i) => `<tr data-i="${i}"><td class="first"><a href="#/oquvchi/${encodeURIComponent(x.id)}">${esc(x.ism)}</a> <span class="small muted">${esc(x.id)}${x.ketgan ? " · ketgan" : ""}</span></td><td data-l="Guruh">${esc(x.guruh)}</td>
            <td class="r" data-l="Narx"><input class="inp num" data-n inputmode="numeric" aria-label="Narx: ${esc(x.ism)}" style="width:120px;height:36px;text-align:right" value="${x.narx == null ? "" : ming(x.narx)}"></td>
            <td class="r" data-l="Chegirma, %"><input class="inp num" data-c inputmode="numeric" aria-label="Chegirma: ${esc(x.ism)}" style="width:64px;height:36px;text-align:right" value="${Number(x.cheg) || ""}" placeholder="0"></td>
            <td class="r num" data-l="Hisob">${ming(x.hisob)}</td><td class="r num" data-l="To'langan">${x.tol ? ming(x.tol) : "—"}</td><td class="r num" data-l="Qarz">${x.qarz ? `<b style="color:var(--red)">${ming(x.qarz)}</b>` : "—"}</td>
            ${boshqaOy ? `<td class="r num" data-l="${oyNomi(d.joriy).split(" ")[0]} narxi">${x.hozir == null ? "—" : ming(x.hozir)}</td>` : ""}</tr>`).join("") || `<tr><td colspan="8" class="empty">O'quvchi yo'q</td></tr>`}</tbody></table></div>
          <div class="empty" id="nYoq" style="display:none">Topilmadi</div></div>
        <div id="nPan" class="card" style="position:sticky;bottom:12px;margin-top:14px;display:none;z-index:5"><div class="card-b" style="display:flex;gap:12px;align-items:center;flex-wrap:wrap;padding:12px 16px">
          <b id="nSon"></b>${boshqaOy ? `<div class="seg" id="nF"><button type="button" class="${faqat ? "on" : ""}" data-f="1">Faqat ${oyNomi(oy).split(" ")[0].toLowerCase()}</button><button type="button" class="${faqat ? "" : "on"}" data-f="">Keyingi oylarga ham</button></div>` : ""}
          <div style="flex:1"></div><button class="btn" id="nBek">Bekor</button><button class="btn pri" id="nKor">Ko'rish va saqlash</button></div></div>`;
      const satr = [...el.querySelectorAll("tr[data-i]")], pan = el.querySelector("#nPan"), tz = x => String(x).toLowerCase().replace(/[ʻʼ'`‘’]/g, "");
      const elak = () => { let n = 0; satr.forEach(tr => { const x = d.royxat[tr.dataset.i], k = (!f.s || tz(x.ism + " " + x.id).includes(tz(f.s))) && (!f.g || f.g === x.fan + "|" + x.guruh) && (!f.q || x.qarz > 0 || oz.has(x.id)); tr.style.display = k ? "" : "none"; if (k) n++; }); el.querySelector("#nYoq").style.display = n || !satr.length ? "none" : ""; };
      const holat = () => { pan.style.display = oz.size ? "" : "none"; el.querySelector("#nSon").textContent = `${oz.size} ta o'zgarish`; };
      satr.forEach(tr => {
        const x = d.royxat[tr.dataset.i], n = tr.querySelector("[data-n]"), c = tr.querySelector("[data-c]");
        const ozgar = () => {
          const nv = n.value.replace(/\D/g, ""), cv = c.value.replace(",", ".").trim();
          const bir = nv === String(x.narx == null ? "" : x.narx) && Number(cv || 0) === Number(x.cheg || 0);
          if (bir) oz.delete(x.id); else oz.set(x.id, { id: x.id, narx: nv, cheg: cv || 0, ism: x.ism });
          tr.style.background = bir ? "" : "var(--blue-bg)"; holat();
        };
        n.oninput = c.oninput = ozgar;
        n.onblur = () => { const v = n.value.replace(/\D/g, ""); n.value = v === "" ? "" : ming(Number(v)); };
        n.onfocus = () => n.select();
        n.onkeydown = e => { if (e.key !== "Enter") return; const k = satr.filter(z => z.style.display !== "none"), y = k[k.indexOf(tr) + 1]; if (y) y.querySelector("[data-n]").focus(); };   // Enter — keyingi o'quvchi
      });
      const nS = el.querySelector("#nS"), nG = el.querySelector("#nG"), nQ = el.querySelector("#nQ");
      if (f.g && !guruhlar.includes(f.g)) f.g = "";
      nS.value = f.s; nG.value = f.g; nQ.checked = f.q;
      nS.oninput = () => { f.s = nS.value.trim(); elak(); }; nG.onchange = () => { f.g = nG.value; elak(); }; nQ.onchange = () => { f.q = nQ.checked; elak(); };
      el.querySelector("#oySel").onchange = e => { location.hash = "#/oynarx?oy=" + e.target.value; };
      el.querySelectorAll("#nF button").forEach(b => b.onclick = () => { faqat = !!b.dataset.f; el.querySelectorAll("#nF button").forEach(z => z.classList.toggle("on", z === b)); });
      el.querySelector("#nBek").onclick = () => App.route();
      el.querySelector("#nKor").onclick = async e => {
        const b = e.currentTarget, r = [...oz.values()];
        const bosh = r.find(x => x.narx === ""); if (bosh) return toast(`${bosh.ism}: narxni yozing`, "err");
        const ch = r.find(x => !(Number(x.cheg) >= 0 && Number(x.cheg) <= 100)); if (ch) return toast(`${ch.ism}: chegirma 0 dan 100 gacha`, "err");
        b.disabled = true;
        try { if (await App.narxKorish(oy, r.map(x => ({ id: x.id, narx: Number(x.narx), cheg: Number(x.cheg) })), boshqaOy ? faqat : false)) App.route(); }
        catch (x) { toast(x.message, "err"); }
        b.disabled = false;
      };
      elak(); holat();
    });
  };
  const hisobHolat = m => (n, j) => {   // oyna ichida «Hisoblanmoqda: 120 / 189»
    let h = m.querySelector("#hisobH");
    if (!h) { h = document.createElement("div"); h.id = "hisobH"; h.style.marginTop = "14px"; m.querySelector(".modal-b").appendChild(h); }
    h.innerHTML = `<div class="small" style="margin-bottom:6px">Summalar qayta hisoblanmoqda: <b class="num">${n} / ${j}</b> o'quvchi</div><div class="bar"><i style="width:${Math.round(n * 100 / (j || 1))}%;background:var(--blue)"></i></div>`;
  };
  S.oyyopish = async (el, arg, q) => {
    await App.yukla(el, "oyyopish", { oy: "-" }, d => {
      const qoldi = o => Math.max(o.hisob - o.zarar - o.tushgan, 0);
      const karta = o => {
        const bel = o.belgilanmagan.reduce((a, x) => a + x.soni, 0), tayyor = !bel && !o.narxsiz;
        return `<div class="card" id="oy-${o.oy}" style="margin-bottom:14px;${q.oy === o.oy ? "outline:2px solid var(--blue)" : ""}">
          <div class="card-h" style="display:flex;gap:10px;align-items:center;flex-wrap:wrap"><div style="flex:1;min-width:0"><h3>${esc(o.nom)}</h3>
            <p>${o.joriy ? "Joriy oy — tugagach yopiladi" : o.yopiq ? `Yopdi: ${esc(o.yopdi || "—")}${o.vaqt ? " · " + new Date(o.vaqt).toLocaleString("uz-UZ", { dateStyle: "short", timeStyle: "short" }) : ""}` : "Tugagan, hali yopilmagan"}</p></div>
            ${o.joriy ? `<span class="pill blue">${ic("clock")} Joriy</span>` : o.yopiq ? `<span class="pill gray">${ic("lock")} Yopilgan</span>` : `<span class="pill amber">${ic("alert")} Ochiq</span>`}</div>
          <div class="card-b">
            <div class="grid g4 keep2" style="gap:10px;margin-bottom:12px">
              <div><div class="small muted">Hisoblangan</div><b class="num">${som(o.hisob)}</b></div>
              <div><div class="small muted">Shu oy uchun tushgan</div><b class="num" style="color:var(--green)">${som(o.tushgan)}</b></div>
              <div><div class="small muted">Hali to'lanmagan</div><b class="num" style="color:var(--red)">${som(qoldi(o))}</b></div>
              <div><div class="small muted">Zarar (ketganlar)</div><b class="num">${som(o.zarar)}</b>${o.kut ? `<div class="small"><a href="#/qarzdorlar?b=kut" style="color:var(--amber)">tasdiq kutmoqda: ${som(o.kut)}</a></div>` : ""}</div></div>
            ${o.yopiq || o.joriy ? "" : `<div class="small muted" style="margin-bottom:6px">Yopishdan oldin tekshiring:</div>
              ${o.belgilanmagan.length ? o.belgilanmagan.map(x => `<a class="list-item" href="#/jurnal/${encodeURIComponent(x.fan)}/${encodeURIComponent(x.guruh)}?oy=${o.oy}"><span class="ic amber">${ic("cal")}</span><div class="tx"><b>${esc(x.guruh)} · ${esc(x.fan)}</b><span>${x.soni} ta dars belgilanmagan</span></div><span class="chev">${ic("chev")}</span></a>`).join("")
                : `<div class="list-item"><span class="ic green">${ic("check")}</span><div class="tx"><b>Hamma darslar belgilangan</b></div></div>`}
              ${o.kelajakSinx && new Date(o.kelajakSinx) >= new Date(o.oy + "-01T00:00:00") ? (() => { const ox = new Date(o.oy + "-01T00:00:00"); ox.setMonth(ox.getMonth() + 1); const ok = new Date(o.kelajakSinx) >= ox;
                  return `<a class="list-item" href="#/kelajak?oy=${o.oy}"><span class="ic ${ok ? "green" : "amber"}">${ic(ok ? "check" : "bank")}</span><div class="tx"><b>Kelajak edu: ${new Date(o.kelajakSinx).toLocaleString("uz-UZ", { dateStyle: "short", timeStyle: "short" })}</b><span>${ok ? "Oy tugagandan keyin yangilangan" : "Oy tugagandan keyin hali yangilanmagan — kompyuterda Kelajak edu'ga bir kiring"}</span></div><span class="chev">${ic("chev")}</span></a>`; })()
                : `<a class="list-item" href="#/kelajak?oy=${o.oy}"><span class="ic amber">${ic("bank")}</span><div class="tx"><b>Kelajak edu ma'lumoti yo'q</b><span>Reestr puli uchun kompyuterda Kelajak edu'ga kiring</span></div><span class="chev">${ic("chev")}</span></a>`}
              ${o.narxsiz ? `<a class="list-item" href="#/oquvchilar?f=narxsiz"><span class="ic red">${ic("wallet")}</span><div class="tx"><b>${o.narxsiz} ta o'quvchining narxi yo'q</b><span>Ularning shu oy puli 0 bo'lib qoladi</span></div><span class="chev">${ic("chev")}</span></a>`
                : `<div class="list-item"><span class="ic green">${ic("check")}</span><div class="tx"><b>Hamma o'quvchida narx bor</b></div></div>`}`}
          </div>
          <div style="display:flex;gap:8px;padding:0 20px 18px;flex-wrap:wrap">
            ${o.joriy ? "" : o.yopiq ? `<button class="btn sm" data-och="${o.oy}">${ic("lock")} Qayta ochish</button>`
              : `<button class="btn ${tayyor ? "pri" : ""}" data-yop="${o.oy}">${ic("lock")} ${esc(o.nom)} ni yopish</button>`}
            <a class="btn sm" href="#/oynarx?oy=${o.oy}">${ic("wallet")} Narxlarni tuzatish</a>
            <a class="btn sm" href="#/hisobotlar?oy=${o.oy}">${ic("chart")} Hisobot</a></div></div>`;
      };
      el.innerHTML = `<div class="head-row"><div><h1 class="page">Oyni yopish</h1><p class="sub" style="margin:0">Tugagan oyni tekshirib, muzlatish</p></div></div>
        ${App.men.hisobQoldi ? `<div class="note" style="margin-bottom:16px">${ic("clock")}<div><b>Summalar hisoblanmoqda</b><p>${App.men.hisobQoldi} ta o'quvchi qoldi, bir-ikki daqiqada tugaydi. Keyin sahifani yangilang.</p></div></div>` : ""}
        <details class="card" style="margin-bottom:16px" ${d.oylar.some(o => !o.yopiq && !o.joriy) ? "open" : ""}><summary class="card-h" style="padding-bottom:16px;cursor:pointer;font-weight:600;color:var(--blue)">${ic("eye")} Oy yopish nima?</summary>
          <div class="card-b small" style="padding-top:0">
            <p><b>Oy yopilsa — o'sha oy muzlatiladi:</b> davomat, vazifa, test ballari, narxlar, kelgan / ketgan / guruh almashgan sanalar va o'sha oy sanasi bilan to'lov yozish <b>o'zgartirilmaydi</b>. Har bir o'quvchining shu oy summasi (hisob) va o'qituvchisi qotib qoladi — keyin kimdir eski ma'lumotni tasodifan o'zgartirsa ham hisobotlar buzilmaydi.</p>
            <p><b>Nima o'zgarishda davom etadi:</b> kech kelgan to'lovlar (bugungi sana bilan yoziladi) — ular avval eng eski qarzni, ya'ni yopilgan oy qarzini ham yopadi; reestr puli davlatdan keyin tushsa ham shunday. O'qituvchi ulushi to'lov qaysi oy uchun bo'lsa, o'sha oyga yoziladi.</p>
            <p><b>Qachon yopish kerak:</b> oy tugagach, barcha darslar belgilangani va narxlar yozilganini tekshirib. Oy o'zi yopilmaydi — yopilmaguncha bosh sahifada eslatma turadi.</p>
            <p><b>Oylik narx xato bo'lsa:</b> oyni ochish shart emas. «Narxlarni tuzatish» da bir nechta o'quvchini birdan to'g'rilab, PIN bilan saqlaysiz.</p>
            <p><b>Boshqa xato topilsa:</b> «Qayta ochish» — sababi yozilib, amallar jurnaliga tushadi. Tuzatib, yana yopasiz.</p></div></details>
        ${d.oylar.map(karta).join("")}`;
      el.querySelectorAll("[data-yop]").forEach(b => b.onclick = () => {
        const o = d.oylar.find(x => x.oy === b.dataset.yop), bel = o.belgilanmagan.reduce((a, x) => a + x.soni, 0);
        modal({ sarl: `${o.nom} ni yopish`, html: `${bel || o.narxsiz ? `<div class="note" style="margin-bottom:12px">${ic("alert")}<div><b>Diqqat: hali tugallanmagan narsalar bor</b><p>${bel ? `${bel} ta dars belgilanmagan. ` : ""}${o.narxsiz ? `${o.narxsiz} ta o'quvchining narxi yo'q.` : ""} Yopilgandan keyin ularni bu oy uchun tuzatib bo'lmaydi.</p></div></div>` : ""}
          <p style="margin-top:0">Yopilgandan keyin <b>${esc(o.nom)}</b> davomati, testlari, narxlari va guruh o'zgarishlari <b>o'zgartirilmaydi</b>, summalar muzlatiladi. Kech to'lovlar baribir shu oy qarziga tushadi.</p>
          <label class="check"><input type="checkbox" id="tush"> Tushundim, ${esc(o.nom)} tekshirildi</label>${UI.pinMaydon()}`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Oyni yopish", cls: "pri", f: async m => {
            if (!m.querySelector("#tush").checked) throw new Error("«Tushundim» ni belgilang");
            const r = await UI.pinBilan(m, pin => API.qismlab("oyYop", { oy: o.oy, pin }, hisobHolat(m), true));
            if (!r) return false;
            if (!r.yopildi) throw new Error("Hisoblash tugamadi, oy hali ochiq. Bir daqiqadan keyin yana bosing");
            API.keshTozala(); App.men = await API.soro("men"); toast(`${r.nom} yopildi`, "ok"); App.qobiq(); App.route(); } }] });
      });
      el.querySelectorAll("[data-och]").forEach(b => b.onclick = () => {
        const o = d.oylar.find(x => x.oy === b.dataset.och);
        modal({ sarl: `${o.nom} ni qayta ochish`, html: `<p style="margin-top:0">Oy ochilsa — uning ma'lumotlarini yana o'zgartirish mumkin bo'ladi va summalar <b>qayta hisoblanadi</b> (hisobotlardagi raqamlar o'zgarishi mumkin). Tuzatib bo'lgach, oyni yana yoping.</p>
          <div class="fld"><label for="sab">Nima uchun ochilmoqda?</label><input class="inp" id="sab" placeholder="Masalan: 7-guruh davomati xato belgilangan"></div>${UI.pinMaydon()}
          <p class="small muted" style="margin:14px 0 0">Faqat bir nechta o'quvchining narxi xato bo'lsa, oyni ochmang: «Narxlarni tuzatish» tugmasi yetarli.</p>`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Qayta ochish", cls: "pri", f: async m => {
            if (!qiy(m, "#sab")) throw new Error("Nima uchun ochilayotganini yozing");
            const r = await UI.pinBilan(m, pin => API.qismlab("oyOch", { oy: o.oy, sabab: qiy(m, "#sab"), pin }, hisobHolat(m)));
            if (!r) return false;
            API.keshTozala(); App.men = await API.soro("men"); toast(r.orqada ? `${r.nom} qayta ochildi. Qolgan summalar bir-ikki daqiqada hisoblanib bo'ladi` : `${r.nom} qayta ochildi`, "ok"); App.qobiq(); App.route(); } }] });
      });
      const t = q.oy && !App.qaytdi && el.querySelector("#oy-" + q.oy); if (t) t.scrollIntoView({ block: "start" });
    });
  };
  // ============================================================ KELAJAK EDU (admin): bola bo'yicha — Kelajak'dagi har fan (to'garak) → bizdagi fan
  S.kelajak = async (el, arg, q) => {
    await App.yukla(el, "kelajak", { oy: q.oy }, d => {
      const vN = v => v ? UI.vaqtN(v) : "—";
      App.kelajakVaqt(d.sinx ? d.sinx.vaqt : null);
      const KUN = { 1: "Du", 2: "Se", 3: "Chor", 4: "Pay", 5: "Ju", 6: "Sha", 7: "Ya" };
      const kunM = k => String(k || "").split("").map(x => KUN[x] || x).join("·");
      const ketma = (k, km, u) => "✓".repeat(k) + "✕".repeat(km) + "○".repeat(Math.max(u - k - km, 0));
      // Kunlar: [sana, holat] — bir kun bir marta, kelgan bo'lsa «keldi» (2 > 1 > 0/3)
      const KH = s => s === 2 ? 3 : s === 1 ? 2 : 1;
      const kunQosh = (m, hl) => { m = m || {}; (hl || []).forEach(([k, st]) => { if (m[k] === undefined || KH(st) > KH(m[k])) m[k] = st; }); return m; };
      // Kunlar oynasi: har dars kuni keldi / kelmadi; oylik reja (13 / 14) — kelganlar shundan oshmaydi, ortig'i pulga qo'shilmaydi
      const kunlarOch = (sarl, kichik, m, reja, son) => {
        const bugun = UI.bugunK(), kn = Object.keys(m || {}).sort();
        const kel = kn.length ? kn.filter(k => m[k] === 2).length : (son && son.keldi) || 0, yoq0 = kn.length ? kn.filter(k => m[k] === 1).length : (son && son.kelmadi) || 0, qolgan = kn.filter(k => k > bugun && m[k] !== 2 && m[k] !== 1).length;
        // asosiy grafik — oyda deyarli har haftada bor hafta kunlari; qolganlari — qo'shimcha dars kunlari
        const hk = k => new Date(k + "T00:00:00").getDay(), sn = {};
        kn.forEach(k => { sn[hk(k)] = (sn[hk(k)] || 0) + 1; });
        const mx = Math.max(0, ...Object.values(sn)), asos = k => sn[hk(k)] >= mx - 1;
        reja = reja || kn.filter(asos).length;
        // qo'shimcha kunda kelganlar boshdagi «kelmadi» kunlar o'rnini to'ldiradi
        let qosh = kn.filter(k => m[k] === 2 && !asos(k)).length;
        const qoplandi = new Set(kn.filter(k => m[k] === 1).filter(() => qosh-- > 0));
        const yoq = Math.max(yoq0 - qoplandi.size, 0);
        let n = 0;
        const hol = (k, st) => st === 2 ? (++n > reja ? ["t2 ortiq", "✓ Ortiqcha"] : ["t2", `✓ ${asos(k) ? "Keldi" : "Qo'shimcha"} · ${n}`])
          : st === 1 ? (qoplandi.has(k) ? ["t0", "✕ → ✓ qoplandi"] : ["t1", "✕ Kelmadi"])
          : !asos(k) ? ["t3", "Qo'shimcha"] : k < bugun ? ["t0", "Belgilanmagan"] : k === bugun ? ["t0", "Bugun"] : ["t3", "Rejada"];
        const hisob = Math.min(kel, reja), kerak = Math.max(reja - kel, 0);
        const izoh = !kn.length ? "" : kel >= reja
          ? `<div class="note" style="background:var(--green-bg);border-color:transparent">${ic("check")}<div><b style="color:var(--green)">Davomat to'ldi — ${reja} / ${reja}</b><p>Oylik reja bajarildi. ${d.oshgan ? "Keyingi darslar ham reestr puliga qo'shiladi" : "To'liq tarifdan oshgani reestr puliga qo'shilmaydi"}${kel > reja ? ` (ortiqcha: ${kel - reja} ta dars)` : ""}.</p></div></div>`
          : kel + qolgan < reja
          ? `<div class="note" style="background:var(--red-bg);border-color:transparent">${ic("alert")}<div><b style="color:var(--red)">Rejani to'ldira olmaydi — ${reja - kel - qolgan} ta dars yetmaydi</b><p>Kerak: yana ${kerak} ta dars, oyda esa ${qolgan} ta dars qoldi. Qo'shimcha dars o'tilsa — o'qituvchi Kelajak edu'da ✕ ni ✓ ga o'zgartiradi.</p></div></div>`
          : `<div class="note blue">${ic("bank")}<div><b>Yana ${kerak} ta dars kerak</b><p>Oyda ${qolgan} ta dars qoldi. Hammasi kelsa — reja to'ladi.</p></div></div>`;
        modal({ cls: "keng", sarl, html: `<p class="muted" style="margin:0 0 12px">${esc(kichik)}</p>
          <div style="display:flex;gap:8px;flex-wrap:wrap;margin-bottom:12px"><span class="pill blue">Oylik reja: ${reja} dars</span><span class="pill violet">Reja: ${hisob} / ${reja}</span>
            <span class="pill green">Keldi: ${kel}</span><span class="pill red">Kelmadi: ${yoq}</span><span class="pill gray">Oyda qolgan darslar: ${qolgan}</span></div>
          <div style="margin-bottom:14px">${izoh}</div>
          <div class="kunlar">${kn.map(k => { const d = new Date(k + "T00:00:00"), h = hol(k, m[k]);
            return `<div class="k ${h[0]} ${k === bugun ? "bugun" : ""}"><b>${d.getDate()}.${String(d.getMonth() + 1).padStart(2, "0")}</b><small>${UI.KUN[d.getDay()]}</small><span class="h">${h[1]}</span></div>`; }).join("")}</div>
          ${kn.length ? "" : `<div class="empty">Kunma-kun ma'lumot hali yo'q — baza yangilanishi yoki Kelajak edu sinxroni kerak</div>`}
          <p class="small muted" style="margin:14px 0 0">Oylik reja — Kelajak edu'dagi asosiy grafik (toq: Du-Chor-Ju yoki juft: Se-Pay-Sha) bo'yicha ${reja} ta dars. Boshqa kuni qo'yilgan qo'shimcha dars rejani oshirmaydi: unda kelsa — boshdagi ✕ o'rniga hisoblanadi. Pul esa har guruh bo'yicha alohida hisoblanadi${d.oshgan ? ", rejadan oshgani ham" : ", bir bolaga to'liq tarifdan oshmaydi"}.</p>`,
          tugmalar: [{ matn: "Yopish" }] });
      };
      // bolalar: har bola — Kelajak'dagi to'garaklari (fanlari) va bizdagi fanlari
      const bolalar = [], bor = {};
      // Bir to'garakda 2–3 guruh (xil dars kunlari) bo'lsa — bitta fan: bitta qator, kelgan kunlar bir martadan, umumiy (reja) dan oshmaydi.
      // Faqat admin kunlar bo'yicha har xil fanimizga biriktirgan bo'lsa — alohida ko'rinadi (kunlar bo'yicha)
      const naqsh = {};
      d.qatorlar.forEach(r => { const k = r.pinfl + "|" + r.togarakId; (naqsh[k] = naqsh[k] || new Set()); if (r.kod) naqsh[k].add(r.kod); });
      d.qatorlar.forEach(r => {
        const b = bor[r.pinfl] || (bor[r.pinfl] = (bolalar.push({ pinfl: r.pinfl, fish: r.fish, variant: r.variant || [], tg: {}, biz: {}, holat: r.holat }), bolalar[bolalar.length - 1]));
        if (r.holat !== "jshshir" && b.holat === "jshshir") b.holat = r.holat;
        const ajrat = naqsh[r.pinfl + "|" + r.togarakId].size > 1, kalit = ajrat ? r.togarakId + "~" + (r.kunlar || "") : String(r.togarakId);
        const t = b.tg[kalit] || (b.tg[kalit] = { id: r.togarakId, kalit, ajrat, kn: r.kunlar || "", nom: r.togarak, kunlar: new Set(), kodlar: new Set(),
          son: ajrat ? { keldi: r.keldi, kelmadi: r.kelmadi, umumiy: r.umumiy } : r.tg || { keldi: r.keldi, kelmadi: r.kelmadi, umumiy: r.umumiy }, qolda: ajrat ? !!r.qolda : !!r.tgQolda, tgQolda: !!r.tgQolda });
        t.kunlar.add(r.kunlar || "");
        t.hl = kunQosh(t.hl, r.hl);
        if (r.kod) { t.kodlar.add(r.kod); b.biz[r.kod] = b.biz[r.kod] || { kod: r.kod, ism: r.ism, fan: r.fan, guruh: r.guruh, summa: r.summa, kelajakSumma: r.kelajakSumma, yoz: r.yoz, saytKel: r.saytKel, saytJami: r.saytJami };
          b.biz[r.kod].hl = kunQosh(b.biz[r.kod].hl, r.hl); b.biz[r.kod].tglar = (b.biz[r.kod].tglar || new Set()).add(r.togarak); }
      });
      const qator = b => {
        const tgl = Object.values(b.tg).map(t => { const k = t.son;
          const nishon = t.kodlar.size ? [...t.kodlar].map(kd => { const z = b.biz[kd]; return `<span class="pill green" style="font-size:11px;padding:1px 7px">→ ${esc(z.fan || "")} · ${esc(kd)}</span>`; }).join(" ") : `<span class="pill amber" style="font-size:11px;padding:1px 7px">→ biriktirilmagan</span>`;
          return `<div style="margin-bottom:6px"><div style="display:flex;gap:6px;align-items:baseline;flex-wrap:wrap"><b class="small">${esc(t.nom)}</b><span class="faint small">${[...t.kunlar].filter(Boolean).map(kunM).join(", ")}</span>${t.ajrat ? '<span class="pill violet" style="font-size:10px;padding:0 6px" title="Kelajak edu bir to\'garak nomida bir nechta xil dars kunlari berdi — har biri alohida fan bo\'lishi mumkin">kunlar bo\'yicha</span>' : ""}${nishon}</div>
            <button class="kun-tg" data-kt="${esc(b.pinfl)}|${esc(t.kalit)}" title="Kunlarni ko'rish"><span class="num" style="letter-spacing:1px;font-size:11px;color:var(--muted);word-break:break-all">${ketma(k.keldi, k.kelmadi, k.umumiy)}</span> <b class="small" style="color:var(--blue)">${k.keldi} / ${k.umumiy}</b></button></div>`; }).join("");
        const biz = Object.values(b.biz);
        const bizQ = biz.map(z => `<div style="margin-bottom:6px"><a href="#/oquvchi/${encodeURIComponent(z.kod)}">${esc(z.fan || "")} · ${esc(z.kod)}</a><span class="small faint"> · ${esc(z.guruh || "")}</span><br>
            <span class="small">Kelgan: ${z.yoz ? `<button class="kun-tg" data-kb="${esc(b.pinfl)}|${esc(z.kod)}" title="Kunlarni ko'rish"><b style="color:var(--blue)">${z.yoz.kelgan == null ? z.yoz.keldi : z.yoz.kelgan} / ${z.yoz.umumiy}</b></button>${z.yoz.umumiy && z.yoz.keldi >= z.yoz.umumiy ? ' <span class="pill green" style="font-size:11px;padding:0 7px">to\'ldi</span>' : ""}` : "<b>—</b>"}</span></div>`).join("");
        const sumQ = (f, cls) => biz.map(z => `<div class="num ${cls || ""}" style="margin-bottom:6px;line-height:2.6">${z[f] == null ? "—" : som(z[f])}</div>`).join("");
        const kerak = b.holat === "jshshir" || Object.values(b.tg).some(t => !t.kodlar.size);
        return `<tr><td class="first"><a href="#" data-bola="${esc(b.pinfl)}" style="font-weight:700">${esc(b.fish)}</a><br>
            ${b.holat === "jshshir" ? '<span class="pill red" style="font-size:11px">bizda topilmadi</span>' : `<span class="small faint">${esc((b.variant[0] && (biz[0] || {}).ism) || "")}</span>`}
            ${kerak ? `<br><button class="btn sm ${b.holat === "jshshir" ? "pri" : "ok"}" data-bola="${esc(b.pinfl)}" style="margin-top:6px">${ic("users")} ${b.holat === "jshshir" ? "Biriktirish" : "Fanlarni biriktirish"}</button>` : ""}</td>
          <td data-l="Kelajak edu fanlari">${tgl}</td>
          <td data-l="Bizda">${bizQ || "—"}</td>
          <td class="r" data-l="Bizdagi summa">${sumQ("summa") || "—"}</td>
          <td class="r bold" data-l="Kelajak bo'yicha">${sumQ("kelajakSumma") || "—"}</td></tr>`;
      };
      const S0 = d.sinx, kerakSoni = bolalar.filter(b => b.holat === "jshshir" || Object.values(b.tg).some(t => !t.kodlar.size)).length;
      el.innerHTML = `<div class="head-row"><div><h1 class="page">Kelajak edu</h1><p class="sub" style="margin:0">Reestr davomati kelajak.uzedu.uz dan — Chrome kengaytmasi orqali · moslash JSHSHIR bo'yicha</p></div><div class="sp"></div>${oySel(d.oylar, d.oy)}</div>
        <div class="note ${d.pul ? "blue" : ""}" style="margin-bottom:16px">${ic("bank")}<div><b>${oyNomi(d.oy)}: ${d.pul ? "reestr puli Kelajak edu davomati bo'yicha" : "faqat hisobot (solishtirish) — pul saytdagi davomat bo'yicha"}</b>
          <p>Pul: har guruhda tarif × kelgan ÷ shu guruhning oydagi darslari, keyin qo'shiladi${d.oshgan ? "" : " (bir bolaga to'liq tarifdan oshmaydi)"}. Kelajak'dagi har fan (to'garak) bizdagi qaysi fanga borishini — bolaning ismini bosib tanlaysiz.${d.yopiq ? " Bu oy yopilgan — yangi ma'lumot qabul qilinmaydi." : ""}</p></div></div>
        <div class="grid g3 keep2" style="margin-bottom:16px">
          <div class="card kpi ${S0 ? "green" : "amber"}"><div class="v" style="font-size:20px">${S0 ? vN(S0.vaqt) : "Hali yo'q"}</div><div class="l">Oxirgi yangilanish</div>
            <div class="d">${S0 ? `${oyNomi(S0.oy)}: ${S0.soni} ta qator${S0.tokenTugash ? `<br>Kelajak sessiyasi: ${vN(S0.tokenTugash)} gacha` : ""}` : "Kengaytmani o'rnating va Kelajak edu'ga kiring"}<br>${oyNomi(d.oy)} uchun: <b>${vN(d.oySinx)}</b></div></div>
          <div class="card kpi ${kerakSoni ? "amber" : "green"}"><div class="v num">${bolalar.length - kerakSoni}<small>/ ${bolalar.length}</small></div><div class="l">Bolalar to'liq biriktirilgan</div>
            <div class="d">Biriktirish kerak: <b>${kerakSoni}</b> (ismini bosing)</div></div>
          <div class="card kpi ${d.yoqlar.length ? "red" : ""}"><div class="v num">${d.yoqlar.length}<small>ta</small></div><div class="l">Bizda reestr, Kelajak edu'da topilmadi</div><div class="d">JSHSHIR yozilmaganlar: <b>${d.yoqlar.filter(x => !x.jshshir).length}</b></div></div></div>
        ${d.pul && d.togaraklar.length ? `<div class="card" style="margin-bottom:16px"><div class="card-h"><h3>To'garaklar jami · ${oyNomi(d.oy)}</h3><p>Kelajak edu'dagi «Oyni yopish» jadvalining «80 foiz» ustuni bilan bir xil bo'lishi kerak</p></div><div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>To'garak</th><th class="r">Bola</th><th class="r">Summa</th></tr></thead><tbody>
          ${d.togaraklar.map(t => `<tr><td class="first">${esc(t.nom)}${t.bosh ? ` <span class="pill amber" style="font-size:11px">${t.bosh} ta dars biriktirilmagan</span>` : ""}</td><td class="r" data-l="Bola">${t.bola}</td><td class="r num bold" data-l="Summa">${som(t.summa)}</td></tr>`).join("")}
          <tr><td class="first"><b>Jami</b></td><td class="r"></td><td class="r num bold" data-l="Summa">${som(d.togaraklar.reduce((a, t) => a + Number(t.summa), 0))}</td></tr></tbody></table></div></div>` : ""}
        <div class="card" style="margin-bottom:16px"><div class="card-h"><h3>Solishtirish · ${oyNomi(d.oy)}</h3><p>Har bola bitta qatorda: Kelajak'dagi fanlari (✓ keldi, ✕ kelmadi, ○ hali o'tilmagan) va bizdagi fanlari. Bolaning ismini bosing — qaysi fan qaysi fanimizga borishini tanlaysiz, bizda yo'q bo'lsa guruhga qo'shasiz.</p></div>
          <div class="card-b tbl-wrap"><table class="tbl cards"><thead><tr><th>Bola (Kelajak edu)</th><th>Kelajak edu fanlari</th><th>Bizda</th><th class="r">Bizdagi summa</th><th class="r">Kelajak bo'yicha</th></tr></thead><tbody>
            ${bolalar.map(qator).join("") || `<tr><td colspan="5" class="empty">Bu oy uchun Kelajak edu ma'lumoti hali kelmagan</td></tr>`}</tbody></table></div></div>
        ${d.yoqlar.length ? `<div class="card" style="margin-bottom:16px"><div class="card-h"><h3>Bizda reestr, Kelajak edu'da topilmadi</h3><p>JSHSHIR yozilmagan yoki noto'g'ri bo'lishi mumkin</p></div>
          ${d.yoqlar.map(x => `<a class="list-item" href="#/oquvchi/${encodeURIComponent(x.kod)}"><span class="ic ${x.jshshir ? "amber" : "red"}">${ic("grad")}</span><div class="tx"><b>${esc(x.ism)}</b><span>${esc(x.guruh)} · ${esc(x.fan)} · ${x.jshshir ? "JSHSHIR bor, Kelajak edu'da yo'q" : "JSHSHIR yozilmagan"}</span></div><span class="chev">${ic("chev")}</span></a>`).join("")}</div>` : ""}
        <details class="card"><summary class="card-h" style="padding-bottom:16px;cursor:pointer;color:var(--blue);font-weight:600">${ic("gear")} Kengaytmani o'rnatish va kalit</summary><div class="card-b small" style="padding-top:0">
          <ol style="margin:0;padding-left:18px;line-height:1.7">
            <li><a href="kengaytma.zip" download><b>kengaytma.zip</b></a> ni yuklab oling va papkaga chiqaring (o'ng tugma → «Extract all»).</li>
            <li>Chrome'da <b>chrome://extensions</b> ni oching, o'ng yuqorida <b>Developer mode</b> ni yoqing.</li>
            <li><b>Load unpacked</b> → chiqarilgan <b>kengaytma</b> papkasini tanlang.</li>
            <li>Pastdagi «Yangi kalit» bilan kalit oling → kengaytma belgisini bosing → kalitni qo'yib «Saqlash».</li>
            <li>kelajak.uzedu.uz ga OneID bilan kiring — davomat o'zi yuboriladi. Sahifa ochiq tursa — har 10 daqiqada. 2–3 kunda bir kirish yetarli.</li></ol>
          <p class="muted" style="margin:10px 0 0">Kelajak edu kirish tokeni (12 soat amal qiladi) brauzerdan chiqmaydi. Boshqa kompyuterga o'tkazsangiz — u yerda o'rnatib, yangi kalit oling (eskisi bekor bo'ladi).</p>
          <button class="btn pri" id="kKalit" style="margin-top:12px">${ic("shield")} Yangi kalit${d.kalit ? " (eskisi bekor bo'ladi)" : ""}</button></div></details>`;

      oyBog(el);
      el.querySelector("#kKalit").onclick = async () => {
        if (d.kalit && !(await tasdiq("Yangi kalit olinsa, eski kalit ishlamay qoladi — kengaytmaga yangisini qo'yasiz. Davom etilsinmi?", "Ha, yangi kalit"))) return;
        const r = await API.soro("kelajakKalit", {});
        modal({ sarl: "Sinxron kaliti", html: `<p style="margin-top:0">Shu kalitni kengaytma oynasiga qo'ying. U <b>faqat hozir</b> ko'rsatiladi.</p>
          <input class="inp num" id="kk" readonly value="${esc(r.kalit)}" style="font-size:15px"><button class="btn" id="kkN" style="margin-top:8px">Nusxalash</button>`, tugmalar: [{ matn: "Tayyor", cls: "pri" }] });
        const bb = document.getElementById("kkN"); if (bb) bb.onclick = () => { const i = document.getElementById("kk"); i.select(); try { navigator.clipboard.writeText(i.value); } catch (e) { document.execCommand("copy"); } toast("Nusxalandi", "ok"); };
        API.keshTozala();
      };

      // ---- ism / FIO yordamchilari
      const norm = t => String(t || "").toLowerCase().replace(/[ʻʼ'`‘’]/g, "").replace(/x/g, "h").replace(/[^a-zа-яё0-9ўқғҳ ]/g, " ");
      const lotinQ = t => { const m = { а: "a", б: "b", в: "v", г: "g", д: "d", е: "e", ё: "yo", ж: "j", з: "z", и: "i", й: "y", к: "k", л: "l", м: "m", н: "n", о: "o", п: "p", р: "r", с: "s", т: "t", у: "u", ф: "f", х: "h", ц: "s", ч: "ch", ш: "sh", ъ: "", ы: "i", ь: "", э: "e", ю: "yu", я: "ya", ў: "o", қ: "q", ғ: "g", ҳ: "h" }; return t.replace(/[а-яёўқғҳ]/g, c => m[c] ?? c); };
      const ball = (kel, biz) => { const a = lotinQ(norm(kel)).split(/\s+/).filter(Boolean), b2 = lotinQ(norm(biz)).split(/\s+/).filter(Boolean);
        return b2.reduce((s2, w) => s2 + (a.some(x => x.slice(0, 5) === w.slice(0, 5)) ? 1 : 0), 0); };
      const fishLat = t => { const m = { а: "a", б: "b", в: "v", г: "g", д: "d", е: "e", ё: "yo", ж: "j", з: "z", и: "i", й: "y", к: "k", л: "l", м: "m", н: "n", о: "o", п: "p", р: "r", с: "s", т: "t", у: "u", ф: "f", х: "x", ц: "s", ч: "ch", ш: "sh", ъ: "", ы: "i", ь: "", э: "e", ю: "yu", я: "ya", ў: "o'", қ: "q", ғ: "g'", ҳ: "h" };
        return String(t || "").toLowerCase().replace(/[а-яёўқғҳ]/g, c => m[c] ?? c).replace(/`/g, "'").split(/\s+/).filter(Boolean).slice(0, 2).map(w => w[0].toUpperCase() + w.slice(1)).join(" "); };

      // ---- bizdagi o'quvchini tanlash (bola bizda topilmasa): JSHSHIR yoziladi, kerak bo'lsa birlashtiriladi
      const oquvchiTanla = b => {
        const ro = d.nomzodlar.map(n => Object.assign({ b: ball(b.fish, n.ism) }, n)).sort((x, y) => (y.b - x.b) || (x.jshshir - y.jshshir) || x.ism.localeCompare(y.ism));
        const m = modal({ sarl: "Bizdagi qaysi o'quvchi?", html: `<div class="note blue" style="margin-bottom:12px"><div><b>${esc(b.fish)}</b><p>JSHSHIR ${esc(b.pinfl)} tanlangan o'quvchiga yoziladi, keyin fanlarini biriktirasiz. Bizda umuman yo'q bo'lsa — yopib, «+ Yangi fan» orqali qo'shing.</p></div></div>
          <input class="inp" id="uq" placeholder="Ism bo'yicha qidirish…" autocomplete="off"><div id="ur" style="margin-top:8px;max-height:50vh;overflow-y:auto"></div>` });
        const inp = m.el.querySelector("#uq"), box = m.el.querySelector("#ur");
        const chiz = () => { const qq = lotinQ(norm(inp.value)).trim();
          box.innerHTML = ro.filter(n => !qq || lotinQ(norm(n.ism + " " + n.kod)).includes(qq)).slice(0, 40).map(n => `<a href="#" class="list-item" data-kod="${esc(n.kod)}" style="padding:10px 6px"><span class="ic ${n.b ? "green" : ""}">${ic("grad")}</span>
            <div class="tx"><b>${esc(n.ism)}</b><span>${esc(n.fan)} · ${esc(n.guruh)} · ${esc(n.kod)}${n.jshshir ? " · JSHSHIR bor" : ""}</span></div>${n.b >= 2 ? '<span class="pill green">mos</span>' : ""}</a>`).join("") || `<div class="empty">Topilmadi</div>`; };
        inp.oninput = chiz; chiz(); setTimeout(() => inp.focus(), 50);
        box.onclick = async e => { const a = e.target.closest("[data-kod]"); if (!a) return; e.preventDefault();
          const n = ro.find(x => x.kod === a.dataset.kod);
          if (!(await tasdiq(`<b>${esc(b.fish)}</b> (Kelajak edu) → <b>${esc(n.ism)}</b> (${esc(n.kod)}). To'g'rimi?`, "Ha"))) return;
          const qo = { pinfl: b.pinfl, kod: n.kod, kunlar: "" };
          for (let i = 0; i < 3; i++) {
            try { await API.soro("kelajakUlash", qo); break; }
            catch (x) {
              if (x.kod === "JSHSHIR_BOR" && !qo.majbur) { if (!(await tasdiq(esc(x.message), "Ha, almashtirish"))) return; qo.majbur = true; continue; }
              if (x.kod === "BIRLASHTIR" && !qo.birlashtir) { if (!(await tasdiq(`${esc(x.message)}<p class="small muted" style="margin:10px 0 0">Bitta bola bazada ikki marta yozilgan bo'lsa — bitta yozuvga birlashtiriladi; fanlar, to'lovlar, davomat saqlanadi.</p>`, "Ha, bitta bola — birlashtirish"))) return; qo.birlashtir = true; continue; }
              return toast(x.message, "err");
            }
          }
          m.yop(); API.keshTozala(); toast("Biriktirildi — endi fanlarini tanlang", "ok"); App.route(); };
      };

      // ---- bola dialogi: har Kelajak fani → bizdagi fan (mavjud) yoki yangi fan + guruh
      const bolaOch = b => {
        const tgs = Object.values(b.tg), v = b.variant;
        const qatorT = t => { const kn = [...t.kunlar].filter(Boolean)[0] || "", joriy = t.qolda ? [...t.kodlar][0] : "";
          return `<div class="card" style="padding:12px;margin-bottom:10px" data-tgq="${esc(t.kalit)}" data-kn="${esc(kn)}">
            <div style="display:flex;gap:8px;align-items:baseline;flex-wrap:wrap"><b>${esc(t.nom)}</b><span class="small faint">${[...t.kunlar].filter(Boolean).map(kunM).join(", ")}</span>${t.ajrat ? '<span class="pill violet" style="font-size:10px;padding:0 6px">kunlar bo\'yicha</span>' : ""}<b class="small" style="margin-left:auto">${t.son.keldi} / ${t.son.umumiy}</b></div>
            <div class="form" style="margin-top:8px"><div class="fld full"><label>Bizdagi fan</label><select class="inp" data-tgs>
              <option value="">avtomatik${t.kodlar.size ? " (hozir: " + [...t.kodlar].join(", ") + ")" : " (topilmadi)"}</option>
              ${v.map(x => `<option value="${esc(x.kod)}" ${x.kod === joriy ? "selected" : ""}>${esc(x.fan)} · ${esc(x.guruh || "")} · ${esc(x.kod)}</option>`).join("")}
              ${d.fanlar.map(f => `<option value="+${f.id}">+ Yangi: ${esc(f.nom)} (guruhga qo'shish)</option>`).join("")}</select></div>
              <div class="fld full" data-gw style="display:none"><label>Guruh</label><select class="inp" data-tgg></select></div></div></div>`; };
        const m = modal({ cls: "keng", sarl: b.fish, html: `<p class="muted" style="margin:0 0 12px">Kelajak edu'dagi har fan bizdagi qaysi fanga borishini tanlang. Bir nechta Kelajak fani bizda bitta fan bo'lishi mumkin. Bizda yo'q bo'lsa — «+ Yangi» va guruhni tanlang: bola reestr bo'lib qo'shiladi.</p>
          ${b.holat === "jshshir" ? `<div class="note" style="margin-bottom:12px">${ic("alert")}<div style="flex:1"><b>Bu bola bizda topilmadi (JSHSHIR yo'q)</b><p>Bizda bor bo'lsa — avval o'quvchini tanlang. Bizda umuman yo'q bo'lsa — pastda «+ Yangi» fan tanlang, yangi o'quvchi yaratiladi.</p></div><button class="btn sm pri" id="bTanla">Bizdagi o'quvchini tanlash</button></div>
            <div class="fld" style="margin-bottom:12px"><label>FISH (yangi o'quvchi uchun)</label><input class="inp" id="bFish" value="${esc(fishLat(b.fish))}"></div>` : ""}
          ${tgs.map(qatorT).join("")}`,
          tugmalar: [{ matn: "Bekor" }, { matn: "Saqlash", cls: "pri", f: async mm => {
            const yangiKod = {}, toldi = {};   // bir xil yangi fan bir marta yaratiladi
            for (const w of mm.querySelectorAll("[data-tgq]")) {
              const val = w.querySelector("[data-tgs]").value, t = b.tg[w.dataset.tgq], tid = t.id;
              // bir to'garakda bir nechta kunlar to'plami — biriktirish kunlar bo'yicha (to'garak bo'yicha biriktirish olib tashlanadi)
              const bog = t.ajrat ? { pinfl: b.pinfl, kunlar: t.kn } : { pinfl: b.pinfl, togarak: tid };
              if (t.ajrat && t.tgQolda && !toldi[tid]) { await API.soro("kelajakBir", { pinfl: b.pinfl, togarak: tid, kod: "" }); toldi[tid] = 1; }
              if (val.startsWith("+")) {
                const fan = val.slice(1);
                if (yangiKod[fan]) { await API.soro("kelajakBir", Object.assign({ kod: yangiKod[fan] }, bog)); continue; }
                const j = await API.soro("kelajakQosh", Object.assign({ kunlar: w.dataset.kn, fan, guruh: w.querySelector("[data-tgg]").value, oy: d.oy, fish: b.holat === "jshshir" ? qiy(mm, "#bFish") : "" }, bog));
                yangiKod[fan] = j.kod; toast(`Qo'shildi: ${j.kod} · ${j.fan} · ${j.guruh}`, "ok");
              } else if (val !== ([...t.kodlar][0] && t.qolda ? [...t.kodlar][0] : "") || (t.ajrat && t.tgQolda && val)) {
                if (val || t.qolda) await API.soro("kelajakBir", Object.assign({ kod: val }, bog));
              }
            }
            API.keshTozala(); toast("Saqlandi — summalar qayta hisoblandi", "ok"); App.route(); } }] });
        m.el.querySelectorAll("[data-tgq]").forEach(w => {
          const sel = w.querySelector("[data-tgs]"), gw = w.querySelector("[data-gw]"), gs = w.querySelector("[data-tgg]"), kn = w.dataset.kn;
          sel.onchange = () => {
            if (!sel.value.startsWith("+")) { gw.style.display = "none"; return; }
            const fan = Number(sel.value.slice(1)), gl = d.guruhlarK.filter(g => g.fan === fan), mos = gl.find(g => g.kunlar === kn);
            gs.innerHTML = gl.map(g => `<option value="${g.id}" ${mos && mos.id === g.id ? "selected" : ""}>${esc(g.nom)} · ${esc(kunM(g.kunlar))}${g.oqt ? " · " + esc(g.oqt) : ""}${g.kunlar === kn ? " ✓ kunlari mos" : ""}</option>`).join("") || `<option value="">Bu fanda guruh yo'q</option>`;
            gw.style.display = "";
          };
        });
        const bt = m.el.querySelector("#bTanla"); if (bt) bt.onclick = () => { m.yop(); oquvchiTanla(b); };
      };
      el.querySelectorAll("[data-bola]").forEach(a => a.onclick = e => { e.preventDefault(); bolaOch(bolalar.find(x => x.pinfl === a.dataset.bola)); });
      el.querySelectorAll("[data-kt]").forEach(a => a.onclick = () => { const [pf, kl] = a.dataset.kt.split("|"), b = bolalar.find(x => x.pinfl === pf), t = b.tg[kl];
        kunlarOch(b.fish, `Kelajak edu: ${t.nom} · ${[...t.kunlar].filter(Boolean).map(kunM).join(", ")} · ${oyNomi(d.oy)}`, t.hl, t.son.umumiy, t.son); });
      el.querySelectorAll("[data-kb]").forEach(a => a.onclick = () => { const [pf, kod] = a.dataset.kb.split("|"), b = bolalar.find(x => x.pinfl === pf), z = b.biz[kod];
        kunlarOch(b.fish, `Bizda: ${z.fan || ""} · ${kod} · ${z.guruh || ""} (Kelajak edu: ${[...(z.tglar || [])].join(", ")}) · ${oyNomi(d.oy)}`, z.hl, z.yoz && z.yoz.umumiy, z.yoz); });
    });
  };
})();
