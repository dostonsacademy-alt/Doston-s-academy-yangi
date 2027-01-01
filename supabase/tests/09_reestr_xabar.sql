-- Sinov: reestr xabarlari (Kelajak edu bo'yicha) — ertalab darsi borlar, kechqurun kelmaganlar / belgilanmaganlar / ketma-ket 2+
begin;
select set_config('app.bugun', '2026-12-08', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
update public.sozlamalar set qiymat = '"2026-12-01"' where kalit = 'KELAJAK_PUL_OYI';
insert into public.sozlamalar (kalit, qiymat) values ('KELAJAK_PUL_OYI', '"2026-12-01"') on conflict (kalit) do nothing;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol, telegram_id) values ('72000000-0000-0000-0000-000000000001', 'admin9', 'Admin', 'superadmin', 9001);
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
-- G: Se, Pay, Sha 17:00. 08.12 — seshanba
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari, dars_vaqti) values (1, 1, 1, 'G9', '{2,4,6}', '17:00');
insert into public.oquvchilar (id, fish, ota_ona_tel) values (951, 'Aliyev Vali', '998901234567'), (952, 'Karimova Laylo', '998907654321'), (953, 'Soliyev Sobir', null);
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values
  (961, 951, 1, 'M-V9', '2026-11-01', true), (962, 952, 1, 'M-L9', '2026-11-01', true), (963, 953, 1, 'M-S9', '2026-11-01', true);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (961, 1, '2026-11-01'), (962, 1, '2026-11-01'), (963, 1, '2026-11-01');
insert into public.reestr_malumot (oquvchi_id, jshshir) values (951, '10000000000001'), (952, '10000000000002'), (953, '10000000000003');
insert into public.kelajak_kalit (xesh) values (encode(extensions.digest('k9', 'sha256'), 'hex'));
-- Se-Pay-Sha dekabr kunlari: 01, 03, 05, 08, … (holatlar ketma-ket)
create or replace function pg_temp.kun(m date, dow int[], s int[]) returns jsonb language sql as $$
  with k as (select d::date sana from generate_series(m, (m + interval '1 month - 1 day')::date, interval '1 day') d),
       t as (select sana, case when extract(isodow from sana)::int = any (dow) then
                                 (select count(*) from k k2 where k2.sana <= k.sana and extract(isodow from k2.sana)::int = any (dow)) end n from k)
  select jsonb_agg(jsonb_build_object('attendanceStatus', coalesce(case when t.n is not null then s[t.n] end, 4), 'markedAt', t.sana || 'T00:00:00') order by t.sana) from t $$;
