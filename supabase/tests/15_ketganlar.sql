-- Sinov (53-qism): ketgan o'quvchi — ketgan oyi kelgan darslariga mutanosib, qarz tasdiq kutadi, tarix turadi; bildirishnomalar 4 kunlik
begin;
select set_config('app.bugun', '2026-12-22', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
update public.sozlamalar set qiymat = '"2099-01-01"' where kalit = 'KELAJAK_PUL_OYI';
insert into public.xodimlar (id, login, ism, rol) values ('75000000-0000-0000-0000-000000000001', 'admin15', 'Admin', 'superadmin'), ('75000000-0000-0000-0000-000000000002', 'ustoz15', 'Ustoz', 'oqituvchi');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('75000000-0000-0000-0000-000000000002', '2026-11-01', 50);
-- A: Se-Pay-Sha (dekabrda 14 dars), B: Du-Chor-Ju (13 dars)
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari, oqituvchi_id) values (1, 1, 1, 'A', '{2,4,6}', '75000000-0000-0000-0000-000000000002'), (2, 1, 1, 'B', '{1,3,5}', '75000000-0000-0000-0000-000000000002');
update public.guruh_oqituvchi set boshlanish = '2026-11-01';
select public.guruh_darslari(g, '2026-11-01', '2027-01-31') from generate_series(1, 2) g \g /dev/null
create temp table b15 (n int, kod text, ism text, narx int, cheg int, reestr boolean, qosh date);
insert into b15 values (1, 'M-1', 'Qarzdor Ketgan', 200000, 0, false, '2026-11-01'), (2, 'M-2', 'Avansli Ketgan', 200000, 0, false, '2026-11-01'), (3, 'M-3', 'Sanadan Keyin Kelgan', 200000, 0, false, '2026-11-01'),
  (4, 'M-4', 'Kelmay Ketgan', 200000, 0, false, '2026-11-01'), (5, 'M-5', 'Reestr Ketgan', 0, 0, true, '2026-12-01'), (6, 'M-6', 'Chegirmali Ketgan', 200000, 25, false, '2026-12-08'),
  (7, 'M-7', 'Guruh Almashgan', 200000, 0, false, '2026-11-01'), (8, 'M-8', 'Faol Bola', 200000, 0, false, '2026-11-01'), (9, 'M-9', 'Noyabrda Ketgan', 200000, 0, false, '2026-11-01'), (10, 'M-10', 'Eski Qarzli', 200000, 0, false, '2026-11-01');
insert into public.oquvchilar (id, fish) select n, ism from b15;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr, oldingi_qarz) select n, n, 1, kod, qosh, reestr, case when n = 10 then 70000 else 0 end from b15;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select n, 1, qosh from b15;
insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz) select n, '2026-11-01', narx, cheg from b15 where not reestr;
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql as $$
  select case when current_setting('app.rol', true) = 'oqituvchi' then '{"rol":"oqituvchi","admin":false,"kassir":false,"xodim":"75000000-0000-0000-0000-000000000002","oqt":"75000000-0000-0000-0000-000000000002","login":"ustoz15","ism":"Ustoz"}'::jsonb
              else '{"rol":"superadmin","admin":true,"kassir":false,"xodim":"75000000-0000-0000-0000-000000000001","login":"admin15","ism":"Admin"}'::jsonb end $$;
create or replace function public.amal_pin(p jsonb) returns jsonb language sql as $$ select null::jsonb $$;   -- PIN 20-sinovda
create or replace function pg_temp.ok(b boolean, t text) returns text language sql as $$ select case when coalesce(b, false) then 'PASS' else 'FAIL' end || '  ' || t $$;
create or replace function pg_temp.keldi(y int, kunlar text[], g int default 1) returns void language sql as $$
  insert into public.davomat (dars_id, yozilish_id, keldi) select d.id, y, true from public.darslar d where d.guruh_id = g and d.sana::text = any (kunlar) on conflict (dars_id, yozilish_id) do update set keldi = true $$;
