-- Sinov (66-qism): eslatmalar saytdagi xabarlarga tushadi, bo'limlar qizaradi, har login faqat o'zinikini ko'radi va o'chiradi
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

create or replace function pg_temp.yig(x text) returns int language sql as $$ select push.yig(pg_temp.t(x)) $$;
-- login ko'radigan holat: «o'qilmagan / qizil bo'limlar»
create or replace function pg_temp.b(k int, p jsonb default '{}') returns text language plpgsql as $$ declare j jsonb; begin perform pg_temp.kim(k); j := public.sayt_belgilar(p);
  return (j ->> 'bildirishnoma') || ' / ' || coalesce((select string_agg(z, ',' order by z) from jsonb_array_elements_text(j -> 'qizil') z), ''); end $$;
create or replace function pg_temp.x(k int, p jsonb default '{}') returns jsonb language plpgsql as $$ begin perform pg_temp.kim(k); return public.sayt_bildirishnomalar(p); end $$;
create or replace function pg_temp.s(k int, p jsonb default '{}') returns text language sql as $$ select coalesce((select string_agg(z ->> 'sarlavha', ' ; ') from jsonb_array_elements(pg_temp.x(k, p) -> 'royxat') z), '-') $$;
select pg_temp.kim(41), public.bugun() \g /dev/null

