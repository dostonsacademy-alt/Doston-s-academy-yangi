-- Sinov: Kelajak edu davomati (kengaytma yuklaydi) — JSHSHIR + to'garak → guruh moslash, noyabr faqat hisobot, dekabrdan pul.
begin;
select set_config('app.bugun', '2026-12-31', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M'), (2, 'Ingliz tili', 'I');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari) values (1, 1, 1, 'GM', '{2,4,6}'), (2, 1, 2, 'GI', '{1,3,5}');
select public.guruh_darslari(1, '2026-11-01', '2026-12-31'), public.guruh_darslari(2, '2026-11-01', '2026-12-31') \g /dev/null
-- R: bitta bola — matematika va ingliz tilida reestr; S — JSHSHIRsiz
insert into public.oquvchilar (id, fish) values (701, 'Rahimov Sardor'), (702, 'Qodirova Malika');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values
  (801, 701, 1, 'M-R', '2026-11-01', true), (802, 701, 2, 'I-R', '2026-11-01', true), (803, 702, 1, 'M-S', '2026-11-01', true);
update public.yozilishlar set reestr_tarif = null;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (801, 1, '2026-11-01'), (802, 2, '2026-11-01'), (803, 1, '2026-11-01');
insert into public.reestr_malumot (oquvchi_id, jshshir) values (701, '11111111111111');
-- jurnal (sayt) bo'yicha noyabrda R matematikada 12 darsning hammasiga keldi
insert into public.davomat (dars_id, yozilish_id, keldi) select d.id, 801, true from public.darslar d where d.guruh_id = 1 and d.sana between '2026-11-01' and '2026-11-30';
select public.hammasini_hisobla() \g /dev/null
create or replace function pg_temp.oy(k text, m date) returns bigint language sql as $$
  select h.summa from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = k and h.oy = m $$;
create or replace function pg_temp.kun(s int[]) returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('attendanceStatus', x, 'markedAt', '2026-12-' || lpad(i::text, 2, '0') || 'T00:00:00')) from unnest(s) with ordinality u(x, i) $$;
select pg_temp.oy('M-R', '2026-11-01') eski_noyabr \gset

-- Kalit
insert into public.kelajak_kalit (xesh) values (encode(extensions.digest('sinov-kalit', 'sha256'), 'hex'));
do $$ begin perform public.kelajak_yukla('xato', '2026-12', '[]'); raise notice 'FAIL  xato kalit o''tdi';
exception when others then raise notice 'PASS  xato kalit rad etildi'; end $$;

-- Noyabr: Kelajak edu'da R matematikada 13 darsdan 5 ta — faqat hisobot, pul o'zgarmaydi
select public.kelajak_yukla('sinov-kalit', '2026-11', jsonb_build_array(
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar',
                     'dayAttendanceDTOs', pg_temp.kun(array[2,2,2,2,2,1,1,1,1,1,1,1,1,4,4])))) \g /dev/null
select case when pg_temp.oy('M-R', '2026-11-01') = :eski_noyabr then 'PASS' else 'FAIL' end || '  noyabr — faqat hisobot, pul o''zgarmadi: ' || pg_temp.oy('M-R', '2026-11-01');

-- Dekabr: 500 «Yosh matematiklar» → GM; 501 «Rus tili kursi» (aslida ingliz tili) → GI; 502 — begona JSHSHIR
select public.kelajak_yukla('sinov-kalit', '2026-12', jsonb_build_array(
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar',
                     'dayAttendanceDTOs', pg_temp.kun(array[2,2,2,2,2,2,2,2,2,2,2,2,1,1,3,3,4,4])),   -- 16 dars: 12 keldi, 2 kelmadi, 2 hali
  jsonb_build_object('id', 2, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 501, 'extraActivityName', 'Rus tili kursi',
                     'dayAttendanceDTOs', pg_temp.kun(array[2,2,2,2,2,2,2,2,2,2,2,2,2,4])),           -- 13 dars, hammasiga keldi
  jsonb_build_object('id', 3, 'fullName', 'BEGONA BOLA', 'pinfl', '99999999999999', 'extraActivityId', 502, 'extraActivityName', 'Fizika',
                     'dayAttendanceDTOs', pg_temp.kun(array[2,2])))) \g /dev/null
-- R da ikkita reestr yozilish bor, to'garaklar hali biriktirilmagan → moslanmaydi (qaysi fan ekanini bilmaymiz)
select case when count(*) filter (where yozilish_id is not null) = 0 then 'PASS' else 'FAIL' end || '  biriktirilmagan to''garak: ikki fanli bola moslanmadi'
  from public.kelajak_moslik('2026-12-01');
update public.kelajak_togarak set guruh_id = 1 where id = 500;
update public.kelajak_togarak set guruh_id = 2 where id = 501;
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
-- matematika: 659200 × 12 / 16 = 494 400 → 494 000 (1000 ga yaxlitlanadi); ingliz tili: 13/13 → to'liq 659 200
select case when pg_temp.oy('M-R', '2026-12-01') = 494000 then 'PASS' else 'FAIL' end || '  dekabr matematika (Kelajak 12/16): ' || pg_temp.oy('M-R', '2026-12-01');
select case when pg_temp.oy('I-R', '2026-12-01') = 659200 then 'PASS' else 'FAIL' end || '  dekabr ingliz tili («Rus tili kursi» 13/13): ' || pg_temp.oy('I-R', '2026-12-01');
select case when (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id is null) = 1 then 'PASS' else 'FAIL' end || '  begona JSHSHIR moslanmadi';
-- yopilgan oyga yuklanmaydi
select public.oyni_yop('2026-11-01') \g /dev/null
select case when public.kelajak_yukla('sinov-kalit', '2026-11', '[]') ? 'otkazildi' then 'PASS' else 'FAIL' end || '  yopilgan noyabrga yuklanmadi';
select case when (select count(*) from public.kelajak_davomat where oy = '2026-11-01') = 1 then 'PASS' else 'FAIL' end || '  noyabr ma''lumoti saqlanib qoldi';
rollback;
