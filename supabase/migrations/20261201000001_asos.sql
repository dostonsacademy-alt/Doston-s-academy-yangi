-- =====================================================================
--  DOSTON ACADEMY — BAZA, 1-qism: jadvallar, rollar, PIN, RLS, jurnal
--  Supabase (PostgreSQL 15+). Summalar so'mda (bigint).
--  Qoida: saytdan yozish faqat baza funksiyalari (RPC) orqali — jadvallarga
--  to'g'ridan-to'g'ri INSERT/UPDATE/DELETE ruxsati yo'q. Hech narsa o'chirilmaydi.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- Tashkilot
create table public.filiallar (
  id          serial primary key,
  nom         text not null unique,
  manzil      text,
  telefon     text,
  faol        boolean not null default true,
  yaratilgan  timestamptz not null default now()
);

create table public.fanlar (
  id       serial primary key,
  nom      text not null unique,                 -- Matematika, Ingliz tili
  id_harf  text not null unique check (id_harf ~ '^[A-Z]$'),   -- M, I  (kod: M-1001)
  tartib   int not null default 0,
  faol     boolean not null default true
);

create table public.xodimlar (
  id              uuid primary key default gen_random_uuid(),
  auth_id         uuid unique,                   -- auth.users.id (Supabase Auth)
  login           text not null unique check (login ~ '^[a-z0-9._-]{3,30}$'),
  ism             text not null,
  telefon         text,
  telegram_id     bigint unique,
  rol             text not null check (rol in ('superadmin', 'admin', 'oqituvchi')),   -- admin — kelajak uchun
  faol            boolean not null default true,
  pin_xesh        text,
  yaratilgan      timestamptz not null default now(),
  ochirilgan_vaqt timestamptz
);

create table public.xodim_filial (
  xodim_id   uuid not null references public.xodimlar (id),
  filial_id  int  not null references public.filiallar (id),
  primary key (xodim_id, filial_id)
);

-- O'qituvchi ulushi tarixi: qaysi oydan qancha % (oddiy va reestr)
create table public.oqituvchi_ulush (
  id                 serial primary key,
  xodim_id           uuid not null references public.xodimlar (id),
  oydan              date not null check (extract(day from oydan) = 1),
  ulush_foiz         numeric(5, 2) not null check (ulush_foiz between 0 and 100),
  reestr_ulush_foiz  numeric(5, 2) check (reestr_ulush_foiz between 0 and 100),   -- null — umumiy sozlama
  unique (xodim_id, oydan)
);

create table public.sozlamalar (
  kalit   text primary key,
  qiymat  jsonb not null,
  izoh    text
);

-- ---------------------------------------------------------------- O'quv jarayoni
create table public.guruhlar (
  id            serial primary key,
  filial_id     int  not null references public.filiallar (id),
  fan_id        int  not null references public.fanlar (id),
  nom           text not null,
  oqituvchi_id  uuid references public.xodimlar (id),
  dars_kunlari  smallint[] not null default '{}' check (dars_kunlari <@ array[0, 1, 2, 3, 4, 5, 6]::smallint[]),   -- 0 = yakshanba
  dars_vaqti    time,
  holat         text not null default 'Faol' check (holat in ('Faol', 'Yopilgan')),
  yaratilgan    timestamptz not null default now(),
  unique (filial_id, fan_id, nom)
);

-- Guruh o'qituvchilari tarixi (oy qaysi ustozga yozilishi shundan aniqlanadi)
create table public.guruh_oqituvchi (
  id            serial primary key,
  guruh_id      int  not null references public.guruhlar (id),
  oqituvchi_id  uuid not null references public.xodimlar (id),
  boshlanish    date not null,
  tugash        date,                            -- null — hozir ham
  check (tugash is null or tugash >= boshlanish)
);

