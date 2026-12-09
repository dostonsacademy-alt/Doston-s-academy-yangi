-- Sinov: Kelajak edu davomati guruh davomatiga ketma-ket tushadi (sanalar mos kelmasa ham)
begin;
select set_config('app.bugun', '2026-12-10', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.sozlamalar (kalit, qiymat) values ('KELAJAK_PUL_OYI', '"2026-12-01"') on conflict (kalit) do update set qiymat = excluded.qiymat;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
-- Guruh: Se-Pay-Sha (1, 3, 5, 8, 10 … dekabr); Kelajak edu'da esa bola Du-Chor-Ju (2, 4, 7, 9 …)
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari) values (1, 1, 1, 'GK', '{2,4,6}');
select public.guruh_darslari(1, '2026-11-01', '2026-12-31') \g /dev/null
insert into public.oquvchilar (id, fish) values (981, 'Ketma Bola');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (991, 981, 1, 'M-KB', '2026-11-01', true);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (991, 1, '2026-11-01');
insert into public.reestr_malumot (oquvchi_id, jshshir) values (981, '20000000000001');
insert into public.kelajak_kalit (xesh) values (encode(extensions.digest('k10', 'sha256'), 'hex'));
-- Kelajak holatlari: sanalar ro'yxati bo'yicha (qolgan kunlar — 4, dars yo'q)
create or replace function pg_temp.yukla(h jsonb) returns void language sql as $$
  select public.kelajak_yukla('k10', '2026-12', jsonb_build_array(jsonb_build_object('id', 1, 'fullName', 'KETMA BOLA', 'pinfl', '20000000000001',
    'extraActivityId', 950, 'extraActivityName', 'Yosh matematiklar', 'dayAttendanceDTOs',
    (select jsonb_agg(jsonb_build_object('attendanceStatus', coalesce((h ->> k::date::text)::int, case when extract(isodow from k) in (1, 3, 5) then 3 else 4 end),
                                         'markedAt', k::date || 'T00:00:00') order by k)
       from generate_series('2026-12-01'::date, '2026-12-31', '1 day') k))));
  select public.kelajak_hisobla()   -- 49-qism: pul hisobi alohida
$$;
create or replace function pg_temp.jurnal() returns text language sql as $$
  select string_agg(to_char(d.sana, 'DD') || ':' || case when v.keldi then '✓' when v.keldi = false then '✗' else '·' end, ' ' order by d.sana)
    from public.darslar d left join public.davomat v on v.dars_id = d.id and v.yozilish_id = 991
   where d.guruh_id = 1 and d.sana between '2026-12-01' and '2026-12-12' $$;

-- 02.12 kelmadi, 04.12 keldi, 07.12 keldi → guruhning 01, 03, 05 darslariga
select pg_temp.yukla('{"2026-12-02": 1, "2026-12-04": 2, "2026-12-07": 2}') \g /dev/null
select case when pg_temp.jurnal() = '01:✗ 03:✓ 05:✓ 08:· 10:· 12:·' then 'PASS' else 'FAIL' end || '  ketma-ket: Kelajak 02/04/07 → guruh 01/03/05: ' || pg_temp.jurnal();
select case when (select count(*) from public.davomat where yozilish_id = 991 and manba = 'kelajak_edu') = 3 then 'PASS' else 'FAIL' end || '  manba — kelajak_edu';

-- O'qituvchi vazifa belgilagan bo'lsa — saqlanadi
update public.davomat set vazifa = true where yozilish_id = 991 and dars_id = (select id from public.darslar where guruh_id = 1 and sana = '2026-12-03');
-- Qo'shimcha dars: 08.12 (seshanba — Kelajak'da asosiy grafikdan tashqari) keldi → boshdagi «kelmadi» (01) o'rniga ✓
select pg_temp.yukla('{"2026-12-02": 1, "2026-12-04": 2, "2026-12-07": 2, "2026-12-08": 2}') \g /dev/null
select case when pg_temp.jurnal() = '01:✓ 03:✓ 05:✓ 08:· 10:· 12:·' then 'PASS' else 'FAIL' end || '  qo''shimcha darsda keldi — boshdagi ✗ o''rniga ✓: ' || pg_temp.jurnal();
select case when (select vazifa from public.davomat v join public.darslar d on d.id = v.dars_id where v.yozilish_id = 991 and d.sana = '2026-12-03') then 'PASS' else 'FAIL' end
       || '  vazifa belgisi saqlandi';

-- Kelajak'da bitta belgi olib tashlandi (07.12 → rejada) — ortiqcha yozuv olinadi
select pg_temp.yukla('{"2026-12-02": 1, "2026-12-04": 2}') \g /dev/null
select case when pg_temp.jurnal() = '01:✗ 03:✓ 05:· 08:· 10:· 12:·' then 'PASS' else 'FAIL' end || '  Kelajak''da kamaydi — jurnal ham: ' || pg_temp.jurnal();
-- Pul davomatga emas, Kelajak edu'ga bog'liq: 1 / 13
select case when h.summa = public.yaxlit(coalesce(y.reestr_tarif, 659200)::numeric * 1 / 13, 1000) then 'PASS' else 'FAIL' end || '  pul Kelajak bo''yicha (1 / 13): ' || h.summa
  from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.yozilish_id = 991 and h.oy = '2026-12-01';
rollback;
