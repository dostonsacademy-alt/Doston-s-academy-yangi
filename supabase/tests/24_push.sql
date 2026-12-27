-- Sinov (63-qism): push eslatmalar — kimga, qachon, necha marta; begona ko'rmaydi; bot soatida jim
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
create or replace function vault.create_secret(s text, n text, d text default '') returns uuid language sql as $$ insert into vault.decrypted_secrets values (n, s); select gen_random_uuid() $$;
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into auth.users (id, email, encrypted_password) select ('00000000-0000-0000-0000-0000000000' || k)::uuid, 'p' || k || '@doston.local', 'x' from generate_series(41, 45) k;
insert into auth.sessions (id, user_id) select ('10000000-0000-0000-0000-0000000000' || k)::uuid, ('00000000-0000-0000-0000-0000000000' || k)::uuid from generate_series(41, 45) k;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Ingliz tili', 'I');
insert into public.xodimlar (id, auth_id, login, ism, rol, pin_xesh) select ('80000000-0000-0000-0000-0000000000' || k)::uuid, ('00000000-0000-0000-0000-0000000000' || k)::uuid, l, i, r, extensions.crypt('ab12', extensions.gen_salt('bf'))
  from (values (41, 'adm', 'Admin', 'superadmin'), (42, 'ust1', 'Ustoz1', 'oqituvchi'), (43, 'ust2', 'Ustoz2', 'oqituvchi'), (44, 'kas', 'Kassir', 'kassir'), (45, 'admust', 'Admin (o''qituvchi)', 'oqituvchi')) z(k, l, i, r);
update public.xodimlar set oqt_uchun = '80000000-0000-0000-0000-000000000041' where login = 'admust';
insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) select ('10000000-0000-0000-0000-0000000000' || k)::uuid, ('80000000-0000-0000-0000-0000000000' || k)::uuid, now() + interval '1 hour' from generate_series(41, 45) k;
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) select ('80000000-0000-0000-0000-0000000000' || k)::uuid, '2026-11-01', 50 from generate_series(41, 43) k;
-- G1, G2 (10:00, 11:00) — Ustoz1; G3 (10:00) — Ustoz2; G4 (10:00) — admin o'zi; G5 — faqat reestr
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, dars_vaqti) values (1, 1, 1, 'G1', '80000000-0000-0000-0000-000000000042', '{4}', '10:00'), (2, 1, 1, 'G2', '80000000-0000-0000-0000-000000000042', '{4}', '11:00'),
  (3, 1, 1, 'G3', '80000000-0000-0000-0000-000000000043', '{4}', '10:00'), (4, 1, 1, 'G4', '80000000-0000-0000-0000-000000000041', '{4}', '10:00'), (5, 1, 1, 'G5', '80000000-0000-0000-0000-000000000043', '{4}', '10:00');
insert into public.darslar (guruh_id, sana, holat) select g, d, 'rejada' from generate_series(1, 5) g, unnest(array['2026-12-24', '2026-12-31']::date[]) d on conflict do nothing;
insert into public.oquvchilar (id, fish) select k, 'Maxfiy Ism' || k from generate_series(1, 5) k;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) select k, k, 1, 'I-300' || k, '2026-12-01', k = 5 from generate_series(1, 5) k;
insert into public.narxlar (yozilish_id, oydan, narx) select k, '2026-12-01', 250000 from generate_series(1, 4) k;
insert into public.azolik (yozilish_id, guruh_id, boshlanish) select k, k, '2026-12-24' from generate_series(1, 5) k;
insert into public.oy_yopish (oy) values ('2026-11-01');
insert into public.reestr_malumot (oquvchi_id, jshshir) values (5, '12345678901234');
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.yoq(k int) returns jsonb language plpgsql as $$ begin perform pg_temp.kim(k);
  return public.sayt_push(jsonb_build_object('amal', 'yoq', 'endpoint', 'https://fcm.googleapis.com/fcm/send/sinov-manzil-' || k, 'p256dh', repeat('B', 87), 'auth', repeat('a', 22), 'nom', 'Sinov')); end $$;
