-- Sinov: moliya hisobi eski Moliya v11.0 bilan bir xil chiqishi kerak.
-- Kutilgan qiymatlar eski oyHisobi_ / FIFO qoidalaridan olingan (ming so'm × 1000).
-- "Bugun" — 2026-11-30, tizim 2026-10 dan boshlanadi.
\set ON_ERROR_STOP 1
begin;
select set_config('app.bugun', '2026-11-30', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-10-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol) values
  ('30000000-0000-0000-0000-000000000001', 'ustoz1', 'Ustoz Bir', 'oqituvchi'),
  ('30000000-0000-0000-0000-000000000002', 'ustoz2', 'Ustoz Ikki', 'oqituvchi');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values
  ('30000000-0000-0000-0000-000000000001', '2026-10-01', 50), ('30000000-0000-0000-0000-000000000002', '2026-10-01', 40);
insert into public.reestr_narx (oydan, narx) values ('2026-10-01', 659200);
-- G1: Se, Pay, Sha (2,4,6)   G2: Du, Chor, Ju (1,3,5)
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values
  (1, 1, 1, 'G1', '30000000-0000-0000-0000-000000000001', '{2,4,6}'),
  (2, 1, 1, 'G2', '30000000-0000-0000-0000-000000000002', '{1,3,5}');
-- o'qituvchi tarixi oktabrdan (trigger bugundan yozgan — ko'chirishdagi kabi to'g'rilaymiz)
update public.guruh_oqituvchi set boshlanish = '2026-10-01';
select public.guruh_darslari(1, '2026-10-01', '2026-12-31'), public.guruh_darslari(2, '2026-10-01', '2026-12-31') \g /dev/null

-- yangi o'quvchi: (kod, fish, qoshilgan, narx, chegirma, oldingi, reestr)
create temp table q (kod text, fish text, qosh date, narx bigint, cheg numeric, oldingi bigint, reestr boolean);
insert into q values
  ('M-A', 'A to''liq', '2026-10-01', 200000, 0, 0, false),
  ('M-B', 'B chegirma', '2026-10-01', 200000, 15, 0, false),
  ('M-C', 'C 12-noyabrda keldi', '2026-11-12', 200000, 0, 0, false),
  ('M-D', 'D 20-noyabrda ketdi', '2026-10-01', 200000, 0, 100000, false),
  ('M-E', 'E eski qarz', '2026-10-01', 200000, 0, 100000, false),
  ('M-F', 'F avans', '2026-10-01', 200000, 0, -50000, false),
  ('M-G', 'G guruh almashdi', '2026-10-01', 200000, 0, 0, false),
  ('M-H', 'H reestr', '2026-11-01', 0, 0, 0, true),
  ('M-I', 'I zarar', '2026-10-01', 200000, 0, 0, false),
  ('M-L', 'L 8-oktabrda keldi', '2026-10-08', 250000, 0, 0, false);
insert into public.oquvchilar (fish) select fish from q order by kod;
insert into public.yozilishlar (oquvchi_id, fan_id, kod, qoshilgan, oldingi_qarz, reestr)
  select o.id, 1, q.kod, q.qosh, q.oldingi, q.reestr from q join public.oquvchilar o on o.fish = q.fish;
-- M-H eski (umumiy 659 200) tarifda — yangi qo'shilganlarga trigger 560 000 beradi, bu yerda eski holatni sinaymiz
update public.yozilishlar set reestr_tarif = null where kod = 'M-H';
insert into public.narxlar (yozilish_id, oydan, narx, chegirma_foiz)
  select y.id, '2026-10-01', q.narx, q.cheg from q join public.yozilishlar y on y.kod = q.kod where not q.reestr;
-- a'zolik
insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab)
  select y.id, case when q.kod = 'M-L' then 2 else 1 end, q.qosh,
         case q.kod when 'M-G' then date '2026-11-15' when 'M-D' then date '2026-11-20' end,
         case q.kod when 'M-G' then 'otdi' when 'M-D' then 'ketdi' end
    from q join public.yozilishlar y on y.kod = q.kod;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select id, 2, '2026-11-16' from public.yozilishlar where kod = 'M-G';