create or replace function pg_temp.yukla(v int[], l int[], s int[], vdow int[] default '{2,4,6}') returns void language sql as $$
  select public.kelajak_yukla('k9', '2026-12', jsonb_build_array(
    jsonb_build_object('id', 1, 'fullName', 'ALIYEV VALI', 'pinfl', '10000000000001', 'extraActivityId', 900, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', pg_temp.kun('2026-12-01', vdow, v)),
    jsonb_build_object('id', 2, 'fullName', 'KARIMOVA LAYLO', 'pinfl', '10000000000002', 'extraActivityId', 900, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{2,4,6}', l)),
    jsonb_build_object('id', 3, 'fullName', 'SOLIYEV SOBIR', 'pinfl', '10000000000003', 'extraActivityId', 900, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs', pg_temp.kun('2026-12-01', '{2,4,6}', s))));
  select public.kelajak_hisobla()   -- 49-qism: pul hisobi alohida
$$;
-- Ertalab: hali hech kim belgilanmagan (08.12 — 4-dars)
select set_config('app.soat', '7', true) \g /dev/null
select pg_temp.yukla('{2,1,1,3,3,3,3,3,3,3,3,3,3,3}', '{2,2,2,3,3,3,3,3,3,3,3,3,3,3}', '{1,2,2,3,3,3,3,3,3,3,3,3,3,3}') \g /dev/null
select case when count(*) = 0 then 'PASS' else 'FAIL' end || '  7:00 dagi sinxron kechki xabar yubormadi' from public.bildirishnomalar where turi = 'reestr_kechki';
select public.reestr_soatlik() \g /dev/null
select case when b.sarlavha like '%3 ta bola%' and jsonb_array_length(b.malumot -> 'qatorlar') = 3
             and b.malumot -> 'qatorlar' -> 0 ->> 'vaqt' = '17:00' and b.matn like '%+998 90 123 45 67%' and b.matn like '%tel. yo''q%' then 'PASS' else 'FAIL' end
       || '  ertalab: bugun darsi borlar, soati va telefoni bilan'
  from public.bildirishnomalar b where turi = 'reestr_ertalab';
select case when public.reestr_ertalab() = 0 then 'PASS' else 'FAIL' end || '  ertalabki bir kunda bir marta';
select case when exists (select 1 from public.xabar_navbat where chat_id = 9001 and matn like '%bugun 3 ta bolaning darsi bor%') then 'PASS' else 'FAIL' end || '  ertalabki xabar adminning Telegram''iga ham';

-- 19:00 dan keyingi sinxron: Vali kelmadi (3-marta ketma-ket), Laylo keldi, Sobir hali belgilanmagan
select set_config('app.soat', '19', true) \g /dev/null
select pg_temp.yukla('{2,1,1,1,3,3,3,3,3,3,3,3,3,3}', '{2,2,2,2,3,3,3,3,3,3,3,3,3,3}', '{1,2,2,0,3,3,3,3,3,3,3,3,3,3}') \g /dev/null
select case when b.sarlavha like '%bugun 1 ta bola kelmadi%' and b.malumot ->> 'keldi' = '1' and b.malumot ->> 'jami' = '3'
             and b.malumot -> 'kelmadi' -> 0 ->> 'ism' = 'Aliyev Vali'
             and b.malumot -> 'belgilanmagan' -> 0 ->> 'ism' = 'Soliyev Sobir'
             and jsonb_array_length(b.malumot -> 'ketma') = 1 and b.malumot -> 'ketma' -> 0 ->> 'soni' = '3'
             and b.malumot -> 'ketma' -> 0 ->> 'sanalar' = '03.12, 05.12, 08.12' and b.malumot ->> 'ogoh' is null then 'PASS' else 'FAIL' end
       || '  kechqurun (sinxrondan keyin): kelmadi, belgilanmagan, ketma-ket 3'
  from public.bildirishnomalar b where turi = 'reestr_kechki';
select pg_temp.yukla('{2,1,1,1,3,3,3,3,3,3,3,3,3,3}', '{2,2,2,2,3,3,3,3,3,3,3,3,3,3}', '{1,2,2,2,3,3,3,3,3,3,3,3,3,3}') \g /dev/null
select case when count(*) = 1 then 'PASS' else 'FAIL' end || '  keyingi sinxronda qayta yuborilmadi' from public.bildirishnomalar where turi = 'reestr_kechki';

-- Kelajak edu'da ✗ → ✓ (qo'shimcha dars): Valining 03.12 «kelmadi» → «keldi» — ketma-ket 2 ga tushadi, pul oshadi
select set_config('app.bugun', '2026-12-10', true), set_config('app.soat', '12', true) \g /dev/null
select h.summa eski from public.oylik_hisob h where h.yozilish_id = 961 and h.oy = '2026-12-01' \gset
select pg_temp.yukla('{2,2,1,1,1,3,3,3,3,3,3,3,3,3}', '{2,2,2,2,2,3,3,3,3,3,3,3,3,3}', '{1,2,2,2,2,3,3,3,3,3,3,3,3,3}') \g /dev/null
select case when (select soni from public.reestr_ketma('2026-12-10') where yozilish_id = 961) = 3
             and (select summa from public.oylik_hisob where yozilish_id = 961 and oy = '2026-12-01') > :eski then 'PASS' else 'FAIL' end
       || '  ✗ → ✓ Kelajak edu''da: pul oshdi, ketma-ket hisob qayta';
select case when (select count(*) from public.reestr_ketma('2026-12-10') where yozilish_id in (962, 963)) = 0 then 'PASS' else 'FAIL' end || '  kelganlar ketma-ket ro''yxatida yo''q';

-- 23:00 — sinxron bo'lmagan kun: oxirgi ma'lumot bilan, ogohlantirish bilan
-- (sinxron vaqti haqiqiy soatdan olinadi — sinov sanasiga moslanadi, aks holda sinov 10.12.2026 dan keyin yiqilardi)
update public.kelajak_sinx set vaqt = '2026-12-10 07:00+00';
select set_config('app.soat', '23', true) \g /dev/null
select public.reestr_soatlik() \g /dev/null
select case when b.malumot ->> 'ogoh' like 'Kelajak edu kechqurun yangilanmadi%' then 'PASS' else 'FAIL' end || '  23:00: sinxronsiz — ogohlantirish bilan'
  from public.bildirishnomalar b where turi = 'reestr_kechki' and b.malumot ->> 'kun' = '2026-12-10';
-- 43-qism: ertasi kuni Kelajak edu yangilandi — 10.12 xabari qayta hisoblanadi (yangi xabar emas), ogohlantirish olib tashlanadi
select set_config('app.bugun', '2026-12-11', true), set_config('app.soat', '10', true) \g /dev/null
select count(*) eski_n from public.bildirishnomalar where turi = 'reestr_kechki' \gset
insert into public.kelajak_sinx (oy, soni, vaqt) values ('2026-12-01', 3, '2026-12-11 05:00+00');
select public.kelajak_hisobla() \g /dev/null   -- 51-qism: sinxrondan keyingi ish fonda
select case when not b.malumot ? 'ogoh' and b.malumot ? 'yangilandi' and b.sarlavha like 'Reestr: 10.12 —%yangilandi'
             and b.matn like 'Yangilandi: Kelajak edu 11.12 10:00%' and not b.oqildi
             and (select count(*) from public.bildirishnomalar where turi = 'reestr_kechki') = :eski_n then 'PASS' else 'FAIL' end
       || '  ertasi sinxron: 10.12 kechki xabari almashtirildi, ogohlantirishsiz'
  from public.bildirishnomalar b where turi = 'reestr_kechki' and b.malumot ->> 'kun' = '2026-12-10';
insert into public.kelajak_sinx (oy, soni, vaqt) values ('2026-12-01', 3, '2026-12-11 05:10+00');
select public.kelajak_hisobla() \g /dev/null   -- 51-qism: sinxrondan keyingi ish fonda
select case when count(*) = 1 then 'PASS' else 'FAIL' end || '  yangilangan xabar Telegram''ga bir marta (keyingi sinxronda qayta emas)'
  from public.xabar_navbat where chat_id = 9001 and matn like '🔄 Reestr: 10.12 —%';


-- Oylik reja: Kelajak edu har kuni dars qo'ysa ham (1–20.12 har kuni keldi) — reja 14 (Se-Pay-Sha), hisobga 14 dan oshmaydi
select set_config('app.bugun', '2026-12-20', true), set_config('app.soat', '12', true) \g /dev/null
select pg_temp.yukla('{2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,3,3,3,3,3,3,3,3,3,3,3}', '{2,2,2,2,2,2,1,1,3,3,3,3,3,3}', '{1,1,1,1,1,1,1,1,3,3,3,3,3,3}', '{1,2,3,4,5,6,7}') \g /dev/null
select case when k.umumiy = 14 and k.keldi = 14 then 'PASS' else 'FAIL' end || '  har kuni dars: umumiy — oylik reja 14, keldi 14 dan oshmaydi: ' || k.keldi || '/' || k.umumiy
  from public.kelajak_yozilish('2026-12-01') k where k.yozilish_id = 961;
select case when h.summa = round(coalesce(y.reestr_tarif, 659200) * 20 / 31.0) then 'PASS' else 'FAIL' end || '  har kuni dars qo''yilgan: Kelajak edu kabi 20 / 31: ' || h.summa
  from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.yozilish_id = 961 and h.oy = '2026-12-01';
select case when (h.keldi, h.reja) = (20, 14) then 'PASS' else 'FAIL' end || '  reestr_holat: kelgan 20 (cheklanmagan), reja 14'
  from public.reestr_holat('2026-12-01', '2026-12-20') h where h.yozilish_id = 961;
select case when b.malumot -> 'qatorlar' -> 0 ->> 'ism' = 'Aliyev Vali' and (b.malumot -> 'qatorlar' -> 0 ->> 'ortiq')::int = 6
             and jsonb_array_length(b.malumot -> 'qatorlar') = 1 and b.sarlavha like '%davomati to''ldi%' then 'PASS' else 'FAIL' end
       || '  «davomat to''ldi» xabari (sinxrondan keyin darhol), ortiqcha 6'
  from public.bildirishnomalar b where b.turi = 'reestr_toldi';
select pg_temp.yukla('{2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,3,3,3,3,3,3,3,3,3,3}', '{2,2,2,2,2,2,1,1,3,3,3,3,3,3}', '{1,1,1,1,1,1,1,1,3,3,3,3,3,3}', '{1,2,3,4,5,6,7}') \g /dev/null
select case when count(*) = 1 then 'PASS' else 'FAIL' end || '  «to''ldi» bir bola uchun oyda bir marta' from public.bildirishnomalar where turi = 'reestr_toldi';
-- Kechqurun 19.12: Sobir 8 ta kelmadi, 19.12 dan keyin 5 dars → 9 yetmaydi; Laylo 6 + 5 = 11 < 14 → 3 yetmaydi
select set_config('app.bugun', '2026-12-19', true), set_config('app.soat', '20', true) \g /dev/null
select public.reestr_kechki() \g /dev/null
select case when jsonb_array_length(b.malumot -> 'yetmaydi') = 2 and b.malumot -> 'yetmaydi' -> 0 ->> 'ism' = 'Soliyev Sobir'
             and (b.malumot -> 'yetmaydi' -> 0 ->> 'yetmaydi')::int = 9 and b.matn like '%rejani to''ldira olmaydi%' then 'PASS' else 'FAIL' end
       || '  kechqurun: oylik rejani to''ldira olmaydiganlar (Sobir: 0 keldi, 5 dars qoldi — 9 yetmaydi)'
  from public.bildirishnomalar b where b.turi = 'reestr_kechki' and b.malumot ->> 'kun' = '2026-12-19';

-- Toq grafik (Du-Chor-Ju, dekabr — 13 dars): 02.12 (chorshanba) kelmadi, 08.12 (seshanba — juft kun) qo'shimcha darsga keldi
select set_config('app.bugun', '2026-12-08', true) \g /dev/null
create temp table _h as select jsonb_agg(jsonb_build_object('s', case when kun = '2026-12-02' then 1 when kun = '2026-12-08' then 2
                                        when extract(isodow from kun) in (1, 3, 5) then 3 else 4 end, 'k', kun::text) order by kun) h
  from generate_series('2026-12-01'::date, '2026-12-31', '1 day') kun;
select case when public.kelajak_kunlar(h) = '135' then 'PASS' else 'FAIL' end || '  qo''shimcha juft kun asosiy grafikka kirmaydi: ' || public.kelajak_kunlar(h) from _h;
select case when (s.umumiy, s.keldi, s.kelmadi) = (13, 1, 0) then 'PASS' else 'FAIL' end
       || '  reja 13 (oshmadi), qo''shimcha darsda keldi — boshdagi «kelmadi» o''rniga: ' || s.keldi || '/' || s.umumiy || ', kelmadi ' || s.kelmadi
  from _h cross join lateral public.kelajak_son(h) s;
-- Kunlar jadvali (sayt): Kelajak edu sahifasida har qatorning kunlari
select case when jsonb_array_length(x -> 'hl') = 14 and x -> 'hl' -> 0 ->> 0 = '2026-12-01' and (x -> 'hl' -> 0 ->> 1)::int = 2 then 'PASS' else 'FAIL' end
       || '  hl: 14 ta dars kuni, sana va holat'
  from (select (select q from jsonb_array_elements(
          (select jsonb_agg(jsonb_build_object('hl', (select coalesce(jsonb_agg(jsonb_build_array(left(e ->> 'k', 10), (e ->> 's')::int) order by e ->> 'k'), '[]')
                                                        from jsonb_array_elements(d.holatlar) e where public.kelajak_h((e ->> 's')::int) is not null)))
             from public.kelajak_davomat d where d.pinfl = '10000000000002' and d.oy = '2026-12-01')) q limit 1) x) z;
-- Sayt funksiyalari (kirish soxta: superadmin)
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql as $$
  select '{"rol":"superadmin","admin":true,"xodim":"72000000-0000-0000-0000-000000000001","login":"admin9","ism":"Admin"}'::jsonb $$;
select case when jsonb_array_length(q -> 'hl') = 14 and q -> 'hl' -> 1 ->> 0 = '2026-12-03' then 'PASS' else 'FAIL' end || '  sayt_kelajak: hl (kunlar jadvali)'
  from jsonb_array_elements(public.sayt_kelajak('{"oy":"2026-12"}') -> 'qatorlar') q where q ->> 'pinfl' = '10000000000002';
select case when (public.sayt_men('{}') ->> 'sorovSoni')::int = 0 and (public.sayt_men('{}') ->> 'bildirishnoma')::int >= 3 then 'PASS' else 'FAIL' end || '  sayt_men: sorovSoni va bildirishnoma';
select case when (j ->> 'oqilmagan')::int >= 3 and j -> 'royxat' -> 0 -> 'malumot' ->> 'tur' = 'kechki'
             and (select count(*) from jsonb_array_elements(public.sayt_bildirishnomalar('{"turi":"reestr_ertalab"}') -> 'royxat')) = 1 then 'PASS' else 'FAIL' end
       || '  sayt_bildirishnomalar: malumot, turi bo''yicha'
  from (select public.sayt_bildirishnomalar('{}') j) z;
select case when (public.sayt_bildirishnomalar('{"oqildi":true}') ->> 'oqilmagan')::int = 0 then 'PASS' else 'FAIL' end || '  o''qildi deb belgilandi';
rollback;
