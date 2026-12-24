# Kamchiliklar va tavsiyalar

## 🟢 To'liq tekshiruv (24.12) — baza 52-qism, sayt v55
Tuzatildi (sinovlar: `supabase/tests/14_tuzatishlar.sql` va brauzer). **Jonli bazaga 52-qism yurgizilmaguncha baza qismi ishlamaydi.**
* Kelajak edu bo'sh javob bersa oy davomati va reestr puli o'chib ketardi — endi rad etiladi.
* Aralash guruhda Kelajak belgisi darsni «o'tilgan» qilib, oddiy bolalar ota-onasiga yolg'on «bugun kelmadi» ketardi.
* Internet uzilib qayta bosilsa to'lov / oylik / xarajat / davlat to'lovi ikki marta yozilardi — endi bir marta (`amalKalit`).
* Summa vergul bilan (200,000) yozilsa qarz 0 bo'lib qolardi — barcha summa maydonlari bitta qoida bilan o'qiladi (`UI.pul`).
* PIN xeshi saytdan o'qilardi; 5 xatodan keyin ham to'g'ri PIN o'tardi.
* Jurnal: internet uzilsa belgilar yo'qolardi — endi saqlab turib, o'zi qayta yuboradi; ilova fonga ketsa darhol yozadi.
* Guruh kunlari oy o'rtasida o'zgarsa o'tgan kunlarga soxta dars yaratilardi. Moliyada boshqa maydon saqlansa keyingi oyga yozilgan narx o'chardi.
* Reestr: hali kelmagan darslar ota-onaga «kelmadi» ko'rinardi; vazifa belgisi davomat manbasini buzardi; kelgusi darslarga belgi yozilardi.
* Davomat % belgilanmagan darslarni hisoblamasdi; kelgusi sanali to'lov qabul qilinardi; o'qituvchisiz guruh puli hisobot jamisida yo'q edi.

