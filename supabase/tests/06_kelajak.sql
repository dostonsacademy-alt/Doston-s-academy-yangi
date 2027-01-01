-- Sinov: Kelajak edu davomati — moslash JSHSHIR + DARS KUNLARI bo'yicha (to'garak nomi muhim emas),
-- bir kun bir marta sanaladi, noyabr faqat hisobot, dekabrdan pul, birlashtirish.
begin;
select set_config('app.bugun', '2026-12-31', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M'), (2, 'Ingliz tili', 'I');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
-- GM — Se, Pay, Sha; GI — Du, Chor, Ju
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari) values (1, 1, 1, 'GM', '{2,4,6}'), (2, 1, 2, 'GI', '{1,3,5}');
select public.guruh_darslari(1, '2026-11-01', '2026-12-31'), public.guruh_darslari(2, '2026-11-01', '2026-12-31') \g /dev/null
-- R: bitta bola — matematika (GM) va ingliz tili (GI) da reestr; S — JSHSHIRsiz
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
-- oyning shu hafta kunlaridagi (ISO: 1 Du … 7 Ya) sanalariga holatlar ketma-ket; boshqa kunlar — 4 (dars yo'q)
create or replace function pg_temp.kun(m date, dow int[], s int[]) returns jsonb language sql as $$
  with k as (select d::date sana from generate_series(m, (m + interval '1 month - 1 day')::date, interval '1 day') d),
       t as (select sana, case when extract(isodow from sana)::int = any (dow) then
                                 (select count(*) from k k2 where k2.sana <= k.sana and extract(isodow from k2.sana)::int = any (dow)) end n from k)
  select jsonb_agg(jsonb_build_object('attendanceStatus', coalesce(case when t.n is not null then s[t.n] end, 4), 'markedAt', t.sana || 'T00:00:00') order by t.sana) from t $$;
select pg_temp.oy('M-R', '2026-11-01') eski_noyabr \gset

-- Kalit
insert into public.kelajak_kalit (xesh) values (encode(extensions.digest('sinov-kalit', 'sha256'), 'hex'));
do $$ begin perform public.kelajak_yukla('xato', '2026-12', '[]'); raise notice 'FAIL  xato kalit o''tdi';
exception when others then raise notice 'PASS  xato kalit rad etildi'; end $$;

-- Noyabr: Kelajak edu'da R Se-Pay-Sha kunlarida 5 ta keldi — faqat hisobot, pul o'zgarmaydi
select public.kelajak_yukla('sinov-kalit', '2026-11', jsonb_build_array(
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar',
                     'dayAttendanceDTOs', pg_temp.kun('2026-11-01', '{2,4,6}', '{2,2,2,2,2,1,1,1,1,1,1,1}')))) \g /dev/null
select public.kelajak_hisobla() \g /dev/null   -- 49-qism: pul hisobi alohida
select case when pg_temp.oy('M-R', '2026-11-01') = :eski_noyabr then 'PASS' else 'FAIL' end || '  noyabr — faqat hisobot, pul o''zgarmadi: ' || pg_temp.oy('M-R', '2026-11-01');

-- Dekabr: Kelajak edu bir kunni ikki to'garakda yozadi; to'garak nomi fanni bildirmaydi — dars kunlari bildiradi.
--  Se-Pay-Sha (14 dars): «Yosh matematiklar» 12 keldi 1 kelmadi + «Rus tili kursi» o'sha kunlar (takror) → matematika (GM)
--  Du-Chor-Ju (13 dars): «Rus tili kursi» hammasiga keldi + «Yosh matematiklar» ikkinchi qator (2 ta) → ingliz tili (GI)
select public.kelajak_yukla('sinov-kalit', '2026-12', jsonb_build_array(
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar',
                     'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{2,4,6}', '{2,2,2,2,2,2,2,2,2,2,2,2,1,3}')),
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 501, 'extraActivityName', 'Rus tili kursi',
                     'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{2,4,6}', '{2,2,2,2,2,2,0,0,0,0,0,0,0,0}')),
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 501, 'extraActivityName', 'Rus tili kursi',
                     'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{1,3,5}', '{2,2,2,2,2,2,2,2,2,2,2,2,2}')),
  jsonb_build_object('id', 1, 'fullName', 'RAHIMOV SARDOR', 'pinfl', '11111111111111', 'extraActivityId', 500, 'extraActivityName', 'Yosh matematiklar',
                     'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{1,3,5}', '{2,2,0,0,0,0,0,0,0,0,0,0,0}')),
  jsonb_build_object('id', 3, 'fullName', 'BEGONA BOLA', 'pinfl', '99999999999999', 'extraActivityId', 502, 'extraActivityName', 'Fizika',
                     'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{1,3,5}', '{2,2}')))) \g /dev/null
