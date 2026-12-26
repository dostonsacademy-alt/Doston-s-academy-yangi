-- 63-qism (foydalanuvchi so'rovi, 26.12.2026): saytga barmoq izi (yuz, ekran qulfi) bilan kirish
--   • Barmoq izi telefondan chiqmaydi. Kalitni Supabase Auth (passkey / WebAuthn) tekshiradi, bu yerda esa qaysi qurilmaga ruxsat berilgani turadi.
--   • Qurilma faqat shu xodimning PIN kodi bilan qo'shiladi: ochiq qolgan sahifadan foydalanib birov o'z barmog'ini qo'sha olmaydi.
--     PIN'siz (to'g'ridan-to'g'ri so'rov bilan) qo'shilgan kalit Supabase'da turgani bilan bu yerdagi ro'yxatda yo'q, u bilan ochilgan sessiya yopiladi.
--   • Boshlanishida hech kimga yoqilmagan (OTPECHATKA_ROLLAR = []). Kimga ruxsat berishni admin Xodimlar sahifasida PIN bilan tanlaydi.
--   • Muhim amallardagi PIN (amal_pin) o'zgarmaydi: barmoq izi uning o'rnini bosmaydi.

create table if not exists public.otpechatka (       -- barmoq izi bilan kirishga ruxsat berilgan qurilmalar
  credential_id uuid primary key,                    -- auth.webauthn_credentials.id
  xodim_id      uuid not null references public.xodimlar (id),
  nom           text not null,
  qoshildi      timestamptz not null default now(),
  oxirgi        timestamptz
);
create index if not exists otpechatka_xodim on public.otpechatka (xodim_id);
alter table public.otpechatka enable row level security;      -- siyosat yo'q: faqat quyidagi funksiyalar orqali
revoke all on public.otpechatka from public, anon, authenticated;

