-- Sinov (61-qism): ustozlar hisobi dekabrdan — noyabr tarixda ko'rinadi, qoldiqqa kirmaydi; foyda va qarz o'zgarmaydi.
begin;
select set_config('app.bugun', '2026-12-24', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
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
create or replace function pg_temp.c(m text) returns boolean language sql as $$ select (x ->> 'chet')::boolean from jsonb_array_elements(public.ledger('80000000-0000-0000-0000-000000000002')) x where x ->> 'oy' = m $$;
create or replace function pg_temp.led(o date) returns void language sql as $$ update public.sozlamalar set qiymat = to_jsonb(o::text) where kalit = 'OQT_HISOB_OYI' $$;
-- 1) Eski va yangi hisob
select pg_temp.led('2026-11-01') \g /dev/null
create temp table s0 as select pg_temp.l('2026-11', 'qoldiq') qn, pg_temp.l('2026-12', 'qoldiq') qd, pg_temp.l('2026-12', 'ulush') ud, pg_temp.l('2026-11', 'ulush') un, public.foyda_oy('2026-11-01') fn, public.foyda_oy('2026-12-01') fd,
  (select sum(qarz) from public.balans) qarz, (select string_agg(x::text, '|' order by x.id) from public.tolov_taqsimot x) tq;
select pg_temp.led('2026-12-01') \g /dev/null
select pg_temp.ok(un > 0 and ud > 0 and qn = un and qd = un + ud, 'eski hisob: noyabr dekabrga qo''shilib turgan') from s0;
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud and pg_temp.l('2026-12', 'oldingi') = 0 and not pg_temp.c('2026-12'), 'yangi hisob: faqat dekabr ulushi, oldingi qoldiq 0') from s0;
select pg_temp.ok(pg_temp.c('2026-11') and pg_temp.l('2026-11', 'ulush') = un and pg_temp.l('2026-11', 'qoldiq') = 0 and pg_temp.l('2026-11', 'oldingi') = 0, 'noyabr tarixda ulushi bilan turadi, qoldiqsiz') from s0;
select pg_temp.ok(public.foyda_oy('2026-11-01') = fn and public.foyda_oy('2026-12-01') = fd and (select sum(qarz) from public.balans) = qarz, 'foyda va o''quvchilar qarzi o''zgarmadi') from s0;
select pg_temp.ok((select (x ->> 'qoldiq')::bigint = ud from jsonb_array_elements(public.sayt_oqituvchilar() -> 'oqt') x where x ->> 'ism' = 'Ustoz') and (public.sayt_bosh() -> 'moliya') is not null and (public.sayt_bosh() ->> 'oqtBerish')::bigint = ud and public.sayt_men() ->> 'oqtOy' = '2026-12', 'o''qituvchilar sahifasi va bosh sahifa: dekabr summasi') from s0;
select pg_temp.ok((select (x ->> 'chet')::boolean and (x ->> 'ulush')::bigint = un from jsonb_array_elements(public.sayt_statistika('{"oy":"2026-11"}') -> 'ledger') x where x ->> 'nm' = 'Ustoz'), 'hisobot: noyabr «hisobga kirmaydi» belgisi bilan') from s0;
-- 2) Oylik berish
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oylikber('{"ism":"Ustoz","oy":"2026-11","summa":100000,"amalKalit":"o-1"}')$$) like '%Dekabr 2026%' and not exists (select 1 from public.oyliklar), 'noyabrga oylik yozilmaydi (qoldiqdan ayirilmay qolmasin)');
select public.sayt_oylikber('{"ism":"Ustoz","oy":"2026-12","summa":100000,"amalKalit":"o-2"}') \g /dev/null
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud - 100000, 'dekabr oyligi qoldiqdan ayirildi') from s0;
insert into public.oyliklar (oqituvchi_id, oy, summa) values ('80000000-0000-0000-0000-000000000002', '2026-11-01', 777000);
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud - 100000 and pg_temp.l('2026-11', 'berildi') = 777000, 'oldin yozilgan noyabr oyligi qoldiqni o''zgartirmaydi') from s0;
-- 3) Qo'shimcha haq
select public.sayt_qoshimchaqosh('{"ism":"Ustoz","oy":"2026-12","summa":"50000","izoh":"guruhga qaragani uchun"}') \g /dev/null
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud - 50000, 'dekabr qo''shimchasi qoldiqqa qo''shildi') from s0;
select public.sayt_qoshimchaqosh('{"ism":"Ustoz","oy":"2026-11","summa":"70000","izoh":"guruhga qaragani uchun","pin":"ab12"}') \g /dev/null
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud - 50000 and pg_temp.l('2026-11', 'qosh') = 70000 and pg_temp.f('2026-11-01', 'foydaA') = (fn ->> 'foydaA')::bigint - 70000, 'noyabr qo''shimchasi faqat noyabr foydasidan ayirildi') from s0;
-- 4) Noyabr qarzi keyin to'lansa
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (2, '2026-12-23', 250000, 'Naqd'); select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(pg_temp.l('2026-11', 'ulush') = un + 125000 and pg_temp.l('2026-12', 'qoldiq') = ud - 50000, 'dekabrda kelgan noyabr puli noyabr ulushiga tushdi, dekabr qoldig''iga emas') from s0;
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (2, '2026-12-24', 250000, 'Naqd'); select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(pg_temp.l('2026-12', 'qoldiq') = ud - 50000 + 125000, 'dekabr uchun to''langani qoldiqqa qo''shildi') from s0;
-- 5) Ustozning o'z ko'rinishi va huquqlar
select pg_temp.kim(19) \g /dev/null
select pg_temp.ok((public.sayt_oyligim() -> 'ledger' -> -1 ->> 'qoldiq')::bigint = pg_temp.l('2026-12', 'qoldiq') and (public.sayt_bosh('{"oy":"2026-11"}') -> 'oqtHisob' ->> 'chet')::boolean and public.sayt_men() ->> 'oqtOy' = '2026-12', 'ustoz o''z sahifasida ham dekabr hisobini ko''radi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.oqt_hisob_oyi()', 'execute') and not has_function_privilege('anon', 'public.oqt_hisob_oyi()', 'execute'), 'huquqlar');
rollback;
