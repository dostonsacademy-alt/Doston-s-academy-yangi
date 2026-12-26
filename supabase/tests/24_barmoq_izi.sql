-- Sinov (63-qism): barmoq izi (passkey) bilan kirish — ruxsat, PIN, o'chirish, yo'qolgan telefon, ishdan ketgan xodim.
begin;
insert into auth.users (id, email, encrypted_password) select ('00000000-0000-0000-0000-0000000000' || k)::uuid, 'f' || k || '@doston.local', extensions.crypt('parol' || k, extensions.gen_salt('bf', 4)) from generate_series(41, 43) k;
insert into public.xodimlar (id, auth_id, login, ism, rol, pin_xesh) values
  ('80000000-0000-0000-0000-000000000041', '00000000-0000-0000-0000-000000000041', 'f41', 'Admin', 'superadmin', extensions.crypt('ab12', extensions.gen_salt('bf', 4))),
  ('80000000-0000-0000-0000-000000000042', '00000000-0000-0000-0000-000000000042', 'f42', 'Ustoz', 'oqituvchi', extensions.crypt('cd34', extensions.gen_salt('bf', 4))),
  ('80000000-0000-0000-0000-000000000043', '00000000-0000-0000-0000-000000000043', 'f43', 'Kassir', 'kassir', extensions.crypt('ef56', extensions.gen_salt('bf', 4)));
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
-- kim: foydalanuvchi k, sessiya n, kirish usuli
create or replace function pg_temp.kim(k int, n int, usul text default 'password') returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true),
         set_config('request.jwt.claims', jsonb_build_object('session_id', '10000000-0000-0000-0000-' || lpad(n::text, 12, '0'), 'amr', jsonb_build_array(jsonb_build_object('method', usul, 'timestamp', 1)))::text, true); $$;