create or replace function pg_temp.ket(k text, s text) returns jsonb language sql as $$
  select public.sayt_oquvchisaqla(jsonb_build_object('id', k, 'fan', 'Matematika', 'guruh', (select guruh from public.talaba_v where kod = k), 'fish', (select ism from public.talaba_v where kod = k),
           'reestr', (select reestr from public.talaba_v where kod = k), 'jshshir', case when k = 'M-5' then '30000000000005' end, 'qosh', (select qosh from public.talaba_v where kod = k), 'holat', 'Ketgan', 'ketgan', s)) $$;
create or replace function pg_temp.qayt(k text, s text) returns jsonb language sql as $$
  select public.sayt_oquvchisaqla(jsonb_build_object('id', k, 'fan', 'Matematika', 'guruh', 'A', 'fish', (select ism from public.talaba_v where kod = k), 'qosh', (select qosh from public.talaba_v where kod = k), 'holat', 'Faol', 'otishSana', s)) $$;
create or replace function pg_temp.b(k text) returns text language sql as $$   -- hisob/tolangan/qarz/kut/zarar/avans
  select concat_ws('/', b.hisob, b.tolangan, b.qarz, b.avto_zarar, b.zarar, b.avans) from public.balans b join public.yozilishlar y on y.id = b.yozilish_id where y.kod = k $$;
create or replace function pg_temp.t(k text, m text) returns text language sql as $$ select h.summa || ':' || coalesce(h.dav_kel::text, '-') || '/' || coalesce(h.dav_jami::text, '-') from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = k and h.oy = (m || '-01')::date $$;
create or replace function pg_temp.tasdiq(k text, s bigint) returns jsonb language sql as $$ select public.sayt_zarartasdiq(jsonb_build_object('royxat', jsonb_build_array(jsonb_build_object('id', k, 'summa', s)))) $$;
create or replace function pg_temp.xato(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;

-- 9) Noyabrda ketgan (eski qoida oyi): ketgan oyi 0 bo'lib qoladi. Keyin noyabr yopiladi
select pg_temp.keldi(9, array['2026-11-03', '2026-11-05']), pg_temp.ket('M-9', '2026-11-10') \g /dev/null
select pg_temp.ok(pg_temp.b('M-9') = '0/0/0/0/0/0', 'KETGAN_HISOB_OYI dan oldingi ketgan oyi — eskicha 0: ' || pg_temp.b('M-9'));
insert into public.oy_yopish (oy) values ('2026-11-01');
update public.oylik_hisob set yopilgan = true where oy = '2026-11-01';

-- 1) Noyabrdan qarzi bor bola dekabrda 4 darsga kelib ketdi
select pg_temp.keldi(1, array['2026-12-01', '2026-12-03', '2026-12-05', '2026-12-10']) \g /dev/null
select pg_temp.ok(pg_temp.b('M-1') = '400000/0/400000/0/0/0', 'ketishdan oldin: to''liq dekabr va noyabr qarz');
select pg_temp.ok((j ->> 'ketdi')::boolean and (j ->> 'kut')::bigint = 260000 and (j ->> 'qarz')::bigint = 0, 'ketdi: javobda tasdiq kutayotgan summa ' || (j ->> 'kut')) from (select pg_temp.ket('M-1', '2026-12-12') j) z;
select pg_temp.ok(pg_temp.t('M-1', '2026-12') = '60000:4/14', 'ketgan oyi: 200 000 × 4 ÷ 14 = 57 143 → 60 000: ' || pg_temp.t('M-1', '2026-12'));
select pg_temp.ok(pg_temp.b('M-1') = '260000/0/0/260000/0/0', 'qarz ro''yxatdan chiqdi, zarar hali yozilmadi, 260 000 kutmoqda: ' || pg_temp.b('M-1'));
select pg_temp.ok(not exists (select 1 from jsonb_array_elements(j -> 'tal') x where x ->> 'id' = 'M-1') and exists (select 1 from jsonb_array_elements(j -> 'kut') x where x ->> 'id' = 'M-1' and (x ->> 'kut')::bigint = 260000
         and jsonb_array_length(x -> 'oyHisob') = 2), 'Qarzdorlar: ro''yxatda yo''q, «tasdiq kutmoqda» da hisob-kitobi bilan bor') from (select public.sayt_qarzdorlar('{}') j) z;