alter table public.pin_tasdiq add column if not exists otpechatka uuid;          -- sessiya qaysi qurilmaniki (qurilma o'chirilsa, sessiyasi ham yopiladi)
alter table public.pin_tasdiq add column if not exists otp_ruxsat timestamptz;   -- PIN to'g'ri kiritilgan: shu vaqtgacha bitta qurilma qo'shsa bo'ladi

insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('OTPECHATKA_ROLLAR', '[]', 'Barmoq izi bilan kirish kimga ruxsat: xodim rollari ro''yxati (bo''sh — o''chiq)'),
  ('OTPECHATKA_PIN', 'false', 'Barmoq izi bilan kirgandan keyin ham PIN so''ralsinmi')
on conflict (kalit) do nothing;

-- ---------------------------------------------------------------- Ichki yordamchilar
create or replace function public.otpechatka_mumkin(p_rol text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(public.soz('OTPECHATKA_ROLLAR') ? p_rol, false)
$$;

-- Sessiya parolsiz ochilganmi. Kirish usuli tokenning o'zida (amr) yozilgan va uni Supabase imzolaydi; «password» bo'lmagan har qanday usul parolsiz hisoblanadi
create or replace function public.parolsiz_sessiya() returns boolean language sql stable set search_path = public as $$
  select coalesce((select count(*) > 0 and not bool_or(coalesce(e ->> 'method', e #>> '{}') = 'password')
    from jsonb_array_elements(case when jsonb_typeof(auth.jwt() -> 'amr') = 'array' then auth.jwt() -> 'amr' else '[]' end) e), false)
$$;

-- Parolsiz sessiya ro'yxatdan o'tkazilmagan (pin_kirishda dan o'tmagan): PIN ham qabul qilinmaydi
create or replace function public.parolsiz_begona() returns boolean language sql stable security definer set search_path = public as $$
  select public.parolsiz_sessiya() and not exists (select 1 from public.pin_tasdiq where session_id = public.joriy_sessiya())
$$;

-- Hozirgina shu sessiyani ochgan qurilma. Oxirgi ishlatilgan vaqtini Supabase sessiya bilan bir vaqtda yozadi.
-- Shu paytda ruxsatsiz kalit ham ishlatilgan bo'lsa — null
create or replace function public.otpechatka_ochgan() returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_ochildi timestamptz; r uuid; begona boolean;
begin
  select created_at into v_ochildi from auth.sessions where id = public.joriy_sessiya() and user_id = auth.uid();
  if v_ochildi is null then return null; end if;
  select (array_agg(w.id order by w.last_used_at desc))[1], bool_or(o.credential_id is null) into r, begona
    from auth.webauthn_credentials w left join public.otpechatka o on o.credential_id = w.id
   where w.user_id = auth.uid() and w.last_used_at >= v_ochildi - interval '10 seconds';
  return case when begona then null else r end;
end $$;

-- Qurilmalarni o'chirish: kalitning o'zi, ro'yxatdagi yozuvi va shu qurilmada ochiq turgan sessiyalar (tokeni tugamagan bo'lsa ham PIN qabul qilinmaydi)
create or replace function public.otpechatka_olib_tashla(p_idlar uuid[], p_qolsin uuid default null) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if coalesce(cardinality(p_idlar), 0) = 0 then return 0; end if;
  delete from auth.sessions where id in (select session_id from public.pin_tasdiq where otpechatka = any (p_idlar)) and id is distinct from p_qolsin;
  update public.pin_tasdiq set amal_qiladi = least(amal_qiladi, now() - interval '1 second'), xato = 5 where otpechatka = any (p_idlar) and session_id is distinct from p_qolsin;
  update public.pin_tasdiq set otpechatka = null where otpechatka = any (p_idlar);
  delete from auth.webauthn_credentials where id = any (p_idlar);
  delete from public.otpechatka where credential_id = any (p_idlar);
  get diagnostics n = row_count;
  return n;
end $$;

-- Xodim ishdan ketsa (faolligi olinsa) yoki logini boshqa hisobga o'tsa — qurilmalari o'zi o'chadi
create or replace function public.otpechatka_xodim_trg() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.otpechatka_olib_tashla(array(select credential_id from public.otpechatka where xodim_id = old.id
                                        union select id from auth.webauthn_credentials where user_id = old.auth_id));
  return null;
end $$;
drop trigger if exists otpechatka_xodim on public.xodimlar;
create trigger otpechatka_xodim after update on public.xodimlar for each row
  when ((old.faol and not new.faol) or (old.ochirilgan_vaqt is null and new.ochirilgan_vaqt is not null) or (old.auth_id is not null and old.auth_id is distinct from new.auth_id))
  execute function public.otpechatka_xodim_trg();

-- ---------------------------------------------------------------- Kirish: PIN funksiyalari
create or replace function public.pin_kirishda() returns jsonb
language plpgsql security definer set search_path = public as $$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; q uuid; pin_ham boolean := false;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  -- faqat yangi sessiya (2 daqiqa ichida yaratilgan) uchun
  if not exists (select 1 from auth.sessions where id = s and created_at > now() - interval '2 minutes') then
    return jsonb_build_object('ok', false, 'kod', 'PIN');
  end if;
  if public.parolsiz_sessiya() then                                        -- 63-qism: faqat PIN bilan qo'shilgan qurilma va ruxsat berilgan rol
    q := case when public.otpechatka_mumkin(x.rol::text) then public.otpechatka_ochgan() end;
    if q is null then
      delete from auth.sessions where id = s;
      return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'Bu qurilmaga barmoq izi bilan kirishga ruxsat yo''q. Login va parol bilan kiring.');
    end if;
    update public.otpechatka set oxirgi = now() where credential_id = q;
    pin_ham := coalesce((public.soz('OTPECHATKA_PIN') #>> '{}')::boolean, false) or x.pin_xesh is null;
  end if;
  daq := coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60);
  if x.pin_xesh is null and q is null then return jsonb_build_object('ok', true, 'pinOrnat', true, 'pinDaqiqa', daq); end if;
  insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi, otpechatka)
  values (s, x.id, case when pin_ham then now() - interval '1 second' else now() + make_interval(mins => daq) end, q)
  on conflict (session_id) do nothing;
  return jsonb_build_object('ok', true, 'pinOrnat', x.pin_xesh is null, 'pinDaqiqa', daq) || case when pin_ham and x.pin_xesh is not null then '{"pinHam": true}'::jsonb else '{}' end;
end $$;

CREATE OR REPLACE FUNCTION public.pin_tekshir(p_pin text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare
  x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; xs int;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if public.parolsiz_begona() then return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'Login va parol bilan qayta kiring.'); end if;   -- 63-qism
  if x.pin_xesh is null then return jsonb_build_object('ok', false, 'kod', 'PIN_ORNAT'); end if;
  -- 52-qism: 5 xatodan keyin sessiya yopilgan — token muddati tugaguncha ham PIN qabul qilinmaydi
  if exists (select 1 from public.pin_tasdiq where session_id = s and xato >= 5) then
    return jsonb_build_object('ok', false, 'kod', 'KIRISH', 'xato', 'PIN 5 marta noto''g''ri. Login va parol bilan qayta kiring.');
  end if;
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
end $function$;

CREATE OR REPLACE FUNCTION public.pin_ornat(p_yangi text, p_parol text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare x public.xodimlar; s uuid := public.joriy_sessiya(); daq int; pw text;
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol and ochirilgan_vaqt is null;
  if x.id is null or s is null then perform public.xato('Kirish kerak'); end if;
  if public.parolsiz_begona() or exists (select 1 from public.pin_tasdiq where session_id = s and xato >= 5) then
    perform public.xato_kod('Login va parol bilan qayta kiring', 'KIRISH');   -- 63-qism: ro'yxatda yo'q yoki o'chirilgan qurilma PIN o'rnata olmaydi
  end if;
  if p_yangi is null or p_yangi !~ '^\S{4,20}$' then perform public.xato('PIN 4 tadan 20 tagacha belgi bo''lsin (harf va raqam, bo''sh joysiz)'); end if;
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
end $function$;

-- ---------------------------------------------------------------- Parol almashsa — qurilmalar ham o'chadi
create or replace function public.auth_foydalanuvchi(p_login text, p_parol text, p_auth uuid default null) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid; em text := lower(p_login) || '@doston.local';
begin
  if length(coalesce(p_parol, '')) < 6 then perform public.xato('Parol kamida 6 belgi bo''lsin'); end if;
  if p_auth is not null and exists (select 1 from auth.users where id = p_auth) then
    update auth.users set encrypted_password = extensions.crypt(p_parol, extensions.gen_salt('bf', 10)), email = em, updated_at = now() where id = p_auth;
    update auth.identities set identity_data = jsonb_build_object('sub', p_auth::text, 'email', em, 'email_verified', true), updated_at = now()
     where user_id = p_auth and provider = 'email';
    perform public.otpechatka_olib_tashla(array(select id from auth.webauthn_credentials where user_id = p_auth));   -- 63-qism
    delete from auth.sessions where user_id = p_auth;          -- eski sessiyalar yopiladi
    return p_auth;
  end if;
  if exists (select 1 from auth.users where email = em) then perform public.xato('Bu login band'); end if;
  uid := gen_random_uuid();
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                          created_at, updated_at, confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', em, extensions.crypt(p_parol, extensions.gen_salt('bf', 10)), now(),
          '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), uid, uid::text, jsonb_build_object('sub', uid::text, 'email', em, 'email_verified', true), 'email', now(), now(), now());
  return uid;
end $$;

create or replace function public.sayt_parolozgartir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare x public.xodimlar; pw text; s uuid := public.joriy_sessiya();
begin
  select * into x from public.xodimlar where auth_id = auth.uid() and faol;
  if x.id is null then perform public.xato_kod('Kirish kerak', 'KIRISH'); end if;
  if not public.pin_ok() then perform public.xato_kod('PIN kodni kiriting', 'PIN'); end if;
  select encrypted_password into pw from auth.users where id = x.auth_id;
  if extensions.crypt(coalesce(p ->> 'eski', ''), pw) <> pw then perform public.xato('Joriy parol noto''g''ri'); end if;
  if length(coalesce(p ->> 'yangi', '')) < 6 then perform public.xato('Yangi parol kamida 6 belgi bo''lsin'); end if;
  update auth.users set encrypted_password = extensions.crypt(p ->> 'yangi', extensions.gen_salt('bf', 10)), updated_at = now() where id = x.auth_id;
  -- 63-qism: boshqa qurilmalarning barmoq izi ham o'chadi (faqat shu qurilmaniki qoladi)
  perform public.otpechatka_olib_tashla(array(select id from auth.webauthn_credentials where user_id = x.auth_id
             and id is distinct from (select otpechatka from public.pin_tasdiq where session_id = s)), s);
  delete from auth.sessions where user_id = x.auth_id and id <> s;   -- boshqa qurilmalardan chiqariladi
  return jsonb_build_object('pinOrnat', false);
end $$;

-- ---------------------------------------------------------------- Sayt
-- Ro'yxat: o'zimning qurilmalarim; admin uchun — hammaniki va kimga ruxsat berilgani
create or replace function public.sayt_otpechatka(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_admin boolean := (c ->> 'admin')::boolean; r jsonb; shu uuid;
begin
  select otpechatka into shu from public.pin_tasdiq where session_id = public.joriy_sessiya();
  r := jsonb_build_object('ruxsat', public.otpechatka_mumkin(c ->> 'rol'),
    'men', coalesce((select jsonb_agg(jsonb_build_object('id', o.credential_id, 'nom', o.nom, 'qoshildi', o.qoshildi, 'oxirgi', o.oxirgi, 'shu', o.credential_id is not distinct from shu) order by o.qoshildi)
                     from public.otpechatka o join auth.webauthn_credentials w on w.id = o.credential_id where o.xodim_id = (c ->> 'xodim')::uuid), '[]'));
  if v_admin then
    r := r || jsonb_build_object('kimga', case jsonb_array_length(public.soz('OTPECHATKA_ROLLAR')) when 0 then 'hech' when 1 then 'admin' else 'hamma' end,
      'hammasi', coalesce((select jsonb_agg(jsonb_build_object('id', o.credential_id, 'nom', o.nom, 'ism', x.ism, 'login', x.login, 'qoshildi', o.qoshildi, 'oxirgi', o.oxirgi) order by x.ism, o.qoshildi)
                     from public.otpechatka o join auth.webauthn_credentials w on w.id = o.credential_id join public.xodimlar x on x.id = o.xodim_id), '[]'));
  end if;
  return r;
end $$;

-- Qurilma qo'shish, 1-qadam: PIN. To'g'ri bo'lsa 5 daqiqa ichida bitta qurilma qo'shsa bo'ladi
create or replace function public.sayt_otpechatkaboshla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); px jsonb; s uuid := public.joriy_sessiya();
begin
  if not public.otpechatka_mumkin(c ->> 'rol') then perform public.xato('Barmoq izi bilan kirish sizga yoqilmagan'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;
  -- oxiriga yetmay qolgan (ro'yxatga tushmagan) kalitlar tozalanadi, aks holda telefon «allaqachon qo'shilgan» deb qaytaradi
  delete from auth.webauthn_credentials w where w.user_id = auth.uid() and not exists (select 1 from public.otpechatka o where o.credential_id = w.id);
  if (select count(*) from public.otpechatka where xodim_id = (c ->> 'xodim')::uuid) >= 5 then perform public.xato('Ko''pi bilan 5 ta qurilma qo''shiladi. Avval keraksizini o''chiring'); end if;
  update public.pin_tasdiq set otp_ruxsat = now() + interval '5 minutes' where session_id = s;
  return jsonb_build_object('ok', true);
end $$;

-- 2-qadam: telefon kaliti Supabase'da saqlangan, shu yerda ro'yxatga olinadi
create or replace function public.sayt_otpechatkaqosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); s uuid := public.joriy_sessiya(); v_id uuid := (p ->> 'id')::uuid; tr jsonb;
  v_nom text := coalesce(nullif(left(trim(regexp_replace(coalesce(p ->> 'nom', ''), '[^[:alnum:] .,()+/-]', '', 'g')), 60), ''), 'Qurilma');
begin
  if not public.otpechatka_mumkin(c ->> 'rol') then perform public.xato('Barmoq izi bilan kirish sizga yoqilmagan'); end if;
  update public.pin_tasdiq set otp_ruxsat = null where session_id = s and otp_ruxsat > now();
  if not found then perform public.xato('Vaqt o''tib ketdi. Qaytadan boshlang'); end if;
  select transports into tr from auth.webauthn_credentials w where w.id = v_id and w.user_id = auth.uid() and w.created_at > now() - interval '10 minutes'
     and not exists (select 1 from public.otpechatka o where o.credential_id = w.id);
  if not found then perform public.xato('Qurilma topilmadi. Qaytadan urinib ko''ring'); end if;
  -- faqat qurilmaning o'z qulfi: tegib qo'yish bilan ishlaydigan alohida USB / NFC kalit emas (u kimligini tekshirmaydi)
  if jsonb_typeof(tr) = 'array' and jsonb_array_length(tr) > 0 and not tr ? 'internal' then perform public.xato('Faqat telefon yoki kompyuterning o''z barmoq izi, yuzi yoki ekran qulfi bilan bo''ladi'); end if;
  insert into public.otpechatka (credential_id, xodim_id, nom) values (v_id, (c ->> 'xodim')::uuid, v_nom);
  update public.pin_tasdiq set otpechatka = v_id where session_id = s;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi) values ((c ->> 'xodim')::uuid, 'otpechatka', 'Barmoq izi qo''shildi', v_id::text, jsonb_build_object('nom', v_nom));
  return jsonb_build_object('ok', true, 'nom', v_nom);
end $$;

-- O'chirish: o'ziniki yoki (admin) xohlagan xodimniki. PIN so'ralmaydi: telefon yo'qolganda tez bo'lsin, bu amal faqat kirishni kamaytiradi
create or replace function public.sayt_otpechatkaochir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); o public.otpechatka; kim uuid := (c ->> 'xodim')::uuid; s uuid := public.joriy_sessiya();
begin
  select * into o from public.otpechatka where credential_id = (p ->> 'id')::uuid and (xodim_id = kim or (c ->> 'admin')::boolean);
  if o.credential_id is null then perform public.xato('Qurilma topilmadi'); end if;
  perform public.otpechatka_olib_tashla(array[o.credential_id], s);
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski) values (kim, 'otpechatka', 'Barmoq izi o''chirildi', o.credential_id::text,
    jsonb_build_object('nom', o.nom, 'xodim', (select login from public.xodimlar where id = o.xodim_id)));
  return jsonb_build_object('ok', true);
end $$;

-- Kimga ruxsat: hech / admin / hamma. Admin, PIN bilan
create or replace function public.sayt_otpechatkasoz(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); px jsonb; v jsonb;
begin
  perform public.sayt_admin(c);
  v := case p ->> 'kimga' when 'hech' then '[]' when 'admin' then '["superadmin"]' when 'hamma' then '["superadmin", "oqituvchi", "kassir"]' end::jsonb;
  if v is null then perform public.xato('Kimga ruxsat berilishini tanlang'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi) values ((c ->> 'xodim')::uuid, 'sozlamalar', 'Barmoq izi bilan kirish', 'OTPECHATKA_ROLLAR', public.soz('OTPECHATKA_ROLLAR'), v);
  update public.sozlamalar set qiymat = v where kalit = 'OTPECHATKA_ROLLAR';
  return jsonb_build_object('ok', true);
end $$;

revoke execute on function public.otpechatka_mumkin(text), public.parolsiz_sessiya(), public.parolsiz_begona(), public.otpechatka_ochgan(), public.otpechatka_olib_tashla(uuid[], uuid),
  public.otpechatka_xodim_trg(), public.auth_foydalanuvchi(text, text, uuid), public.sayt_otpechatka(jsonb), public.sayt_otpechatkaboshla(jsonb), public.sayt_otpechatkaqosh(jsonb),
  public.sayt_otpechatkaochir(jsonb), public.sayt_otpechatkasoz(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_otpechatka(jsonb), public.sayt_otpechatkaboshla(jsonb), public.sayt_otpechatkaqosh(jsonb), public.sayt_otpechatkaochir(jsonb), public.sayt_otpechatkasoz(jsonb) to authenticated;