create or replace function pg_temp.sid(n int) returns uuid language sql as $$ select ('10000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$;
create or replace function pg_temp.kid(n int) returns uuid language sql as $$ select ('90000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$;
create or replace function pg_temp.och(k int, n int) returns void language sql as $$ insert into auth.sessions (id, user_id, created_at) values (pg_temp.sid(n), ('00000000-0000-0000-0000-0000000000' || k)::uuid, clock_timestamp()); $$;
-- parol bilan kirish
create or replace function pg_temp.parol(k int, n int) returns jsonb language plpgsql as $$ begin perform pg_temp.och(k, n); perform pg_temp.kim(k, n); return public.pin_kirishda(); end $$;
-- Supabase kalitni saqlaydi (id = n)
create or replace function pg_temp.kalit(k int, n int, tr jsonb default '["internal","hybrid"]') returns void language sql as $$
  insert into auth.webauthn_credentials (id, user_id, credential_id, public_key, transports, created_at) values (pg_temp.kid(n), ('00000000-0000-0000-0000-0000000000' || k)::uuid, decode(lpad(n::text, 6, '0'), 'hex'), '\x00', tr, now()); $$;
-- barmoq izi bilan kirish: Supabase oxirgi ishlatilgan vaqtni yozadi, sessiya ochadi
create or replace function pg_temp.barmoq(k int, n int, kal int) returns jsonb language plpgsql as $$ begin
  update auth.webauthn_credentials set last_used_at = null where user_id = ('00000000-0000-0000-0000-0000000000' || k)::uuid;   -- sinovda hammasi bir tranzaksiyada: oldingi kirish izlari yangisiga aralashmasin
  update auth.webauthn_credentials set last_used_at = clock_timestamp() where id = pg_temp.kid(kal); perform pg_temp.och(k, n); perform pg_temp.kim(k, n, 'passkey'); return public.pin_kirishda(); end $$;
create or replace function pg_temp.qosh(n int, pin text, nom text default 'Android telefon') returns jsonb language plpgsql as $$ declare j jsonb; begin
  j := public.sayt_otpechatkaboshla(jsonb_build_object('pin', pin)); if j ? 'pinXato' then return j; end if;
  perform pg_temp.kalit(right(auth.uid()::text, 2)::int, n); return public.sayt_otpechatkaqosh(jsonb_build_object('id', pg_temp.kid(n), 'nom', nom)); end $$;
create or replace function pg_temp.sess(n int) returns boolean language sql as $$ select exists (select 1 from auth.sessions where id = pg_temp.sid(n)) $$;

create temp table r (j jsonb);   -- yozadigan amal javobi; tekshirish keyingi so'rovda (bitta so'rov o'zi yozganini ko'rmaydi)

-- Boshlanishida o'chiq
select pg_temp.parol(41, 1) \g /dev/null
select pg_temp.ok((public.sayt_otpechatka() ->> 'kimga') = 'hech' and not (public.sayt_otpechatka() ->> 'ruxsat')::boolean, 'boshlanishida hech kimga yoqilmagan');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_otpechatkaboshla('{"pin":"ab12"}')$$) like '%yoqilmagan%', 'yoqilmaguncha qurilma qo''shib bo''lmaydi');
select pg_temp.kalit(41, 1) \g /dev/null
select pg_temp.ok((select j ->> 'kod' = 'KIRISH' from pg_temp.barmoq(41, 2, 1) j) and not pg_temp.sess(2), 'yoqilmaguncha barmoq izi bilan kirilmaydi, sessiya yopiladi');
-- Kimga ruxsat: PIN bilan, faqat admin
select pg_temp.kim(41, 1) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_otpechatkasoz('{"kimga":"admin"}')$$) like '%PIN%' and public.soz('OTPECHATKA_ROLLAR') = '[]', 'sozlama PINsiz o''zgarmaydi');
select pg_temp.ok((public.sayt_otpechatkasoz('{"kimga":"admin","pin":"xato1"}') ->> 'kod') = 'PIN_XATO' and public.soz('OTPECHATKA_ROLLAR') = '[]', 'sozlama xato PIN bilan o''zgarmaydi');
insert into r select public.sayt_otpechatkasoz('{"kimga":"admin","pin":"ab12"}');
select pg_temp.ok((select (j ->> 'ok')::boolean from r) and (public.sayt_otpechatka() ->> 'kimga') = 'admin', 'admin o''ziga yoqdi');
select pg_temp.parol(42, 3) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_otpechatkaboshla('{"pin":"cd34"}')$$) like '%yoqilmagan%', '«Faqat admin» rejimida o''qituvchi qo''sha olmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_otpechatkasoz('{"kimga":"hamma","pin":"cd34"}')$$) like '%admin%', 'o''qituvchi sozlamani o''zgartira olmaydi');
-- Qurilma qo'shish
select pg_temp.kim(41, 1) \g /dev/null
select pg_temp.ok((pg_temp.qosh(10, 'xato1') ->> 'kod') = 'PIN_XATO' and (select count(*) from public.otpechatka) = 0, 'xato PIN bilan qurilma qo''shilmaydi');
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_otpechatkaqosh('{"id":"%s"}')$$, pg_temp.kid(1))) like '%Vaqt%', 'PIN bosqichisiz to''g''ridan-to''g''ri qo''shib bo''lmaydi');
delete from r; insert into r select pg_temp.qosh(11, 'ab12', '<b>Android</b> (SM-A546)');
select pg_temp.ok((select j ->> 'nom' from r) = 'bAndroid/b (SM-A546)' and not exists (select 1 from auth.webauthn_credentials where id = pg_temp.kid(1)), 'to''g''ri PIN bilan qo''shildi, ro''yxatsiz eski kalit tozalandi, nomdagi belgilar tozalandi');
select pg_temp.ok((public.sayt_otpechatka() -> 'men' -> 0 ->> 'shu')::boolean and jsonb_array_length(public.sayt_otpechatka() -> 'hammasi') = 1, 'ro''yxatda «shu qurilma» bo''lib ko''rinadi');
select pg_temp.kalit(41, 12) \g /dev/null
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_otpechatkaqosh('{"id":"%s"}')$$, pg_temp.kid(12))) like '%Vaqt%', 'bitta PIN bilan faqat bitta qurilma');
select pg_temp.ok((select j ->> 'kod' = 'KIRISH' from pg_temp.barmoq(41, 4, 12) j) and not pg_temp.sess(4), 'ro''yxatda yo''q kalit bilan kirilmaydi');
select pg_temp.ok((public.pin_tekshir('ab12') ->> 'kod') = 'KIRISH' and not public.pin_ok(), 'ro''yxatda yo''q kalit sessiyasida to''g''ri PIN ham o''tmaydi');
select pg_temp.kim(41, 1) \g /dev/null
select public.sayt_otpechatkaboshla('{"pin":"ab12"}') \g /dev/null
select pg_temp.kalit(41, 13, '["usb"]') \g /dev/null
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_otpechatkaqosh('{"id":"%s"}')$$, pg_temp.kid(13))) like '%Faqat telefon%', 'USB kalit qabul qilinmaydi');
select pg_temp.kalit(42, 14) \g /dev/null
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_otpechatkaqosh('{"id":"%s"}')$$, pg_temp.kid(14))) like '%topilmadi%', 'birovning kaliti o''ziga yozilmaydi');
delete from auth.webauthn_credentials where id in (pg_temp.kid(12), pg_temp.kid(13), pg_temp.kid(14));
-- Barmoq izi bilan kirish
delete from r; insert into r select pg_temp.barmoq(41, 5, 11);
select pg_temp.ok((select (j ->> 'ok')::boolean and not j ? 'pinHam' from r) and public.pin_ok(), 'qo''shilgan qurilma bilan kirildi, PIN so''ralmadi');
select pg_temp.ok((select oxirgi is not null from public.otpechatka where credential_id = pg_temp.kid(11)) and (public.sayt_otpechatka() -> 'men' -> 0 ->> 'shu')::boolean, 'oxirgi kirish vaqti yozildi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_tolovbekor('{"q":1,"sabab":"sinov uchun"}')$$) like '%PIN kod kerak%' and pg_temp.xatomi($$select public.sayt_oyyop('{"oy":"2026-11"}')$$) like '%PIN kod kerak%'
  and pg_temp.xatomi($$select public.sayt_otpechatkasoz('{"kimga":"hamma"}')$$) like '%PIN kod kerak%', 'muhim amallar barmoq izi bilan kirganda ham PIN so''raydi');
