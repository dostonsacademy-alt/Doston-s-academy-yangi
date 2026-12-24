-- Sinov: ketib-qaytganlar, oyni yopish qulfi, zarar ustma-ust qo'shilmasligi, reestr — oyda 13 dars.
-- "Bugun" — 2026-12-31: noyabr tugagan (yopsa bo'ladi), dekabr — joriy oy.
begin;
select set_config('app.bugun', '2026-12-31', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Ingliz tili', 'I');
insert into public.xodimlar (id, login, ism, rol) values ('50000000-0000-0000-0000-000000000001', 'ustoz5', 'Ustoz Besh', 'oqituvchi');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('50000000-0000-0000-0000-000000000001', '2026-11-01', 50);
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
-- G: Se, Pay, Sha → noyabr 12 dars, dekabr 14 dars
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'G', '50000000-0000-0000-0000-000000000001', '{2,4,6}');
update public.guruh_oqituvchi set boshlanish = '2026-11-01';
select public.guruh_darslari(1, '2026-11-01', '2026-12-31') \g /dev/null

create temp table q (kod text, fish text, reestr boolean);
insert into q values ('I-A', 'Afruza (3-da ketdi, 3-da qaytdi)', false), ('I-K', 'Kamron (19-da ketdi, 30-da qaytdi)', false),
  ('I-Z', 'Zarar (ketgan, qarzi bor)', false), ('I-R', 'Reestr 14 darsga keldi', true), ('I-S', 'Reestr 7 darsga keldi', true);
insert into public.oquvchilar (fish) select fish from q;
insert into public.yozilishlar (oquvchi_id, fan_id, kod, qoshilgan, reestr)
  select o.id, 1, q.kod, '2026-11-01', q.reestr from q join public.oquvchilar o on o.fish = q.fish;
update public.yozilishlar set reestr_tarif = null where reestr;
insert into public.narxlar (yozilish_id, oydan, narx) select id, '2026-11-01', 200000 from public.yozilishlar where not reestr;
insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) select y.id, 1, '2026-11-01', v.t::date, v.s
  from (values ('I-A', '2026-11-03', 'ketdi'), ('I-K', '2026-11-19', 'ketdi'), ('I-Z', null, null), ('I-R', null, null), ('I-S', null, null)) v(kod, t, s)
  join public.yozilishlar y on y.kod = v.kod;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select id, 1, '2026-11-03' from public.yozilishlar where kod = 'I-A';
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select id, 1, '2026-11-30' from public.yozilishlar where kod = 'I-K';
insert into public.tolovlar (yozilish_id, sana, summa, usul) select id, '2026-11-23', 200000, 'Naqd' from public.yozilishlar where kod = 'I-A';
-- reestr: dekabrning 14 darsi — R hammasiga, S 7 tasiga keldi
insert into public.davomat (dars_id, yozilish_id, keldi)
  select d.id, y.id, y.kod = 'I-R' or row_number() over (partition by y.id order by d.sana) <= 7
    from public.darslar d cross join public.yozilishlar y where d.guruh_id = 1 and d.sana between '2026-12-01' and '2026-12-31' and y.reestr;
update public.azolik set tugash = '2026-12-10', sabab = 'ketdi' where yozilish_id = (select id from public.yozilishlar where kod = 'I-Z');
update public.yozilishlar set holat = 'Ketgan', ketgan_sana = '2026-12-10' where kod = 'I-Z';

create or replace function pg_temp.oy(k text, m date) returns bigint language sql as $$
  select h.summa from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = k and h.oy = m $$;

-- 1) Ketib-qaytganlar
select case when pg_temp.oy('I-A', '2026-11-01') = 200000 then 'PASS' else 'FAIL' end || '  Afruza noyabr to''liq: ' || pg_temp.oy('I-A', '2026-11-01');
select case when b.qarz = 200000 and b.avans = 0 then 'PASS' else 'FAIL' end || '  Afruza to''lovi noyabrga tushdi, dekabr qarzi: ' || b.qarz
  from public.balans b join public.yozilishlar y on y.id = b.yozilish_id where y.kod = 'I-A';