-- Shaxs: bitta bola — bitta yozuv (bir nechta fanda o'qishi mumkin)
create table public.oquvchilar (
  id               serial primary key,
  fish             text not null check (length(trim(fish)) >= 3),
  tugilgan_sana    date,
  ota_ona_tel      text,                          -- faqat raqamlar: 998901234567
  qoshimcha_tel    text,
  izoh             text,
  yaratilgan       timestamptz not null default now(),
  ochirilgan_vaqt  timestamptz
);

-- Fan bo'yicha yozilish (hozirgi M-1001 / I-1034)
create table public.yozilishlar (
  id             serial primary key,
  oquvchi_id     int  not null references public.oquvchilar (id),
  fan_id         int  not null references public.fanlar (id),
  kod            text not null unique,           -- M-1001
  reestr         boolean not null default false,
  oldingi_qarz   bigint not null default 0,       -- tizimdan oldingi qarz (minus — avans)
  qoshilgan      date not null,
  holat          text not null default 'Faol' check (holat in ('Faol', 'Ketgan')),
  ketgan_sana    date,                            -- oxirgi o'qigan kuni
  yaratilgan     timestamptz not null default now(),
  check ((holat = 'Ketgan') = (ketgan_sana is not null))
);

-- Guruh a'zoligi (hozirgi "Guruh tarixi"): [boshlanish, tugash] — ikkala kun ham hisobda
create table public.azolik (
  id           serial primary key,
  yozilish_id  int  not null references public.yozilishlar (id),
  guruh_id     int  not null references public.guruhlar (id),
  boshlanish   date not null,
  tugash       date,
  check (tugash is null or tugash >= boshlanish)
);

create table public.darslar (
  id          serial primary key,
  guruh_id    int  not null references public.guruhlar (id),
  sana        date not null,
  holat       text not null default 'rejada' check (holat in ('rejada', 'bekor')),
  qolda_ochilgan timestamptz,                     -- 07:00 dan oldin superadmin ochsa
  izoh        text,
  unique (guruh_id, sana)
);

create table public.davomat (
  dars_id      int  not null references public.darslar (id),
  yozilish_id  int  not null references public.yozilishlar (id),
  keldi        boolean not null default false,
  vazifa       boolean not null default false,
  belgilagan   uuid references public.xodimlar (id),
  vaqt         timestamptz not null default now(),
  manba        text not null default 'sayt' check (manba in ('sayt', 'kelajak_edu', 'kochirish')),
  primary key (dars_id, yozilish_id)
);

create table public.testlar (
  id         serial primary key,
  guruh_id   int  not null references public.guruhlar (id),
  sana       date not null,
  max_ball   numeric(6, 2) not null check (max_ball > 0),
  nom        text,
  yaratdi    uuid references public.xodimlar (id),
  yaratilgan timestamptz not null default now(),
  bekor      boolean not null default false
);

create table public.test_ballari (
  test_id      int  not null references public.testlar (id),
  yozilish_id  int  not null references public.yozilishlar (id),
  ball         numeric(6, 2) not null check (ball >= 0),
  belgilagan   uuid references public.xodimlar (id),
  vaqt         timestamptz not null default now(),
  primary key (test_id, yozilish_id)
);

-- ---------------------------------------------------------------- Moliya
create table public.narxlar (
  id             serial primary key,
  yozilish_id    int  not null references public.yozilishlar (id),
  oydan          date not null check (extract(day from oydan) = 1),
  narx           bigint not null check (narx >= 0),
  chegirma_foiz  numeric(5, 2) not null default 0 check (chegirma_foiz between 0 and 100),
  unique (yozilish_id, oydan)
);

create table public.tolovlar (
  id            bigserial primary key,
  yozilish_id   int  not null references public.yozilishlar (id),
  sana          date not null,
  summa         bigint not null check (summa > 0),
  usul          text not null check (usul in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar')),
  izoh          text,
  qabul_qildi   uuid references public.xodimlar (id),
  yaratilgan    timestamptz not null default now(),
  bekor         boolean not null default false,  -- o'chirilmaydi, bekor qilinadi
  bekor_sabab   text,
  bekor_qildi   uuid references public.xodimlar (id),
  bekor_vaqt    timestamptz
);

-- Avtomatik: har o'quvchi-fan-oy uchun hisoblangan summa (hisobla() funksiyasi yozadi)
create table public.oylik_hisob (
  yozilish_id   int  not null references public.yozilishlar (id),
  oy            date not null,
  summa         bigint not null default 0,
  guruh_id      int references public.guruhlar (id),
  oqituvchi_id  uuid references public.xodimlar (id),
  turi          text not null default 'oddiy' check (turi in ('oddiy', 'reestr')),
  dav_kel       int,                              -- reestr: kelgan darslar
  dav_jami      int,                              -- reestr: oydagi rejadagi darslar
  zarar         bigint not null default 0,        -- ketganda to'lanmay qolgan (avtomatik)
  yopilgan      boolean not null default false,   -- oy yopilgan — summa o'zgarmaydi
  primary key (yozilish_id, oy)
);

-- Avtomatik: har to'lov qaysi oyni yopgani (avval eski qarz, keyin eng eski oy)
create table public.tolov_taqsimot (
  id            bigserial primary key,
  tolov_id      bigint references public.tolovlar (id),
  yozilish_id   int  not null references public.yozilishlar (id),
  oy            date,                             -- null — eski qarz (tizimdan oldingi)
  avans         boolean not null default false,
  summa         bigint not null,
  oqituvchi_id  uuid references public.xodimlar (id),
  ulush         bigint not null default 0,
  ulush_oyi     date                              -- ulush qaysi oyda beriladi (kech to'langan bo'lsa — to'langan oy)
);

create table public.oyliklar (
  id            bigserial primary key,
  oqituvchi_id  uuid not null references public.xodimlar (id),
  sana          date not null default current_date,
  oy            date not null check (extract(day from oy) = 1),
  summa         bigint not null check (summa > 0),
  izoh          text,
  berdi         uuid references public.xodimlar (id),
  xabar_holati  text,
  yaratilgan    timestamptz not null default now(),
  bekor         boolean not null default false
);

create table public.oy_yopish (
  oy     date primary key check (extract(day from oy) = 1),
  yopdi  uuid references public.xodimlar (id),
  vaqt   timestamptz not null default now()
);

-- ---------------------------------------------------------------- Reestr va Kelajak edu
create table public.reestr_narx (
  oydan             date primary key check (extract(day from oydan) = 1),
  narx              bigint not null check (narx >= 0),          -- to'liq oylik
  davlat_foiz       numeric(5, 2) not null default 100,
  ota_ona_foiz      numeric(5, 2) not null default 0,
  check (davlat_foiz + ota_ona_foiz = 100)
);

create table public.reestr_malumot (
  oquvchi_id      int primary key references public.oquvchilar (id),
  jshshir         text check (jshshir ~ '^\d{14}$'),
  hujjat          text,
  kelajak_edu_id  text,
  izoh            text
);

create table public.reestr_davomat_tashqi (
  yozilish_id  int  not null references public.yozilishlar (id),
  sana         date not null,
  keldi        boolean not null,
  manba        text not null default 'kelajak_edu',
  import_vaqti timestamptz not null default now(),
  primary key (yozilish_id, sana, manba)
);

-- ---------------------------------------------------------------- Ota-onalar, bot, bildirishnomalar
create table public.ota_onalar (
  id           uuid primary key default gen_random_uuid(),
  telegram_id  bigint not null unique,
  telefon      text,
  ism          text,
  faol         boolean not null default true,
  yaratilgan   timestamptz not null default now()
);

create table public.ota_ona_farzand (
  id           serial primary key,
  ota_ona_id   uuid not null references public.ota_onalar (id),
  oquvchi_id   int  not null references public.oquvchilar (id),
  holat        text not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'tasdiqlangan', 'rad')),
  usul         text not null default 'telefon' check (usul in ('telefon', 'ism')),
  sorov_vaqt   timestamptz not null default now(),
  tasdiqladi   uuid references public.xodimlar (id),
  tasdiq_vaqt  timestamptz,
  unique (ota_ona_id, oquvchi_id)
);

create table public.bot_obuna (                   -- ota-ona qaysi xabarlarni oladi
  ota_ona_id  uuid not null references public.ota_onalar (id),
  turi        text not null,                      -- kelmadi, test, oylik, tolov, eslatma
  yoqilgan    boolean not null default true,
  primary key (ota_ona_id, turi)
);

create table public.bildirishnomalar (
  id         bigserial primary key,
  kimga      uuid references public.xodimlar (id),   -- null — barcha superadminlar
  turi       text not null,                          -- ota_ona_sorov, ...
  sarlavha   text not null,
  matn       text,
  havola     text,
  manba_id   text,                                   -- masalan, ota_ona_farzand.id
  oqildi     boolean not null default false,
  vaqt       timestamptz not null default now()
);

create table public.xabar_navbat (
  id          bigserial primary key,
  chat_id     bigint not null,
  turi        text not null,
  matn        text,
  rasm        jsonb,
  holat       text not null default 'kutilmoqda' check (holat in ('kutilmoqda', 'yuborildi', 'xato')),
  urinish     int not null default 0,
  xato        text,
  yaratilgan  timestamptz not null default now(),
  yuborilgan  timestamptz
);

create table public.pin_tasdiq (                  -- har sessiya uchun PIN qachongacha amal qiladi
  session_id   uuid primary key,
  xodim_id     uuid not null references public.xodimlar (id),
  amal_qiladi  timestamptz not null,
  xato         int not null default 0
);

create table public.amallar_jurnali (
  id        bigserial primary key,
  vaqt      timestamptz not null default now(),
  xodim_id  uuid,
  jadval    text not null,
  amal      text not null,                          -- INSERT / UPDATE / DELETE / boshqa
  yozuv_id  text,
  eski      jsonb,
  yangi     jsonb
);

-- ---------------------------------------------------------------- Indekslar
create index on public.guruhlar (oqituvchi_id);
create index on public.guruh_oqituvchi (guruh_id, boshlanish);
create index on public.yozilishlar (oquvchi_id);
create index on public.azolik (yozilish_id, boshlanish);
create index on public.azolik (guruh_id);
create index on public.darslar (guruh_id, sana);
create index on public.davomat (yozilish_id);
create index on public.testlar (guruh_id, sana);
create index on public.test_ballari (yozilish_id);
create index on public.narxlar (yozilish_id, oydan);
create index on public.tolovlar (yozilish_id, sana);
create index on public.tolovlar (sana);
create index on public.oylik_hisob (oy);
create index on public.tolov_taqsimot (yozilish_id);
create index on public.tolov_taqsimot (tolov_id);
create index on public.tolov_taqsimot (oqituvchi_id, ulush_oyi);
create index on public.oyliklar (oqituvchi_id, oy);
create index on public.ota_ona_farzand (oquvchi_id);
create index on public.bildirishnomalar (oqildi, vaqt);
create index on public.xabar_navbat (holat, yaratilgan);
create index on public.amallar_jurnali (vaqt);
create index on public.oquvchilar (ota_ona_tel);

-- =====================================================================
--  YORDAMCHI FUNKSIYALAR (kim kirgan, PIN, ruxsat)
-- =====================================================================
create or replace function public.joriy_xodim_id() returns uuid
language sql stable security definer set search_path = public as $$
  select id from public.xodimlar
  where auth_id = auth.uid() and faol and ochirilgan_vaqt is null
$$;

create or replace function public.joriy_rol() returns text
language sql stable security definer set search_path = public as $$
  select rol from public.xodimlar
  where auth_id = auth.uid() and faol and ochirilgan_vaqt is null
$$;

create or replace function public.joriy_sessiya() returns uuid
language sql stable as $$
  select nullif(auth.jwt() ->> 'session_id', '')::uuid
$$;

-- PIN shu sessiya uchun hali amal qiladimi
create or replace function public.pin_ok() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.pin_tasdiq p
    where p.session_id = public.joriy_sessiya()
      and p.xodim_id = public.joriy_xodim_id()
      and p.amal_qiladi > now()
  )
