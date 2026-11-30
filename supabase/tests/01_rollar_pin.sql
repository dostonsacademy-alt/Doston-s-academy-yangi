-- Sinov: rollar, PIN, RLS. Ishga tushirish: psql -d da_test -f 00_supabase_stub.sql -f ../migrations/... -f 01_rollar_pin.sql
\set ON_ERROR_STOP 1
begin;
-- Ma'lumot (postgres sifatida)
insert into auth.users (id, email, encrypted_password) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@doston.local', extensions.crypt('admin123', extensions.gen_salt('bf'))),
  ('00000000-0000-0000-0000-00000000000b', 'aziz@doston.local', extensions.crypt('123456', extensions.gen_salt('bf'))),
  ('00000000-0000-0000-0000-00000000000c', 'bobur@doston.local', extensions.crypt('123456', extensions.gen_salt('bf')));
insert into auth.sessions (id, user_id) values
  ('10000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000a'),
  ('10000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000b');
insert into public.filiallar (nom) values ('Markaziy'), ('2-filial');
insert into public.fanlar (nom, id_harf) values ('Matematika', 'M'), ('Ingliz tili', 'I');
insert into public.xodimlar (id, auth_id, login, ism, rol) values
  ('20000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000a', 'admin', 'Administrator', 'superadmin'),
  ('20000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000b', 'aziz', 'Aziz', 'oqituvchi'),
  ('20000000-0000-0000-0000-00000000000c', '00000000-0000-0000-0000-00000000000c', 'bobur', 'Bobur', 'oqituvchi');
insert into public.guruhlar (filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values
  (1, 1, 'Aziz', '20000000-0000-0000-0000-00000000000b', '{2,4,6}'),
  (1, 1, 'Bobur', '20000000-0000-0000-0000-00000000000c', '{2,4,6}');
insert into public.oquvchilar (fish, ota_ona_tel) values ('Rahimov Sardor', '998900000001'), ('Qodirova Malika', '998900000002');
insert into public.yozilishlar (oquvchi_id, fan_id, kod, qoshilgan) values (1, 1, 'M-1003', '2026-11-01'), (2, 1, 'M-1028', '2026-11-01');
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (1, 1, '2026-11-01'), (2, 2, '2026-11-01');
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (1, '2026-11-05', 200000, 'Naqd');

-- 1) Superadmin, PIN hali yo'q (sessiya yangi) — hech narsa ko'rinmaydi
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true),
       set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-00000000000a"}', true) \g /dev/null
select 'PIN yo''q, tolovlar ko''rinadi: ' || count(*) from public.tolovlar;
select 'pin_kirishda: ' || public.pin_kirishda()::text;
select 'pin_ornat: ' || public.pin_ornat('4321')::text;
select 'PIN bor, tolovlar: ' || count(*) || ', guruhlar: ' || (select count(*) from public.guruhlar) from public.tolovlar;
select 'xato PIN: ' || public.pin_tekshir('0000')::text;
select 'xato PIN dan keyin tolovlar: ' || count(*) from public.tolovlar;
select 'to''g''ri PIN: ' || public.pin_tekshir('4321')::text;
select 'tolovlar: ' || count(*) from public.tolovlar;
-- to'g'ridan-to'g'ri yozish taqiqlangan
do $$ begin insert into public.tolovlar (yozilish_id, sana, summa, usul) values (1, current_date, 1, 'Naqd'); raise notice 'XATO: yozish o''tdi!';
exception when insufficient_privilege then raise notice 'to''g''ridan-to''g''ri yozish: taqiqlangan ✓'; end $$;

-- 2) O'qituvchi Aziz
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true),
       set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-00000000000b"}', true) \g /dev/null
select 'oqt pin_kirishda: ' || public.pin_kirishda()::text;
select 'oqt pin_ornat: ' || public.pin_ornat('1111')::text;
select 'oqt guruhlar: ' || string_agg(nom, ', ') from public.guruhlar;
select 'oqt oquvchilar: ' || string_agg(fish, ', ') from public.oquvchilar;
select 'oqt tolovlar: ' || count(*) from public.tolovlar;
select 'oqt xodimlar: ' || string_agg(login, ', ') from public.xodimlar;
select 'oqt superadminmi: ' || public.men_superadmin();
reset role;
-- 3) O'chirish taqiqi
do $$ begin delete from public.tolovlar; raise notice 'XATO: o''chdi!'; exception when others then raise notice 'o''chirish: %', sqlerrm; end $$;
select 'jurnal yozuvlari: ' || count(*) from public.amallar_jurnali;
rollback;