update public.yozilishlar set holat = 'Ketgan', ketgan_sana = '2026-11-20' where kod = 'M-D';
-- reestr H: noyabrdagi 12 darsdan 8 tasiga keldi
insert into public.davomat (dars_id, yozilish_id, keldi)
  select d.id, (select id from public.yozilishlar where kod = 'M-H'), row_number() over (order by d.sana) <= 8
    from public.darslar d where d.guruh_id = 1 and d.sana between '2026-11-01' and '2026-11-30';
-- to'lovlar
insert into public.tolovlar (yozilish_id, sana, summa, usul)
  select y.id, v.sana::date, v.summa, v.usul from (values
    ('M-A', '2026-10-05', 200000, 'Naqd'), ('M-A', '2026-11-10', 150000, 'Karta'),
    ('M-E', '2026-10-05', 250000, 'Naqd'),
    ('M-F', '2026-11-05', 150000, 'Naqd'),
    ('M-I', '2026-11-20', 300000, 'Zarar'), ('M-I', '2026-11-25', 100000, 'Naqd')
  ) v(kod, sana, summa, usul) join public.yozilishlar y on y.kod = v.kod;

-- ---------------------------------------------------------------- Tekshiruv
create temp table kut (kod text, oy date, summa bigint);
insert into kut values
  ('M-A', '2026-10-01', 200000), ('M-A', '2026-11-01', 200000),
  ('M-B', '2026-11-01', 170000),
  ('M-C', '2026-10-01', 0), ('M-C', '2026-11-01', 130000),
  ('M-D', '2026-10-01', 200000), ('M-D', '2026-11-01', 0),
  ('M-G', '2026-11-01', 200000),
  ('M-H', '2026-11-01', 406000),
  ('M-L', '2026-10-01', 190000), ('M-L', '2026-11-01', 250000);
select case when h.summa = k.summa then 'PASS' else 'FAIL' end || '  oylik ' || k.kod || ' ' || to_char(k.oy, 'YYYY-MM') || ': ' || coalesce(h.summa::text, 'yo''q') || ' (kutilgan ' || k.summa || ')'
  from kut k join public.yozilishlar y on y.kod = k.kod left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = k.oy order by k.kod, k.oy;

create temp table kutb (kod text, qarz bigint, avans bigint, zarar bigint, tolangan bigint, kut bigint default 0);
insert into kutb (kod, qarz, avans, zarar, tolangan, kut) values
  ('M-A', 50000, 0, 0, 350000, 0),
  ('M-D', 0, 0, 0, 0, 300000),          -- 200k oktabr + 100k eski qarz — tasdiq kutmoqda (53-qism)
  ('M-E', 250000, 0, 0, 250000, 0),     -- eski 100k + okt 150k yopildi; okt 50k + noy 200k qarz
  ('M-F', 200000, 0, 0, 150000, 0),     -- avans 50k + 150k = oktabr yopildi; noyabr 200k qarz
  ('M-I', 0, 0, 300000, 100000, 0);
select case when b.qarz = k.qarz and b.avans = k.avans and b.zarar = k.zarar and b.tolangan = k.tolangan and b.avto_zarar = k.kut then 'PASS' else 'FAIL' end
       || '  balans ' || k.kod || ': qarz ' || b.qarz || ', avans ' || b.avans || ', zarar ' || b.zarar || ', kut ' || b.avto_zarar || ', to''langan ' || b.tolangan
       || ' (kutilgan ' || k.qarz || '/' || k.avans || '/' || k.zarar || '/' || k.tolangan || ')  oylar: ' || array_to_string(b.qarz_oylar, ',')
  from kutb k join public.yozilishlar y on y.kod = k.kod join public.balans b on b.yozilish_id = y.id order by k.kod;

-- O'qituvchi ulushi: A: okt 200k×50% = 100k (okt), noy 150k×50% = 75k (noy); E: okt 150k×50% = 75k; F: okt 150k (noyabrda to'langan — kech) = 75k oktabr hisobiga; I: zarardan keyingi to'lov — ulush yo'q
select case when coalesce(sum(t.ulush) filter (where y.kod = 'M-A' and t.ulush_oyi = '2026-10-01'), 0) = 100000
             and coalesce(sum(t.ulush) filter (where y.kod = 'M-A' and t.ulush_oyi = '2026-11-01'), 0) = 75000
             and coalesce(sum(t.ulush) filter (where y.kod = 'M-E'), 0) = 75000
             and coalesce(sum(t.ulush) filter (where y.kod = 'M-F' and t.ulush_oyi = '2026-10-01'), 0) = 75000
             and coalesce(sum(t.ulush) filter (where y.kod = 'M-I'), 0) = 0
            then 'PASS' else 'FAIL' end || '  ulushlar: ' ||
       string_agg(y.kod || ' ' || coalesce(to_char(t.oy, 'MM'), 'eski') || '→' || coalesce(to_char(t.ulush_oyi, 'MM'), '-') || ' ' || t.summa || '/' || t.ulush, '; ' order by y.kod, t.id)
  from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id;

