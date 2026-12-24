-- Sinov (54-qism): reestr davomati tushsa ham, ustoz olmaguncha dars «olindi» bo'lmaydi; «Hech kim kelmadi» tugmasi
begin;
select set_config('app.bugun', '2026-12-08', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.sozlamalar (kalit, qiymat) values ('KELAJAK_PUL_OYI', '"2026-12-01"') on conflict (kalit) do update set qiymat = excluded.qiymat;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
insert into public.xodimlar (id, login, ism, rol, telegram_id) values
  ('74000000-0000-0000-0000-000000000001', 'admin14', 'Admin', 'superadmin', 14001), ('74000000-0000-0000-0000-000000000002', 'ustoz14', 'Ustoz', 'oqituvchi', 14002);
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('74000000-0000-0000-0000-000000000002', '2026-11-01', 50);
-- A — aralash guruh (oddiy + reestr), R — faqat reestr, N — o'qituvchisiz. Se-Pay-Sha: 1, 3, 5, 8, 10 … dekabr. Bugun — 08.12 (seshanba)
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari, oqituvchi_id) values
  (1, 1, 1, 'A', '{2,4,6}', '74000000-0000-0000-0000-000000000002'), (2, 1, 1, 'R', '{2,4,6}', '74000000-0000-0000-0000-000000000002'), (3, 1, 1, 'N', '{2,4,6}', null);
update public.guruh_oqituvchi set boshlanish = '2026-11-01';
select public.guruh_darslari(g, '2026-11-01', '2026-12-31') from generate_series(1, 3) g \g /dev/null
insert into public.oquvchilar (id, fish) values (1, 'Oddiy Bola'), (2, 'Reestr Aralash'), (3, 'Reestr Yolgiz'), (4, 'Ustozsiz Bola');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (1, 1, 1, 'M-O', '2026-11-01', false), (2, 2, 1, 'M-R', '2026-11-01', true),
  (3, 3, 1, 'M-Y', '2026-11-01', true), (4, 4, 1, 'M-N', '2026-11-01', false);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (1, 1, '2026-11-01'), (2, 1, '2026-11-01'), (3, 2, '2026-11-01'), (4, 3, '2026-11-01');
insert into public.narxlar (yozilish_id, oydan, narx) values (1, '2026-11-01', 200000), (4, '2026-11-01', 200000);
insert into public.reestr_malumot (oquvchi_id, jshshir) values (2, '30000000000002'), (3, '30000000000003');
insert into public.kelajak_kalit (xesh) values (encode(extensions.digest('k14', 'sha256'), 'hex'));
insert into public.ota_onalar (id, telegram_id, telefon, ism) select ('74000000-0000-0000-0000-00000000010' || i)::uuid, 14100 + i, '99890000000' || i, 'Ota-ona ' || i from generate_series(1, 2) i;
insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat) select ('74000000-0000-0000-0000-00000000010' || i)::uuid, i, 'tasdiqlangan' from generate_series(1, 2) i;
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql as $$
  select '{"rol":"superadmin","admin":true,"kassir":false,"xodim":"74000000-0000-0000-0000-000000000001","login":"admin14","ism":"Admin"}'::jsonb $$;
create or replace function public.mini_ota_ona_(p_init text) returns public.ota_onalar language sql as $$ select * from public.ota_onalar where telegram_id = p_init::bigint $$;
create or replace function pg_temp.ok(b boolean, t text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || t $$;
-- Kelajak: h — sana → holat (2 keldi, 1 kelmadi); qolgan Se-Pay-Sha — 3 (rejada)
create or replace function pg_temp.yukla(h2 jsonb, h3 jsonb) returns jsonb language plpgsql as $$
declare j jsonb;
begin
  j := public.kelajak_yukla('k14', '2026-12', (select jsonb_agg(jsonb_build_object('id', q.i, 'fullName', 'BOLA ' || q.i, 'pinfl', '3000000000000' || q.i, 'extraActivityId', 960,
    'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', (select jsonb_agg(jsonb_build_object('attendanceStatus',
       coalesce((q.h ->> k::date::text)::int, case when extract(isodow from k) in (2, 4, 6) then 3 else 4 end), 'markedAt', k::date || 'T00:00:00') order by k)
       from generate_series('2026-12-01'::date, '2026-12-31', '1 day') k))) from (values (2, h2), (3, h3)) q(i, h)));
  perform public.kelajak_hisobla();
  return j;
end $$;
create or replace function pg_temp.jq(k text) returns jsonb language sql as $$   -- jurnaldagi qator (A guruh)
  select q from jsonb_array_elements(public.sayt_jurnal('{"fan":"Matematika","guruh":"A","oy":"2026-12"}') -> 'qatorlar') q where q ->> 'id' = k $$;
create or replace function pg_temp.d(s date, g int default 1) returns int language sql as $$ select id from public.darslar where guruh_id = g and sana = s $$;

-- O'qituvchi 1, 3, 5-dekabrni belgilagan (Oddiy bola keldi). 8-dekabr (bugun) — hali belgilanmagan
insert into public.davomat (dars_id, yozilish_id, keldi) select pg_temp.d(s::date), 1, true from unnest(array['2026-12-01', '2026-12-03', '2026-12-05']) s;

insert into public.oquvchilar (id, fish) values (5, 'Ikkinchi Oddiy');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) values (5, 5, 1, 'M-K', '2026-11-01');
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (5, 1, '2026-11-01');
insert into public.narxlar (yozilish_id, oydan, narx) values (5, '2026-11-01', 200000);
create or replace function pg_temp.bel(k text, s date, v boolean, vz int default 0) returns jsonb language sql as $$
  select public.sayt_belgila(jsonb_build_object('fan', 'Matematika', 'guruh', 'A', 'ozg', jsonb_build_array(jsonb_build_object('id', k, 'c', pg_temp.d(s) * 2 + vz, 'v', v)))) $$;
