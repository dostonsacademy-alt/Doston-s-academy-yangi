/* Kelajak edu sahifasi ichida ishlaydi: siz kirgan sessiya (localStorage.accessToken) bilan joriy va o'tgan oy davomatini oladi
   va fon.js orqali Doston Academy bazasiga yuboradi. Token hech qayerga yuborilmaydi — faqat Kelajak edu'ning o'ziga. */
(() => {
  const API = "/api/Attendance/GetAllStudentAttendances";
  const ORALIQ = 10 * 60 * 1000;          // sahifa ochiq tursa — har 10 daqiqada
  const token = () => { const t = localStorage.getItem("accessToken"); return t ? t.replace(/^"|"$/g, "") : ""; };
  const tugash = t => { try { const p = JSON.parse(atob(t.split(".")[1].replace(/-/g, "+").replace(/_/g, "/"))); return p.exp ? new Date(p.exp * 1000).toISOString() : null; } catch (e) { return null; } };
  const oylar = () => { const d = new Date(), y = d.getFullYear(), m = d.getMonth() + 1; return [m === 1 ? [y - 1, 12] : [y, m - 1], [y, m]]; };

  async function oyOl(t, y, m) {
    const items = [];
    for (let i = 0, jami = 1; i < jami && i < 100; i++) {
      const r = await fetch(API, { method: "POST", credentials: "include",
        headers: { "Content-Type": "application/json", "Accept": "application/json", "Authorization": "Bearer " + t },
        body: JSON.stringify({ pageIndex: i, pageSize: 100, filter: [{ key: "month", value: String(m) }, { key: "year", value: String(y) }] }) });
      if (r.status === 401 || r.status === 403) throw new Error("Kelajak edu sessiyasi tugagan — sahifani yangilab, qayta kiring");
      if (!r.ok) throw new Error("Kelajak edu javobi: " + r.status);
      const j = await r.json();
      (j.items || []).forEach(x => items.push({ id: x.id, fullName: x.fullName, pinfl: x.pinfl, extraActivityId: x.extraActivityId, extraActivityName: x.extraActivityName,
        spStudyFieldName: x.spStudyFieldName, spExtraActivityName: x.spExtraActivityName,
        dayAttendanceDTOs: (x.dayAttendanceDTOs || []).map(d => ({ attendanceStatus: d.attendanceStatus, markedAt: d.markedAt })) }));
      jami = j.pageTotal || 0;
    }
    return items;
  }

  let band = false;
  async function sinx(qolda) {
    if (band) return;
    const { holat } = await chrome.storage.local.get("holat");
    if (!qolda && holat && !holat.xato && Date.now() - new Date(holat.vaqt).getTime() < 5 * 60 * 1000) return;   // yaqinda yangilangan
    band = true;
    const yoz = h => chrome.storage.local.set({ holat: Object.assign({ vaqt: new Date().toISOString() }, h) });
    try {
      const t = token();
      if (!t) return yoz({ xato: "Kelajak edu'ga kirilmagan (OneID bilan kiring)" });
      if (tugash(t) && new Date(tugash(t)) < new Date()) return yoz({ xato: "Kelajak edu sessiyasi tugagan — qayta kiring" });
      const natija = [];
      for (const [y, m] of oylar()) {
        const items = await oyOl(t, y, m);
        const j = await chrome.runtime.sendMessage({ tur: "yukla", oy: `${y}-${String(m).padStart(2, "0")}`, items, tokenTugash: tugash(t) });
        if (!j || j.xato) throw new Error((j && j.xato) || "Saytga yuborib bo'lmadi");
        natija.push(j);
      }
      await yoz({ natija, tokenTugash: tugash(t) });
    } catch (e) { await yoz({ xato: e.message }); }
    finally { band = false; }
  }

  chrome.runtime.onMessage.addListener((x, s, javob) => { if (x && x.tur === "hozir") { sinx(true).then(() => javob(true)); return true; } });
  setTimeout(() => sinx(false), 5000);      // sahifa ochilgach (Kelajak edu o'zi yuklanib olsin)
  setInterval(() => sinx(false), ORALIQ);
})();
