# Doston Academy — boshqaruv sayti

O'quvchilar, guruhlar, davomat, to'lovlar, o'qituvchi oyliklari va **reestr** (davlat) o'quvchilarini boshqarish uchun sayt.
Ma'lumotlar o'sha Google jadvallarda qoladi (**Matematika**, **Ingliz tili**, **Moliya**): saytda yozilgan narsa jadvalga,
jadvalda yozilgan narsa saytga tushadi (ko'pi bilan 2 daqiqada). Sayt telefonda ham to'liq ishlaydi.

Manzil: **https://dostonsacademy-alt.github.io/Doston-s-academy-yangi/**

```
Sayt (GitHub Pages, bepul)  ──►  Moliya Apps Script (Sayt.gs, API)  ──►  Moliya + fan jadvallari
                                         │
                                         └──►  Fan jadvali (SaytFan.gs) — guruh varaqlarini darhol yangilaydi
```

## Imkoniyatlar

| Bo'lim | Admin | O'qituvchi |
|---|---|---|
| Bosh sahifa | Tushum, qarzdorlar, reestr subsidiyasi prognozi, «Diqqat talab qiladi», bugungi darslar | O'z guruhlari, to'lov holati (summasiz), o'z hisobi |
| Guruhlar | Hammasi, qo'shish / tahrirlash | Faqat o'zinikilar |
| Davomat (jurnal) | Hamma guruh | Faqat o'z guruhlari: keldi / vazifa / test bali |
| O'quvchilar | Qo'shish, tahrirlash, «Ketgan» qilish, moliya (narx, chegirma, oldingi qarz) | Ro'yxat, davomat, to'lov holati (summasiz) |
| Reestr | Ishlangan / prognoz / maksimal, yo'qotilgan summa, guruhlar bo'yicha | O'z reestr o'quvchilari davomati |
| To'lovlar, Qarzdorlar | To'lov qabul qilish (FIFO — avval eski qarz) | «To'lov holati» — kim to'lamagan (summasiz) |
| Hisobotlar | Moliya «📊 Statistika» bilan bir xil | — |
| O'qituvchilar | Oylik berish (Telegram xabari bilan), ulush %, hisob tarixi | «Mening oyligim» |
| Xodimlar | Login, parol, rol, PIN ni tozalash | — |
| Sozlamalar | PIN muddati, reestr narxi va ulushi, markaz | Profil: parol va PIN |

* **Kirish**: login + parol bir marta (30 kun), keyin har **60 daqiqada PIN** (muddatini «Sozlamalar» da o'zgartirasiz).
* **Admin** yuqoridagi «👁 Admin» tanlovidan istalgan o'qituvchi ko'rinishiga o'ta oladi.
* **Hech narsa o'chirilmaydi**: o'quvchi «Ketgan» qilinadi, to'lov va oyliklar saqlanadi. Saytdagi har bir amal yashirin
  «Sayt jurnali» varag'iga yoziladi (Boshqaruv → Amallar jurnali).
* API ulanmaguncha sayt **namuna rejimida** ochiladi (o'ylab topilgan ma'lumotlar): `admin / admin123` yoki `aziz / 123456`, PIN `1234`.

---

## O'rnatish (bir marta, ~15 daqiqa)

### 1. Moliya jadvaliga API ni qo'shish
1. **Moliya** jadvalini oching → **Kengaytmalar → Apps Script**.
2. Chapdagi **Fayllar** yonidagi **+** → **Skript** → nomi: `Sayt`.
3. [`apps-script/moliya/Sayt.gs`](apps-script/moliya/Sayt.gs) ichidagi hamma kodni nusxalab qo'ying → 💾 Saqlash.
4. Yuqoridagi funksiyalar ro'yxatidan **`saytSozlash`** ni tanlang → **▶ Run** (ruxsat so'rasa — ruxsat bering).
   Bu: Moliya va har bir fan jadvali Sozlamalariga `SAYT_KALIT` yozadi, yashirin «Sayt foydalanuvchilar» va «Sayt jurnali» varaqlarini yaratadi.
5. Moliya jadvalida yashirin **«Sayt foydalanuvchilar»** varag'ini oching (pastdagi ☰ ro'yxatdan) →
   `admin` qatoridagi **«Yangi parol»** katagiga parolingizni yozing (kamida 6 belgi). Sayt uni shifrlab qo'yadi va katakni tozalaydi.
