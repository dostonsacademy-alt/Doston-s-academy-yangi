-- Sinov (55-qism): oy yopiq turib o'quvchi narxini tuzatish, har safar PIN.
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into auth.users (id, email, encrypted_password) values ('00000000-0000-0000-0000-000000000018', 'a18@doston.local', 'x'), ('00000000-0000-0000-0000-000000000019', 'u18@doston.local', 'x');
insert into auth.sessions (id, user_id) values ('10000000-0000-0000-0000-000000000018', '00000000-0000-0000-0000-000000000018'), ('10000000-0000-0000-0000-000000000019', '00000000-0000-0000-0000-000000000019');
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Ingliz tili', 'I');
insert into public.xodimlar (id, auth_id, login, ism, rol, pin_xesh) values
  ('80000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000018', 'admin18', 'Admin', 'superadmin', extensions.crypt('ab12', extensions.gen_salt('bf'))),
  ('80000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000019', 'ustoz18', 'Ustoz', 'oqituvchi', extensions.crypt('ab12', extensions.gen_salt('bf')));
insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) values ('10000000-0000-0000-0000-000000000018', '80000000-0000-0000-0000-000000000001', now() + interval '1 hour'),
  ('10000000-0000-0000-0000-000000000019', '80000000-0000-0000-0000-000000000002', now() + interval '1 hour');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('80000000-0000-0000-0000-000000000002', '2026-11-01', 50);
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'G5', '80000000-0000-0000-0000-000000000002', '{2,4,6}'), (2, 1, 1, 'G6', '80000000-0000-0000-0000-000000000002', '{2,4,6}');
update public.guruh_oqituvchi set boshlanish = '2026-11-01';
select public.guruh_darslari(g, '2026-11-01', '2026-12-31') from generate_series(1, 2) g \g /dev/null
insert into public.oquvchilar (id, fish) select k, 'Sinov bola ' || k from generate_series(1, 5) k;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) select k, k, 1, 'I-10' || (76 + k), '2026-11-01' from generate_series(1, 5) k;
insert into public.narxlar (yozilish_id, oydan, narx) select k, '2026-11-01', 250000 from generate_series(1, 5) k;
insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) values (1, 1, '2026-11-01', null, null), (2, 1, '2026-11-01', null, null),
  (3, 1, '2026-11-01', '2026-12-10', 'otdi'), (3, 2, '2026-12-11', null, null), (4, 1, '2026-11-01', null, null), (5, 1, '2026-11-01', null, null);
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (1, '2026-11-05', 250000, 'Naqd'), (1, '2026-12-14', 250000, 'Naqd'), (4, '2026-11-05', 200000, 'Naqd'), (4, '2026-12-05', 250000, 'Naqd');
insert into public.davomat (dars_id, yozilish_id, keldi) select id, 1, true from public.darslar where guruh_id = 1 and sana in ('2026-12-15', '2026-12-17');
select public.hammasini_hisobla() \g /dev/null
insert into public.oy_yopish (oy) values ('2026-11-01'); update public.oylik_hisob set yopilgan = true where oy = '2026-11-01';
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.h(k int, m date) returns bigint language sql as $$ select summa from public.oylik_hisob where yozilish_id = k and oy = m $$;
select pg_temp.kim(18) \g /dev/null

