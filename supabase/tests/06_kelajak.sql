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

-- Dekabr: 500 «Yosh matematiklar» → Matematika; 501 «Rus tili kursi» (aslida ingliz tili) → Ingliz tili; 502 — begona JSHSHIR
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
update public.kelajak_togarak set fan_id = 1 where id = 500;   -- «Yosh matematiklar» → Matematika
update public.kelajak_togarak set fan_id = 2 where id = 501;   -- «Rus tili kursi» → Ingliz tili
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
-- matematika: 659200 × 12 / 16 = 494 400 → 494 000 (1000 ga yaxlitlanadi); ingliz tili: 13/13 → to'liq 659 200
select case when pg_temp.oy('M-R', '2026-12-01') = 494000 then 'PASS' else 'FAIL' end || '  dekabr matematika (Kelajak 12/16): ' || pg_temp.oy('M-R', '2026-12-01');
select case when pg_temp.oy('I-R', '2026-12-01') = 659200 then 'PASS' else 'FAIL' end || '  dekabr ingliz tili («Rus tili kursi» 13/13): ' || pg_temp.oy('I-R', '2026-12-01');
select case when (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id is null) = 1 then 'PASS' else 'FAIL' end || '  begona JSHSHIR moslanmadi';
-- yopilgan oyga yuklanmaydi
select public.oyni_yop('2026-11-01') \g /dev/null
select case when public.kelajak_yukla('sinov-kalit', '2026-11', '[]') ? 'otkazildi' then 'PASS' else 'FAIL' end || '  yopilgan noyabrga yuklanmadi';
select case when (select count(*) from public.kelajak_davomat where oy = '2026-11-01') = 1 then 'PASS' else 'FAIL' end || '  noyabr ma''lumoti saqlanib qoldi';
-- Istisno: 502 «Fizika» qatori shu bolaga tegishli bo'lsa (JSHSHIR boshqa bo'lgani uchun moslanmaydi) — qo'lda biriktirish JSHSHIR bo'yicha ishlaydi:
-- R ning «Rus tili kursi» qatorini qo'lda Matematikaga biriktiramiz → matematika: umumiy max(16,13)=16; kelgan kunlar 1–12 va 1–13 —
-- bir kun bir marta sanaladi (Kelajak edu bir kunni ikki to'garakda yozadi) → 13 → 659200 × 13 / 16 = 535 600 → 536 000
insert into public.kelajak_biriktirish (pinfl, togarak_id, yozilish_id) values ('11111111111111', 501, 801);
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
select case when pg_temp.oy('M-R', '2026-12-01') = 536000 and (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id = 801) = 2 then 'PASS' else 'FAIL' end
       || '  qo''lda biriktirish: ikki qator bitta fanga (bir kun bir marta, umumiy — eng kattasi): ' || pg_temp.oy('M-R', '2026-12-01');
-- reestr hisoboti (oy_tahlil) Kelajak edu sonlaridan: M-R — 13/16 → ishlangan 659200 × 13 / 16 = 535 600, kelajak belgisi
select case when (t ->> 'ish')::bigint = 535600 and (t ->> 'jami')::int = 16 and (t ->> 'kelajak')::boolean then 'PASS' else 'FAIL' end
       || '  reestr hisoboti Kelajak edu''dan: ' || (t ->> 'kel') || '/' || (t ->> 'jami') || ', ishlangan ' || (t ->> 'ish')
  from jsonb_array_elements(public.oy_tahlil('2026-12-01') -> 'talaba') t where t ->> 'id' = 'M-R';
-- bir to'garakda ikki qator saqlanadi — Kelajak edu'da id o'quvchi raqami (ikkala qatorda bir xil), kalit — qator tartibi
select public.kelajak_yukla('sinov-kalit', '2026-12', jsonb_build_array(
  jsonb_build_object('id', 11, 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', pg_temp.kun(array[2,1,0])),
  jsonb_build_object('id', 11, 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', pg_temp.kun(array[0,0,2])))) \g /dev/null
select case when count(*) = 2 then 'PASS' else 'FAIL' end || '  bir to''garakda ikki qator saqlandi: ' || count(*) from public.kelajak_davomat where oy = '2026-12-01';
select case when (select umumiy from public.kelajak_son('[{"s":0},{"s":1},{"s":2},{"s":3},{"s":4}]')) = 4 then 'PASS' else 'FAIL' end || '  holat 0 umumiy darslarga kiradi';
-- shaxs bo'yicha turli kunlar: 1-qator kun1 keldi, kun2 kelmadi; 2-qator kun3 keldi → keldi 2, kelmadi 1
select case when keldi = 2 and kelmadi = 1 then 'PASS' else 'FAIL' end || '  shaxs (JSHSHIR) bo''yicha turli kunlar: keldi ' || keldi || ', kelmadi ' || kelmadi
  from public.kelajak_pinfl('2026-12-01') where pinfl = '11111111111111';
-- Birlashtirish: bitta bola ikki marta (Qodirova Malika M-S + yangi yozuv I-Q ingliz tilida) → bitta shaxs, ikkala fan saqlanadi
insert into public.oquvchilar (id, fish, ota_ona_tel) values (703, 'Qodirova Malikabonu', '998901112233');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (804, 703, 2, 'I-Q', '2026-12-01', true);
insert into public.reestr_malumot (oquvchi_id, jshshir) values (703, '22222222222222');
select public.oquvchi_birlashtir(703, 702) \g /dev/null
select case when (select count(*) from public.yozilishlar where oquvchi_id = 703) = 2 and (select ochirilgan_vaqt is not null from public.oquvchilar where id = 702)
            then 'PASS' else 'FAIL' end || '  birlashtirish: ikkala fan bitta bolada, ikkinchi yozuv o''chirilgan deb belgilandi';
do $$ begin perform public.oquvchi_birlashtir(703, 701); raise notice 'FAIL  bir fanda ikkalasi faol — birlashdi';
exception when others then raise notice 'PASS  bir fanda ikkalasi faol bo''lsa birlashtirilmaydi'; end $$;
rollback;