select pg_temp.ok(x -> 'oyHisob' -> 0 = '{"oy":"2026-11","hisob":200000,"tol":0,"zarar":0,"kut":200000,"qoldi":0,"kel":null,"jami":null,"narx":200000,"cheg":0.00,"yopiq":true}'::jsonb and (x -> 'oyHisob' -> 1 ->> 'kel')::int = 4 and x ->> 'tolov' = 'kut',
         'kartada tarix turibdi: noyabr 200 000, dekabr 4/14 dars') from (select public.sayt_oquvchi('{"id":"M-1"}') -> 't' x) z;
select pg_temp.ok((select x ->> 'sarl' from jsonb_array_elements(public.sayt_bosh('{}') -> 'diqqat') x where x ->> 'tur' = 'zarar') = '1 ta ketgan o''quvchi qarzi tasdiq kutmoqda: 260 000 so''m', 'bosh sahifada eslatma');

-- hisobotlar: tasdiqqacha zarar emas
select pg_temp.ok((f -> 'oddiy' ->> 'zarar')::bigint = 0 and (f -> 'oddiy' ->> 'kut')::bigint = 200000, 'noyabr hisoboti: zarar 0, kutmoqda 200 000') from (select public.foyda_oy('2026-11-01') f) z;

-- dars keyin belgilandi (yo'qlama kech qo'yildi) — o'zi qayta hisoblaydi
select pg_temp.keldi(1, array['2026-12-08']) \g /dev/null
select pg_temp.ok(pg_temp.t('M-1', '2026-12') = '70000:5/14' and pg_temp.b('M-1') = '270000/0/0/270000/0/0', 'kech belgilangan dars darhol qo''shildi: ' || pg_temp.b('M-1'));
-- kutayotganda to'lov tushdi: eng eski oydan
select public.sayt_tolovqosh('{"id":"M-1","summa":50000,"usul":"Naqd"}') \g /dev/null
select pg_temp.ok(pg_temp.b('M-1') = '270000/50000/0/220000/0/0', 'kutayotganda to''lov — kutayotgani kamaydi: ' || pg_temp.b('M-1'));
-- eskirgan summa, takror va o'qituvchi
select pg_temp.ok(pg_temp.xato($$ select pg_temp.tasdiq('M-1', 270000) $$) like '%220 000%', 'summa o''zgargan bo''lsa tasdiqlanmaydi');
select set_config('app.rol', 'oqituvchi', true) \g /dev/null
select pg_temp.ok(pg_temp.xato($$ select pg_temp.tasdiq('M-1', 220000) $$) like '%faqat admin%', 'o''qituvchi tasdiqlay olmaydi');
select pg_temp.ok(not (j ? 'kut') and not (j ? 'zararlar') and j::text not like '%M-1"%', 'o''qituvchiga ketganlar va summalar chiqmaydi') from (select public.sayt_qarzdorlar('{}') j) z;
select pg_temp.ok(x -> 'oyHisob' = 'null'::jsonb and not (x ? 'kut'), 'o''qituvchi kartasida pul yo''q') from (select public.sayt_oquvchi('{"id":"M-1"}') -> 't' x) z;
select set_config('app.rol', '', true) \g /dev/null
select pg_temp.ok((j ->> 'soni')::int = 1 and (j ->> 'summa')::bigint = 220000, 'admin tasdiqladi') from (select pg_temp.tasdiq('M-1', 220000) j) z;
select pg_temp.ok(pg_temp.b('M-1') = '270000/50000/0/0/220000/0', 'zararga o''tdi: ' || pg_temp.b('M-1'));
select pg_temp.ok(pg_temp.xato($$ select pg_temp.tasdiq('M-1', 220000) $$) like '%tasdiq kutayotgan qarz yo%' and (select count(*) from public.tolovlar where yozilish_id = 1 and usul = 'Zarar') = 1, 'ikkinchi marta yozilmaydi');
select pg_temp.ok((f -> 'oddiy' ->> 'zarar')::bigint = 150000 and (f -> 'oddiy' ->> 'kut')::bigint = 0, 'noyabr hisoboti tasdiqdan keyin: zarar 150 000') from (select public.foyda_oy('2026-11-01') f) z;
select pg_temp.ok(x ->> 'tolov' = 'zarar' and (select sum((q ->> 'zarar')::bigint) from jsonb_array_elements(x -> 'oyHisob') q) = 220000, 'kartada tarix tasdiqdan keyin ham turibdi') from (select public.sayt_oquvchi('{"id":"M-1"}') -> 't' x) z;
-- zarardan keyin to'lov: zarar kamayadi, ustoz ulushi yoziladi
select public.sayt_tolovqosh('{"id":"M-1","summa":100000,"usul":"Naqd"}') \g /dev/null
select pg_temp.ok(pg_temp.b('M-1') = '270000/150000/0/0/120000/0', 'zarardan keyingi to''lov zararni kamaytirdi: ' || pg_temp.b('M-1'));
select pg_temp.ok((select sum(ulush) from public.tolov_taqsimot where yozilish_id = 1) = 75000, 'ustoz ulushi yo''qolmadi (150 000 × 50%): ' || (select sum(ulush) from public.tolov_taqsimot where yozilish_id = 1));
-- tasdiqni bekor qilish
select public.sayt_tolovbekor(jsonb_build_object('q', (select id from public.tolovlar where yozilish_id = 1 and usul = 'Zarar'), 'sabab', 'xato bosildi')) \g /dev/null
select pg_temp.ok(pg_temp.b('M-1') = '270000/150000/0/120000/0/0', 'tasdiq bekor qilindi — yana kutmoqda: ' || pg_temp.b('M-1'));
-- qaytib keldi (kutayotganda): qarz joyiga qaytadi
select pg_temp.ok((j ->> 'qaytdi')::boolean and (j ->> 'kut')::bigint = 0 and (j ->> 'qarz')::bigint > 0, 'qaytdi: qarzi ro''yxatga qaytdi ' || (j ->> 'qarz')) from (select pg_temp.qayt('M-1', '2026-12-22') j) z;
select pg_temp.ok(exists (select 1 from jsonb_array_elements(public.sayt_qarzdorlar('{}') -> 'tal') x where x ->> 'id' = 'M-1'), 'qaytgan bola yana qarzdorlar ro''yxatida');

