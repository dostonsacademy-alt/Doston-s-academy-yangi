-- Sinov (52-qism): Kelajak edu bo'sh javobi, aralash guruhda «kelmadi», vazifa belgisi, kelgusi darslar, jadval o'zgarishi, PIN, takror to'lov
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

-- 0) Davomat %: 3 ta o'tilgan darsdan biriga kelgan, qolganida umuman belgilanmagan bola — 33% (100% emas)
insert into public.oquvchilar (id, fish) values (5, 'Kam Kelgan');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) values (5, 5, 1, 'M-K', '2026-11-01');
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (5, 1, '2026-11-01');
insert into public.davomat (dars_id, yozilish_id, keldi) values (pg_temp.d('2026-12-01'), 5, true);
select pg_temp.ok((select foiz from public.dav_oy('2026-12-01') where yozilish_id = 5) = 0.3333, 'davomat %: belgilanmagan darslar ham hisobda: ' || (select foiz from public.dav_oy('2026-12-01') where yozilish_id = 5));

-- 1) Reestr bolaning belgisi Kelajak'dan hali kelmagan — ota-onaga «kelmadi» deb ko'rinmaydi
select pg_temp.ok((select count(*) from jsonb_array_elements(j -> 'darslar') x where (x ->> 'otildi')::boolean) = 0 and (j ->> 'otilgan')::int = 0,
  'ota-ona: Kelajak edu''da hali yo''q darslar «kelmadi» emas (reestr)') from (select public.mini_farzand('14102', 2) -> 'fanlar' -> 0 j) z;

-- 2) Reestr bolaga vazifa belgilandi — davomati «kelmadi» bo'lib qolmaydi
select public.sayt_belgila(jsonb_build_object('fan', 'Matematika', 'guruh', 'A', 'ozg', jsonb_build_array(jsonb_build_object('id', 'M-R', 'c', pg_temp.d('2026-12-01') * 2 + 1, 'v', true)))) \g /dev/null
select pg_temp.ok(pg_temp.jq('M-R') -> 'D' -> 0 = 'null' and (pg_temp.jq('M-R') -> 'V' ->> 0) = '1', 'reestr: vazifa belgilandi, davomat bo''sh qoldi: ' || (pg_temp.jq('M-R') -> 'D' -> 0)::text);

-- 3) Kelajak'da 4 ta «keldi» (1, 3, 5, 8-dekabr). Bugungi darsni o'qituvchi hali belgilamagan
select pg_temp.yukla('{"2026-12-01": 2, "2026-12-03": 2, "2026-12-05": 2, "2026-12-08": 2}', '{"2026-12-01": 2, "2026-12-03": 1, "2026-12-05": 2, "2026-12-08": 2}') \g /dev/null
select pg_temp.ok(pg_temp.jq('M-R') -> 'D' ->> 3 = '1', 'reestr: Kelajak belgisi jurnalga tushdi');
select pg_temp.ok(not (select (x ->> 'belgilandi')::boolean from jsonb_array_elements(public.sayt_bosh('{}') -> 'bugungi') x where x ->> 'guruh' = 'A'),
  'bosh sahifa: aralash guruh bugun hali belgilanmagan (Kelajak belgisi hisob emas)');
select pg_temp.ok((select (x ->> 'belgilandi')::boolean from jsonb_array_elements(public.sayt_bosh('{}') -> 'bugungi') x where x ->> 'guruh' = 'R'), 'bosh sahifa: faqat reestr guruh — Kelajak belgisi yetarli');
select public.bot_kechki() \g /dev/null
select pg_temp.ok(not exists (select 1 from public.xabar_navbat where chat_id = 14101 and turi = 'kelmadi'), 'ota-onaga yolg''on «bugun kelmadi» ketmadi (dars belgilanmagan)');
select pg_temp.ok((select matn like '%A · Matematika — dars belgilanmagan%' from public.xabar_navbat where chat_id = 14002), 'o''qituvchiga: A guruh — dars belgilanmagan');
select set_config('app.bugun', '2026-12-09', true) \g /dev/null
select pg_temp.ok((public.oy_tahlil('2026-12-01') -> 'guruh' -> 'Matematika|A' -> 'belgilanmagan') = '["2026-12-08"]', '«Diqqat»: 8-dekabr belgilanmagan deb chiqdi: '
  || (public.oy_tahlil('2026-12-01') -> 'guruh' -> 'Matematika|A' ->> 'belgilanmagan'));