-- Kamron: 12 darsdan 19.11 gacha 8 ta + 30.11 = yo'q (dushanba) → 8/12 × 200000 = 133 333 → 130 000
select case when pg_temp.oy('I-K', '2026-11-01') = 130000 then 'PASS' else 'FAIL' end || '  Kamron noyabr mutanosib: ' || pg_temp.oy('I-K', '2026-11-01');

-- 2) Reestr: oyda 13 dars hisobga olinadi
select case when pg_temp.oy('I-R', '2026-12-01') = 659200 then 'PASS' else 'FAIL' end || '  reestr 14/14 → to''liq: ' || pg_temp.oy('I-R', '2026-12-01');
select case when pg_temp.oy('I-S', '2026-12-01') = 355000 then 'PASS' else 'FAIL' end || '  reestr 7 dars → 659200×7/13: ' || pg_temp.oy('I-S', '2026-12-01');
select case when (public.oy_tahlil('2026-12-01') -> 'R' ->> 'maks')::bigint = 1318400 then 'PASS' else 'FAIL' end || '  reestr maksimal (2 × 659200): ' || (public.oy_tahlil('2026-12-01') -> 'R' ->> 'maks');

-- 3) Kunlik ish oyni o'zi yopmaydi (noyabr tugagan, lekin admin tasdiqlamagan)
select public.kunlik_ish() \g /dev/null
select case when not public.oy_yopiqmi('2026-11-01') then 'PASS' else 'FAIL' end || '  kunlik ish noyabrni o''zi yopmadi';

-- 4) Noyabrni yopish → qulf
select public.oyni_yop('2026-11-01') \g /dev/null
do $$ begin
  insert into public.davomat (dars_id, yozilish_id, keldi) select d.id, y.id, true from public.darslar d, public.yozilishlar y where d.guruh_id = 1 and d.sana = '2026-11-28' and y.kod = 'I-Z'
    on conflict (dars_id, yozilish_id) do update set keldi = not public.davomat.keldi;
  raise notice 'FAIL  yopilgan oyda davomat o''zgardi';
exception when others then raise notice 'PASS  davomat qulf: %', left(sqlerrm, 40); end $$;
do $$ begin insert into public.tolovlar (yozilish_id, sana, summa, usul) select id, '2026-11-25', 1000, 'Naqd' from public.yozilishlar where kod = 'I-K';
  raise notice 'FAIL  yopilgan oy sanasi bilan to''lov yozildi';
exception when others then raise notice 'PASS  yopilgan oy sanasi bilan to''lov yo''q'; end $$;
do $$ begin update public.yozilishlar set holat = 'Ketgan', ketgan_sana = '2026-11-22' where kod = 'I-K';
  raise notice 'FAIL  yopilgan oyga ketgan sana yozildi';
exception when others then raise notice 'PASS  yopilgan oyga ketgan sana yozilmaydi'; end $$;
do $$ begin insert into public.azolik (yozilish_id, guruh_id, boshlanish) select id, 1, '2026-11-15' from public.yozilishlar where kod = 'I-S';
  raise notice 'FAIL  yopilgan oyga a''zolik yozildi';
exception when others then raise notice 'PASS  yopilgan oyga a''zolik yozilmaydi'; end $$;
-- bugungi to'lov yopilgan noyabr qarzini yopadi (FIFO)
insert into public.tolovlar (yozilish_id, sana, summa, usul) select id, '2026-12-31', 130000, 'Naqd' from public.yozilishlar where kod = 'I-K';
select case when t.summa = 130000 then 'PASS' else 'FAIL' end || '  kech to''lov yopilgan noyabrga tushdi: ' || t.summa
  from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where y.kod = 'I-K' and t.oy = '2026-11-01';

-- 5) Tasdiq kutayotgan zarar ustma-ust qo'shilmaydi: Z noyabr qarzi (200 000); qayta-qayta hisoblash o'zgartirmaydi
select public.hammasini_hisobla() \g /dev/null
select public.hammasini_hisobla() \g /dev/null
select case when h.kut_zarar = 200000 and h.zarar = 0 then 'PASS' else 'FAIL' end || '  yopilgan oyda kutayotgan zarar o''zgarmadi: ' || h.kut_zarar
  from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where y.kod = 'I-Z' and h.oy = '2026-11-01';