Jonli baza tekshiruvi (24.12, faqat o'qib):
* Jonli funksiyalar, jadvallar, ruxsatlar va cron 0001–0051 bilan bir xil. Pul yozuvlari butun: taqsimot, balans va oylik hisob bir-biriga mos.
* Kelajak edu ba'zan chala ro'yxat beradi (masalan 44 o'rniga 16 qator, 04, 07, 10, 11-dekabr) va 03.12 da 3 marta bo'sh javob berdi —
  endi ikkalasi ham to'liq ma'lumotni o'chirmaydi (chala javob 2 soat uzluksiz takrorlansa — qabul qilinadi).
* Markaz telefoni bazada bitta ortiqcha raqam bilan turibdi — endi sozlamalarda tekshiriladi. Jurnalga PIN xeshi yozilmaydi.
* K1: Fizika davomati endi kelyapti (4 bola); faol reestr o'quvchilarning hammasi Kelajak edu bilan moslangan.
* Bu fayl ochiq repoda — o'quvchilar ismi o'rniga kod yoziladi.

Ochiq:
* K1 (quyida) — qolgan qismi (qatorlar qaysi guruhniki) Kelajak edu Guruhlar ma'lumotisiz aniqlanmaydi.
* Qaror kerak: guruh o'qituvchisi oy o'rtasida almashsa butun oy ulushi yangi o'qituvchiga o'tadi, saytdagi yozuv esa «keyingi oylar» deydi.
* Bot Telegram javobini tekshirmaydi — yetib bormagan xabar ham «yuborildi» bo'lib qoladi.
* Noto'g'ri yozilgan oylikni saytda bekor qilib bo'lmaydi.

## 🔴 Kelajak edu — navbatdagi tuzatish (03.12)

### K1. Davomat API to'garakni noto'g'ri beradi — bir fandagi guruhlar bo'linib, Fizika yo'qoladi
* Kuzatildi (dekabr):
  * **1-bola** (Kelajak edu'da: Yosh matematiklar + Fizika kursi) — `GetAllStudentAttendances` 2 qator beradi,
    **ikkalasi ham «Yosh matemtatiklar»** (Se-Pay-Sha va Du-Chor-Ju). Fizika umuman kelmaydi.
    Kelajak edu → Guruhlar → Fizika: u **3-guruhda** («Fizika kursi», Chor-Ju-Du 17:30, 2 o'quvchi) — demak Du-Chor-Ju qatori aslida Fizika.
    Noyabrda 5 qator (3 YM + 2 Fizika) kelgan edi.
  * **2-bola** — 4 qator: YM ×2 + Rus tili ×2 (Se-Pay-Sha / Du-Chor-Ju). Bir xil kunli qatorlarning davomati **aynan bir xil**
    → API bolaning guruhlarini to'garaklariga ko'paytirib (2 × 2) beradi.
  * Shu sabab saytda bir fan 2–3 qatorga bo'linadi («kunlar bo'yicha»), reestr xabarlarida bir bola ikki marta chiqadi
    (aka-uka ikki bola — Rus tili ham, YM ham).
* Sabab (bizda): kengaytma (`kengaytma/ichki.js`) `studentGroupId` ni olmaydi; `kelajak_yukla` to'garakni qatordagi `extraActivityId` dan oladi —
  u esa ishonchsiz.
* Tuzatish rejasi:
  1. Kengaytma Kelajak edu **Guruhlar** ro'yxatini (guruh → to'garak → dars kunlari → vaqt) va har guruh **o'quvchilarini** ham oladi
     (sahifa: `kelajak.uzedu.uz/admin/group?first=0&rows=10&extraActivityId=…`; ichki so'rov nomlari — foydalanuvchidan DevTools rasmi kutilmoqda).
     Davomat qatoridagi `studentGroupId` ham yuboriladi.
  2. Baza: `kelajak_guruh` (id, togarak_id, kunlar, vaqt), `kelajak_guruh_oquvchi` (guruh_id, pinfl). Davomat qatori → bolaning guruhi
     (`studentGroupId`, bo'lmasa kunlar bo'yicha) → to'garak guruhdan olinadi.
  3. Bir xil (bola, guruh) nusxalari tashlanadi; **bir to'garakda 2–3 guruh bo'lsa — saytda bitta qator** (jamlanadi).
     ✅ 03.12 qilindi (sayt v50): Kelajak edu sahifasida bir to'garak — bitta qator; kelgan kunlar bir martadan, reja (13 / 14) dan oshmaydi.
     Alohida ko'rinadi faqat admin kunlar bo'yicha har xil fanimizga biriktirgan bo'lsa. Pul (kelajak_yozilish) oldindan shunday edi.
     Hali ochiq: Fizika (1-bola, 3-guruh Du-Chor-Ju) davomat API'sida umuman kelmaydi. 03.12 tekshiruv: shu guruhdagi yana bir bolada ham yo'q,
     boshqa Fizika guruhlaridagi bolalarda (ikki bola) — bor (davomat olingan). Taxmin: Kelajak edu guruhni
     davomat olingandan keyingina beradi. **Kutilmoqda**: 3-guruhda davomat olingach chiqmasa — guruhlar ro'yxatini olish (K1, 1–2-band).
  4. Bizda yo'q to'garak (Fizika) — «Fanga qo'shish» taklifi.

### ✅ K2. Reestr kechki xabari qotib qoladi — tuzatildi 03.12 (43-qism, sayt v50)
* Endi: ogohlantirish bilan yozilgan kechki xabar keyingi Kelajak edu sinxronida (o'sha kun 19:00 dan keyin, oxirgi 7 kun) qayta hisoblanadi —
  eskisi almashtiriladi («Reestr: 02.12 — … · yangilandi»), ogohlantirish o'rniga yashil «qayta hisoblandi» belgisi, Telegram'ga 🔄 bilan.
  Saytda «Bugun kelmadi» o'rniga «02.12 kuni kelmadi». 02.12 xabari qo'lda yangilandi: 11/16 → 14/21, kelmadi 5 → 7. Sinov: `tests/09_reestr_xabar.sql`.
* Kuzatildi: 02.12 23:01 xabari — «Kelajak edu kechqurun yangilanmadi (oxirgi: 02.12 18:17)». 03.12 10:28 da Kelajak edu yangilandi,
  lekin xabar (Bugun kelmadi — 5 ta, Ketma-ket 2+ kelmagan — 13 ta) o'sha eski ma'lumot bilan qolgan.
* Sabab: `reestr_kechki` (37-qism) 23:00 da sinxron bo'lmasa oxirgi ma'lumot bilan bir marta yozadi; keyingi sinxronda qayta ko'rilmaydi.
* Tuzatish: ogohlantirish bilan yozilgan kechki xabar — keyingi Kelajak edu sinxronidan so'ng (`kelajak_yukla` oxirida) **o'sha kun uchun qayta
  hisoblanib, xabar yangilansin** (yangi bildirishnoma emas — eskisi almashtiriladi, ogohlantirish olib tashlanadi; Telegram'ga «yangilandi» qisqa xabari).
  «Bugun kelmadi» sarlavhasida sana ko'rsatilsin (ertasi kuni ko'rilganda «bugun» chalkashtirmasin).
  Ketma-ket ro'yxatida K1 tuzatilgach takrorlar (bitta bola ikki to'garakda) yo'qoladi.


## Qolgan ishlar (01.12 kechqurun holati)
1. ✅ **Telegram bot** (33–34-qism): xodim qismi olib tashlandi — botda faqat bildirishnomalar (ish saytda).
   Har kuni 20:00 — ota-onaga «bugun kelmadi» va test natijasi, o'qituvchiga guruhlari xulosasi (ketma-ket 2 dars qoldirganlar), adminga kun xulosasi;
   10:00 — qarz eslatmasi (`BOT_QARZ_KUNLARI` kunlari), oyning 1-sanasida o'tgan oy hisoboti; ota-ona ulanish so'rovi — adminga darhol.
   Keyinroq: rasmli hisobotlar.
2. ✅ **Saytni ilova qilib o'rnatish** (PWA): «Ilovani o'rnatish» tugmasi (kirish oynasi va menyu pastida), iPhone yo'riqnomasi,
   o'z oynasida ochiladi, internet uzilsa xabar chiqadi, yangi versiya chiqsa «Yangilash» taklifi. Keyin: o'z domeni.
   ⚙️ Har yangilashda `index.html`, `mini/index.html` dagi `?v=` va `sw.js` dagi `VERSIYA` birga oshiriladi.
3. ✅ **Haftalik zaxira** (35–36-qism): har yakshanba 22:00 — barcha jadvallar `.json.gz` fayl bo'lib superadminning Telegram'iga;
   Sozlamalar → «Zaxira nusxa»: «Hozir yuborish», «Kompyuterga yuklab olish». Tiklash — `docs/ZAXIRA.md`.
   Kechki bot xabarlari soati endi Sozlamalardagi «Kechki xabarlar soati» (BOT_KUNLIK_SOAT, hozir 20) bo'yicha.
4. 🟡 **Ma'lumotlar**: 2 ta reestr bolada JSHSHIR yo'q (13/15 yozilgan); 2 ta o'quvchida narx yo'q; 30 ta o'quvchida ota-ona telefoni yo'q
   (ota-ona botga raqam bilan ulana olmaydi); M-1038 / I-1110 — bitta bola bo'lsa birlashtirish (formada JSHSHIR orqali).
5. 🟡 **Noyabrni yopish**: Kelajak edu'da bolalarni fanlarga biriktirish → davlat to'lovini yozish → «Oyni yopish».
6. 🟡 **Asosiy kompyuter**: Kelajak edu kengaytmasini o'rnatish + yangi kalit.
7. 🟡 **O'tish kuni**: eski Google jadvallar va Apps Script triggerlarini o'chirish (sayt allaqachon Supabase'da ishlayapti) — tasdiqlash kerak.
8. ⚪ README eskirgan; eski repo (`Tillabolaijarabook/doston-academy`) — arxivlash.
9. ⚪ Keyinroq: filiallar tanlovi, Kelajak edu'ni kompyutersiz (server) olish — token 12 soat, hozircha mumkin emas; Supabase maslahatchisi kichik eslatmalari.
10. ⚪ Hal bo'ldi / kerak emas: «oy yopishda reestr dars sonini so'rash» va «12/13» savollari — Kelajak edu umumiy darslarni o'zi beradi;
    reestr jadvalidagi «Davomat %» — dekabrdan Kelajak edu sonlari.


## 01.12 da bajarildi
* ✅ Bot tokeni (Vault nomi).
* ✅ Ketib-qaytganlar hisobi (I-1058, I-1076, I-1051, M-1016).
* ✅ Zarar yopilgan oyda har qayta hisoblashda ustma-ust qo'shilardi (I-1067 noyabr: 200 000 → keyingi kecha 400 000 bo'lardi).
* ✅ Oyni yopish — faqat admin tasdig'i bilan; yopilgan oyga tegishli davomat, test, narx, a'zolik, to'lov sanasi, xarajat o'zgarmaydi.
* ✅ Yuqorida oy tanlovi — barcha sahifalar tanlangan oyni ko'rsatadi; yopilgan oy — faqat ko'rish.
* ✅ Hisobotlar → «Foyda va zarar»: kutilma / amalda, o'qituvchi ulushi, xarajatlar (yangi), kassa oqimi.
* ✅ Reestr: summa = tarif × keldi ÷ min(darslar, 13) (`REESTR_DARS_SONI`); to'liq oy — to'liq tarif (oldin 659 000 chiqardi).

## Navbatda (01.12 qarorlari)
* ✅ (18-qism) O'qituvchi ulushi — to'lov qaysi oy uchun bo'lsa o'sha oyga (kech to'lansa ham). Reestr: har oy uchun dars soni (`reestr_oy`), Reestr sahifasida o'zgartiriladi.
* 🔴 **Oy yopilayotganda** «Reestr uchun shu oy necha dars (Kelajak edu bo'yicha)?» deb so'ralsin — javob `reestr_oy` ga yoziladi, keyin oy yopiladi.
* 🔴 **Ochiq savol — reestr formulasi** (Kelajak edu'da 13 dars, bizda 12 yoki 14 o'tilgan):
  A) qoldirganga qarab: tarif × (N − qoldirgan) ÷ N — bizdagi hamma darsga kelgan bo'lsa to'liq;
  B) davomat foizi: tarif × keldi ÷ bizdagi darslar;
  C) hozirgisi: tarif × min(keldi, N) ÷ N (12 dan 12 → 12/13).
  Hozir C ishlayapti. Noyabr: 12 darsli guruhlardagi 6 o'quvchi 659 200 → 608 000.
* 🔴 **Kelajak edu ulash** — uzdavomat usuli (Chrome kengaytmasi token beradi, server davomatni o'zi tortadi). Reja pastda, «Kelajak edu» bo'limida.
* 🔴 **JSHSHIR**: o'quvchi reestr qilinganda JSHSHIR (14 raqam) so'ralsin — bazada shu orqali aniqlanadi (`reestr_malumot`).
* 🔴 **Kelajak edu** ulangach reestr davomati u yerdan avtomatik olinadi, qo'lda belgilanmaydi (faqat reestr o'quvchilar).
* 🟡 Reestr jadvalida «Davomat %» — hozir o'tgan darslarga nisbatan (1 darsdan 1 ta → 100%). Savol: 13 ga nisbatan ko'rsatilsinmi?
* 🟡 Reestr: oyda 12 ta dars bo'lsa — 12 ga bo'linadi (to'liq qatnashsa to'liq tarif). Tasdiqlash kerak: davlat 12/13 to'laydimi?

Holat: 01.12.2026. Belgilar: ✅ tuzatildi · 🔴 muhim · 🟡 o'rtacha · ⚪ kichik / keyinroq.

## ✅ 1. Telegram bot — «Bot hali sozlanmagan (Vault: telegram_bot_token)»
* Sabab: Vault'dagi kalitning nomi `telegram_bot_token` emas edi (nom maydoniga token yozilgan).
* Tuzatildi (01.12): to'g'ri nom bilan qayta qo'yildi. Tekshirildi: getMe ok, menyu tugmasi → sayt → `mini/`, imzo tekshiruvi ishlaydi.
* ⚪ Hozirgi bot vaqtinchalik (`@asasdassddasd_bot`). Doimiy bot ochilsa — faqat Vault'dagi tokenni almashtirish kifoya.

## ✅ 0. Ketib, qaytib kelgan o'quvchilar — noyabr hisobi 0 (I-1058 va yana 5 kishi) — tuzatildi 01.12 (0016)
* Sabab: guruh tarixida «ketdi» yozuvi bor, keyin o'sha/boshqa guruhga qaytgan. `hisobla()` «ketgan oyi — 0» qoidasini
  oxirgi «ketdi» bo'yicha qo'llaydi — qaytib kelganini hisobga olmaydi.
* Ta'sir (noyabr hozir 0): I-1058 (7-guruh, 01–03.11 ketdi → 03.11 qaytdi, to'lagan 200 000 dekabrga o'tib ketgan,
  o'qituvchi noyabr ulushida yo'q); I-1076; M-1016; I-1051;
  I-1035, I-1116 (narxi yo'q).
* Tuzatish: «ketgan oyi — 0» faqat **qaytib kelmagan** bo'lsa; qaytgan bo'lsa — darslar soniga mutanosib.
  Kutilgan noyabr: I-1058 200 000 (to'langan), I-1076 ~230 000, I-1051 ~130 000, M-1016 ~130 000.
* Noyabr yopilgan — qayta ochish kerak (4-band bilan birga).

## 🔴 2. Bot — faqat ota-onalar uchun (yangi qaror, 01.12)
* Qaror: admin, o'qituvchi, kassir **hamma ishni saytda** qiladi. Botda xodim bo'limi kerak emas.
* Qilish kerak:
  * Mini App'dan xodim yo'lini olib tashlash: «login bilan kirish», `mini_xodim_tasdiq`, `mini_soro` (xodim sahifalari),
    `mini_sorovlar` / `mini_sorov_hal` (botdan tasdiqlash), ota-ona/xodim almashtirgichi.
  * Botda xodim raqami yuborilsa — «Xodimlar saytdan foydalanadi: <havola>» degan xabar.
  * Ota-ona so'rovlarini tasdiqlash — faqat saytda (Bildirishnomalar / So'rovlar).
  * **Qaror (01.12)**: xodim botda ro'yxatdan o'tsa (raqam bilan) — unga **barcha bildirishnomalar** keladi
    (kunlik xulosa, kelmaganlar, oylik berildi, to'lovlar...). Keyin — hisobotlar va boshqalar.
  * Baza: tegishli `mini_*` funksiyalarini yopish, sinovlarni (`tests/04_mini.py`) yangilash.

## 🔴 3. Saytni ilova qilib o'rnatish (kompyuter va telefon) — PWA
* **Qaror (01.12)**: rentbooks kabi — brauzerdan «O'rnatish», alohida oynada ochiladi. Keyin o'z domeni olinadi —
  hamma narsa (sayt, Mini App, bot havolalari) domenga ko'chiriladi.
* Hozir: `manifest.webmanifest` bor, lekin **service worker yo'q**, ikonka faqat SVG → Chrome/Edge «O'rnatish» tugmasini
  ishonchli ko'rsatmaydi, internet uzilsa oq sahifa.
* Qilish kerak:
  * `sw.js` (service worker): sayt fayllarini keshlash, internet bo'lmasa — oxirgi ma'lumot (kesh allaqachon bor) yoki «Internet yo'q» ekrani.
  * PNG ikonkalar 192 / 512 (+ maskable), `apple-touch-icon` (iPhone), `id`, `scope`, `description`, `shortcuts`
    (Davomat, To'lov qabul qilish).
  * Saytda «📥 Ilovani o'rnatish» tugmasi (`beforeinstallprompt`), iPhone uchun ko'rsatma («Ulashish → Bosh ekranga»).
  * Yangi versiya chiqsa — «Yangilash» xabari (eski kesh qolib ketmasin).
  * Sessiya: hozir Supabase sessiyasi muddatsiz (yangilanib turadi) + PIN har 60 daqiqada — «istalgan paytda kirish» uchun mos.

## ✅ 4. Oy avtomatik yopilishi juda erta — tuzatildi 01.12 (0016: admin yopadi, qulf, «Oyni yopish» sahifasi, noyabr qayta ochildi)
* `kunlik_ish()` (har kuni 00:05 Toshkent) o'tgan oyni **1-sana kechasi** yopadi. Noyabr 01.12 00:05 da yopildi,
  o'qituvchilar 00:35 gacha davomat belgilagan. Yopilgan oyda reestr davomati o'zgarsa ham puli qayta hisoblanmaydi.
* Murodbek guruhida noyabrning 12 darsidan **8 tasida birorta belgi yo'q** — noyabr yopilib bo'lgan.
* **Qaror (01.12)**: avtomatik yopish yo'q — **admin tasdiqlaydi**. Yangi oy boshlanganda «Diqqat talab qiladi»ga bildirish:
  «Noyabr hali yopilmagan» + oy yopish nima ekanligi tushuntirishi; yopishdan oldin ogohlantirish
  («yopilgandan keyin summa, davomat va to'lov taqsimoti o'zgarmaydi»). Yopilgan oy — ogohlantirish belgisi bilan.

## 🔴 5. Zaxira (backup) yo'q
* Ma'lumot allaqachon jonli kiritilmoqda (davomat, to'lovlar), bepul rejada Supabase zaxira bermaydi.
* **Qaror (01.12)**: **haftasiga bir marta** to'liq zaxira → fayl adminning Telegram botiga yuboriladi.

## 🟡 6. Ma'lumotlar
* 4 ta faol o'quvchida narx yo'q: M-1040, I-1122, I-1116, I-1035 (oldin 7 ta edi).
* 29 ta faol o'quvchida ota-ona telefoni yo'q → ota-ona botga raqam bilan ulana olmaydi (ism yozib, admin tasdig'i bilan bo'ladi).
  Ko'pi: 1-guruh (7), 7-guruh (5), Diyorbek (4).
* M-1038 va I-1110 — telefon bir xil: bitta bola bo'lsa birlashtirish.
  (Qolgan bir xil telefonlilar — aka-uka/opa-singil, to'g'ri.)

## 🟡 7. README va eski repo
* README hali Google Sheets / Apps Script tizimini tasvirlaydi — Supabase tuzilmasiga moslab qayta yozish.
* `Tillabolaijarabook/doston-academy` — eski repo; «yangisi — …» yozuvi qo'yib arxivlash. `apps-script/` — o'tish kunidan keyin olib tashlash.

## ⚪ 8. Texnik (Supabase maslahatchisi)
* Xavfsizlik joyida: ro'yxatdan o'tish yopiq, barcha jadvallarda RLS, saytdan faqat o'qish + RPC.
* Kichik: 21 funksiyada `search_path` belgilanmagan; `pg_net` public sxemada; RLS siyosatlarini birlashtirish
  (14 jadvalda 2 tadan SELECT siyosati) va 21 ta indekssiz tashqi kalit — hozirgi hajmda sezilmaydi.

## ⚪ 9. Hali qilinmagan (HOLAT.md «Keyingi ishlar»)
* Avtomatik xabarlar ota-onaga (kelmadi, test, oylik hisobot, qarz eslatmasi).
* Rasmli hisobotlar (GitHub Actions).
* O'tish kuni, filiallar tanlovi, Kelajak edu.

## Kelajak edu ulash rejasi (uzdavomat usuli, 01.12)
1. **Chrome kengaytmasi** (o'zimizniki): admin kelajak.uzedu.uz/admin ga OneID bilan kiradi → kengaytma belgisini bosadi → saytdan olingan
   bir martalik **ulash kodi** (30 daqiqa) kiritiladi → kengaytma kelajak sahifasidagi kirish tokenini bizning serverga (Supabase Edge Function) yuboradi.
   Parol ko'rinmaydi va yuborilmaydi; token bazada shifrlangan holda (Vault) saqlanadi.
2. **Sinxronlash** (Edge Function + pg_cron): dars vaqtida har 3–5 daqiqada, kechasi to'liq — to'garaklar, o'quvchilar (JSHSHIR bilan), davomat.
3. **Moslash**: o'quvchi — JSHSHIR bo'yicha (shuning uchun reestrda JSHSHIR majburiy), guruh — to'garak kodi bo'yicha.
   Davomat `reestr_davomat_tashqi` ga, reestr puli shundan hisoblanadi; oydagi dars soni (13) ham shu yerdan keladi.
4. **Hisobot**: «Kelajak edu vs sayt» farqlari.
* Kerak: kelajak.uzedu.uz ichki API so'rovlari (DevTools → Network yozuvi, tokenlarsiz), token qancha amal qilishi, Kelajak edu foydalanish qoidalari.

### Kelajak edu «Davomat» hisoboti (kelajak.uzedu.uz/admin/reports/report-attendance, 01.12 ko'rildi)
* Ustunlar: F.I.O, hujjat raqami, **JSHSHIR**, tug'ilgan kun, yoshi, **to'garak nomi**, yo'nalishi, turi, **umumiy darslar soni** (to'garakka qarab 12 yoki 13),
  **o'tilgan darslar**, **kelgan**, **kelmagan**; oy tanlanadi; **Excel'ga yuklab olish** tugmasi bor.
* Bitta o'quvchi bir to'garakda bir necha qatorda bo'lishi mumkin (har xil guruh / davr) — qanday qo'shilishini aniqlash kerak.
* **Tezkor yo'l (token kerak emas):** oy oxirida admin shu Excel'ni yuklab, saytga beradi → JSHSHIR bo'yicha moslanadi →
  reestr puli Kelajak edu'dagi «kelgan ÷ umumiy darslar» bo'yicha. Kengaytma (avtomatik) — keyingi bosqich.
* Haqiqiy fayl va undagi shaxsiy ma'lumotlar repoga qo'yilmaydi.
* **Aniqlandi (01.12):** «Umumiy darslar soni»ni Kelajak edu'dagi **dars jadvali** belgilaydi — to'garak va oyga qarab o'zgaradi
  (noyabr: 12 / 13, dekabr: 14 ham bor). Demak reestr maxraji = Kelajak edu'dagi umumiy darslar (har o'quvchi / to'garak / oy uchun),
  yagona «13» emas. Hozircha vaqtincha: `reestr_oy` (oy bo'yicha, standart 13) — ulangach Kelajak edu raqami bilan almashtiriladi.
* **Aniqlandi:** Kelajak edu'da «Ingliz tili» yo'q — ingliz tili o'quvchilari boshqa fan/to'garak nomi bilan yozilgan
  (masalan «Rus tili kursi»). To'garak ↔ bizdagi fan/guruh moslash jadvali kerak — keyin hal qilinadi.
* Kelajak edu ichki so'rovi: **GetAllStudentAttendances** (XHR) — davomat ro'yxati shundan keladi. URL, parametrlar va javob tuzilmasi kutilmoqda.

### Kelajak edu API (01.12, DevTools orqali ko'rildi)
* `POST https://kelajak.uzedu.uz/api/Attendance/GetAllStudentAttendances`
  so'rov: `{"pageIndex":0,"pageSize":10,"filter":[{"key":"month","value":"12"},{"key":"year","value":"2026"}]}`
  javob: `{pageIndex, pageSize, total, filteredTotal, pageTotal, items:[...]}`
* `items[]` maydonlari: `id`, `fullName`, **`pinfl`** (JSHSHIR), `metricSN` (hujjat), `age`, `birthDate`, `institutionId`, `institutionName`, `inn`,
  `regionId/Name`, `districtId/Name`, `studentGroupId`, **`extraActivityId`** / **`extraActivityName`** (to'garak), `spStudyFieldId/Name`,
  `spExtraActivityTypeId/Name`, **`dayAttendanceDTOs`**: `[{attendanceStatus, markedAt}]` — oyning har kuni.
* `attendanceStatus` (taxmin, tasdiqlash kerak): 2 — keldi, 3 — dars bor (hali o'tilmagan), 4 — dars yo'q, 1 — kelmadi (?).
  Tekshiruv: Se/Pay/Sha guruhida dekabr — 14 dars = Kelajak edu'dagi «umumiy darslar 14».
* Kirish: Request headers'da Authorization ko'rinmadi, javobda `Access-Control-Allow-Credentials: true` — sessiya **cookie** orqali bo'lishi mumkin.
* Reja (tavsiya): **kengaytma brauzerning o'zida sinxronlaydi** — kelajak sahifasi ochiq bo'lsa, shu sessiya bilan davomatni olib,
  bizning Supabase'ga yuboradi. Token / cookie brauzerdan chiqmaydi; chet el serveri Kelajak edu'ga ulanishi shart emas.