-- 2) Avansli: noyabr 230 000 to'lagan, dekabrda 2 darsga keldi → 30 000, avans yopadi, ustozga ulush
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (2, '2026-12-02', 230000, 'Naqd');
select pg_temp.keldi(2, array['2026-12-01', '2026-12-03']), pg_temp.ket('M-2', '2026-12-04') \g /dev/null
select pg_temp.ok(pg_temp.b('M-2') = '230000/230000/0/0/0/0' and (select sum(ulush) from public.tolov_taqsimot where yozilish_id = 2 and oy = '2026-12-01') = 15000, 'avans ketgan oyini yopdi: ' || pg_temp.b('M-2'));
-- 3) Ketgan sanasi 01.12 yozilgan, 5-dekabrda ham kelgan — kelgan kuni hisobda
select pg_temp.keldi(3, array['2026-12-01', '2026-12-05']), pg_temp.ket('M-3', '2026-12-01') \g /dev/null
select pg_temp.ok(pg_temp.t('M-3', '2026-12') = '30000:2/14', 'yozilgan ketgan sanadan keyin kelgani ham sanaldi: ' || pg_temp.t('M-3', '2026-12'));
-- 4) Dekabrda umuman kelmagan: 0, noyabr qarzi kutadi
select pg_temp.ket('M-4', '2026-12-09') \g /dev/null
select pg_temp.ok(pg_temp.b('M-4') = '200000/0/0/200000/0/0' and pg_temp.t('M-4', '2026-12') = '0:0/14', 'dekabrda kelmagan — faqat noyabr qarzi: ' || pg_temp.b('M-4'));
-- 5) Reestr: 3 darsga kelib ketdi — davlat hisobi kelganicha, davlat ro'yxatida qolgan puli ko'rinadi
select pg_temp.keldi(5, array['2026-12-01', '2026-12-03', '2026-12-05']), pg_temp.ket('M-5', '2026-12-07') \g /dev/null
select pg_temp.ok((select summa > 0 and dav_kel = 3 from public.oylik_hisob where yozilish_id = 5 and oy = '2026-12-01') and split_part(pg_temp.b('M-5'), '/', 4)::bigint > 0, 'reestr ketgan: ' || pg_temp.t('M-5', '2026-12') || ', ' || pg_temp.b('M-5'));
select pg_temp.ok((select (q ->> 'qoldi')::bigint = (q ->> 'hisob')::bigint and (q ->> 'hisob')::bigint > 0 from jsonb_array_elements(public.sayt_davlat('{"oy":"2026-12"}') -> 'qatorlar') q where q ->> 'kod' = 'M-5'), 'davlat to''lovi ro''yxatida ketgan bola ham bor (pul kelsa taqsimlanadi)');
-- 6) Chegirma 25%, oy o'rtasida (8-dekabr) kelib, shu oyda ketdi: 150 000 × 3 ÷ 14 = 32 143 → 30 000
select pg_temp.keldi(6, array['2026-12-08', '2026-12-10', '2026-12-12']), pg_temp.ket('M-6', '2026-12-15') \g /dev/null
select pg_temp.ok(pg_temp.t('M-6', '2026-12') = '30000:3/14', 'chegirma bilan, shu oyda kelib-ketgan: ' || pg_temp.t('M-6', '2026-12'));
-- 7) Oy ichida guruh almashib ketgan: ikkala guruhdagi darslari sanaladi
select public.sayt_oquvchisaqla('{"id":"M-7","fan":"Matematika","guruh":"B","fish":"Guruh Almashgan","qosh":"2026-11-01","holat":"Faol","otishSana":"2026-12-13"}') \g /dev/null
select pg_temp.keldi(7, array['2026-12-01', '2026-12-03']), pg_temp.keldi(7, array['2026-12-14', '2026-12-16'], 2), pg_temp.ket('M-7', '2026-12-17') \g /dev/null
select pg_temp.ok(pg_temp.t('M-7', '2026-12') = '60000:4/14', 'guruh almashib ketgan: ' || pg_temp.t('M-7', '2026-12'));
-- 10) Tizimdan oldingi qarz ham kutadi
select pg_temp.ket('M-10', '2026-12-05') \g /dev/null
select pg_temp.ok(pg_temp.b('M-10') = '200000/0/0/270000/0/0' and (select x -> 'oyHisob' -> 0 ->> 'kut' from (select public.sayt_oquvchi('{"id":"M-10"}') -> 't' x) z) = '70000', 'oldingi qarz ham tarixda va kutmoqda: ' || pg_temp.b('M-10'));

