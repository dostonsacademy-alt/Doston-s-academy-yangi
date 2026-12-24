-- Sinov (60-qism): ustozga ulushdan tashqari qo'shimcha haq — hisobga qo'shiladi, foydadan bir marta ayiriladi, oylik bilan beriladi.
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit in ('BOSHLANISH_OYI', 'OQT_HISOB_OYI');
insert into auth.users (id, email, encrypted_password) values ('00000000-0000-0000-0000-000000000018', 'a19@doston.local', 'x'), ('00000000-0000-0000-0000-000000000019', 'u19@doston.local', 'x');
insert into auth.sessions (id, user_id) values ('10000000-0000-0000-0000-000000000018', '00000000-0000-0000-0000-000000000018'), ('10000000-0000-0000-0000-000000000019', '00000000-0000-0000-0000-000000000019');
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Ingliz tili', 'I');
insert into public.xodimlar (id, auth_id, login, ism, rol, pin_xesh) values
  ('80000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000018', 'admin18', 'Admin', 'superadmin', extensions.crypt('ab12', extensions.gen_salt('bf'))),
  ('80000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000019', 'ustoz18', 'Ustoz', 'oqituvchi', extensions.crypt('ab12', extensions.gen_salt('bf')));
insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) values ('10000000-0000-0000-0000-000000000018', '80000000-0000-0000-0000-000000000001', now() + interval '1 hour'),
  ('10000000-0000-0000-0000-000000000019', '80000000-0000-0000-0000-000000000002', now() + interval '1 hour');
