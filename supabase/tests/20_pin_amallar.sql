-- Sinov (59-qism): oyni yopish, to'lovni bekor qilish, zararni tasdiqlash — har safar PIN bilan.
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into auth.users (id, email, encrypted_password) values ('00000000-0000-0000-0000-000000000018', 'a19@doston.local', 'x'), ('00000000-0000-0000-0000-000000000019', 'u19@doston.local', 'x');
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
insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) values (1, 1, '2026-11-01', '2026-12-01', 'ketdi'), (1, 1, '2026-12-14', null, null), (2, 1, '2026-11-01', null, null),
  (3, 1, '2026-11-01', '2026-12-10', 'otdi'), (3, 2, '2026-12-11', null, null), (4, 1, '2026-11-01', null, null), (5, 1, '2026-11-01', null, null);
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (1, '2026-11-05', 250000, 'Naqd'), (1, '2026-12-14', 250000, 'Naqd'), (4, '2026-11-05', 200000, 'Naqd'), (4, '2026-12-05', 250000, 'Naqd');
update public.sozlamalar set qiymat = '"2026-12-01"' where kalit = 'KETGAN_HISOB_OYI';
update public.azolik set tugash = '2026-12-10', sabab = 'ketdi' where yozilish_id in (2, 5);
update public.yozilishlar set holat = 'Ketgan', ketgan_sana = '2026-12-10' where id in (2, 5);
insert into public.davomat (dars_id, yozilish_id, keldi) select id, 1, true from public.darslar where guruh_id = 1 and sana in ('2026-12-15', '2026-12-17');
select public.hammasini_hisobla() \g /dev/null
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.h(k int, m date) returns bigint language sql as $$ select summa from public.oylik_hisob where yozilish_id = k and oy = m $$;
select pg_temp.kim(18) \g /dev/null
create or replace function pg_temp.surat() returns text language sql as $$ select md5(string_agg(t, '|' order by t)) from (select 'b' || x::text t from public.balans x union all select 't' || x::text from public.tolovlar x
  union all select 'o' || x::text from public.oylik_hisob x union all select 'y' || x::text from public.oy_yopish x union all select 'd' || x::text from public.davlat_tushum x union all select 'n' || x::text from public.hisob_navbat x) z $$;
create or replace function pg_temp.xs() returns int language sql as $$ select xato from public.pin_tasdiq where session_id = '10000000-0000-0000-0000-000000000018' $$;
create or replace function pg_temp.kut(k int) returns bigint language sql as $$ select avto_zarar from public.balans where yozilish_id = k $$;
insert into public.davlat_tushum (id, oy, sana, jami) values (1, '2026-11-01', '2026-12-05', 1000);
insert into public.tolovlar (id, yozilish_id, sana, summa, usul, davlat_tushum_id) values (901, 3, '2026-12-05', 1000, 'Davlat', 1), (902, 4, '2026-12-05', 2000, 'Davlat', 1);
create temp table s0 as select pg_temp.surat() x, pg_temp.kut(2) k2, pg_temp.kut(5) k5; create temp table r (j jsonb); create temp table am (n text, q text);
select pg_temp.ok((select k2 > 0 and k5 > 0 from s0), 'boshida ikki ketganning qarzi tasdiq kutadi');
insert into am values
  ('to''lovni bekor qilish', $q$select public.sayt_tolovbekor('{"q":PQ,"sabab":"xato yozilgan"PIN}')$q$),
  ('davlat partiyasini bekor qilish', $q$select public.sayt_davlatbekor('{"id":1,"sabab":"xato yozilgan"PIN}')$q$),
  ('zararni tasdiqlash (bir nechta)', $q$select public.sayt_zarartasdiq('{"royxat":[{"id":"I-1078","summa":K2},{"id":"I-1081","summa":K5}]PIN}')$q$),
  ('to''lov oynasida «Zarar»', $q$select public.sayt_tolovqosh('{"id":"I-1078","usul":"Zarar","summa":"","amalKalit":"zz-1"PIN}')$q$),
  ('oyni yopish (bo''lib)', $q$select public.sayt_oyyop('{"oy":"2026-11","qism":true PIN}')$q$),
  ('oyni yopish (davomi)', $q$select public.sayt_oyyop('{"oy":"2026-11","qism":true,"davom":true PIN}')$q$),
  ('oyni yopish', $q$select public.sayt_oyyop('{"oy":"2026-11"PIN}')$q$);