update public.pin_tasdiq set amal_qiladi = now() - interval '1 minute' where session_id = pg_temp.sid(5);
select pg_temp.ok(not public.pin_ok() and pg_temp.xatomi('select public.sayt_otpechatka()') like '%PIN%', 'muddat o''tgach qulflanadi');
select pg_temp.ok((public.pin_tekshir('ab12') ->> 'ok')::boolean, 'shu sessiyada PIN bilan ham ochiladi');
update auth.sessions set created_at = now() - interval '5 minutes' where id = pg_temp.sid(5);
select pg_temp.ok((public.pin_kirishda() ->> 'kod') = 'PIN', 'eski sessiya bilan PIN chetlab o''tilmaydi');
-- «PIN ham so'ralsin» rejimi
update public.sozlamalar set qiymat = 'true' where kalit = 'OTPECHATKA_PIN';
delete from r; insert into r select pg_temp.barmoq(41, 6, 11);
select pg_temp.ok((select (j ->> 'pinHam')::boolean from r) and not public.pin_ok(), '«PIN ham» rejimida barmoq izining o''zi ochmaydi');
select public.pin_tekshir('ab12') \g /dev/null
select pg_temp.ok(public.pin_ok(), '«PIN ham» rejimida barmoq izidan keyin PIN so''raladi');
update public.sozlamalar set qiymat = 'false' where kalit = 'OTPECHATKA_PIN';
-- Hamma xodimga
select public.sayt_otpechatkasoz('{"kimga":"hamma","pin":"ab12"}') \g /dev/null
select pg_temp.kim(42, 3) \g /dev/null
select pg_temp.ok((pg_temp.qosh(20, 'cd34', 'iPhone') ->> 'ok')::boolean and not public.sayt_otpechatka() ? 'hammasi', 'o''qituvchi qo''shdi, boshqalarnikini ko''rmaydi');
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_otpechatkaochir('{"id":"%s"}')$$, pg_temp.kid(11))) like '%topilmadi%', 'o''qituvchi birovnikini o''chira olmaydi');
select pg_temp.barmoq(42, 7, 20) \g /dev/null
select pg_temp.parol(43, 8) \g /dev/null
select pg_temp.ok((pg_temp.qosh(30, 'ef56') ->> 'ok')::boolean, 'kassir ham qo''shdi');
-- Yo'qolgan telefon: admin o'chiradi
select pg_temp.kim(41, 1) \g /dev/null
delete from r; insert into r select public.sayt_otpechatkaochir(jsonb_build_object('id', pg_temp.kid(20)));
select pg_temp.ok((select (j ->> 'ok')::boolean from r) and not pg_temp.sess(7) and not pg_temp.sess(3) and not exists (select 1 from auth.webauthn_credentials where id = pg_temp.kid(20)), 'admin yo''qolgan telefonni o''chirdi: kalit va shu telefondagi sessiyalar yopildi');
select pg_temp.kim(42, 7, 'passkey') \g /dev/null
select pg_temp.ok(not public.pin_ok() and (public.pin_tekshir('cd34') ->> 'kod') = 'KIRISH' and pg_temp.xatomi($$select public.pin_ornat('yangi1', 'parol42')$$) like '%qayta kiring%', 'o''chirilgan telefonda tokeni tugamagan bo''lsa ham hech narsa ochilmaydi');
select pg_temp.parol(42, 9) \g /dev/null
select pg_temp.ok( public.pin_ok(), 'xodimning paroli ishlayveradi');
-- Parol almashsa
select pg_temp.qosh(21, 'cd34') \g /dev/null
select public.sayt_otpechatkaboshla('{"pin":"cd34"}') \g /dev/null
select pg_temp.kalit(42, 22) \g /dev/null
insert into public.otpechatka values (pg_temp.kid(22), '80000000-0000-0000-0000-000000000042', 'Eski telefon');
select public.sayt_parolozgartir('{"eski":"parol42","yangi":"parol42x"}') \g /dev/null
select pg_temp.ok((select array_agg(credential_id) from public.otpechatka where xodim_id = '80000000-0000-0000-0000-000000000042') = array[pg_temp.kid(21)] and pg_temp.sess(9), 'o''zi parolni almashtirdi: faqat shu qurilma qoldi');
select pg_temp.kim(41, 1) \g /dev/null
select public.sayt_foysaqla('{"login":"f42","rol":"oqituvchi","ism":"Ustoz","faol":true,"parol":"yangi42"}') \g /dev/null
select pg_temp.ok(not exists (select 1 from auth.webauthn_credentials where user_id = '00000000-0000-0000-0000-000000000042') and not pg_temp.sess(9), 'admin parolni yangiladi: hamma qurilmasi o''chdi');
-- Ishdan ketgan xodim
select public.sayt_foysaqla('{"login":"f43","rol":"kassir","ism":"Kassir","faol":false}') \g /dev/null
select pg_temp.ok(not exists (select 1 from auth.webauthn_credentials where user_id = '00000000-0000-0000-0000-000000000043') and not exists (select 1 from public.otpechatka where xodim_id = '80000000-0000-0000-0000-000000000043') and not pg_temp.sess(8), 'faolligi olingan xodimning qurilmalari o''chdi');
-- Rol o'zgarsa / o'chirib qo'yilsa
select public.sayt_otpechatkasoz('{"kimga":"hech","pin":"ab12"}') \g /dev/null
select pg_temp.ok((select j ->> 'kod' = 'KIRISH' from pg_temp.barmoq(41, 15, 11) j), 'umumiy o''chirib qo''yilsa qo''shilgan qurilma ham kirita olmaydi');
select pg_temp.kim(41, 1) \g /dev/null
select public.sayt_otpechatkasoz('{"kimga":"admin","pin":"ab12"}') \g /dev/null
select pg_temp.ok((select (j ->> 'ok')::boolean from pg_temp.barmoq(41, 16, 11) j), 'qayta yoqilsa ishlaydi');
-- PIN tozalangan
update public.xodimlar set pin_xesh = null where login = 'f41';
delete from r; insert into r select pg_temp.barmoq(41, 17, 11);
select pg_temp.ok((select (j ->> 'pinOrnat')::boolean from r) and not public.pin_ok(), 'PIN tozalangan: barmoq izining o''zi ochmaydi');
select public.pin_ornat('zz99') \g /dev/null
select pg_temp.ok(public.pin_ok(), 'PIN tozalangan bo''lsa, avval yangi PIN o''rnatiladi');
-- O'zi o'zinikini o'chiradi: shu oynada qoladi
delete from r; insert into r select public.sayt_otpechatkaochir(jsonb_build_object('id', pg_temp.kid(11)));
select pg_temp.ok((select (j ->> 'ok')::boolean from r) and pg_temp.sess(17) and public.pin_ok() and jsonb_array_length(public.sayt_otpechatka() -> 'men') = 0, 'o''z qurilmasini o''chirdi, ochiq oynasi yopilmadi');
select pg_temp.ok((select count(*) from public.amallar_jurnali where jadval = 'otpechatka' or yozuv_id = 'OTPECHATKA_ROLLAR') >= 9, 'qo''shish, o''chirish va sozlama amallar jurnaliga yozildi');
select pg_temp.ok(not has_table_privilege('authenticated', 'public.otpechatka', 'select') and not has_function_privilege('authenticated', 'public.otpechatka_olib_tashla(uuid[],uuid)', 'execute') and not has_function_privilege('anon', 'public.sayt_otpechatka(jsonb)', 'execute')
  and not has_function_privilege('authenticated', 'public.auth_foydalanuvchi(text,text,uuid)', 'execute') and has_function_privilege('authenticated', 'public.pin_kirishda()', 'execute') and has_function_privilege('authenticated', 'public.sayt_parolozgartir(jsonb)', 'execute'), 'huquqlar joyida');
rollback;