-- 5) Yopiq oy: narx (bir nechta birdan)
create temp table r as select public.sayt_oynarx('{"oy":"2026-11"}') j;
select pg_temp.ok((select (j ->> 'yopiq')::boolean and jsonb_array_length(j -> 'royxat') = 5 from r), 'noyabr narxlari ro''yxati');
delete from r; insert into r select public.sayt_oynarxsaqla('{"oy":"2026-11","faqat":true,"tekshir":true,"royxat":[{"id":"I-1077","narx":200000},{"id":"I-1081","narx":300000,"cheg":10}]}');
select pg_temp.ok((select jsonb_array_length(j -> 'natija') = 2 and (j #>> '{natija,0,keyin,oylar,2026-11,hisob}')::int = 200000 and (j #>> '{natija,0,keyin,avans}')::int = 50000
  and (j #>> '{natija,0,oldin,oylar,2026-11,ulush}')::int = 125000 and (j #>> '{natija,0,keyin,oylar,2026-11,ulush}')::int = 100000 from r) and pg_temp.h(1, '2026-11-01') = 250000, 'ko''rish: hisob, avans, ustoz ulushi; saqlanmadi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oynarxsaqla('{"oy":"2026-11","sabab":"xato","royxat":[{"id":"I-1077","narx":200000}]}')$$) like '%PIN kod kerak%', 'narx: PIN siz saqlanmaydi');
select public.sayt_oynarxsaqla('{"oy":"2026-11","faqat":true,"sabab":"narx xato","pin":"ab12","royxat":[{"id":"I-1077","narx":200000},{"id":"I-1081","narx":300000,"cheg":10}]}') \g /dev/null
select pg_temp.ok(pg_temp.h(1, '2026-11-01') = 200000 and pg_temp.h(1, '2026-12-01') = 250000 and pg_temp.h(5, '2026-11-01') = 270000 and pg_temp.h(5, '2026-12-01') = 250000
  and (select bool_and(yopilgan) from public.oylik_hisob where oy = '2026-11-01'), 'faqat noyabr o''zgardi, dekabr eski narxda, oy yopiq');
select public.sayt_oynarxsaqla('{"oy":"2026-11","faqat":false,"sabab":"narx xato","pin":"ab12","royxat":[{"id":"I-1081","narx":220000}]}') \g /dev/null
select pg_temp.ok(pg_temp.h(5, '2026-11-01') = 220000 and pg_temp.h(5, '2026-12-01') = 220000, 'shu oydan boshlab hamma oylarga');
select pg_temp.ok((select count(*) from public.amallar_jurnali where amal = 'Yopilgan oy narxi tuzatildi') = 3, 'har o''quvchi jurnalda');
select pg_temp.ok(pg_temp.xatomi($$update public.narxlar set narx = 1 where yozilish_id = 2 and oydan = '2026-11-01'$$) like '%yopilgan%', 'boshqa yo''l bilan yopiq oy narxi o''zgarmaydi');
delete from r; insert into r select public.sayt_oynarxsaqla('{"oy":"2026-11","pin":"xato","royxat":[{"id":"I-1078","narx":1000}]}');
select pg_temp.ok((select j ->> 'pinXato' like '%4 ta urinish%' and j ->> 'kod' = 'PIN_XATO' from r) and pg_temp.h(2, '2026-11-01') = 250000 and public.pin_ok(), 'xato PIN: saqlanmadi, urinish sanaldi, sessiya ochiq');
select public.sayt_oynarxsaqla('{"oy":"2026-11","faqat":true,"pin":"ab12","royxat":[{"id":"I-1078","narx":240000}]}') \g /dev/null
select pg_temp.ok(pg_temp.h(2, '2026-11-01') = 240000 and (select xato = 0 from public.pin_tasdiq where session_id = '10000000-0000-0000-0000-000000000018'), 'izohsiz ham saqlanadi, to''g''ri PIN urinishlarni nolladi');
create temp table s as select yozilish_id, oy, summa, yopilgan, zarar, kut_zarar, oqituvchi_id from public.oylik_hisob; select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(not exists (select * from s except select yozilish_id, oy, summa, yopilgan, zarar, kut_zarar, oqituvchi_id from public.oylik_hisob), 'umumiy qayta hisob natijani o''zgartirmaydi');

-- 7) Huquq va 5 urinish
select pg_temp.kim(19) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oynarx('{"oy":"2026-11"}')$$) like '%faqat admin%', 'ustoz tuzata olmaydi');
select pg_temp.kim(18) \g /dev/null
select public.amal_pin('{"pin":"q"}') from generate_series(1, 4) \g /dev/null
delete from r; insert into r select public.amal_pin('{"pin":"q"}');
select pg_temp.ok((select j ->> 'kod' = 'KIRISH' from r) and not exists (select 1 from auth.sessions where id = '10000000-0000-0000-0000-000000000018'), '5 xato: sessiya yopildi');
select pg_temp.ok((public.amal_pin('{"pin":"ab12"}') ->> 'kod') = 'KIRISH', 'yopilgandan keyin to''g''ri PIN ham o''tmaydi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.amal_pin(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_oynarxsaqla(jsonb)', 'execute') and has_function_privilege('authenticated', 'public.sayt_oynarxsaqla(jsonb)', 'execute'), 'huquqlar');
rollback;