6. Apps Script'da **Deploy → New deployment** → ⚙️ turi: **Web app**
   * Execute as: **Me**
   * Who has access: **Anyone**
   * **Deploy** → berilgan **Web app URL** ni nusxalang (`https://script.google.com/macros/s/…/exec`).

> «Anyone» — saytga ulanish uchun shart. Ma'lumotlar baribir faqat login + parol + PIN bilan ochiladi.

### 2. Saytga API havolasini qo'yish
[`js/config.js`](js/config.js) faylida `API_URL: ""` ga 6-qadamdagi havolani qo'ying (GitHub'da faylni ochib ✏️ tugmasi bilan ham bo'ladi).

### 3. Har bir fan jadvaliga (Matematika va Ingliz tili) — ixtiyoriy, lekin tavsiya etiladi
Saytdan o'quvchi / guruh / test qo'shilganda guruh varaqlari **darhol** yangilanishi uchun:
1. Fan jadvali → **Kengaytmalar → Apps Script** → **+ Skript** → nomi `SaytFan` → [`apps-script/fan/SaytFan.gs`](apps-script/fan/SaytFan.gs) kodini qo'ying.
2. **Deploy → New deployment → Web app** (Execute as: Me, Who has access: Anyone) → Deploy.
3. Funksiyalardan **`saytUlash`** → **▶ Run**.

Buni qilmasangiz ham sayt ishlaydi — guruh varaqlari fan jadvalining soatlik yangilanishida (1 soatgacha) yangilanadi.

### 4. GitHub Pages ni yoqish
Repo → **Settings → Pages** → Source: **Deploy from a branch** → Branch: **main**, papka **/(root)** → **Save**.
1–2 daqiqadan keyin sayt `https://dostonsacademy-alt.github.io/Doston-s-academy-yangi/` da ochiladi.

### 5. O'qituvchilarga login berish
Saytga admin bo'lib kiring → **Xodimlar → Xodim qo'shish**: login, parol, rol «O'qituvchi», va o'qituvchi ismini tanlang
(fan jadvalidagi «Guruhlar» → «O'qituvchi» bilan aynan bir xil bo'lishi shart). Birinchi kirishda o'qituvchi o'z PIN kodini o'rnatadi.

---

## Kodni yangilash
* **Sayt** (`index.html`, `js/`, `css/`) — GitHub'ga yuklangach 1–2 daqiqada yangilanadi.
* **API** (`Sayt.gs`) o'zgarsa: kodni Apps Script'ga qayta qo'ying → **Deploy → Manage deployments → ✏️ → Version: New version → Deploy**
  (havola o'zgarmaydi, `config.js` ga tegmaysiz).

## Muhim
* Fan va Moliya kodlariga (v11.0) **tegilmagan** — sayt ularning funksiyalaridan foydalanadi. Ular yangilansa, `Sayt.gs` ham mos kelishini tekshiring.
* Summalar jadvalda **ming so'mda** (200 = 200 000 so'm), saytda to'liq so'mda ko'rsatiladi va kiritiladi.
* **Reestr** alohida bo'limda. Davomat hozir fan jadvallaridan olinadi. Kelajak edu (Face ID) bilan ulash uchun u tomonda API yoki
  Excel eksport bo'lishi kerak — aniqlangach «Sozlamalar → Kelajak edu» ga qo'shiladi.

## Fayllar
```
index.html               sayt
css/app.css              dizayn (kun / tun rejimi, telefon)
js/config.js             API havolasi  ← shu yerga /exec havola
js/api.js                API bilan aloqa, token, PIN
js/app.js                kirish, PIN qulfi, menyu, qidiruv (Ctrl K)
js/sahifa1.js            bosh sahifa, guruhlar, davomat jurnali, o'quvchilar
js/sahifa2.js            reestr, to'lovlar, qarzdorlar, hisobotlar, o'qituvchilar, xodimlar, sozlamalar
js/demo.js               namuna rejim (API ulanmaguncha)
apps-script/moliya/Sayt.gs   API — Moliya jadvaliga
apps-script/fan/SaytFan.gs   fan jadvallariga (guruh varaqlarini darhol yangilash)
```
