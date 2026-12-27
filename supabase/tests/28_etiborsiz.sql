-- Sinov (67-qism): e'tiborsiz qoldirish — faqat shu holat jim, yangisi eslatiladi, qaytarib olinadi, summa o'zgarmaydi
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

select set_config('app.bugun', '2026-12-28', true) \g /dev/null
delete from public.narxlar where yozilish_id in (1, 2, 3); insert into public.narxlar (yozilish_id, oydan, narx) values (1, '2026-12-01', 0), (3, '2027-01-01', 200000);
delete from public.oqituvchi_ulush where xodim_id = '80000000-0000-0000-0000-000000000043'; delete from public.reestr_malumot;
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari, dars_vaqti) values (6, 1, 1, 'G6', null, '{1}', '10:00');
insert into public.oquvchilar (id, fish) values (6, 'Maxfiy Ism4'), (7, 'Yangi Bola');
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (6, 6, 1, 'I-3006', '2026-12-01', false); insert into public.narxlar (yozilish_id, oydan, narx) values (6, '2026-12-01', 250000);
create or replace function pg_temp.i() returns text language sql as $$ select string_agg(kalit || ':' || soni, ' ' order by tartib) from push.ishlar('2026-12-28') where kalit in ('narx', 'jshshir', 'ustozsiz', 'ulush', 'takror') $$;
create or replace function pg_temp.e(k int, p jsonb) returns jsonb language plpgsql as $$ begin perform pg_temp.kim(k); return public.sayt_etiborsiz(p); end $$;
create or replace function pg_temp.diq() returns text language plpgsql as $$ begin perform pg_temp.kim(41); return coalesce((select string_agg(z ->> 'tur' || '=' || (z ->> 'sarl'), ' ; ' order by z ->> 'tur') from jsonb_array_elements(public.sayt_bosh() -> 'diqqat') z where z ->> 'tur' in ('narx', 'jshshir', 'guruh', 'oqt', 'takror')), ''); end $$;
create or replace function pg_temp.pul() returns text language sql as $$ select md5(coalesce((select jsonb_agg(to_jsonb(h) order by h.yozilish_id, h.oy)::text from public.oylik_hisob h), '') || (select jsonb_agg(to_jsonb(n) order by n.yozilish_id, n.oydan)::text from public.narxlar n) || (select jsonb_agg(jsonb_build_array(t.id, t.qarz, t.kut) order by t.id)::text from public.talaba_v t) || coalesce((select jsonb_agg(to_jsonb(u))::text from public.oqituvchi_ulush u), '')) $$;
create temp table pul0 as select pg_temp.pul() p;
select pg_temp.ok(pg_temp.i() = 'narx:3 jshshir:1 ustozsiz:1 ulush:1 takror:1', 'boshida hammasi sanaladi: ' || pg_temp.i());
select pg_temp.ok((select string_agg(z ->> 'izoh', '|' order by z ->> 'obyekt') from jsonb_array_elements(pg_temp.e(41, '{"tur":"narx"}') -> 'qatorlar') z) = 'Ingliz tili · G1 · I-3001|Ingliz tili · G2 · I-3002|Ingliz tili · G3 · I-3003 · narxi 01.2027 dan yozilgan', 'ro''yxatda har biri alohida, keyingi oydan narxi borligi yozilgan');
select pg_temp.kim(42) \g /dev/null
select pg_temp.ok(pg_temp.xatomi('select public.sayt_etiborsiz()') like '%faqat admin%', 'ustozga yopiq');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.e(41, '{"amal":"qoy","tur":"narx","obyekt":"4"}')$$) like '%allaqachon%', 'narxi bor o''quvchini belgilab bo''lmaydi');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.e(41, '{"amal":"qoy","tur":"kut","obyekt":"1"}')$$) is not null, 'bajarilishi shart ishlarga tugma ishlamaydi');
-- ishlar xabari
insert into push.ish (kalit, birinchi) select k, pg_temp.t('2026-12-20 10:00') from unnest(array['narx', 'jshshir', 'ustozsiz', 'ulush', 'takror']) k;
select pg_temp.yig('2026-12-28 10:00') \g /dev/null
select pg_temp.ok(pg_temp.b(41) like '%oquvchilar%', 'eslatma: O''quvchilar qizil');
select pg_temp.e(41, '{"amal":"qoy","tur":"narx","obyekt":"1"}') \g /dev/null
select pg_temp.ok(pg_temp.i() like 'narx:2 %' and (select malumot -> 'qatorlar' @> '[{"kalit":"narx","sarlavha":"Oylik narxi yozilmagan: 2 ta"}]' from public.bildirishnomalar where turi = 'eslatma_ishlar'), 'bittasi e''tiborsiz: sanoqda va turgan xabarda 2 ta');
select pg_temp.ok((select z ->> 'kim' from jsonb_array_elements(pg_temp.e(41, '{"tur":"narx"}') -> 'qatorlar') z where (z ->> 'chet')::boolean) = 'Admin' and (pg_temp.e(41, '{}') ->> 'etiborsiz')::int = 1, 'kim qoldirgani ko''rinadi');
select pg_temp.e(41, '{"amal":"qoy","tur":"narx","obyekt":"2"}'), pg_temp.e(41, '{"amal":"qoy","tur":"narx","obyekt":"3"}'), pg_temp.e(41, '{"amal":"qoy","tur":"jshshir","obyekt":"5"}') \g /dev/null
select pg_temp.ok(pg_temp.i() = 'ustozsiz:1 ulush:1 takror:1' and pg_temp.b(41) not like '%oquvchilar%' and (select malumot -> 'chet' @> '["narx","jshshir"]' and not malumot -> 'ochiq' ? 'narx' from public.bildirishnomalar where turi = 'eslatma_ishlar'), 'hammasi e''tiborsiz: O''quvchilar qizili darhol o''chdi');
select pg_temp.ok(pg_temp.diq() !~ 'narx=|jshshir=' and pg_temp.diq() ~ 'guruh=.*oqt=.*takror=', 'bosh sahifadagi «Diqqat»da ham yo''q, qolganlari turibdi');
select pg_temp.e(41, jsonb_build_object('amal', 'qoy', 'tur', z ->> 'tur', 'obyekt', z ->> 'obyekt')) from jsonb_array_elements(pg_temp.e(41, '{}') -> 'qatorlar') z where not (z ->> 'chet')::boolean \g /dev/null
select pg_temp.ok(pg_temp.i() is null and pg_temp.diq() = '' and (select malumot -> 'ochiq' <@ '["sorov","belgilanmagan","oy","kut","kelajak"]' and jsonb_array_length(malumot -> 'chet') = 5 from public.bildirishnomalar where turi = 'eslatma_ishlar'), 'beshala turi ham ishlaydi: ' || (select malumot ->> 'ochiq' from public.bildirishnomalar where turi = 'eslatma_ishlar'));
select pg_temp.ok((select p from pul0) = pg_temp.pul(), 'narx, ulush, qarz va hisob o''zgarmadi');
-- telefonga ham bormaydi
select pg_temp.yoq(41) \g /dev/null
delete from push.eslatma; delete from push.ish; insert into push.ish (kalit, birinchi) values ('narx', pg_temp.t('2026-12-20 10:00'));
select pg_temp.yig('2026-12-28 10:30') \g /dev/null
select pg_temp.ok(not exists (select 1 from push.xabar where tur = 'ishlar' and sarlavha || matn ~ 'narxi|JSHSHIR|Ulush|Takror|Ustozi'), 'telefonga ham bormaydi');
-- yangi holat eslatiladi
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (7, 7, 1, 'I-3007', '2026-12-28', false); insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (7, 1, '2026-12-28');
select pg_temp.ok(pg_temp.i() = 'narx:1' and pg_temp.diq() = 'narx=1 ta o''quvchining oylik narxi yozilmagan', 'yangi narxsiz o''quvchi odatdagidek chiqadi');
insert into public.oquvchilar (id, fish) values (8, 'maxfiy ism4'); insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (8, 8, 1, 'I-3008', '2026-12-28', false); insert into public.narxlar (yozilish_id, oydan, narx) values (8, '2026-12-01', 1);
select pg_temp.ok(pg_temp.i() = 'narx:1 takror:1', 'bir xil ismga uchinchisi qo''shilsa yana chiqadi');
-- qaytarib olish
select pg_temp.e(41, '{"amal":"qaytar","tur":"narx","obyekt":"1"}') \g /dev/null
select pg_temp.ok(pg_temp.i() like 'narx:2%', 'qaytarildi: yana sanaladi');
-- to'g'rilangan holat yozuvi o'chadi
insert into public.narxlar (yozilish_id, oydan, narx) values (2, '2026-12-01', 250000); select pg_temp.yig('2026-12-28 11:00') \g /dev/null
select pg_temp.ok(not exists (select 1 from public.eslatma_etiborsiz where tur = 'narx' and obyekt = '2') and exists (select 1 from public.eslatma_etiborsiz where tur = 'narx' and obyekt = '3'), 'narxi yozilganining belgisi o''zi o''chdi, boshqasi turibdi');
select pg_temp.ok((select count(*) from public.amallar_jurnali where jadval = 'eslatma_etiborsiz' and amal = 'INSERT' and xodim_id is not null) >= 6, 'amallar jurnaliga yozildi');
select pg_temp.ok(has_function_privilege('authenticated', 'public.sayt_etiborsiz(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_etiborsiz(jsonb)', 'execute') and not has_table_privilege('authenticated', 'public.eslatma_etiborsiz', 'select')
  and not has_function_privilege('authenticated', 'push.qatorlar(date)', 'execute') and not has_function_privilege('authenticated', 'public.etiborsizmi(text, text)', 'execute') and has_function_privilege('authenticated', 'public.sayt_bosh(jsonb)', 'execute'), 'huquqlar');
rollback;