-- Tasdiqdan keyin qaytdi: eski zarar zararligicha, yangi oy qarzi zararga «yutilmaydi»
select pg_temp.tasdiq('M-4', 200000) \g /dev/null
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (4, '2026-12-20', 200000, 'Naqd');   -- keyin noyabrni to'lab qo'ydi
select pg_temp.qayt('M-4', '2026-12-22') \g /dev/null
select set_config('app.bugun', '2027-01-15', true), public.hammasini_hisobla() \g /dev/null
select pg_temp.ok((select summa from public.oylik_hisob where yozilish_id = 4 and oy = '2027-01-01') = 200000 and split_part(pg_temp.b('M-4'), '/', 3)::bigint >= 200000 and split_part(pg_temp.b('M-4'), '/', 5)::bigint = 0,
         'qaytgandan keyingi yanvar qarzi eski zararga yutilmadi: ' || pg_temp.b('M-4'));
-- ortiqcha hisob qayta-qayta ishlatilsa ham o'zgarmaydi
create temp table s1 as select kod, pg_temp.b(kod) b from b15;
select public.hammasini_hisobla(), public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(not exists (select 1 from s1 where b is distinct from pg_temp.b(kod)), 'qayta hisoblash hech narsani o''zgartirmaydi');
-- har bolada: hisob = to'langan(taqsimlangan) + zarar + kutmoqda + qarz
select pg_temp.ok(not exists (select 1 from public.balans b join public.yozilishlar y on y.id = b.yozilish_id
   where b.hisob + greatest(y.oldingi_qarz, 0) <> (b.tolangan - b.avans) + b.zarar + b.avto_zarar + b.qarz), 'balans tenglamasi hammada to''g''ri');