create or replace function pg_temp.t(x text) returns timestamptz language sql as $$ select (x::timestamp) at time zone 'Asia/Tashkent' $$;
-- oxirgi yig'ishdan chiqqan xabarlar: egasi, turi, sarlavha
create temp table oxir (id bigint); insert into oxir values (0);
create or replace function pg_temp.y(x text) returns text language plpgsql as $$ declare j text; begin perform push.yig(pg_temp.t(x));
  select string_agg(w.login || '/' || m.tur || '/' || m.sarlavha, ' ; ' order by w.login, m.id) into j from push.xabar m join push.qurilma u on u.id = m.qurilma_id join public.xodimlar w on w.id = u.xodim_id where m.id > (select id from oxir);
  update oxir set id = coalesce((select max(id) from push.xabar), 0); return coalesce(j, '-'); end $$;

select pg_temp.ok(pg_temp.y('2026-12-24 13:05') = '-', 'hech kim yoqmagan: telefonga hech narsa');
select pg_temp.ok(exists (select 1 from public.bildirishnomalar where turi = 'eslatma_davomat'), 'saytga esa tushadi (66-qism)');
delete from push.eslatma; delete from public.bildirishnomalar;
select pg_temp.kim(44) \g /dev/null
select pg_temp.ok(pg_temp.xatomi('select public.sayt_push()') like '%admin va o''qituvchilar uchun%', 'kassirga yo''q');
select pg_temp.kim(42) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_push('{"amal":"yoq","endpoint":"https://yomon.example.com/aaaaaaaaaaaaaaa","p256dh":"x","auth":"y"}')$$) like '%qo''llanmaydi%', 'begona manzil olinmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_push('{"amal":"yoq","endpoint":"https://evilgoogleapis.com/aaaaaaaaaaaaaaa","p256dh":"x","auth":"y"}')$$) like '%qo''llanmaydi%', 'o''xshash manzil ham olinmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_push('{"amal":"sina","endpoint":"https://fcm.googleapis.com/fcm/send/sinov-manzil-43"}')$$) like '%Avval%', 'yoqmasdan sinab bo''lmaydi');
select pg_temp.ok((pg_temp.yoq(41) ->> 'yoqiq')::boolean and (pg_temp.yoq(42) ->> 'yoqiq')::boolean and (pg_temp.yoq(43) ->> 'yoqiq')::boolean, 'admin va ikki ustoz yoqdi');
select pg_temp.kim(42) \g /dev/null
select pg_temp.ok(not (public.sayt_push('{"endpoint":"https://fcm.googleapis.com/fcm/send/sinov-manzil-43"}') ->> 'yoqiq')::boolean, 'birovning qurilmasi ko''rinmaydi');
select public.sayt_push('{"amal":"ochir","endpoint":"https://fcm.googleapis.com/fcm/send/sinov-manzil-43"}') \g /dev/null
select pg_temp.ok((select count(*) from push.qurilma) = 3, 'birovning qurilmasini o''chirib bo''lmaydi');