select pg_temp.ok((pg_temp.jq('M-O') -> 'N' ->> 0)::numeric = 1, 'oddiy bola davomati 100% (belgilanmagan dars hisobga kirmaydi): ' || (pg_temp.jq('M-O') -> 'N' ->> 0));
select pg_temp.ok((public.mini_farzand('14101', 1) -> 'fanlar' -> 0 ->> 'otilgan')::int = 3, 'ota-ona: oddiy bolaga 3 dars, 8-dekabr «kelmadi» emas');
select set_config('app.bugun', '2026-12-08', true) \g /dev/null

-- 4) Vazifa belgisi Kelajak belgisini (K) buzmaydi
select public.sayt_belgila(jsonb_build_object('fan', 'Matematika', 'guruh', 'A', 'ozg', jsonb_build_array(jsonb_build_object('id', 'M-R', 'c', pg_temp.d('2026-12-03') * 2 + 1, 'v', true)))) \g /dev/null
select pg_temp.ok((select v.keldi and v.vazifa and v.manba = 'kelajak_edu' from public.davomat v where dars_id = pg_temp.d('2026-12-03') and yozilish_id = 2), 'vazifa belgilandi — Kelajak belgisi joyida');

-- 5) Kelajak'da bizdagi o'tgan darslardan ko'p belgi — kelgusi darslarga yozilmaydi
select pg_temp.yukla('{"2026-12-01": 2, "2026-12-02": 2, "2026-12-03": 2, "2026-12-04": 2, "2026-12-05": 2, "2026-12-08": 2}', '{"2026-12-01": 2}') \g /dev/null
select pg_temp.ok(not exists (select 1 from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = 2 and d.sana > '2026-12-08'), 'kelgusi darslarga davomat yozilmadi');

-- 6) Kelajak edu bo'sh javob berdi — oy ma'lumoti va reestr puli o'chib ketmaydi
create temp table _s as select summa from public.oylik_hisob where yozilish_id = 2 and oy = '2026-12-01';
create temp table _j as select public.kelajak_yukla('k14', '2026-12', '[]') j;
select public.kelajak_hisobla() \g /dev/null
select pg_temp.ok((select count(*) from public.kelajak_davomat where oy = '2026-12-01') = 2 and (select j ? 'otkazildi' from _j), 'bo''sh javob rad etildi, davomat saqlandi');
select pg_temp.ok((select summa from _s) > 0 and (select summa from _s) = (select summa from public.oylik_hisob where yozilish_id = 2 and oy = '2026-12-01'), 'reestr puli o''zgarmadi: ' || (select summa from _s));

-- 7) Guruh dars kunlari oy o'rtasida o'zgardi — o'tgan kunlarga soxta dars yaratilmaydi, kelgusilari yangilanadi
update public.guruhlar set dars_kunlari = '{1,3,5}' where id = 1;
select public.hamma_darslar() \g /dev/null
select pg_temp.ok((select string_agg(to_char(sana, 'DD'), ' ' order by sana) from public.darslar where guruh_id = 1 and holat = 'rejada' and sana between '2026-12-01' and '2026-12-14') in ('01 03 05 08 09 11 14', '01 03 05 09 11 14'),
  'jadval o''zgardi: ' || (select string_agg(to_char(sana, 'DD'), ' ' order by sana) from public.darslar where guruh_id = 1 and holat = 'rejada' and sana between '2026-12-01' and '2026-12-14'));
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari) values (4, 1, 1, 'Yangi', '{2,4,6}');
select pg_temp.ok((select count(*) from public.darslar where guruh_id = 4 and sana between '2026-12-01' and '2026-12-07') = 3, 'yangi guruhga darslar oy boshidan (avvalgidek)');

