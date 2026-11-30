# Ish holati (davom ettirish uchun)

## Tayyor ✅
| Qism | Holat |
|---|---|
| Supabase baza (`supabase/migrations/` 0001–0008) | Yuklangan; Dashboard → Database → Migrations'da ko'rinadi |
| Moliya hisobi (FIFO, ulush, reestr, ketganlar zarari, oy yopish) | Eski Moliya v11.0 bilan solishtirildi — 162/162 mos |
| Ko'chirish (`supabase/kochirish/kochir.py`, `solishtir.py`) | 30.11.2026 Excel holati ko'chirilgan; qayta-qayta ishga tushirsa bo'ladi |
| Sayt (GitHub Pages: dostonsacademy-alt.github.io/Doston-s-academy-yangi) | Supabase'ga ulangan: login + PIN, barcha sahifalar, So'rovlar |
| Jurnal | O'tgan / ketganlar oxirida xira, izoh bilan; telefonda faqat belgilar |
| Mini App baza qismi (imzo, ro'yxat, tasdiq, xabar navbati) | Yuklangan, sinalgan (`tests/03_telegram.py`) |

## Keyingi ishlar (tartib bilan)
1. **Telegram Mini App sahifasi** (`mini/` papka, GitHub Pages): kirish (Telegram imzosi), telefon yuborish, ro'yxatdan o'tish;
   rollar bo'yicha bo'limlar — ota-ona (farzandim, davomat, natijalar, to'lov/qarz, sozlamalar),
   o'qituvchi (bugungi darslar, davomat/vazifa belgilash, test ballari, to'lov holati summasiz, oyligim),
   superadmin (bosh ko'rsatkichlar, so'rovlarni tasdiqlash, to'lov qabul qilish, istalgan jurnal).
   Baza: `mini_*` funksiyalarini kengaytirish (ma'lumot berish va belgilash).
2. **Botni sozlash**: BotFather → Menu button / Web App URL; bot tokenini Supabase **Vault**'ga (`telegram_bot_token`) — foydalanuvchi o'zi qo'yadi.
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