select pg_temp.ok(pg_temp.y('2026-12-24 11:25') = '-', '85 daqiqa: hali erta');
select pg_temp.ok(pg_temp.y('2026-12-24 11:30') = 'adm/davomat1/Davomat olinmagan: G4 ; ust1/davomat1/Davomat olinmagan: G1 ; ust2/davomat1/Davomat olinmagan: G3', '90 daqiqa: har kim faqat o''z guruhi; reestr guruh (G5) yo''q');
select pg_temp.ok(pg_temp.y('2026-12-24 11:35') = '-', 'takrorlanmaydi');
select pg_temp.ok(pg_temp.y('2026-12-24 12:30') = 'ust1/davomat1/Davomat olinmagan: G1, G2', 'ikkinchi guruhi ham kechiksa: bitta xabarda ikkalasi');
insert into public.davomat (dars_id, yozilish_id, keldi) select id, 3, true from public.darslar where guruh_id = 3 and sana = '2026-12-24';
select pg_temp.ok(pg_temp.y('2026-12-24 13:00') = 'adm/davomat2/Davomat olinmagan: G4 ; ust1/davomat2/Davomat olinmagan: G1, G2', '3 soat: ikkinchi eslatma; belgilagan ustozga bormaydi');
select pg_temp.ok(pg_temp.y('2026-12-24 13:30') = 'adm/admin_davomat/Jurnal bo''sh: G1', '3,5 soat: adminga boshqa ustozning guruhi, o''ziniki emas');
select pg_temp.ok(pg_temp.y('2026-12-24 14:30') = 'adm/admin_davomat/Jurnal bo''sh: G1, G2 ; ust1/davomat2/Davomat olinmagan: G1, G2', 'keyingi guruh: ro''yxat yangilanadi');
select pg_temp.ok(pg_temp.y('2026-12-24 17:00') = '-' and pg_temp.y('2026-12-24 19:40') = '-', 'keyin jim');
delete from push.eslatma;
select pg_temp.ok(pg_temp.y('2026-12-24 19:45') = '-' and pg_temp.y('2026-12-24 20:00') = '-' and pg_temp.y('2026-12-24 07:55') = '-' and pg_temp.y('2026-12-24 23:00') = '-', 'botning 20:00 xulosasi atrofida, tunda va ertalab 8 gacha jim');
select pg_temp.y('2026-12-24 19:30') \g /dev/null
-- ertasi
select set_config('app.bugun', '2026-12-25', true) \g /dev/null
select pg_temp.ok(pg_temp.y('2026-12-25 08:30') = 'adm/eski/Belgilanmagan darslar: 1 ta ; ust1/eski/Belgilanmagan darslar: 2 ta', 'ertasi 08:30: eski darslar bitta xabarda');
select pg_temp.ok(pg_temp.y('2026-12-25 08:35') = '-' and pg_temp.y('2026-12-26 08:30') = '-', 'yangisi qo''shilmasa keyingi kuni yo''q');
select pg_temp.ok(pg_temp.y('2026-12-27 08:30') = '-', 'yakshanba jim');
select pg_temp.ok(pg_temp.y('2026-12-28 08:30') = 'adm/eski/Belgilanmagan darslar: 1 ta ; ust1/eski/Belgilanmagan darslar: 2 ta', '3 kundan keyin yana bir marta');
-- admin ishlari
select pg_temp.ok(pg_temp.y('2026-12-28 10:00') = 'adm/ishlar/Belgilanmagan darslar: 2 ta', 'admin 10:00: bitta ish bo''lsa o''z nomi bilan (o''z darsi kirmaydi)');
select pg_temp.ok(pg_temp.y('2026-12-28 10:05') = '-' and pg_temp.y('2026-12-29 10:00') = '-', 'shu ish 3 kundan oldin qaytmaydi');
insert into public.ota_onalar (id, telegram_id) values ('90000000-0000-0000-0000-000000000001', 1);
insert into public.kurs_ariza (ota_ona_id, fish, fan_id) values ('90000000-0000-0000-0000-000000000001', 'Maxfiy Ism9', 1);
delete from public.narxlar where yozilish_id = 1;
select pg_temp.ok(pg_temp.y('2026-12-29 14:30') = '-' and pg_temp.y('2026-12-29 17:00') = '-', 'so''rov 3 soat kutmagan: hali jim');
select pg_temp.ok(pg_temp.y('2026-12-30 10:00') = 'adm/ishlar/Javob kutayotgan so''rovlar: 1 ta', 'ertasi so''rov eslatiladi; narx hali 1 kun to''lmagan');
select pg_temp.ok(pg_temp.y('2026-12-30 17:00') = '-', 'bir kunda ikki marta emas');
select pg_temp.ok(pg_temp.y('2026-12-31 10:00') like 'adm/ishlar/3 ta ish %', 'bir nechta ish: bitta xabar');
select pg_temp.ok((select matn from push.xabar order by id desc limit 1) = E'Javob kutayotgan so''rovlar: 1 ta\nBelgilanmagan darslar: 2 ta\nOylik narxi yozilmagan: 1 ta', 'matnida ro''yxat');
update public.kurs_ariza set holat = 'rad';
select pg_temp.y('2026-12-31 10:30') \g /dev/null
select pg_temp.ok(not exists (select 1 from push.ish where kalit = 'sorov'), 'hal bo''lgan ish unutiladi');
-- bog'langan ustoz logini (admin o'zi ham o'qituvchi)
delete from push.eslatma; delete from push.qurilma; update oxir set id = coalesce((select max(id) from push.xabar), 0);
select set_config('app.bugun', '2026-12-31', true), pg_temp.yoq(45) \g /dev/null
select pg_temp.ok(pg_temp.y('2026-12-31 14:00') = 'admust/davomat2/Davomat olinmagan: G4', 'bog''langan login: faqat asl egasining guruhlari, adminlik ishlari yo''q');
-- maxfiylik
select pg_temp.ok(not exists (select 1 from push.xabar where sarlavha || matn ~* 'maxfiy|so''m|\+998|I-300'), 'matnlarda ism, kod, telefon, summa yo''q');
-- kalit bir marta
select pg_temp.ok(public.push_kalit_ornat(repeat('A', 87), repeat('b', 43)) and not public.push_kalit_ornat(repeat('C', 87), repeat('d', 43)), 'kalit faqat bir marta yoziladi');
-- yuborish va natija
update push.xabar set holat = 'yuborildi';
select pg_temp.kim(45) \g /dev/null
select public.sayt_push('{"amal":"sina","endpoint":"https://fcm.googleapis.com/fcm/send/sinov-manzil-45"}') \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_push('{"amal":"sina","endpoint":"https://fcm.googleapis.com/fcm/send/sinov-manzil-45"}')$$) like '%hozirgina%', 'sinov ketma-ket bosilmaydi');
create temp table tay as select public.push_tayyorla() j;
select pg_temp.ok((select jsonb_array_length(j -> 'xabarlar') = 1 and j ->> 'ochiq' = repeat('A', 87) and j ->> 'maxfiy' = repeat('b', 43) from tay) and public.push_tayyorla() is null, 'xabar bir marta olinadi');
select public.push_natija(jsonb_build_array(jsonb_build_object('id', j #> '{xabarlar,0,id}', 'kod', 503))) from tay \g /dev/null
select pg_temp.ok((select jsonb_array_length(public.push_tayyorla() -> 'xabarlar')) = 1, 'vaqtinchalik xato: yana urinadi');
select public.push_natija(jsonb_build_array(jsonb_build_object('id', j #> '{xabarlar,0,id}', 'kod', 410))) from tay \g /dev/null
select pg_temp.ok(not exists (select 1 from push.qurilma), 'bekor qilingan qurilma o''chadi');
-- huquqlar
select pg_temp.ok(not has_schema_privilege('authenticated', 'push', 'usage') and not has_schema_privilege('anon', 'push', 'usage') and has_function_privilege('authenticated', 'public.sayt_push(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_push(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'public.push_tayyorla()', 'execute') and not has_function_privilege('anon', 'public.push_tayyorla()', 'execute') and not has_function_privilege('authenticated', 'public.push_natija(jsonb)', 'execute')
  and has_function_privilege('service_role', 'public.push_tayyorla()', 'execute'), 'huquqlar: sayt faqat sayt_push ni chaqiradi');
update public.sozlamalar set qiymat = 'false' where kalit = 'PUSH_YOQIQ';
select pg_temp.ok(push.eslat() = 0, 'umumiy o''chirgich');
rollback;
