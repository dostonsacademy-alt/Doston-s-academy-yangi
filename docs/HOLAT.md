# Ish holati (davom ettirish uchun)

## Tayyor ✅
| Qism | Holat |
|---|---|
| Supabase baza (`supabase/migrations/` 0001–0015) | Yuklangan; Dashboard → Database → Migrations'da ko'rinadi |
| Moliya hisobi (FIFO, ulush, reestr, ketganlar zarari, oy yopish) | Eski Moliya v11.0 bilan solishtirildi — 162/162 mos |
| Ko'chirish (`supabase/kochirish/kochir.py`, `solishtir.py`) | 30.11.2026 Excel holati ko'chirilgan; qayta-qayta ishga tushirsa bo'ladi |
| Sayt (GitHub Pages: dostonsacademy-alt.github.io/Doston-s-academy-yangi) | Supabase'ga ulangan: login + PIN, barcha sahifalar, So'rovlar |
| Jurnal | O'tgan / ketganlar oxirida xira, izoh bilan; telefonda faqat belgilar |
| Mini App baza qismi (imzo, ro'yxat, tasdiq, xabar navbati) | Yuklangan, sinalgan (`tests/03_telegram.py`) |
| Mini App sahifasi (`mini/`, `js/mini.js`, `css/mini.css`) | Ro'yxatdan o'tish (telefon / login), ota-ona ko'rinishi (davomat, vazifa, testlar, to'lov, xabar sozlamalari), xodim — saytning o'zi (`mini_soro`, PIN'siz). Sinalgan (`tests/04_mini.py` + brauzer) |
| Botga kirish (0010–0011) | Faqat telefon raqami: xodim — sayt paroli bilan bir marta tasdiqlaydi; ota-ona — "Farzandingiz shumi?" → Ha → darhol ochiladi (sozlama: OTA_ONA_AVTO_TASDIQ); topilmasa — ismini yozadi, admin tasdiqlaydi. Sayt Telegram ichida ochilsa `mini/` ga o'tadi |
| Reestr davomat jadvali, ulush tafsiloti (0012) | Reestr → «Davomat jadvali»: o'tgan kunlarni ham o'zgartirish, pul o'zi qayta hisoblanadi; o'qituvchi puli — qaysi o'quvchining qaysi to'lovidan |
| Rollar (0013) | superadmin, o'qituvchi, **kassir** (faqat to'lov qabul qiladi: bugungi sana, Naqd/Karta/Click/Payme/O'tkazma). Admin o'zi ham o'qituvchi bo'lsa — menyuda «Admin / O'qituvchi» almashtirgichi |
| O'qituvchi logini, to'lov cheki (0014) | Admin o'zi ham dars bersa — Xodimlar → O'qituvchi → o'z ismi: alohida login (oqt_uchun). To'lov cheki ota-onaga har doim boradi |
| Reestr tarifi (0015) | Har o'quvchiga alohida (yozilishlar.reestr_tarif); bo'sh — umumiy 659 200; yangi qo'shilganlarga avtomatik 560 000 (REESTR_NARX_YANGI). Reestr → Davomat jadvali → ism → tarif |
| Reestr xabarlari, qo'ng'iroqcha (0037–0038) | Ertalab 07:00 — bugun Kelajak edu grafigida darsi bor reestr bolalar (soat, ism, telefon); kechqurun 19:00 dan keyingi birinchi Kelajak edu sinxronidan so'ng — kelmaganlar, belgilanmaganlar, ketma-ket 2+ kelmaganlar (sinxron bo'lmasa 23:00 da ogohlantirish bilan). Saytda: yuqorida 🔔 → «Xabarlar»; Telegram'ga ham. Kelajak edu sahifasida «1 / 14» bosilsa — kunma-kun keldi / kelmadi. **Oylik reja** — guruh dars kunlari bo'yicha (toq / juft: 13–14 dars); Kelajak edu har kuni dars qo'ysa ham hisobga shundan oshmaydi (kelajak_yozilish, kelajak_tg); reja to'lganda darhol «davomat to'ldi», kechqurun — «rejani to'ldira olmaydi». Sinov: `tests/09_reestr_xabar.sql` |
| Reja Kelajak edu bo'yicha (0039) | Oylik reja — Kelajak edu'dagi asosiy grafik (toq / juft) kunlari; boshqa kuni qo'yilgan qo'shimcha dars rejani oshirmaydi, unda kelsa boshdagi «kelmadi» o'rniga. Har kuni dars qo'yilsa — guruh dars kunlari bo'yicha. Yuklandi 02.12, reestr summalari qayta hisoblandi |
| Ketganlar qarzi, 4 kunlik xabarlar (0053) | Ketgan oyi kelgan darslariga mutanosib (KETGAN_HISOB_OYI = 2026-12). To'lanmagani: balans.avto_zarar / oylik_hisob.kut_zarar — qarz ham, zarar ham emas. Tasdiq: Qarzdorlar pastida yoki o'quvchi kartasida → tolovlar'ga «Zarar» yozuvi (zarar_oy bilan); qaytarish — shu yozuvni bekor qilish. Bildirishnomalar: bugun + 3 kun (BILDIRISHNOMA_KUN), tungi ishda tozalanadi. Noyabr qayta ochilsa ham noyabrda ketganlar eski qoida bilan (0) qoladi. Sinov: `tests/15_ketganlar.sql` |
| Davomat olindi / olinmadi (0054) | Oddiy o'quvchisi bor guruhda dars faqat ustoz kimnidir «Keldi» desa yoki «Hech kim kelmadi» ni bossa olingan (dars_otildi, darslar.davomat_olindi). Kelajak edu'dan tushgan reestr belgisi, vazifa yoki qo'yib olingan belgi yetarli emas; shu paytgacha hech kim «kelmadi» emas va dars belgilanmaganlar ro'yxatida turadi |
| Yopiq oy narxini tuzatish (0055) | Oyni yopish → «Narxlarni tuzatish» (`#/oynarx`) yoki o'quvchi kartasi → Moliya. Oy yopiqligicha qoladi, faqat tanlangan o'quvchilar qayta hisoblanadi; saqlashdan oldin farq ko'rinadi, PIN serverda shu amalning ichida tekshiriladi (`amal_pin`). Eski va yangi qiymat amallar_jurnali'da |
| Oyni qayta ochish, tez hisob (0056–0057) | Hamma summani qayta hisoblash bo'lib-bo'lib bajariladi (`hisob_navbat`, `sayt_hisobdavom`), chala qolsa cron «hisob-navbat» bir daqiqada tugatadi. Oyni ochish / yopish 8 soniyalik chegaraga urilmaydi |
| Guruh tarixini tuzatish (0058) | O'quvchi kartasi → «Guruh tarixi» → «Tuzatish»: sanalar va oraliqlar, saqlashdan oldin farq ko'rinadi. Shu amalda va oyni qayta ochishda har safar PIN |
| Yana uch amalda PIN (0059) | Oyni yopish, to'lovni bekor qilish (davlat partiyasi va zararni qaytarish ham), zararni tasdiqlash (birdan bir nechtasi va to'lov oynasidagi «Zarar» ham) — `amal_pin` shu funksiyalarning ichida. Ekranda umumiy oyna: `UI.pinTasdiq`. Bot va cron bu funksiyalarni chaqirmaydi |
| Filtr va joy saqlanadi (sayt v61) | `App.filtr` (js/app.js): har tarix yozuvi o'z filtri va joyini saqlaydi, menyudan kirilganda sahifaning oxirgi filtri turadi (sessionStorage, chiqishda o'chadi). «Filtrni tozalash» tugmasi. Kartadagi «orqaga» — kelingan ro'yxatga |
| Ustozga qo'shimcha haq (0060) | O'qituvchilar → «Qo'shimcha haq» yoki Hisobotlar → Xarajatlar → «Ustozga». `xarajatlar`ga `oqituvchi_id` bilan yoziladi: `ledger`da `qosh` bo'lib «Markaz berishi kerak»ga qo'shiladi, `foyda_oy`da shu oy xarajati (bir marta), kassada esa faqat oylik berilganda chiqim. Yopiq oyga yozish / bekor qilish — PIN bilan |
| Ustozlar hisobi dekabrdan (0061) | `OQT_HISOB_OYI` = 2026-12: `ledger`da oldingi oylar `chet` belgisi bilan ko'rinadi, «Markaz berishi kerak» qoldig'iga kirmaydi (noyabr oyligi berilgan, lekin yozilmagan). Oldingi oyga oylik yozilmaydi, qo'shimcha haq yozilsa faqat o'sha oy foydasidan ayiriladi. Foyda va o'quvchilar qarziga ta'siri yo'q |
| Ruxsatlar (0009) | anon faqat `mini_*` ni chaqiradi; xodim — sayt sahifalari va PIN; ichki funksiyalar (hisobla, oyni_yop, ledger...) faqat baza ichidan |
| Bayram bezaklari va jonzotlar (v66) | `js/bayram.js` sana bo'yicha o'zi yoqiladi (UTC+5); sayt uni kutmaydi (`async`, uslubini o'zi yuklaydi), birorta bezak fayli yuklanmasa sahifa bezaksiz ochiladi. 21-dekabrdan 18-yanvargacha bosh sahifada `js/qish.js`: kartalar ustida yig'iladigan qor (bosilsa to'kiladi; jadvalli kartada yo'q). Yil bo'yi bosh sahifada bitta jonzot, hammasi do'ppida: qishda pingvincha, bahorda quyoncha, yozda toshbaqacha, kuzda tipratikancha (`js/jonzot.js` — harakat, kiyim, ob-havo; `js/jonzot-<nomi>.js` — rasmi; `js/jonzot-joy.js` — shu saytdagi joyi). Sahifa ochilib bo'lgach yuklanadi, faqat shu faslniki. Ob-havo `js/obhavo.js` dan (`da:obhavo` hodisasi): 10 darajadan past — kurtka (`SOVUQ`), 28 va undan yuqori — ko'zoynak (`ISSIQ`), qor yog'sa qor kuraydi, yomg'irda soyabon; ob-havo noma'lum bo'lsa faslga qarab. Xotira va qadrlash kunlari (2–9-may) jonzot chiqmaydi. O'chirish: menyu pasti yoki Profil. Ota-onalar bo'limida qor va jonzot yo'q. Umumiy to'plam Kadrlar sayti bilan bir xil: jonzot.js va rasm fayllarini ikkala saytda birga o'zgartiring. Ortga qaytarish: fayllarni da2e0a3 (v65) holatidan bitta commit bilan qaytarish, bazaga tegilmaydi; faqat jonzot kerak bo'lmasa — `js/bayram.js` dagi `jonzot(k)` chaqiruvlari |
| Tezlik va yuklanish belgisi (v65, 0062) | Baza: `kelajak_kunlar` / `kelajak_son` plpgsql ga o'tkazildi (natija bir xil, `tests/23_kelajak_tez_son.sql`) — bosh sahifa, Guruhlar, Reestr, Foyda, Kelajak edu hisobi 3–8 barobar tez. Sayt: skriptlar `defer`, shrift kutilmaydi, oxirgi «men» javobi (`da_men`) bilan qobiq darhol chiziladi (faqat shu login va PIN muddati tugamagan bo'lsa), yangisi orqada keladi; PIN muddati o'tgani qurilmada ma'lum bo'lsa darhol so'raladi. sw.js: yangi versiya kodi oldindan olinadi, sahifa 1,5 soniyada kelmasa keshdan. Belgi: `#och` (ochilish), `.loading` (sahifa va oynalar), `#yuk` (yuqoridagi chiziq va «Saqlanmoqda…», `API.onKutish` → `UI.yuklanish`). O'qiydigan so'rov 30 soniyada to'xtaydi, yozadigani hech qachon uzilmaydi. Yangi o'qish so'rovi qo'shilsa — api.js dagi OQISH ro'yxatiga |
| Ob-havo (yuqori panel) | `js/obhavo.js`: Urganch tumani (41.557 / 60.591), manba MET Norway (kalitsiz, CC BY 4.0, manbasi oynada ko'rsatiladi). Brauzer to'g'ridan-to'g'ri so'raydi, faqat shu nuqta yuboriladi; javob brauzerda saqlanadi, Expires vaqtigacha qayta so'ralmaydi. Javob bo'lmasa yoki 6 soatdan eski bo'lsa — ko'rinmaydi. `mini/` da yo'q |

## Keyingi ishlar (tartib bilan)
1. ~~Telegram Mini App sahifasi~~ — tayyor.
2. **Botni sozlash** (foydalanuvchi qiladi): BotFather → Menu button / Web App URL `https://dostonsacademy-alt.github.io/Doston-s-academy-yangi/mini/`; bot tokenini Supabase **Vault**'ga (`telegram_bot_token`) — foydalanuvchi o'zi qo'yadi.
3. **Avtomatik xabarlar** (pg_cron): ota-onaga "bugun kelmadi", test natijasi, oylik hisobot, qarz eslatmasi;
   xodimlarga kunlik xulosa, ketma-ket 2 dars qoldirganlar, haftalik hisobot.
4. **Rasmli hisobotlar** — GitHub Actions: test natijasi, oylik hisobot, moliya yakuni (PNG → Telegram); logotiplar Drive'dan.
5. **Zaxira**: har kecha eksport (yopiq joyga).
6. **O'tish kuni**: jadvallardan oxirgi Excel → `kochir.py --yubor` → `solishtir.py`; eski Apps Script triggerlarini o'chirish.
7. **Keyinroq**: filiallar tanlovi, Kelajak edu.

## Eslatmalar
* 7 ta o'quvchining narxi Moliya'da yo'q edi (keyin qo'shiladi): M-1040, I-1122, I-1107, I-1108, I-1116, I-1012, I-1035.
* Murodbek guruhida noyabrda faqat 3 ta dars belgilangan (jadvalda ham shunday).
* Doston — superadmin va o'z guruhlarida o'qituvchi.
* SQL'ni men Supabase Management API orqali joylayman (`supabase/sql_yubor.py`); har yangi migratsiyani
  `supabase_migrations.schema_migrations` ga ham yozib qo'yaman.
* Xodimlarning Telegram ID'lari eski jadvaldan ko'chgan — ular Mini App'ni ochishi bilan darhol o'z bo'limiga kiradi.
* M-1038 va I-1110 — telefoni bir xil, ismi biroz farq qiladi: bitta bola bo'lsa, birlashtirish kerak.