$$;

create or replace function public.men_superadmin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.joriy_rol() = 'superadmin', false) and public.pin_ok()
$$;

-- O'qituvchi: bu guruh menikimi (hozirgi o'qituvchi yoki tarixda bo'lgan)
create or replace function public.mening_guruhim(g int) returns boolean
language sql stable security definer set search_path = public as $$
  select public.pin_ok() and exists (
    select 1 from public.guruhlar where id = g and oqituvchi_id = public.joriy_xodim_id()
    union all
    select 1 from public.guruh_oqituvchi where guruh_id = g and oqituvchi_id = public.joriy_xodim_id()
  )
$$;

-- Yozilish men o'qitgan guruhlardan birida bo'lganmi
create or replace function public.mening_oquvchim(y int) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.azolik a where a.yozilish_id = y and public.mening_guruhim(a.guruh_id))
$$;

create or replace function public.soz(k text) returns jsonb
language sql stable security definer set search_path = public as $$
  select qiymat from public.sozlamalar where kalit = k
$$;

-- Dars ochiqmi: dars kuni soat 07:00 dan (Toshkent vaqti) yoki superadmin qo'lda ochgan
create or replace function public.dars_ochiq(d public.darslar) returns boolean
language sql stable as $$
  select d.holat = 'rejada' and (
    d.qolda_ochilgan is not null
    or now() >= ((d.sana + coalesce((public.soz('DARS_OCHILISH_SOATI') #>> '{}')::time, time '07:00')) at time zone 'Asia/Tashkent')
  )
$$;

-- Xatolik matni (saytda shu ko'rsatiladi)
create or replace function public.xato(matn text) returns void
language plpgsql as $$ begin raise exception using message = matn, errcode = 'P0001'; end $$;

-- =====================================================================
--  PIN
-- =====================================================================
-- PIN muddatini tekshirish/yangilash: to'g'ri bo'lsa — SAYT_PIN_DAQIQA ga uzaytiriladi
create or replace function public.pin_tekshir(p_pin text) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; xs int;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if x.pin_xesh is null then return jsonb_build_object('ok', false, 'kod', 'PIN_ORNAT'); end if;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  if extensions.crypt(p_pin, x.pin_xesh) = x.pin_xesh then
    insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi, xato) values (s, x.id, now() + make_interval(mins => daq), 0)
    on conflict (session_id) do update set amal_qiladi = excluded.amal_qiladi, xato = 0, xodim_id = excluded.xodim_id;
    return jsonb_build_object('ok', true, 'pinDaqiqa', daq);
  end if;
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi, xato) values (s, x.id, now() - interval '1 second', 1)
  on conflict (session_id) do update set xato = public.pin_tasdiq.xato + 1, amal_qiladi = least(public.pin_tasdiq.amal_qiladi, now())
  returning xato into xs;
  if xs >= 5 then
    delete from auth.sessions where id = s;           -- 5 marta xato — sessiya yopiladi, qayta login
    return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'PIN 5 marta noto''g''ri. Login va parol bilan qayta kiring.');
  end if;
  return jsonb_build_object('ok', false, 'kod', 'PIN_XATO', 'xato', format('PIN noto''g''ri (%s ta urinish qoldi)', 5 - xs));
end $$;

-- Login qilingandan keyin (parol endi kiritilgan) — PIN shu zahoti amal qiladi
create or replace function public.pin_kirishda() returns jsonb
language plpgsql security definer set search_path = public as $$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); daq int;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  -- faqat yangi sessiya (2 daqiqa ichida yaratilgan) uchun
  if not exists (select 1 from auth.sessions where id = s and created_at > now() - interval '2 minutes') then
    return jsonb_build_object('ok', false, 'kod', 'PIN');
  end if;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  if x.pin_xesh is null then return jsonb_build_object('ok', true, 'pinOrnat', true, 'pinDaqiqa', daq); end if;
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) values (s, x.id, now() + make_interval(mins => daq))
  on conflict (session_id) do nothing;
  return jsonb_build_object('ok', true, 'pinOrnat', false, 'pinDaqiqa', daq);