select pg_temp.ok(pg_temp.b(41) = '0 / ' and pg_temp.b(42) = '0 / ' and pg_temp.b(44) = '0 / ', 'boshida hammasi toza');
select pg_temp.yig('2026-12-24 11:30') \g /dev/null
select pg_temp.ok((select count(*) from push.qurilma) = 0 and (select count(*) from push.xabar) = 0, 'telefonida hech kim yoqmagan');
select pg_temp.ok(pg_temp.b(42) = '1 / davomat' and pg_temp.b(43) = '1 / davomat' and pg_temp.b(41) = '1 / davomat', '90 daqiqa: ustozlarda Xabarlar va Davomat qizaradi');
select pg_temp.ok(pg_temp.b(45) = '1 / davomat', 'bog''langan o''qituvchi logini ham oladi');
select pg_temp.ok(pg_temp.b(44) = '0 / ', 'kassirda hech narsa');
select pg_temp.ok(pg_temp.s(42) = 'Davomat olinmagan: G1' and pg_temp.s(43) = 'Davomat olinmagan: G3' and pg_temp.s(41) = 'Davomat olinmagan: G4', 'har kim faqat o''zinikini ko''radi');
select pg_temp.kim(44) \g /dev/null
select pg_temp.ok(pg_temp.xatomi('select public.sayt_bildirishnomalar()') like '%admin va o''qituvchilar uchun%', 'kassirga xabarlar yopiq');
select pg_temp.kim(42) \g /dev/null
select pg_temp.ok((public.sayt_men() ->> 'bildirishnoma')::int = 1 and public.sayt_men() -> 'qizil' = '["davomat"]', 'menyu ham shuni aytadi');
select pg_temp.ok(not exists (select 1 from public.xabar_navbat where turi = 'bildirishnoma'), 'eslatma Telegram''ga ikkinchi marta ketmaydi');
-- bo'lim ochildi: qizili o'chadi, xabar o'qilmagan bo'lib turaveradi; boshqalarga ta'sir qilmaydi
select pg_temp.ok(pg_temp.b(42, '{"korildi":"davomat"}') = '1 / ', 'bo''lim ochildi: bo''lim qizili o''chdi, xabar turibdi');
select pg_temp.ok(pg_temp.b(43) = '1 / davomat' and pg_temp.b(41) = '1 / davomat', 'boshqalarniki joyida');
-- xabarlar ochildi
select pg_temp.x(42, '{"oqildi":true,"turi":"-"}') \g /dev/null
select pg_temp.ok(pg_temp.b(42) = '0 / ' and pg_temp.b(43) = '1 / davomat', 'xabarlar ochildi: faqat o''ziniki o''qilgan bo''ldi');
select pg_temp.x(43, '{"oqildi":true}') \g /dev/null
select pg_temp.ok(pg_temp.b(43) = '0 / davomat', 'xabar o''qildi, bo''lim hali ochilmagan: bo''lim qizil turadi');
-- ish hali qilinmagan: ikkinchi eslatma yana qizartiradi, ro'yxatda bitta bo'lib
select pg_temp.yig('2026-12-24 13:00') \g /dev/null
select pg_temp.ok(pg_temp.b(42) = '1 / davomat' and pg_temp.s(42) = 'Davomat olinmagan: G1, G2', '3 soat: qilinmagan ish yana qizaradi, o''sha kungi eskisining o''rnida');
select pg_temp.ok(pg_temp.yig('2026-12-24 13:05') = 0 and (select count(*) from public.bildirishnomalar where kimga = '80000000-0000-0000-0000-000000000042') = 1, 'takrorlanmaydi');
-- davomat olindi: darhol o'chadi
insert into public.davomat (dars_id, yozilish_id, keldi) select id, guruh_id, true from public.darslar where guruh_id = 1 and sana = '2026-12-24';
select pg_temp.ok(pg_temp.b(42) = '1 / davomat', 'ikkita darsdan bittasi belgilandi: hali qizil');
insert into public.davomat (dars_id, yozilish_id, keldi) select id, guruh_id, true from public.darslar where guruh_id = 2 and sana = '2026-12-24';
select pg_temp.ok(pg_temp.b(42) = '0 / ' and (pg_temp.x(42) #>> '{royxat,0,hal}')::boolean, 'ikkalasi belgilandi: qizili darhol o''chdi, xabar «bajarildi»');
-- admin: boshqa ustozniki
select pg_temp.yig('2026-12-24 13:30') \g /dev/null
select pg_temp.ok(pg_temp.s(41) = 'Jurnal bo''sh: G3 ; Davomat olinmagan: G4' and pg_temp.b(41) = '2 / davomat', 'adminga boshqa ustozning guruhi');
select pg_temp.ok(pg_temp.s(45) = 'Davomat olinmagan: G4', 'bog''langan loginda adminlik xabari yo''q');
-- admin ustoz ko'rinishida
select pg_temp.ok(pg_temp.b(41, '{"sifatida":"Ustoz2"}') = '0 / ' and pg_temp.s(41, '{"sifatida":"Ustoz2"}') = '-', 'boshqa ustoz ko''rinishida xabar yo''q');
select pg_temp.ok(pg_temp.s(41, '{"sifatida":"Admin"}') = 'Davomat olinmagan: G4', 'o''zining o''qituvchi rolida faqat o''z darslari');
select pg_temp.x(41, '{"sifatida":"Ustoz2","oqildi":true}'), pg_temp.b(41, '{"sifatida":"Ustoz2","korildi":"davomat"}') \g /dev/null
select pg_temp.ok(pg_temp.b(41) = '2 / davomat' and pg_temp.b(43) = '1 / davomat', 'boshqa ko''rinishda hech narsa «ko''rildi» bo''lmaydi');
-- filtr bilan ochilganda faqat ko'ringani o'qilgan bo'ladi
insert into public.bildirishnomalar (turi, sarlavha, havola, vaqt) values ('reestr_kechki', 'Reestr', '#/kelajak', pg_temp.t('2026-12-24 13:40'));
select pg_temp.ok(pg_temp.b(41) = '3 / davomat', 'reestr xabari hamma adminga; bo''limni qizartirmaydi');
select pg_temp.ok(pg_temp.s(42, '{}') not like '%Reestr%', 'umumiy admin xabari ustozga ko''rinmaydi');
select pg_temp.x(41, '{"oqildi":true,"oqilganTuri":"reestr","turi":"-"}') \g /dev/null
select pg_temp.ok(pg_temp.b(41) = '2 / davomat', 'filtr ochiq: faqat reestr xabari o''qildi');
select pg_temp.x(41, jsonb_build_object('oqildi', true, 'turi', '-', 'gacha', (select min(id) from public.bildirishnomalar where kimga = '80000000-0000-0000-0000-000000000041'))) \g /dev/null
select pg_temp.ok(pg_temp.b(41) = '1 / davomat', 'ekranga chiqmay turib kelgan yangi xabar o''qilgan bo''lib qolmaydi');
-- so'rov
insert into public.ota_onalar (id, telegram_id) values ('90000000-0000-0000-0000-000000000001', 1);
insert into public.kurs_ariza (ota_ona_id, fish, fan_id) values ('90000000-0000-0000-0000-000000000001', 'Maxfiy Ism9', 1);
insert into public.bildirishnomalar (turi, sarlavha, havola, vaqt) values ('kurs_ariza', 'Ariza', '#/sorovlar', pg_temp.t('2026-12-24 14:00'));
select pg_temp.ok(pg_temp.b(41) = '2 / davomat,sorovlar', 'yangi so''rov: So''rovlar bo''limi qizaradi');
select pg_temp.ok(pg_temp.b(41, '{"korildi":"sorovlar"}') = '2 / davomat', 'ochildi: o''chdi');
update public.bildirishnomalar set bolimlar = '{sorovlar}' where turi = 'kurs_ariza'; update public.kurs_ariza set holat = 'rad';
select pg_temp.ok(pg_temp.b(41) = '2 / davomat', 'kutayotgan so''rov qolmasa bo''lim qizarmaydi');
-- Xabarlar ichidagi bo'limlar: «Hammasi» ochilsa turadi, o'zi ochilsa o'chadi
create or replace function pg_temp.tb(k int) returns text language plpgsql as $$ begin perform pg_temp.kim(k); return coalesce((select string_agg(z, ',' order by z) from jsonb_array_elements_text(public.sayt_belgilar() -> 'tablar') z), ''); end $$;
delete from public.bildirishnomalar;
insert into public.bildirishnomalar (turi, sarlavha, vaqt) values ('reestr_kechki', 'K', pg_temp.t('2026-12-24 15:00')), ('reestr_toldi', 'T', pg_temp.t('2026-12-24 15:01')), ('ota_ona_uzildi', 'U', pg_temp.t('2026-12-24 15:02')), ('ota_ona_sorov', 'S', pg_temp.t('2026-12-24 15:03'));
insert into public.bildirishnomalar (kimga, turi, sarlavha, malumot, vaqt) select '80000000-0000-0000-0000-000000000041', 'eslatma_admin_davomat', 'E', jsonb_build_object('darslar', jsonb_build_array(id)), pg_temp.t('2026-12-24 15:04') from public.darslar where guruh_id = 3 and sana = '2026-12-24';
select pg_temp.ok(pg_temp.tb(41) = 'eslatma_admin_davomat,ota_ona_uzildi,reestr_kechki,reestr_toldi', 'bo''limlar: ' || pg_temp.tb(41) || ' (kutayotgan so''rovi yo''q bo''lgani qizarmaydi)');
select pg_temp.x(41, '{"oqildi":true,"oqilganTuri":""}') \g /dev/null
select pg_temp.ok(pg_temp.b(41) = '0 / ' and pg_temp.tb(41) = 'eslatma_admin_davomat,ota_ona_uzildi,reestr_kechki,reestr_toldi', '«Hammasi» ochildi: Xabarlar qizili o''chdi, ichidagi bo''limlar turibdi');
select pg_temp.ok(not (select (z ->> 'tabOqildi')::boolean from jsonb_array_elements(pg_temp.x(41, '{"turi":"reestr_kechki"}') -> 'royxat') z), 'bo''lim ichida «yangi» bo''lib ko''rinadi');
select pg_temp.x(41, '{"oqildi":true,"oqilganTuri":"reestr_kechki"}') \g /dev/null
select pg_temp.ok(pg_temp.tb(41) = 'eslatma_admin_davomat,ota_ona_uzildi,reestr_toldi', 'Kelmaganlar ochildi: faqat o''ziniki o''chdi');
select pg_temp.x(41, '{"oqildi":true,"oqilganTuri":"reestr"}') \g /dev/null
select pg_temp.ok(pg_temp.tb(41) = 'eslatma_admin_davomat,ota_ona_uzildi', 'Reestr ochildi: ichidagilari ham o''chdi');
update public.bildirishnomalar set oqildi = false where turi = 'reestr_kechki';
select pg_temp.ok(pg_temp.tb(41) = 'eslatma_admin_davomat,ota_ona_uzildi,reestr_kechki' and pg_temp.b(41) = '1 / ', 'kechki xabar yangilansa yana qizaradi');
insert into public.davomat (dars_id, yozilish_id, keldi) select id, guruh_id, true from public.darslar where guruh_id = 3 and sana = '2026-12-24';
select pg_temp.ok(pg_temp.tb(41) = 'ota_ona_uzildi,reestr_kechki', 'davomat olindi: Eslatmalar qizili ham o''chdi');
delete from public.davomat where yozilish_id = 3;
select pg_temp.ok(pg_temp.tb(43) = '', 'ustozga admin bo''limlari kelmaydi');
-- eski darslar va admin ishlari
delete from public.bildirishnomalar; delete from public.narxlar where yozilish_id = 1; delete from public.oqituvchi_ulush where xodim_id = '80000000-0000-0000-0000-000000000043';
select set_config('app.bugun', '2026-12-28', true) \g /dev/null
select pg_temp.yig('2026-12-28 08:30') \g /dev/null
select pg_temp.ok(pg_temp.s(43) = 'Belgilanmagan darslar: 1 ta' and pg_temp.b(43) = '1 / davomat' and pg_temp.s(42) = '-', 'ertalab: eski darsi qolgan ustozga');
select pg_temp.yig('2026-12-28 10:00') \g /dev/null
select pg_temp.ok((select turi || malumot::text from public.bildirishnomalar where turi = 'eslatma_ishlar') is not null, 'admin 10:00: ishlar xabari');
select set_config('app.bugun', '2026-12-31', true), pg_temp.yig('2026-12-31 10:00') \g /dev/null
select pg_temp.ok(pg_temp.b(41) like '%davomat%' and pg_temp.b(41) like '%oquvchilar%' and pg_temp.b(41) like '%oqituvchilar%', 'bir nechta ish: har birining bo''limi qizaradi: ' || pg_temp.b(41));
select pg_temp.b(41, '{"korildi":"oquvchilar"}') \g /dev/null
select pg_temp.ok(pg_temp.b(41) not like '%oquvchilar%' and pg_temp.b(41) like '%oqituvchilar%', 'ochilgani o''chdi, qolgani turibdi');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('80000000-0000-0000-0000-000000000043', '2026-11-01', 50);
select pg_temp.yig('2026-12-31 10:20') \g /dev/null
select pg_temp.ok(pg_temp.b(41) not like '%oqituvchilar%' and (select not malumot -> 'ochiq' ? 'ulush' and malumot -> 'ochiq' ? 'narx' from public.bildirishnomalar where turi = 'eslatma_ishlar' order by id desc limit 1), 'bajarilgan ish: qatori belgilandi, bo''limi o''chdi');
select pg_temp.ok(pg_temp.b(42) not like '%oquvchilar%' and pg_temp.s(42) not like '%ish%', 'admin ishlari ustozga ko''rinmaydi');
-- 4 kun
select set_config('app.bugun', '2027-01-04', true) \g /dev/null
select pg_temp.ok(pg_temp.b(41) = '0 / ' and pg_temp.b(43) = '0 / ' and pg_temp.s(41) = '-', '4 kundan keyin o''zi ketadi');
select pg_temp.ok(not exists (select 1 from public.bildirishnomalar where turi like 'eslatma%' and sarlavha || coalesce(matn, '') || malumot::text ~* 'maxfiy|so''m|\+998|I-300'), 'eslatmalarda ism, kod, telefon, summa yo''q');
-- huquqlar
select pg_temp.ok(has_function_privilege('authenticated', 'public.sayt_belgilar(jsonb)', 'execute') and has_function_privilege('authenticated', 'public.sayt_men(jsonb)', 'execute') and has_function_privilege('authenticated', 'public.sayt_bildirishnomalar(jsonb)', 'execute')
  and not has_function_privilege('anon', 'public.sayt_belgilar(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_bildirishnomalar(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'public.xabar_meniki(jsonb)', 'execute') and not has_function_privilege('authenticated', 'public.xabar_belgi(jsonb)', 'execute') and not has_function_privilege('authenticated', 'push.saytga(uuid, text, text, text, text, text[], jsonb, timestamptz)', 'execute'), 'huquqlar');
select pg_temp.kim(42) \g /dev/null
set local role authenticated;
select case when (select count(*) from public.bildirishnomalar) = 0 then 'PASS' else 'FAIL' end || '  jadvalni to''g''ridan-to''g''ri o''qiganda ham ustozga hech narsa chiqmaydi';
rollback;