insert into public.oqituvchi_ulush (xodim_id, oydan, ulush_foiz) values ('80000000-0000-0000-0000-000000000002', '2026-11-01', 50);
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'G5', '80000000-0000-0000-0000-000000000002', '{2,4,6}'), (2, 1, 1, 'G6', '80000000-0000-0000-0000-000000000002', '{2,4,6}');
update public.guruh_oqituvchi set boshlanish = '2026-11-01';
select public.guruh_darslari(g, '2026-11-01', '2026-12-31') from generate_series(1, 2) g \g /dev/null
insert into public.oquvchilar (id, fish) select k, 'Sinov bola ' || k from generate_series(1, 5) k;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan) select k, k, 1, 'I-10' || (76 + k), '2026-11-01' from generate_series(1, 5) k;
insert into public.narxlar (yozilish_id, oydan, narx) select k, '2026-11-01', 250000 from generate_series(1, 5) k;
insert into public.azolik (yozilish_id, guruh_id, boshlanish, tugash, sabab) values (1, 1, '2026-11-01', '2026-12-01', 'ketdi'), (1, 1, '2026-12-14', null, null), (2, 1, '2026-11-01', null, null),
  (3, 1, '2026-11-01', '2026-12-10', 'otdi'), (3, 2, '2026-12-11', null, null), (4, 1, '2026-11-01', null, null), (5, 1, '2026-11-01', null, null);
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (1, '2026-11-05', 250000, 'Naqd'), (1, '2026-12-14', 250000, 'Naqd'), (4, '2026-11-05', 200000, 'Naqd'), (4, '2026-12-05', 250000, 'Naqd');
update public.sozlamalar set qiymat = '"2026-12-01"' where kalit = 'KETGAN_HISOB_OYI';
insert into public.davomat (dars_id, yozilish_id, keldi) select id, 1, true from public.darslar where guruh_id = 1 and sana in ('2026-12-15', '2026-12-17');
select public.hammasini_hisobla() \g /dev/null
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.h(k int, m date) returns bigint language sql as $$ select summa from public.oylik_hisob where yozilish_id = k and oy = m $$;
select pg_temp.kim(18) \g /dev/null
insert into public.oy_yopish (oy) values ('2026-11-01'); update public.oylik_hisob set yopilgan = true where oy = '2026-11-01';
create or replace function pg_temp.l(m text, k text) returns bigint language sql as $$ select (x ->> k)::bigint from jsonb_array_elements(public.ledger('80000000-0000-0000-0000-000000000002')) x where x ->> 'oy' = m $$;
create or replace function pg_temp.f(m date, k text) returns bigint language sql as $$ select (public.foyda_oy(m) ->> k)::bigint $$;
create or replace function pg_temp.q(qosh jsonb) returns jsonb language sql as $$ select public.sayt_qoshimchaqosh('{"ism":"Ustoz","oy":"2026-12","summa":"1 050 000","izoh":"guruhga qaragani uchun"}'::jsonb || qosh) $$;
create temp table s0 as select pg_temp.l('2026-11', 'qoldiq') qn, pg_temp.l('2026-12', 'qoldiq') qd, pg_temp.l('2026-12', 'ulush') ud, pg_temp.l('2026-11', 'ulush') un, pg_temp.f('2026-11-01', 'foydaA') fn, pg_temp.f('2026-12-01', 'foydaA') fd, pg_temp.f('2026-12-01', 'foydaK') fk; create temp table r (j jsonb);
-- 1) Ochiq oy
insert into r select pg_temp.q('{"amalKalit":"q-1"}'); insert into r select pg_temp.q('{"amalKalit":"q-1"}');
select pg_temp.ok((select count(distinct j) from r) = 1 and (select count(*) from public.xarajatlar) = 1, 'bir marta yozildi, takror so''rov ikkinchisini yozmadi');
select pg_temp.ok(pg_temp.l('2026-12', 'qosh') = 1050000 and pg_temp.l('2026-12', 'qoldiq') = qd + 1050000 and pg_temp.l('2026-12', 'ulush') = ud and pg_temp.l('2026-12', 'oldingi') = qn and pg_temp.l('2026-11', 'qoldiq') = qn, 'ustoz hisobiga qo''shildi, ulush o''zgarmadi') from s0;
select pg_temp.ok((select (j ->> 'qoldiq')::bigint from r limit 1) = pg_temp.l('2026-12', 'qoldiq'), 'javobda yangi qoldiq');
select pg_temp.ok(pg_temp.f('2026-12-01', 'foydaA') = fd - 1050000 and pg_temp.f('2026-12-01', 'foydaK') = fk - 1050000, 'dekabr foydasidan bir marta ayirildi') from s0;
create temp table k0 as select public.sayt_foyda('{"oy":"2026-12"}') -> 'kassa' j;
select pg_temp.ok((select (j ->> 'xarajat')::bigint = 0 and (j ->> 'oyliklar')::bigint = 0 from k0), 'yozilganda kassadan pul chiqmagan');
select public.sayt_oylikber('{"ism":"Ustoz","oy":"2026-12","summa":1050000}') \g /dev/null
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = qd and pg_temp.f('2026-12-01', 'foydaA') = fd - 1050000, 'oylik berildi: qoldiq joyiga qaytdi, foyda ikkinchi marta kamaymadi') from s0;
select pg_temp.ok((public.sayt_foyda('{"oy":"2026-12"}') -> 'kassa' ->> 'oyliklar')::bigint = 1050000 and (public.sayt_foyda('{"oy":"2026-12"}') -> 'kassa' ->> 'xarajat')::bigint = 0, 'kassada bir marta: oylik sifatida');
select pg_temp.ok((select x ->> 'oqt' = 'Ustoz' and x ->> 'izoh' = 'guruhga qaragani uchun' from jsonb_array_elements(public.sayt_foyda('{"oy":"2026-12"}') -> 'xarajatlar') x), 'xarajatlar ro''yxatida ustoz ismi bilan');
select pg_temp.ok(jsonb_array_length(public.sayt_oqituvchilar() -> 'qoshimcha') = 1, 'o''qituvchilar sahifasida ko''rinadi');
-- 2) Yopiq oy: faqat PIN bilan
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.q('{"oy":"2026-11"}')$$) like '%PIN kod kerak%', 'yopiq oyga PINsiz yozilmaydi');
delete from r; insert into r select pg_temp.q('{"oy":"2026-11","pin":"9999","amalKalit":"q-2"}');
select pg_temp.ok((select j ->> 'kod' = 'PIN_XATO' from r) and pg_temp.l('2026-11', 'qosh') = 0 and not exists (select 1 from public.amal_kalitlari where kalit = 'q-2'), 'xato PIN: yozilmadi');
delete from r; insert into r select pg_temp.q('{"oy":"2026-11","pin":"ab12","amalKalit":"q-2"}');
select pg_temp.ok(pg_temp.l('2026-11', 'qosh') = 1050000 and pg_temp.l('2026-11', 'qoldiq') = qn + 1050000 and pg_temp.f('2026-11-01', 'foydaA') = fn - 1050000 and public.oy_yopiqmi('2026-11-01') and coalesce(current_setting('app.yopiq_tuzat', true), '') = '', 'to''g''ri PIN: yopiq noyabrga yozildi, oy yopiqligicha qoldi') from s0;
select pg_temp.ok(pg_temp.xatomi($$insert into public.xarajatlar (oy, turi, summa) values ('2026-11-01', 'Ijara', 1)$$) like '%yopilgan%', 'boshqa xarajat yopiq oyga baribir yozilmaydi');
select pg_temp.ok(pg_temp.xatomi(format($$select public.sayt_xarajatbekor('{"id":%s,"sabab":"xato"}')$$, (select j ->> 'id' from r))) like '%PIN kod kerak%', 'yopiq oydagini bekor qilish PINsiz bo''lmaydi');
insert into r select public.sayt_xarajatbekor(jsonb_build_object('id', (select j -> 'id' from r limit 1), 'sabab', 'xato', 'pin', 'ab12'));
select pg_temp.ok(pg_temp.l('2026-11', 'qoldiq') = qn and pg_temp.f('2026-11-01', 'foydaA') = fn, 'bekor qilindi: hisob va foyda joyiga qaytdi') from s0;
-- 3) Tekshiruvlar va huquqlar
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.q('{"izoh":""}')$$) like '%Nima uchun%' and pg_temp.xatomi($$select pg_temp.q('{"summa":"0"}')$$) like '%Summani%' and pg_temp.xatomi($$select pg_temp.q('{"oy":"2027-01"}')$$) like '%Oy noto%' and pg_temp.xatomi($$select pg_temp.q('{"oy":"2026-10"}')$$) like '%Oy noto%' and pg_temp.xatomi($$select pg_temp.q('{"ism":"Yo''q"}')$$) is not null, 'sababsiz, summasiz, kelajak va boshlanishdan oldingi oyga yozilmaydi');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_xarajatqosh('{"oy":"2026-12","turi":"Ustozga qo''''shimcha","summa":"5"}')$$) is not null, 'ustozsiz «Ustozga qo''shimcha» xarajat bo''lmaydi');
select pg_temp.kim(19) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.q('{}')$$) like '%admin%', 'o''qituvchi o''ziga yoza olmaydi');
select pg_temp.ok((select x ->> 'izoh' = 'guruhga qaragani uchun' and jsonb_array_length(public.sayt_oyligim() -> 'qoshimcha') = 1 from jsonb_array_elements(public.sayt_oyligim() -> 'qoshimcha') x), 'ustoz o''z oyligida ko''radi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.qoshimchaqosh_(jsonb)', 'execute') and not has_function_privilege('authenticated', 'public.qoshimcha_json(uuid)', 'execute') and not has_function_privilege('anon', 'public.sayt_qoshimchaqosh(jsonb)', 'execute'), 'huquqlar');
rollback;