-- 6) Xarajatlar va foyda: dekabr — oddiy 400 000 (ulush 50%), reestr 659 200 + 355 000 (ulush 30%), xarajat 100 000
insert into public.xarajatlar (oy, turi, summa) values ('2026-12-01', 'Ijara', 100000);
select case when (f ->> 'foydaK')::bigint = 809940 and (f ->> 'foydaA')::bigint = -100000 and (f -> 'reestr' ->> 'ulushK')::bigint = 304260
            then 'PASS' else 'FAIL' end || '  foyda dekabr: kutilma ' || (f ->> 'foydaK') || ', amalda ' || (f ->> 'foydaA') || ', reestr ulushi ' || (f -> 'reestr' ->> 'ulushK')
  from (select public.foyda_oy('2026-12-01') f) z;
do $$ begin insert into public.xarajatlar (oy, turi, summa) values ('2026-11-01', 'Ijara', 1);
  raise notice 'FAIL  yopilgan oyga xarajat yozildi';
exception when others then raise notice 'PASS  yopilgan oyga xarajat yozilmaydi'; end $$;
-- 7) Reestr: dekabrga davlat 14 dars uchun to'laydi deb yozilsa — S: 659200 × 7 / 14 = 329 600 → 330 000
insert into public.reestr_oy (oy, dars_soni) values ('2026-12-01', 14);
select public.hisobla(id) from public.yozilishlar where reestr \g /dev/null
select case when pg_temp.oy('I-S', '2026-12-01') = 330000 and pg_temp.oy('I-R', '2026-12-01') = 659200 then 'PASS' else 'FAIL' end
       || '  reestr oy dars soni 14: S ' || pg_temp.oy('I-S', '2026-12-01') || ', R ' || pg_temp.oy('I-R', '2026-12-01');
-- 8) Kech to'lov ulushi qaysi oy uchun bo'lsa o'sha oyga: Kamron 31.12 da noyabr uchun to'ladi → ulush noyabrda
select case when t.ulush_oyi = '2026-11-01' and t.ulush = 65000 then 'PASS' else 'FAIL' end || '  kech to''lov ulushi noyabrga: ' || t.ulush_oyi || ' / ' || t.ulush
  from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where y.kod = 'I-K' and t.oy = '2026-11-01';
-- 9) JSHSHIR: reestr o'quvchida majburiy, 14 raqam, boshqa o'quvchida takrorlanmaydi
do $$ declare o int := (select oquvchi_id from public.yozilishlar where kod = 'I-R'); o2 int := (select oquvchi_id from public.yozilishlar where kod = 'I-S'); begin
  begin perform public.jshshir_yoz(o, null, true, false, null); raise notice 'FAIL  JSHSHIRsiz reestr o''tdi'; exception when others then raise notice 'PASS  JSHSHIRsiz reestr: %', left(sqlerrm, 45); end;
  begin perform public.jshshir_yoz(o, '123', true, false, null); raise notice 'FAIL  qisqa JSHSHIR o''tdi'; exception when others then raise notice 'PASS  qisqa JSHSHIR rad etildi'; end;
  perform public.jshshir_yoz(o, '1234 5678 9012 34', true, false, null);
  begin perform public.jshshir_yoz(o2, '12345678901234', true, false, null); raise notice 'FAIL  takror JSHSHIR o''tdi'; exception when others then raise notice 'PASS  takror JSHSHIR rad etildi'; end;
  perform public.jshshir_yoz(o, null, true, false, null);   -- bor bo'lsa — qayta so'ralmaydi
  raise notice '%', case when (select jshshir from public.reestr_malumot where oquvchi_id = o) = '12345678901234' then 'PASS  JSHSHIR saqlandi' else 'FAIL  JSHSHIR saqlanmadi' end;
end $$;
rollback;