-- Guruh almashgan G: noyabr o'qituvchisi — asosiy guruh G1 ustozi
select case when h.oqituvchi_id = '30000000-0000-0000-0000-000000000001' and h.guruh_id = 1 then 'PASS' else 'FAIL' end || '  G noyabr: guruh ' || h.guruh_id || ', ustoz ' || x.ism
  from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id join public.xodimlar x on x.id = h.oqituvchi_id where y.kod = 'M-G' and h.oy = '2026-11-01';

-- Darslar: noyabr G1 — 12 ta, G2 — 13 ta
select case when count(*) filter (where guruh_id = 1) = 12 and count(*) filter (where guruh_id = 2) = 13 then 'PASS' else 'FAIL' end
       || '  noyabr darslari: G1 ' || count(*) filter (where guruh_id = 1) || ', G2 ' || count(*) filter (where guruh_id = 2)
  from public.darslar where sana between '2026-11-01' and '2026-11-30';

-- Oyni yopish: oktabr yopiladi, keyin narx o'zgarsa oktabr summasi o'zgarmaydi
select public.oyni_yop('2026-10-01') \g /dev/null
-- yopilgan oktabrdagi narxni o'zgartirib bo'lmaydi (qulf); noyabrdan yangi narx — mumkin
do $$ begin update public.narxlar set narx = 300000 where yozilish_id = (select id from public.yozilishlar where kod = 'M-A') and oydan = '2026-10-01';
  raise notice 'FAIL  yopilgan oyda narx o''zgardi'; exception when others then raise notice 'PASS  yopilgan oyda narx o''zgarmaydi: %', sqlerrm; end $$;
insert into public.narxlar (yozilish_id, oydan, narx) select id, '2026-11-01', 300000 from public.yozilishlar where kod = 'M-A';
select case when (select summa from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = 'M-A' and oy = '2026-10-01') = 200000
             and (select summa from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = 'M-A' and oy = '2026-11-01') = 300000
            then 'PASS' else 'FAIL' end || '  yopilgan oktabr o''zgarmadi, noyabr yangi narxda';

-- Reestr tarifi: yangi qo'shilgan reestr — 560 000; M-H ni yangi tarifga o'tkazsak: 560000 × 8 / 13 (oyda 13 dars hisobga olinadi) = 344 615 → 345 000
select case when (select reestr_tarif from public.yozilishlar where kod = 'M-H') is null then 'PASS' else 'FAIL' end || '  M-H eski tarifda (umumiy)';
update public.yozilishlar set reestr_tarif = 560000 where kod = 'M-H';
select public.hisobla((select id from public.yozilishlar where kod = 'M-H')) \g /dev/null
select case when summa = 345000 then 'PASS' else 'FAIL' end || '  M-H yangi tarif 560000: ' || summa from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = 'M-H' and h.oy = '2026-11-01';
insert into public.oquvchilar (fish) values ('Yangi reestr bola');
insert into public.yozilishlar (oquvchi_id, fan_id, kod, qoshilgan, reestr) select id, 1, 'M-Y', '2026-11-20', true from public.oquvchilar where fish = 'Yangi reestr bola';
select case when reestr_tarif = 560000 then 'PASS' else 'FAIL' end || '  yangi reestr o''quvchiga avtomatik tarif: ' || reestr_tarif from public.yozilishlar where kod = 'M-Y';

-- Jadval o'zgarishi: G2 endi faqat Du, Chor — kelgusi juma darslari bekor
select set_config('app.bugun', '2026-11-30', true) \g /dev/null
update public.guruhlar set dars_kunlari = '{1,3}' where id = 2;
select case when count(*) filter (where holat = 'bekor') = 4 then 'PASS' else 'FAIL' end || '  dekabr juma darslari bekor: ' || count(*) filter (where holat = 'bekor')
  from public.darslar where guruh_id = 2 and sana >= '2026-12-01';
rollback;
