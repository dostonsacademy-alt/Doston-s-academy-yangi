# Kamchiliklar va tavsiyalar (navbat bilan tuzatiladi)

Holat: 01.12.2026. Belgilar: ✅ tuzatildi · 🔴 muhim · 🟡 o'rtacha · ⚪ kichik / keyinroq.

## ✅ 1. Telegram bot — «Bot hali sozlanmagan (Vault: telegram_bot_token)»
* Sabab: Vault'dagi kalitning nomi `telegram_bot_token` emas edi (nom maydoniga token yozilgan).
* Tuzatildi (01.12): to'g'ri nom bilan qayta qo'yildi. Tekshirildi: getMe ok, menyu tugmasi → sayt → `mini/`, imzo tekshiruvi ishlaydi.
* ⚪ Hozirgi bot vaqtinchalik (`@asasdassddasd_bot`). Doimiy bot ochilsa — faqat Vault'dagi tokenni almashtirish kifoya.

## 🔴 2. Bot — faqat ota-onalar uchun (yangi qaror, 01.12)
* Qaror: admin, o'qituvchi, kassir **hamma ishni saytda** qiladi. Botda xodim bo'limi kerak emas.
* Qilish kerak:
  * Mini App'dan xodim yo'lini olib tashlash: «login bilan kirish», `mini_xodim_tasdiq`, `mini_soro` (xodim sahifalari),
    `mini_sorovlar` / `mini_sorov_hal` (botdan tasdiqlash), ota-ona/xodim almashtirgichi.
  * Botda xodim raqami yuborilsa — «Xodimlar saytdan foydalanadi: <havola>» degan xabar.
  * Ota-ona so'rovlarini tasdiqlash — faqat saytda (Bildirishnomalar / So'rovlar).
  * Xodimlarga keladigan **xabarlar** (kunlik xulosa, oylik berildi va h.k.) qolsinmi — alohida hal qilinadi
    (xabar olish uchun bot faqat telegram_id ni bilishi yetarli, Mini App shart emas).
  * Baza: tegishli `mini_*` funksiyalarini yopish, sinovlarni (`tests/04_mini.py`) yangilash.

## 🔴 3. Saytni ilova qilib o'rnatish (kompyuter va telefon) — PWA
* Hozir: `manifest.webmanifest` bor, lekin **service worker yo'q**, ikonka faqat SVG → Chrome/Edge «O'rnatish» tugmasini
  ishonchli ko'rsatmaydi, internet uzilsa oq sahifa.
* Qilish kerak:
  * `sw.js` (service worker): sayt fayllarini keshlash, internet bo'lmasa — oxirgi ma'lumot (kesh allaqachon bor) yoki «Internet yo'q» ekrani.
  * PNG ikonkalar 192 / 512 (+ maskable), `apple-touch-icon` (iPhone), `id`, `scope`, `description`, `shortcuts`
    (Davomat, To'lov qabul qilish).
  * Saytda «📥 Ilovani o'rnatish» tugmasi (`beforeinstallprompt`), iPhone uchun ko'rsatma («Ulashish → Bosh ekranga»).
  * Yangi versiya chiqsa — «Yangilash» xabari (eski kesh qolib ketmasin).
  * Sessiya: hozir Supabase sessiyasi muddatsiz (yangilanib turadi) + PIN har 60 daqiqada — «istalgan paytda kirish» uchun mos.

## 🔴 4. Oy avtomatik yopilishi juda erta
* `kunlik_ish()` (har kuni 00:05 Toshkent) o'tgan oyni **1-sana kechasi** yopadi. Noyabr 01.12 00:05 da yopildi,
  o'qituvchilar 00:35 gacha davomat belgilagan. Yopilgan oyda reestr davomati o'zgarsa ham puli qayta hisoblanmaydi.
* Murodbek guruhida noyabrning 12 darsidan **8 tasida birorta belgi yo'q** — noyabr yopilib bo'lgan.
* Tavsiya: avtomatik yopishni oyning N-sanasiga surish (sozlama, masalan 5) yoki faqat qo'lda yopish;
  yopilgan oyga kech kiritilgan reestr davomati haqida ogohlantirish. Noyabrni (superadmin) qayta ochish kerakmi — hal qilish.

## 🔴 5. Zaxira (backup) yo'q
* Ma'lumot allaqachon jonli kiritilmoqda (davomat, to'lovlar), bepul rejada Supabase zaxira bermaydi.
* Tavsiya: har kecha avtomatik eksport (GitHub Actions → yopiq repo yoki Google Drive), 30 kun saqlash.

## 🟡 6. Ma'lumotlar
* 4 ta faol o'quvchida narx yo'q: M-1040, I-1122, I-1116, I-1035 (oldin 7 ta edi).
* 29 ta faol o'quvchida ota-ona telefoni yo'q → ota-ona botga raqam bilan ulana olmaydi (ism yozib, admin tasdig'i bilan bo'ladi).
  Ko'pi: 1-guruh (7), 7-guruh (5), Diyorbek (4).
* M-1038 «Abdullayev Shohruz» va I-1110 «Abdullayev Shohruzbek» — telefon bir xil: bitta bola bo'lsa birlashtirish.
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
