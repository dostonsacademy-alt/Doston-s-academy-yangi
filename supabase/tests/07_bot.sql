-- Sinov: bot xabarlari — kechqurun (ota-ona: kelmadi, test; o'qituvchi: guruhlari; admin: kun xulosasi), ertalab (qarz, oylik hisobot)
begin;
select set_config('app.bugun', '2026-12-10', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol, telegram_id) values
  ('70000000-0000-0000-0000-000000000001', 'admin7', 'Admin', 'superadmin', 7001),
  ('70000000-0000-0000-0000-000000000002', 'ustoz7', 'Ustoz', 'oqituvchi', 7002);
-- G: Se, Pay, Sha (10.12 — payshanba)
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'G7', '70000000-0000-0000-0000-000000000002', '{2,4,6}');
select public.guruh_darslari(1, '2026-11-01', '2026-12-31') \g /dev/null
insert into public.oquvchilar (id, fish) values (901, 'Aliyev Vali'), (902, 'Karimova Laylo');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) values (911, 901, 1, 'M-V', '2026-11-01'), (912, 902, 1, 'M-L', '2026-11-01');
insert into public.narxlar (yozilish_id, oydan, narx) values (911, '2026-11-01', 200000), (912, '2026-11-01', 200000);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (911, 1, '2026-11-01'), (912, 1, '2026-11-01');
insert into public.ota_onalar (id, telegram_id, telefon) values ('71000000-0000-0000-0000-000000000001', 8001, '998900000001');
insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, holat) values ('71000000-0000-0000-0000-000000000001', 901, 'tasdiqlangan');
-- 10.12 dars: Laylo keldi, Vali kelmadi; 08.12 ham Vali kelmadi (ketma-ket 2)
insert into public.davomat (dars_id, yozilish_id, keldi) select d.id, 912, true from public.darslar d where d.guruh_id = 1 and d.sana in ('2026-12-08', '2026-12-10');
insert into public.testlar (id, guruh_id, sana, max_ball) values (51, 1, '2026-12-10', 20);
insert into public.test_ballari (test_id, yozilish_id, ball) values (51, 911, 15), (51, 912, 18);
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (912, '2026-12-10', 200000, 'Naqd');
select public.hammasini_hisobla() \g /dev/null
delete from public.xabar_navbat;

select public.bot_kechki() \g /dev/null
select case when exists (select 1 from public.xabar_navbat where chat_id = 8001 and turi = 'kelmadi' and matn like '%Aliyev Vali bugun%kelmadi%') then 'PASS' else 'FAIL' end || '  ota-onaga: bugun kelmadi';
select case when exists (select 1 from public.xabar_navbat where chat_id = 8001 and turi = 'test' and matn like '%15 / 20 ball (75%%)%2-o''rin%') then 'PASS' else 'FAIL' end || '  ota-onaga: test natijasi va o''rni';
select case when exists (select 1 from public.xabar_navbat where chat_id = 7002 and turi = 'oqt_kunlik' and matn like '%G7%keldi 1 / 2%Kelmadi: Aliyev Vali%Ketma-ket 2 dars%Aliyev Vali%') then 'PASS' else 'FAIL' end || '  o''qituvchiga: guruh xulosasi, ketma-ket 2 dars';
select case when exists (select 1 from public.xabar_navbat where chat_id = 7001 and turi = 'admin_kunlik' and matn like '%Tushum: 200 000%Naqd%Darslar: 1 ta%Kelmaganlar: 1%Yopilmagan oy: Noyabr 2026%') then 'PASS' else 'FAIL' end || '  adminga: kun xulosasi';
select case when public.bot_kechki() = 0 then 'PASS' else 'FAIL' end || '  bir kunda ikkinchi marta yuborilmaydi';

-- ertalab: 10-sana — qarz eslatmasi (Vali: noyabr + dekabr = 400 000)
select public.bot_ertalab() \g /dev/null
select case when exists (select 1 from public.xabar_navbat where chat_id = 8001 and turi = 'qarz' and matn like '%Qarz: 400 000%') then 'PASS' else 'FAIL' end || '  ota-onaga: qarz eslatmasi';
-- 1-yanvar: dekabr hisoboti
select public.bot_ertalab('2027-01-01') \g /dev/null
select case when exists (select 1 from public.xabar_navbat where chat_id = 8001 and turi = 'oylik' and matn like '%Dekabr 2026 hisoboti%Davomat: 0 / 2%Test: 75%%') then 'PASS' else 'FAIL' end || '  ota-onaga: oylik hisobot';
-- ota-ona so'rovi — adminga darhol
insert into public.bildirishnomalar (turi, sarlavha, matn) values ('ota_ona_sorov', 'Sinov ota-ona ulanmoqchi', 'Aliyev Vali');
select case when exists (select 1 from public.xabar_navbat where chat_id = 7001 and turi = 'bildirishnoma') then 'PASS' else 'FAIL' end || '  adminga: so''rov darhol';
-- Mini App'da xodim sahifalari yo'q
do $$ begin perform public.mini_soro('x', 'bosh', '{}'); raise notice 'FAIL  mini_soro ishladi';
exception when others then raise notice 'PASS  mini_soro: %', sqlerrm; end $$;
rollback;