-- 8) Takror so'rov (internet uzilib, qayta bosilganda) — to'lov bir marta yoziladi
create temp table _t (n int, j jsonb);
insert into _t select 1, public.sayt_tolovqosh('{"id":"M-O","summa":200000,"usul":"Naqd","amalKalit":"sinov-kalit-0001"}');
insert into _t select 2, public.sayt_tolovqosh('{"id":"M-O","summa":200000,"usul":"Naqd","amalKalit":"sinov-kalit-0001"}');
select pg_temp.ok((select count(*) from public.tolovlar where yozilish_id = 1) = 1 and (select j from _t where n = 1) = (select j from _t where n = 2), 'bir xil kalit — bitta to''lov, javob ham o''sha: '
  || (select count(*) from public.tolovlar where yozilish_id = 1));
select public.sayt_tolovqosh('{"id":"M-O","summa":50000,"usul":"Naqd","amalKalit":"sinov-kalit-0002"}'), public.sayt_tolovqosh('{"id":"M-O","summa":50000,"usul":"Naqd"}') \g /dev/null
select pg_temp.ok((select count(*) from public.tolovlar where yozilish_id = 1) = 3, 'boshqa kalit yoki kalitsiz — alohida to''lov');
select public.sayt_oylikber('{"ism":"Ustoz","summa":100000,"oy":"2026-12","amalKalit":"sinov-kalit-0003"}'), public.sayt_oylikber('{"ism":"Ustoz","summa":100000,"oy":"2026-12","amalKalit":"sinov-kalit-0003"}') \g /dev/null
select pg_temp.ok((select count(*) from public.oyliklar) = 1, 'oylik ham bir marta');
do $$ begin
  perform public.sayt_tolovqosh('{"id":"M-O","summa":1000,"usul":"Naqd","sana":"2027-12-08"}'); raise notice 'FAIL  kelgusi sanali to''lov yozildi';
exception when raise_exception then raise notice 'PASS  kelgusi sanali to''lov: %', left(sqlerrm, 60); end $$;

-- 9) «Oldingi qarz» noto'g'ri o'qilsa (null) — qarz nolga tushib qolmaydi
update public.yozilishlar set oldingi_qarz = 300000 where id = 1;
select public.sayt_moliyasaqla('{"id":"M-O","oldingi":null}') \g /dev/null
select pg_temp.ok((select oldingi_qarz from public.yozilishlar where id = 1) = 300000, 'oldingi qarz null bilan o''chmadi');

-- 12) Kelajak edu chala javobi (20 qatordan 6 tasi): oldingi ma'lumot qoladi; 2 soat uzluksiz takrorlansa — qabul qilinadi
create or replace function pg_temp.kop(n int) returns jsonb language sql as $$
  select public.kelajak_yukla('k14', '2026-12', (select jsonb_agg(jsonb_build_object('id', i, 'fullName', 'BOLA ' || i, 'pinfl', (31000000000000 + i)::text, 'extraActivityId', 960,
    'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', '[{"attendanceStatus":2,"markedAt":"2026-12-01T00:00:00"}]'::jsonb)) from generate_series(1, n) i)) $$;
select pg_temp.ok((pg_temp.kop(20) ->> 'soni')::int = 20, 'to''liq javob qabul qilindi');
select pg_temp.ok((select j ->> 'otkazildi' like '%chala%' from (select pg_temp.kop(6) j) z), 'chala javob (6 / 20) rad etildi');
select pg_temp.ok((select count(*) from public.kelajak_davomat where oy = '2026-12-01') = 20, 'chala javobdan keyin 20 qator joyida');
select pg_temp.ok((pg_temp.kop(18) ->> 'soni')::int = 18, 'biroz kamaygan (18 / 20) — odatdagidek qabul');
select pg_temp.ok(not exists (select 1 from public.kelajak_kam), 'to''liq javobdan keyin chala belgisi tozalandi');
select pg_temp.kop(5) \g /dev/null
update public.kelajak_kam set dan = now() - interval '3 hours', oxirgi = now() - interval '20 hours';
select pg_temp.ok(pg_temp.kop(5) ? 'otkazildi', 'ertasi kungi birinchi chala javob ham rad etiladi');
update public.kelajak_kam set dan = now() - interval '3 hours', oxirgi = now() - interval '10 minutes';
select pg_temp.ok((pg_temp.kop(5) ->> 'soni')::int = 5, '2 soatdan beri shunday — qabul qilindi');