update am set q = replace(replace(replace(q, 'PQ', (select min(id)::text from public.tolovlar where yozilish_id = 1)), 'K2', (select k2::text from s0)), 'K5', (select k5::text from s0));
create or replace function pg_temp.ish(x text) returns jsonb language plpgsql as $$ declare j jsonb; begin execute x into j; return j; end $$;
-- PINsiz va xato PIN bilan hech narsa yozilmaydi
select pg_temp.ok(pg_temp.xatomi(replace(q, 'PIN}', '}')) like '%PIN kod kerak%', n || ': PINsiz rad etiladi') from am;
select pg_temp.ok(pg_temp.surat() = (select x from s0) and pg_temp.xs() = 0, 'PINsiz urinishlar hech narsani o''zgartirmadi');
do $$ declare a record; j jsonb; begin for a in select * from am loop
  j := pg_temp.ish(replace(a.q, 'PIN}', ',"pin":"9999"}')); insert into r values (j || jsonb_build_object('n', a.n, 'xs', pg_temp.xs(), 'bir', pg_temp.surat() = (select x from s0)));
  update public.pin_tasdiq set xato = 0; end loop; end $$;
select pg_temp.ok(j ->> 'kod' = 'PIN_XATO' and (j ->> 'xs')::int = 1 and (j ->> 'bir')::boolean, (j ->> 'n') || ': xato PIN — urinish sanaldi, hech narsa o''zgarmadi') from r;
select pg_temp.ok((select count(*) from public.amal_kalitlari where kalit = 'zz-1') = 0, 'xato PIN javobi takror kalitiga yozilib qolmadi');
-- PIN dan oldingi tekshiruvlar joyida: ustoz, sababsiz, oddiy to'lov PINsiz
select pg_temp.kim(19) \g /dev/null
select pg_temp.ok(pg_temp.xatomi(replace(q, 'PIN}', ',"pin":"ab12"}')) like '%admin%', n || ': o''qituvchi to''g''ri PIN bilan ham qila olmaydi') from am where n not like 'to''lov oyna%';
select pg_temp.kim(18) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_tolovbekor('{"q":1,"sabab":"","pin":"ab12"}')$$) like '%sababini%', 'sababsiz bekor bo''lmaydi');
select pg_temp.ok((select (public.sayt_tolovqosh('{"id":"I-1080","usul":"Naqd","summa":50000}') ->> 'summa')::int = 50000), 'oddiy to''lov qabul qilish PIN so''ramaydi');
-- To'g'ri PIN bilan
delete from r; insert into r select pg_temp.ish((select replace(q, 'PIN}', ',"pin":"ab12"}') from am where n = 'to''lovni bekor qilish'));
select pg_temp.ok((select j = '{}' from r) and (select bekor from public.tolovlar where yozilish_id = 1 order by id limit 1), 'to''lov bekor bo''ldi');
delete from r; insert into r select pg_temp.ish((select replace(q, 'PIN}', ',"pin":"ab12"}') from am where n like 'davlat%'));
select pg_temp.ok((select j ->> 'ok' = 'true' from r) and (select bool_and(bekor) from public.tolovlar where davlat_tushum_id = 1), 'davlat partiyasi bekor bo''ldi');
delete from r; insert into r select pg_temp.ish((select replace(q, 'PIN}', ',"pin":"ab12"}') from am where n like 'zararni%'));
select pg_temp.ok((select (j ->> 'soni')::int = 2 from r) and pg_temp.kut(2) = 0 and pg_temp.kut(5) = 0 and (select sum(zarar) from public.balans where yozilish_id in (2, 5)) = (select k2 + k5 from s0), 'bitta PIN bilan ikkala zarar tasdiqlandi');
delete from r; insert into r select public.sayt_tolovbekor(jsonb_build_object('q', (select id from public.tolovlar where yozilish_id = 2 and usul = 'Zarar'), 'sabab', 'qaytarildi', 'pin', 'ab12'));
select pg_temp.ok(pg_temp.kut(2) = (select k2 from s0), 'zarar qaytarildi, yana tasdiq kutadi');
delete from r; insert into r select pg_temp.ish((select replace(q, 'PIN}', ',"pin":"ab12"}') from am where n like 'to''lov oyna%')); insert into r select pg_temp.ish((select replace(q, 'PIN}', '}') from am where n like 'to''lov oyna%'));
select pg_temp.ok((select count(distinct j) = 1 and bool_and((j ->> 'summa')::bigint = (select k2 from s0)) from r) and (select count(*) from public.tolovlar where yozilish_id = 2 and usul = 'Zarar' and not bekor) = 1, '«Zarar» bir marta yozildi, takror so''rov ikkinchisini yozmadi');
delete from r; insert into r select pg_temp.ish((select replace(q, 'PIN}', ',"pin":"ab12"}') from am where n like 'oyni yopish (bo%'));
select pg_temp.ok((select (j ->> 'yopildi')::boolean from r) and public.oy_yopiqmi('2026-11-01'), 'oy PIN bilan yopildi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.tolovqosh_(jsonb)', 'execute') and not has_function_privilege('authenticated', 'public.bir_marta(text,jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_oyyop(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'public.oyni_yop(date,uuid)', 'execute') and not has_function_privilege('authenticated', 'public.oyni_muzlat(date,uuid)', 'execute') and has_function_privilege('authenticated', 'public.sayt_zarartasdiq(jsonb)', 'execute'), 'PINsiz aylanma yo''l yo''q (huquqlar)');
rollback;
