-- Sinov: ota-ona raqami o'zgarsa bot ulanishi uziladi; telefon o'chirilsa — o'chadi; saytda «bot» belgisi
begin;
create or replace function public.sayt_ctx(p jsonb) returns jsonb language sql as $$
  select jsonb_build_object('admin', true, 'xodim', '73000000-0000-0000-0000-000000000001') $$;
insert into public.sozlamalar (kalit, qiymat) values ('MARKAZ_TELEFON', '"+998 90 000 00 00"') on conflict (kalit) do update set qiymat = excluded.qiymat;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol, telegram_id) values ('73000000-0000-0000-0000-000000000001', 'admin11', 'Admin', 'superadmin', 9101);
insert into public.guruhlar (id, filial_id, fan_id, nom, dars_kunlari) values (1, 1, 1, 'G11', '{2,4,6}');
insert into public.oquvchilar (id, fish, ota_ona_tel, qoshimcha_tel) values
  (1101, 'Aliyeva Madina', '998901110000', null), (1102, 'Karimov Jasur', '998902220000', '998903330000'), (1103, 'Soliyev Bek', '998904440000', null);
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) values
  (1111, 1101, 1, 'M-1101', '2026-11-01'), (1112, 1102, 1, 'M-1102', '2026-11-01'), (1113, 1103, 1, 'M-1103', '2026-11-01');
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (1111, 1, '2026-11-01'), (1112, 1, '2026-11-01'), (1113, 1, '2026-11-01');
insert into public.ota_onalar (id, telegram_id, telefon, ism) values
  ('74000000-0000-0000-0000-000000000001', 7101, '998901110000', 'Ona1'),
  ('74000000-0000-0000-0000-000000000002', 7102, '998903330000', 'Ota2'),
  ('74000000-0000-0000-0000-000000000003', 7103, '998909990000', 'Ism bilan');
insert into public.ota_ona_farzand (ota_ona_id, oquvchi_id, usul, holat, tasdiq_vaqt) values
  ('74000000-0000-0000-0000-000000000001', 1101, 'telefon', 'tasdiqlangan', now()),
  ('74000000-0000-0000-0000-000000000002', 1102, 'telefon', 'tasdiqlangan', now()),
  ('74000000-0000-0000-0000-000000000003', 1103, 'ism', 'tasdiqlangan', now());

select case when (select x ->> 'bot' from jsonb_array_elements(public.sayt_oquvchilar() -> 'tal') x where x ->> 'id' = 'M-1101') = '1'
             and (select x ->> 'bot' from jsonb_array_elements(public.sayt_oquvchilar() -> 'tal') x where x ->> 'id' = 'M-1103') = '1'
            then 'PASS' else 'FAIL' end || '  ro''yxatda «bot» belgisi';
select case when public.ota_ona_tekshir() = 0 then 'PASS' else 'FAIL' end || '  raqamlar mos — hech kim uzilmadi (qo''shimcha raqam ham hisob)';

-- telefonni formadan o'chirish: avval eski raqam qolib ketardi
select public.sayt_oquvchisaqla('{"id":"M-1101","fish":"Aliyeva Madina","fan":"Matematika","guruh":"G11","tel":"","qosh":"2026-11-01"}') \g /dev/null
select case when (select ota_ona_tel from public.oquvchilar where id = 1101) is null then 'PASS' else 'FAIL' end || '  tahrirda telefon o''chirildi';
select case when (select holat || ':' || (uzildi_vaqt is not null) from public.ota_ona_farzand where oquvchi_id = 1101) = 'rad:true' then 'PASS' else 'FAIL' end
       || '  raqam o''chgach ota-ona darhol uzildi';
select case when exists (select 1 from public.xabar_navbat where chat_id = 7101 and matn like '%Aliyeva Madina bo''yicha bot ulanishi to''xtatildi%+998 90 000 00 00%')
            then 'PASS' else 'FAIL' end || '  ota-onaga Telegram xabari';
select case when exists (select 1 from public.bildirishnomalar where turi = 'ota_ona_uzildi' and sarlavha like 'Aliyeva Madina%') then 'PASS' else 'FAIL' end || '  adminga bildirishnoma';
select case when (select x ->> 'bot' from jsonb_array_elements(public.sayt_oquvchilar() -> 'tal') x where x ->> 'id' = 'M-1101') = '0' then 'PASS' else 'FAIL' end || '  belgi olib tashlandi';
do $$ begin perform public.sayt_oquvchisaqla('{"id":"M-1101","fish":"Aliyeva Madina","fan":"Matematika","guruh":"G11","tel":"12345","qosh":"2026-11-01"}');
  raise notice 'FAIL  noto''g''ri raqam o''tib ketdi';
exception when others then raise notice 'PASS  noto''g''ri raqam — xato'; end $$;

-- qo'shimcha raqam o'zgardi — Ota2 uziladi; asosiy raqam o'zgarishi «ism» bilan ulanganga tegmaydi
update public.oquvchilar set qoshimcha_tel = null where id = 1102;
update public.oquvchilar set ota_ona_tel = '998905550000' where id = 1103;
select case when (select holat from public.ota_ona_farzand where oquvchi_id = 1102) = 'rad'
             and (select holat from public.ota_ona_farzand where oquvchi_id = 1103) = 'tasdiqlangan' then 'PASS' else 'FAIL' end
       || '  qo''shimcha raqam o''chdi — uzildi; ism bilan ulangan — tegilmadi';

-- kunlik tekshiruv: trigger chetlab o'tilgan o'zgarish ham ushlanadi
update public.ota_ona_farzand set holat = 'tasdiqlangan', uzildi_vaqt = null where oquvchi_id = 1102;
select case when public.ota_ona_tekshir() = 1 then 'PASS' else 'FAIL' end || '  kunlik tekshiruv mos kelmaganni uzdi';

-- raqam qaytsa — ota-ona botda qayta ulanadi
update public.oquvchilar set ota_ona_tel = '998901110000' where id = 1101;
insert into public.tg_foydalanuvchilar (telegram_id, ism, telefon) values (7101, 'Ona1', '998901110000');
select case when (select public.mini_nomzod_(t) -> 'nomzodlar' -> 0 ->> 'oquvchi_id' from public.tg_foydalanuvchilar t where telegram_id = 7101) = '1101'
            then 'PASS' else 'FAIL' end || '  uzilgan farzand qayta nomzod';
rollback;
