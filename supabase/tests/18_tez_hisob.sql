-- Sinov (56-qism): oyni ochish / yopish bo'lib-bo'lib hisoblanadi, chala qolsa ham ma'lumot buzilmaydi.
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Ingliz tili', 'I');
insert into public.xodimlar (id, login, ism, rol) values ('70000000-0000-0000-0000-000000000001', 'admin17', 'Admin', 'superadmin'), ('70000000-0000-0000-0000-000000000002', 'ustoz17', 'Ustoz', 'oqituvchi');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('70000000-0000-0000-0000-000000000002', '2026-11-01', 50);
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql stable as $$
  select jsonb_build_object('xodim', case when p ->> 'kim' = 'u' then '70000000-0000-0000-0000-000000000002' else '70000000-0000-0000-0000-000000000001' end,
    'admin', p ->> 'kim' is distinct from 'u', 'kassir', false, 'oqt', null, 'rol', case when p ->> 'kim' = 'u' then 'oqituvchi' else 'superadmin' end, 'login', 'x', 'ism', 'Admin') $$;
create or replace function public.amal_pin(p jsonb) returns jsonb language sql as $$ select null::jsonb $$;   -- PIN 18-sinovda
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'G', '70000000-0000-0000-0000-000000000002', '{2,4,6}');
insert into public.oquvchilar (id, fish) select k, 'Sinov ' || k from generate_series(1, 40) k;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) select k, k, 1, 'I-' || (1000 + k), '2026-11-01' from generate_series(1, 40) k;
insert into public.narxlar (yozilish_id, oydan, narx) select k, '2026-11-01', 200000 from generate_series(1, 40) k;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select k, 1, '2026-11-01' from generate_series(1, 40) k;
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;

-- 1) Yopish: birinchi bo'lak chala qolsa oy ochiq turadi
select public.hisob_navbatga() \g /dev/null
select pg_temp.ok(public.hisob_navbat_ishla(0) = 39, 'bo''lak: vaqt tugasa bittadan keyin to''xtaydi, 39 tasi qoldi');
select pg_temp.ok((public.sayt_men('{}') ->> 'hisobQoldi')::int = 39, 'sayt qancha qolganini ko''radi');
select pg_temp.ok(not public.oy_yopiqmi('2026-11-01'), 'chala hisobda oy yopilmaydi');
create temp table r as select public.sayt_oyyop('{"oy":"2026-11","qism":true}') j;
select pg_temp.ok((select (j ->> 'yopildi')::boolean and (j ->> 'qoldi')::int = 0 and (j ->> 'qator')::int = 40 from r) and public.oy_yopiqmi('2026-11-01'), 'hisob tugagach oy yopildi, 40 qator muzladi');
select pg_temp.ok(not exists (select 1 from public.hisob_navbat), 'navbat bo''sh');

-- 2) Yopilgan oy qayta hisobda o'zgarmaydi, ochilgach yangi ma'lumot bilan hisoblanadi
insert into public.narxlar (yozilish_id, oydan, narx) values (1, '2026-10-01', 999000) on conflict do nothing;
select set_config('app.kochirish', 'on', true) \g /dev/null
do $$ begin perform set_config('session_replication_role', 'replica', true); update public.narxlar set narx = 300000 where yozilish_id = 2; perform set_config('session_replication_role', 'origin', true); end $$;
select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok((select summa from public.oylik_hisob where yozilish_id = 2 and oy = '2026-11-01') = 200000, 'yopiq noyabr narx o''zgarsa ham 200 000');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oyoch('{"oy":"2026-11","sabab":"x","qism":true}')$$) like '%Nima uchun%', 'sababsiz ochilmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oyoch('{"oy":"2026-11","sabab":"tuzatish","kim":"u"}')$$) is not null and public.oy_yopiqmi('2026-11-01'), 'ustoz oyni ocha olmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_hisobdavom('{"kim":"u"}')$$) is not null, 'ustoz hisoblashni boshlay olmaydi');
delete from r; insert into r select public.sayt_oyoch('{"oy":"2026-11","sabab":"narx xato","qism":true}');
select pg_temp.ok((select (j ->> 'jami')::int = 40 and (j ->> 'qoldi')::int = 0 from r) and not public.oy_yopiqmi('2026-11-01'), 'noyabr ochildi, hamma hisoblandi');
select pg_temp.ok((select summa from public.oylik_hisob where yozilish_id = 2 and oy = '2026-11-01') = 300000, 'ochilgach yangi narx: 300 000');
select pg_temp.ok((select count(*) from public.amallar_jurnali where amal = 'Oy qayta ochildi') = 1, 'ochish jurnalda');

-- 3) Eski sahifa (qism yo'q) — bir martada, avvalgidek
delete from r; insert into r select public.sayt_oyyop('{"oy":"2026-11"}');
select pg_temp.ok((select (j ->> 'qator')::int = 40 from r) and public.oy_yopiqmi('2026-11-01'), 'eski sahifadan ham yopiladi');
delete from r; insert into r select public.sayt_oyoch('{"oy":"2026-11","sabab":"yana"}');
select pg_temp.ok(not public.oy_yopiqmi('2026-11-01'), 'eski sahifadan ham ochiladi');

-- 4) «Hammasini qayta hisoblash» va davom ettirish
delete from r; insert into r select public.sayt_yangila('{"qism":true}');
select pg_temp.ok((select (j ->> 'jami')::int = 40 and (j ->> 'qoldi')::int = 0 from r), 'yangila bo''lib hisoblaydi');
select public.hisob_navbatga() \g /dev/null
select pg_temp.ok((public.sayt_hisobdavom('{}') ->> 'qoldi')::int = 0, 'davom ettirish navbatni tugatadi');
-- 5) Kesh tranzaksiyada qolib ketmaydi, huquqlar yopiq
select pg_temp.ok(coalesce(current_setting('app.ky_202612', true), '') = '', 'Kelajak keshi tozalangan');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.hisob_navbat_ishla(int)', 'execute') and not has_function_privilege('anon', 'public.sayt_hisobdavom(jsonb)', 'execute')
  and has_function_privilege('authenticated', 'public.sayt_hisobdavom(jsonb)', 'execute') and not has_table_privilege('authenticated', 'public.hisob_navbat', 'select'), 'ichki funksiya va navbat jadvali yopiq');
rollback;