select public.kelajak_hisobla() \g /dev/null   -- 49-qism: pul hisobi alohida
select case when count(*) = 5 then 'PASS' else 'FAIL' end || '  har qator saqlandi (id bir xil bo''lsa ham): ' || count(*) from public.kelajak_davomat where oy = '2026-12-01';
-- 68-qism: har qator alohida, qo'shiladi: matematika 12/14 + 6/14 → 847 543; ingliz tili 13/13 + 2/13 → 760 615 (to'liq tarifdan oshgani ham)
select case when pg_temp.oy('M-R', '2026-12-01') = 847543 then 'PASS' else 'FAIL' end || '  dekabr matematika (12/14 + 6/14): ' || pg_temp.oy('M-R', '2026-12-01');
select case when pg_temp.oy('I-R', '2026-12-01') = 760615 then 'PASS' else 'FAIL' end || '  dekabr ingliz tili (13/13 + 2/13): ' || pg_temp.oy('I-R', '2026-12-01');
select case when (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id is null) = 1 then 'PASS' else 'FAIL' end || '  begona JSHSHIR moslanmadi';
select case when (t ->> 'jami')::int = 14 and (t ->> 'kel')::int = 18 and (t ->> 'ish')::bigint = 847543 and (t ->> 'ortiq')::bigint = 188343 and (t ->> 'kelajak')::boolean then 'PASS' else 'FAIL' end
       || '  reestr hisoboti Kelajak edu''dan: ' || (t ->> 'kel') || '/' || (t ->> 'jami')
  from jsonb_array_elements(public.oy_tahlil('2026-12-01') -> 'talaba') t where t ->> 'id' = 'M-R';
select case when count(*) = 2 and min(keldi) = 12 and max(keldi) = 13 then 'PASS' else 'FAIL' end || '  bola + dars kunlari: 2 ta fan (12 va 13 kun)'
  from public.kelajak_guruh('2026-12-01') where pinfl = '11111111111111';
-- Bola dialogi: to'garak bo'yicha — «Yosh matematiklar» → matematika, «Rus tili kursi» → ingliz tili (kunlaridan qat'i nazar)
--  matematika: 12/14 + 2/13 → 666 444; ingliz: 6/14 + 13/13 → 941 714
insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id) values ('11111111111111', 500, 801), ('11111111111111', 501, 802);
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
select case when pg_temp.oy('M-R', '2026-12-01') = round(659200 * (12 / 14.0 + 2 / 13.0)) and pg_temp.oy('I-R', '2026-12-01') = round(659200 * (6 / 14.0 + 1))
             and (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id = 801 and togarak_id = 500) = 2 then 'PASS' else 'FAIL' end
       || '  to''garak bo''yicha tanlash: YM → matematika, Rus → ingliz tili';
select case when keldi = 14 and umumiy = 14 then 'PASS' else 'FAIL' end || '  kelajak_tg: Rus tili kursi (umumiy — qatorlarning kattasi 14) ' || keldi || '/' || umumiy
  from public.kelajak_tg('2026-12-01') where pinfl = '11111111111111' and togarak_id = 501;
delete from public.kelajak_fan_bir;
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
-- Qo'lda: Du-Chor-Ju qatorlarini ham matematikaga → 12/14 + 6/14 + 13/13 + 2/13
insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id) values ('11111111111111', '135', 801);
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
select case when pg_temp.oy('M-R', '2026-12-01') = 1608158 and (select count(*) from public.kelajak_moslik('2026-12-01') where yozilish_id = 801) = 4 then 'PASS' else 'FAIL' end
       || '  qo''lda tanlash (kunlar bo''yicha): ' || pg_temp.oy('M-R', '2026-12-01');
delete from public.kelajak_bir_kun;
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
select case when (select umumiy from public.kelajak_son('[{"s":0},{"s":1},{"s":2},{"s":3},{"s":4}]')) = 4 then 'PASS' else 'FAIL' end || '  holat 0 umumiy darslarga kiradi';
-- yopilgan oyga yuklanmaydi
select public.oyni_yop('2026-11-01') \g /dev/null
select case when public.kelajak_yukla('sinov-kalit', '2026-11', '[]') ? 'otkazildi' then 'PASS' else 'FAIL' end || '  yopilgan noyabrga yuklanmadi';
select case when (select count(*) from public.kelajak_davomat where oy = '2026-11-01') = 1 then 'PASS' else 'FAIL' end || '  noyabr ma''lumoti saqlanib qoldi';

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