select pg_temp.ok(not exists (select 1 from b15 cross join lateral (select sum((q ->> 'kut')::bigint) k, sum((q ->> 'zarar')::bigint) z, sum((q ->> 'qoldi')::bigint) q from jsonb_array_elements(public.oy_hisobi(b15.n)) q) h
   join public.balans b on b.yozilish_id = b15.n where (h.k, h.z, h.q) is distinct from (b.avto_zarar::numeric, b.zarar::numeric, b.qarz::numeric)), 'oylar jadvali balans bilan bir xil');
select pg_temp.ok(pg_temp.b('M-8') = '600000/0/600000/0/0/0', 'faol bolaga hech narsa o''zgarmadi: ' || pg_temp.b('M-8'));

-- Ota-ona sahifasi: ketgan bola — oxirgi o'qigan oyi ochiladi, qarz yashirilmaydi
insert into public.ota_onalar (id, telegram_id, telefon, ism) values ('75000000-0000-0000-0000-000000000101', 15101, '998900000101', 'Ota');
insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat) values ('75000000-0000-0000-0000-000000000101', 3, 'tasdiqlangan');
create or replace function public.mini_ota_ona_(p_init text) returns public.ota_onalar language sql as $$ select * from public.ota_onalar where telegram_id = p_init::bigint $$;
select pg_temp.ok(j ->> 'oy' = '2026-12' and jsonb_array_length(j -> 'fanlar') = 1 and (j -> 'fanlar' -> 0 -> 'tolov' ->> 'qarz')::bigint = 230000 and j -> 'fanlar' -> 0 -> 'tolov' -> 'qarzOylar' = '["2026-11","2026-12"]'::jsonb,
         'ota-ona: yanvarda ham dekabr tarixi va qarzi ko''rinadi') from (select public.mini_farzand('15101', 3) j) z;

-- Bildirishnomalar: bugun va oldingi 3 kun
insert into public.bildirishnomalar (turi, sarlavha, vaqt) select 'sinov', k::text, (date '2027-01-15' - k)::timestamp at time zone 'Asia/Tashkent' + interval '1 hour' from generate_series(0, 6) k;
select pg_temp.ok((select count(*) from jsonb_array_elements(public.sayt_bildirishnomalar('{"turi":"sinov"}') -> 'royxat') x) = 4, 'qo''ng''iroqchada 4 kunligi ko''rinadi');
select public.kunlik_ish() \g /dev/null
select pg_temp.ok((select string_agg(sarlavha, ',' order by sarlavha) from public.bildirishnomalar where turi = 'sinov') = '0,1,2,3', 'tungi ish eskilarini o''chirdi');
rollback;
