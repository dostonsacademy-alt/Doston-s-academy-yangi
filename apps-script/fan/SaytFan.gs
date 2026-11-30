/*
 * ============================================================
 *  DOSTON ACADEMY — SAYT ↔ FAN JADVALI  (v1.0)
 *  HAR BIR FAN jadvalining (Matematika, Ingliz tili) Apps Script loyihasiga
 *  YANGI FAYL sifatida qo'shiladi: "SaytFan.gs". Fan kodini o'zgartirish shart emas.
 * ============================================================
 *  Nima uchun kerak: saytdan o'quvchi / guruh / test qo'shilganda Google "tahrir" triggerini
 *  ishga tushirmaydi. Moliya API shu yerga xabar beradi — guruh varaqlari 5–10 soniyada yangilanadi.
 *  Bu fayl bo'lmasa ham sayt ishlaydi, faqat guruh varaqlari soatlik yangilanishda (1 soatgacha) yangilanadi.
 * ------------------------------------------------------------
 *  O'RNATISH:
 *   1) Moliya da "saytSozlash" bajarilgan bo'lsin (u shu jadval Sozlamalariga SAYT_KALIT yozadi).
 *   2) Shu faylni qo'shing → Deploy → New deployment → Web app:
 *      Execute as: Me, Who has access: Anyone → Deploy.
 *   3) Funksiyalar ro'yxatidan "saytUlash" ni tanlab ▶ Run bosing (havolani Sozlamalarga yozadi).
 * ============================================================
 */
function doGet() {
  return ContentService.createTextOutput(JSON.stringify({ ok: true, fan: cfg_().FAN })).setMimeType(ContentService.MimeType.JSON);
}

function doPost(e) {
  const chiq = o => ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
  let q = {};
  try { q = JSON.parse(e && e.postData && e.postData.contents || "{}"); } catch (x) { return chiq({ ok: false }); }
  const kalit = String(cfg_().SAYT_KALIT || "").trim();
  if (!kalit || String(q.kalit || "") !== kalit) return chiq({ ok: false, xato: "kalit" });
  if (q.amal === "yangila") {
    // Javobni darhol qaytaramiz, yangilash 5 soniyadan keyin alohida ishlaydi (sayt kutib qolmasin)
    if (!ScriptApp.getProjectTriggers().some(t => t.getHandlerFunction() === "saytYangila")) {
      ScriptApp.newTrigger("saytYangila").timeBased().after(5000).create();
    }
    return chiq({ ok: true });
  }
  return chiq({ ok: false, xato: "amal" });
}

function saytYangila() {
  ScriptApp.getProjectTriggers().filter(t => t.getHandlerFunction() === "saytYangila").forEach(t => ScriptApp.deleteTrigger(t));
  const lock = LockService.getDocumentLock();
  if (!lock.tryLock(60000)) return;
  try { hammasiniYangila(true); } catch (e) { console.error(e && e.stack || e); }
  finally { lock.releaseLock(); }
}

// Deploy qilingandan keyin bir marta ▶ Run: web app havolasini Sozlamalarga yozadi (Moliya shundan o'qiydi)
function saytUlash() {
  const url = ScriptApp.getService().getUrl();
  if (!url) throw new Error("Avval Deploy → New deployment → Web app qiling, keyin qayta Run bosing.");
  sozYoz_("SAYT_URL", url, "Sayt shu havola orqali guruh varaqlarini yangilatadi (o'zi yoziladi)");
  console.log("✅ Ulandi: " + url);
}