create or replace function pg_temp.olindi(s date, v boolean) returns jsonb language sql as $$
  select public.sayt_davomatolindi(jsonb_build_object('fan', 'Matematika', 'guruh', 'A', 'dars', pg_temp.d(s) * 2, 'olindi', v)) $$;
create or replace function pg_temp.bekat(s date) returns boolean language sql as $$   -- belgilanmaganlar ro'yxatidami
  select coalesce(public.oy_tahlil('2026-12-01', null) -> 'guruh' -> 'Matematika|A' -> 'belgilanmagan' ? s::text, false) $$;
create temp table bal as select yozilish_id, hisob, tolangan, zarar, qarz, avans, avto_zarar from public.balans;

-- 1, 3, 5-dekabr: birinchi bola keldi, ikkinchisi yo'q. 8-dekabr (bugun): faqat Kelajak'dan reestr bola keldi
select pg_temp.yukla('{"2026-12-01":2,"2026-12-03":2,"2026-12-05":2,"2026-12-08":2}', '{"2026-12-01":2,"2026-12-03":2,"2026-12-05":2,"2026-12-08":2}') \g /dev/null
select pg_temp.ok((select keldi and manba = 'kelajak_edu' from public.davomat where dars_id = pg_temp.d('2026-12-08') and yozilish_id = 2), 'reestr belgisi Kelajak edu''dan tushdi');
select pg_temp.ok(not public.dars_otildi(pg_temp.d('2026-12-08')), 'faqat reestr kelgan: dars olinmagan');
select pg_temp.ok(public.dars_otildi(pg_temp.d('2026-12-08', 2)), 'faqat reestr o''quvchili guruh: Kelajak belgisi yetarli');
-- belgi qo'yib olindi
select pg_temp.bel('M-O', '2026-12-08', true) \g /dev/null
select pg_temp.ok(public.dars_otildi(pg_temp.d('2026-12-08')), 'ustoz bittasini «Keldi» dedi: dars olindi');
select pg_temp.bel('M-O', '2026-12-08', false) \g /dev/null
select pg_temp.ok(not public.dars_otildi(pg_temp.d('2026-12-08')), 'belgi qo''yib olindi: dars yana olinmagan');
select pg_temp.bel('M-R', '2026-12-08', true, 1) \g /dev/null
select pg_temp.ok(not public.dars_otildi(pg_temp.d('2026-12-08')), 'reestr bolaning vazifasi davomat o''rniga o''tmaydi');
select pg_temp.bel('M-O', '2026-12-08', true, 1) \g /dev/null
select pg_temp.ok(not public.dars_otildi(pg_temp.d('2026-12-08')), 'oddiy bolaning vazifasi ham davomat emas');
select pg_temp.ok((select foiz from public.dav_oy('2026-12-01') where yozilish_id = 1) = 1, 'foiz: olinmagan dars «kelmadi» bo''lib sanalmaydi');
select pg_temp.ok((select count(*) from jsonb_array_elements(public.mini_farzand('14101', 1) -> 'fanlar' -> 0 -> 'darslar') x where (x ->> 'otildi')::boolean and not coalesce((x ->> 'keldi')::boolean, false)) = 0, 'ota-ona sahifasi: «Kelmadi» yo''q');
select pg_temp.ok((select (x ->> 'belgilandi')::boolean = false and (x ->> 'reestrKeldi')::int = 1 from jsonb_array_elements(public.sayt_bosh('{}') -> 'bugungi') x where x ->> 'guruh' = 'A'), 'bosh sahifa: olinmagan, reestr 1 ta keldi');
select pg_temp.ok((select not (x ->> 'otdi')::boolean and not (x ->> 'olindi')::boolean from jsonb_array_elements(public.sayt_jurnal('{"fan":"Matematika","guruh":"A","oy":"2026-12"}') -> 'darslar') x where x ->> 'sana' = '2026-12-08'), 'jurnal: olinmagan');
select set_config('app.bugun', '2026-12-09', true) \g /dev/null
select pg_temp.ok(pg_temp.bekat('2026-12-08'), 'ertasi kuni belgilanmaganlar ro''yxatida');
select pg_temp.ok((select (x ->> 'matn') like '%Ustoz davomatni olmagan%' from jsonb_array_elements(public.sayt_bosh('{}') -> 'diqqat') x where x ->> 'tur' = 'davomat' and x ->> 'sarl' like 'A ·%'), 'bosh sahifa «Diqqat»: ustoz olmagan');
select pg_temp.ok((select (o ->> 'belgilanmagan')::jsonb @> '[{"guruh":"A","soni":1}]' from jsonb_array_elements(public.sayt_oyyopish('{}') -> 'oylar') o where o ->> 'oy' = '2026-12'), 'oy yopish: 1 ta belgilanmagan');
select set_config('app.bugun', '2026-12-08', true) \g /dev/null
-- kechki xabar
savepoint k;
select public.bot_kechki() \g /dev/null
select pg_temp.ok((select count(*) from public.xabar_navbat where turi = 'kelmadi') = 0, 'kechki xabar: ota-onaga «kelmadi» ketmaydi');
select pg_temp.ok((select matn like '%dars belgilanmagan%Reestr davomati Kelajak edu%' from public.xabar_navbat where turi = 'oqt_kunlik'), 'kechki xabar: ustozga reestr tushgani, dars belgilanmagani aytiladi');
rollback to k;
-- haqiqatan hech kim kelmagan
select pg_temp.olindi('2026-12-08', true) \g /dev/null
select pg_temp.ok(public.dars_otildi(pg_temp.d('2026-12-08')), '«Hech kim kelmadi»: dars olindi');
select pg_temp.ok((select foiz from public.dav_oy('2026-12-01') where yozilish_id = 1) = 0.75, '«Hech kim kelmadi»: foizga kiradi (3 / 4)');
savepoint k;
select public.bot_kechki() \g /dev/null
select pg_temp.ok((select count(*) from public.xabar_navbat where turi = 'kelmadi') = 1, '«Hech kim kelmadi»: oddiy bolaning ota-onasiga xabar boradi, reestrnikiga yo''q');
rollback to k;
select pg_temp.bel('M-O', '2026-12-08', true) \g /dev/null
select pg_temp.ok((select davomat_olindi is null and davomat_oldi is null from public.darslar where id = pg_temp.d('2026-12-08')), 'kimdir «Keldi» bo''lsa, «Hech kim kelmadi» bo''shaydi');
do $$ begin perform pg_temp.olindi('2026-12-08', true); raise notice 'FAIL  «Keldi» turganda «Hech kim kelmadi» o''tdi'; exception when others then raise notice 'PASS  «Keldi» turganda «Hech kim kelmadi» o''tmaydi: %', sqlerrm; end $$;
select pg_temp.bel('M-O', '2026-12-08', false) \g /dev/null
select pg_temp.olindi('2026-12-08', true), pg_temp.olindi('2026-12-08', false) \g /dev/null
select pg_temp.ok(not public.dars_otildi(pg_temp.d('2026-12-08')), '«Hech kim kelmadi» qaytarildi: dars olinmagan');
do $$ begin perform pg_temp.olindi('2026-12-29', true); raise notice 'FAIL  kelgusi dars'; exception when others then raise notice 'PASS  kelgusi darsni olindi deb bo''lmaydi: %', sqlerrm; end $$;
select pg_temp.ok(not has_function_privilege('anon', 'public.sayt_davomatolindi(jsonb)', 'execute'), 'anon chaqira olmaydi');
select pg_temp.ok(not exists (select 1 from bal o join public.balans b using (yozilish_id) join public.yozilishlar y on y.id = b.yozilish_id
  where not y.reestr and (b.hisob, b.tolangan, b.zarar, b.qarz, b.avans, b.avto_zarar) is distinct from (o.hisob, o.tolangan, o.zarar, o.qarz, o.avans, o.avto_zarar)), 'pul hisobi o''zgarmaydi');
rollback;