end $$;

-- PIN o'rnatish: birinchi marta — erkin (yangi sessiyada); o'zgartirish — joriy parol bilan
create or replace function public.pin_ornat(p_yangi text, p_parol text default null) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; pw text;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if p_yangi !~ '^\d{4,6}$' then perform public.xato('PIN 4–6 ta raqamdan iborat bo''lsin'); end if;
  if x.pin_xesh is not null then
    select encrypted_password into pw from auth.users where id = auth.uid();
    if p_parol is null or extensions.crypt(p_parol, pw) <> pw then perform public.xato('Joriy parol noto''g''ri'); end if;
  elsif not exists (select 1 from auth.sessions where id = s and created_at > now() - interval '15 minutes') then
    perform public.xato('PIN o''rnatish uchun qayta login qiling');
  end if;
  update public.xodimlar set pin_xesh = extensions.crypt(p_yangi, extensions.gen_salt('bf')) where id = x.id;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) values (s, x.id, now() + make_interval(mins => daq))
  on conflict (session_id) do update set amal_qiladi = excluded.amal_qiladi, xato = 0;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id) values (x.id, 'xodimlar', 'PIN o''rnatildi', x.id::text);
  return jsonb_build_object('ok', true, 'pinDaqiqa', daq);
end $$;

-- =====================================================================
--  JURNAL (kim nimani o'zgartirdi) — trigger
-- =====================================================================
create or replace function public.jurnal_trigger() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  k := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end ->> coalesce(tg_argv[0], 'id');
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values (public.joriy_xodim_id(), tg_table_name, tg_op, k,
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end $$;

do $$
declare t text;
begin
  foreach t in array array['filiallar', 'fanlar', 'xodimlar', 'guruhlar', 'guruh_oqituvchi', 'oquvchilar', 'yozilishlar', 'azolik',
                           'darslar', 'testlar', 'narxlar', 'tolovlar', 'oyliklar', 'oy_yopish', 'sozlamalar', 'oqituvchi_ulush',
                           'reestr_narx', 'reestr_malumot', 'ota_ona_farzand'] loop
    execute format('create trigger jurnal after insert or update or delete on public.%I for each row execute function public.jurnal_trigger(%L)',
                   t, case t when 'sozlamalar' then 'kalit' when 'oy_yopish' then 'oy' when 'reestr_narx' then 'oydan' when 'reestr_malumot' then 'oquvchi_id' else 'id' end);
  end loop;
end $$;
-- davomat va test ballari ko'p yoziladi — jurnalga faqat o'zgartirish (UPDATE) yoziladi
create trigger jurnal after update on public.davomat for each row execute function public.jurnal_trigger('dars_id');
create trigger jurnal after update on public.test_ballari for each row execute function public.jurnal_trigger('test_id');

-- Hech narsa o'chirilmaydi: DELETE taqiqlangan (faqat avtomatik jadvallar bundan mustasno)
create or replace function public.ochirish_taqiq() returns trigger language plpgsql as $$
begin raise exception 'O''chirish taqiqlangan (%): yozuvni bekor qiling yoki "Ketgan" qiling', tg_table_name; end $$;
do $$
declare t text;
begin
  foreach t in array array['filiallar', 'fanlar', 'xodimlar', 'guruhlar', 'oquvchilar', 'yozilishlar', 'azolik', 'darslar',
                           'testlar', 'tolovlar', 'oyliklar', 'ota_onalar', 'ota_ona_farzand', 'amallar_jurnali'] loop
    execute format('create trigger ochirish_taqiq before delete on public.%I for each row execute function public.ochirish_taqiq()', t);
  end loop;
end $$;

-- =====================================================================
--  RLS: kim nimani O'QIY oladi (yozish — faqat RPC orqali)
-- =====================================================================
do $$
declare t text;
begin
  foreach t in array array['filiallar', 'fanlar', 'xodimlar', 'xodim_filial', 'oqituvchi_ulush', 'sozlamalar', 'guruhlar', 'guruh_oqituvchi',
                           'oquvchilar', 'yozilishlar', 'azolik', 'darslar', 'davomat', 'testlar', 'test_ballari', 'narxlar', 'tolovlar',
                           'oylik_hisob', 'tolov_taqsimot', 'oyliklar', 'oy_yopish', 'reestr_narx', 'reestr_malumot', 'reestr_davomat_tashqi',
                           'ota_onalar', 'ota_ona_farzand', 'bot_obuna', 'bildirishnomalar', 'xabar_navbat', 'pin_tasdiq', 'amallar_jurnali'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    -- Superadmin hammasini o'qiydi (PIN amal qilsa)
    execute format('create policy superadmin_oqish on public.%I for select to authenticated using (public.men_superadmin())', t);
  end loop;
end $$;

-- authenticated faqat o'qiy oladi (RLS cheklaydi); maxfiy jadvallar ochilmaydi
grant select on public.filiallar, public.fanlar, public.xodimlar, public.xodim_filial, public.oqituvchi_ulush, public.sozlamalar,
  public.guruhlar, public.guruh_oqituvchi, public.oquvchilar, public.yozilishlar, public.azolik, public.darslar, public.davomat,
  public.testlar, public.test_ballari, public.narxlar, public.tolovlar, public.oylik_hisob, public.tolov_taqsimot, public.oyliklar,
  public.oy_yopish, public.reestr_narx, public.reestr_malumot, public.reestr_davomat_tashqi, public.ota_onalar, public.ota_ona_farzand,
  public.bot_obuna, public.bildirishnomalar, public.amallar_jurnali to authenticated;
-- pin_tasdiq, xabar_navbat — faqat server (security definer funksiyalar / service_role)

-- O'qituvchi: umumiy ma'lumotnomalar
create policy oqituvchi_oqish on public.filiallar for select to authenticated using (public.pin_ok());
create policy oqituvchi_oqish on public.fanlar    for select to authenticated using (public.pin_ok());
-- o'zi haqida
create policy oz_malumot on public.xodimlar for select to authenticated using (auth_id = auth.uid());
create policy oz_ulush   on public.oqituvchi_ulush for select to authenticated using (public.pin_ok() and xodim_id = public.joriy_xodim_id());
create policy oz_oylik   on public.oyliklar for select to authenticated using (public.pin_ok() and oqituvchi_id = public.joriy_xodim_id());
-- o'z guruhlari va ulardagi o'quvchilar, darslar, davomat, testlar
create policy oqituvchi_guruh   on public.guruhlar     for select to authenticated using (public.mening_guruhim(id));
create policy oqituvchi_tarix   on public.guruh_oqituvchi for select to authenticated using (public.mening_guruhim(guruh_id));
create policy oqituvchi_azolik  on public.azolik       for select to authenticated using (public.mening_guruhim(guruh_id));
create policy oqituvchi_yoz     on public.yozilishlar  for select to authenticated using (public.mening_oquvchim(id));
create policy oqituvchi_oquvchi on public.oquvchilar   for select to authenticated
  using (exists (select 1 from public.yozilishlar y where y.oquvchi_id = oquvchilar.id and public.mening_oquvchim(y.id)));
create policy oqituvchi_dars    on public.darslar      for select to authenticated using (public.mening_guruhim(guruh_id));
create policy oqituvchi_davomat on public.davomat      for select to authenticated
  using (exists (select 1 from public.darslar d where d.id = davomat.dars_id and public.mening_guruhim(d.guruh_id)));
create policy oqituvchi_test    on public.testlar      for select to authenticated using (public.mening_guruhim(guruh_id));
create policy oqituvchi_ball    on public.test_ballari for select to authenticated
  using (exists (select 1 from public.testlar t where t.id = test_ballari.test_id and public.mening_guruhim(t.guruh_id)));
-- O'qituvchi tolovlar / narxlar / oylik_hisob / taqsimotni KO'RMAYDI (summasiz holat — alohida funksiya orqali)

-- RPC funksiyalarni faqat kirganlar chaqiradi
revoke execute on all functions in schema public from anon, public;
grant execute on function public.pin_tekshir(text), public.pin_kirishda(), public.pin_ornat(text, text) to authenticated;
grant execute on function public.joriy_xodim_id(), public.joriy_rol(), public.pin_ok(), public.men_superadmin(),
  public.mening_guruhim(int), public.mening_oquvchim(int), public.soz(text), public.joriy_sessiya() to authenticated;

-- =====================================================================
--  BOSHLANG'ICH SOZLAMALAR
-- =====================================================================
insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('MARKAZ_NOMI',            '"Doston''s Academy"', 'Markaz nomi'),
  ('MARKAZ_TELEFON',         '""',                  'Hisobotlar va botda ko''rsatiladi'),
  ('SAYT_PIN_DAQIQA',        '60',                  'Har necha daqiqada PIN so''ralsin'),
  ('DARS_OCHILISH_SOATI',    '"07:00"',             'Dars kuni shu soatdan belgilash mumkin'),
  ('CHEGIRMA_YAXLITLASH',    '10000',               'Chegirmali narx shu songa yaxlitlanadi (so''m)'),
  ('PROPORSIYA_YAXLITLASH',  '10000',               'Oy o''rtasida kelgan/ketgan summasi yaxlitlanadi (so''m)'),
  ('REESTR_YAXLITLASH',      '1000',                'Reestr summasi yaxlitlanadi (so''m)'),
  ('REESTR_ULUSH',           '30',                  'Reestrdan o''qituvchi ulushi, % (o''qituvchiga alohida berilmagan bo''lsa)'),
  ('TEST_SONI',              '4',                   'Oyiga ko''pi bilan nechta test (hisobot uchun)'),
  ('VAZN',                   '{"davomat": 1, "vazifa": 1, "test": 1}', 'Umumiy natijadagi ulushlar'),
  ('BOSHLANISH_OYI',         '"2026-10-01"',        'Tizim shu oydan hisoblaydi'),
  ('BOT_KUNLIK_SOAT',        '19',                  'Kunlik xulosa va "kelmadi" tekshiruvi soati'),
  ('BOT_QARZ_KUNLARI',       '[10, 20, 30]',        'Qarz eslatmasi kunlari'),
  ('BOT_HAFTALIK_KUN',       '0',                   'Haftalik hisobot kuni (0 — yakshanba)')
on conflict (kalit) do nothing;
