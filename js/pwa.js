/* Saytni ilova qilib o'rnatish (PWA): service worker, «Ilovani o'rnatish» tugmasi, iPhone yo'riqnomasi,
   yangi versiya haqida xabar, internet yo'qligi haqida xabar.
   Tugmalar `.pwa-ornat` klassi bilan istalgan joyda turadi — o'rnatish mumkin bo'lganda <html class="pwa-mumkin"> orqali ko'rinadi. */
(function () {
  const H = document.documentElement;
  const standalone = () => matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
  const ios = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
  let taklif = null;   // brauzerning o'rnatish oynasi (Chrome, Edge, Android)

  const holat = () => H.classList.toggle("pwa-mumkin", !standalone() && (!!taklif || ios));
  if (standalone()) H.classList.add("pwa-ilova");

  window.addEventListener("beforeinstallprompt", e => { e.preventDefault(); taklif = e; holat(); });
  window.addEventListener("appinstalled", () => { taklif = null; holat(); UI.toast("Ilova o'rnatildi — endi uni ish stolidan / menyudan ochishingiz mumkin", "ok"); });
  holat();

  function iosYoriq() {
    UI.modal({ sarl: "iPhone / iPad ga o'rnatish", html: `<ol style="margin:0;padding-left:20px;line-height:1.9">
        <li><b>Safari</b> brauzerida oching (Chrome emas)</li>
        <li>Pastdagi <b>«Ulashish»</b> tugmasini bosing <span style="font-size:18px">⎋</span> (kvadrat ichida yuqoriga strelka)</li>
        <li><b>«Ekranga qo'shish»</b> (Add to Home Screen) ni tanlang</li>
        <li><b>«Qo'shish»</b> ni bosing — ekranda «Doston Academy» belgisi paydo bo'ladi</li></ol>`,
      tugmalar: [{ matn: "Tushunarli", cls: "pri" }] });
  }

  async function ornat() {
    if (taklif) {
      taklif.prompt();
      const { outcome } = await taklif.userChoice;
      if (outcome === "accepted") taklif = null;
      holat();
    } else if (ios) iosYoriq();
  }
  document.addEventListener("click", e => {
    const b = e.target.closest(".pwa-ornat");
    if (!b) return;
    e.preventDefault();
    ornat();
  });

  // ------------------------------------------------------------ Internet yo'q
  function tarmoq() {
    let b = document.getElementById("oflayn");
    if (navigator.onLine) { if (b) b.remove(); return; }
    if (b) return;
    b = document.createElement("div");
    b.id = "oflayn"; b.className = "oflayn";
    b.textContent = "Internet yo'q — ma'lumotlar saqlanmaydi va yangilanmaydi. Ulanish tiklanishini kuting.";
    document.documentElement.appendChild(b);
  }
  window.addEventListener("online", () => { tarmoq(); UI.toast("Internet tiklandi", "ok"); });
  window.addEventListener("offline", tarmoq);
  if (!navigator.onLine) document.addEventListener("DOMContentLoaded", tarmoq);

  // ------------------------------------------------------------ Service worker va yangi versiya
  if (!("serviceWorker" in navigator) || location.protocol === "file:") return;
  let qaytaYuklash = false;
  function yangiBor(sw) {
    if (document.getElementById("yangiVer")) return;
    const b = document.createElement("div");
    b.id = "yangiVer"; b.className = "yangiver";
    b.innerHTML = `<span>Saytning yangi versiyasi tayyor</span><button class="btn pri sm" type="button">Yangilash</button><button class="ibtn" type="button" aria-label="Keyinroq">${UI.ic("x")}</button>`;
    b.querySelector(".btn").onclick = () => { qaytaYuklash = true; sw.postMessage("yangila"); };
    b.querySelector(".ibtn").onclick = () => b.remove();
    document.documentElement.appendChild(b);
  }
  navigator.serviceWorker.addEventListener("controllerchange", () => { if (qaytaYuklash) location.reload(); });
  // Sahifa keshdan ochilgan, lekin sayt hozir yopiq ekan (sw.js): yopiq sahifaga o'tamiz
  navigator.serviceWorker.addEventListener("message", e => { if (e.data === "tamir") location.reload(); });
  window.addEventListener("load", async () => {
    try {
      const reg = await navigator.serviceWorker.register("sw.js");
      if (reg.waiting && navigator.serviceWorker.controller) yangiBor(reg.waiting);
      reg.addEventListener("updatefound", () => {
        const sw = reg.installing;
        if (!sw) return;
        sw.addEventListener("statechange", () => { if (sw.state === "installed" && navigator.serviceWorker.controller) yangiBor(sw); });
      });
      // Uzoq ochiq turgan oynada ham yangilanishni tekshirish
      const tekshir = () => reg.update().catch(() => {});
      setInterval(tekshir, 30 * 60000);
      document.addEventListener("visibilitychange", () => { if (document.visibilityState === "visible") tekshir(); });
    } catch (_) { /* SW ishlamasa — sayt odatdagidek ishlaydi */ }
  });

  window.PWA = { ornat, standalone };
})();