-- 13) Markaz telefoni va jurnaldagi PIN
do $$ begin
  perform public.sayt_sozsaqla('{"soz":{"MARKAZ_TELEFON":"+9989012345678"}}'); raise notice 'FAIL  ortiqcha raqamli telefon saqlandi';
exception when raise_exception then raise notice 'PASS  noto''g''ri telefon: %', left(sqlerrm, 60); end $$;
select public.sayt_sozsaqla('{"soz":{"MARKAZ_TELEFON":"901234567"}}') \g /dev/null
select pg_temp.ok(public.soz('MARKAZ_TELEFON') #>> '{}' = '+998 90 123 45 67', 'telefon chiroyli saqlandi: ' || (public.soz('MARKAZ_TELEFON') #>> '{}'));
update public.xodimlar set pin_xesh = 'xesh' where login = 'ustoz14';
select pg_temp.ok(not exists (select 1 from public.amallar_jurnali where jadval = 'xodimlar' and (yangi ? 'pin_xesh' or eski ? 'pin_xesh')), 'jurnalda PIN xeshi yo''q');

-- 10) O'qituvchisi yo'q guruh puli ham «Hisobotlar» jamisida
select pg_temp.ok((j -> 'jami' ->> 'kutilma')::bigint = 400000, 'Hisobotlar jami = bosh sahifadagi kutilma: ' || (j -> 'jami' ->> 'kutilma')) from (select public.sayt_statistika('{"oy":"2026-12"}') j) z;
rollback;

-- 11) PIN: xesh saytdan o'qilmaydi; 5 xatodan keyin to'g'ri PIN ham ochmaydi (qayta login)
begin;
insert into auth.users (id, email) values ('74000000-0000-0000-0000-0000000000a1', 'pin14@doston.local');
insert into auth.sessions (id, user_id) values ('74000000-0000-0000-0000-0000000000b1', '74000000-0000-0000-0000-0000000000a1');
insert into public.xodimlar (login, ism, rol, auth_id, pin_xesh) values ('pin14', 'Pin', 'oqituvchi', '74000000-0000-0000-0000-0000000000a1', extensions.crypt('4321', extensions.gen_salt('bf')));
select set_config('request.jwt.claim.sub', '74000000-0000-0000-0000-0000000000a1', true), set_config('request.jwt.claims', '{"session_id":"74000000-0000-0000-0000-0000000000b1"}', true) \g /dev/null
set local role authenticated;
do $$ declare x text; begin
  select pin_xesh into x from public.xodimlar where login = 'pin14'; raise notice 'FAIL  PIN xeshi PIN kiritmasdan o''qildi';
exception when insufficient_privilege then raise notice 'PASS  PIN xeshi saytdan o''qilmaydi'; end $$;
select case when (select ism from public.xodimlar where login = 'pin14') = 'Pin' then 'PASS' else 'FAIL' end || '  o''zi haqidagi boshqa ma''lumot ochiq';
select public.pin_tekshir('0000'), public.pin_tekshir('0001'), public.pin_tekshir('0002'), public.pin_tekshir('0003') \g /dev/null
select case when public.pin_tekshir('0004') ->> 'kod' = 'KIRISH' then 'PASS' else 'FAIL' end || '  5-xato — qayta login';
select case when j ->> 'kod' = 'KIRISH' and not (j ->> 'ok')::boolean then 'PASS' else 'FAIL' end || '  yopilgan sessiyada to''g''ri PIN ham ochmaydi: ' || j from (select public.pin_tekshir('4321') j) z;
rollback;
