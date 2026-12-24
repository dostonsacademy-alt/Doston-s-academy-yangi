-- Sinov (58-qism): guruh tarixini tuzatish, muhim amalda har safar PIN.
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
insert into public.davomat (dars_id, yozilish_id, keldi) select id, 1, true from public.darslar where guruh_id = 1 and sana in ('2026-12-15', '2026-12-17');
select public.hammasini_hisobla() \g /dev/null
insert into public.oy_yopish (oy) values ('2026-11-01'); update public.oylik_hisob set yopilgan = true where oy = '2026-11-01';
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.h(k int, m date) returns bigint language sql as $$ select summa from public.oylik_hisob where yozilish_id = k and oy = m $$;
create or replace function pg_temp.tarix(k text, q text, qosh text default '{}') returns jsonb language sql as $$
  select public.sayt_tarixsaqla(jsonb_build_object('id', k, 'belgi', public.azolik_json((select id from public.yozilishlar where kod = k)), 'qator', q::jsonb) || qosh::jsonb) $$;
select pg_temp.kim(18) \g /dev/null

-- 1) Otaboyeva misoli: 1–14 dekabr oralig'i xato
select pg_temp.ok(pg_temp.h(1, '2026-12-01') = 160000 and (select avans from public.balans where yozilish_id = 1) = 90000, 'boshida: dekabr 160 000, avans 90 000');
create temp table r as select pg_temp.tarix('I-1077', '[{"id":1,"g":"G5","b":"2026-11-01","t":null}]', '{"tekshir":true}') j;
select pg_temp.ok((select (j #>> '{oldin,oylar,2026-12,hisob}')::int = 160000 and (j #>> '{keyin,oylar,2026-12,hisob}')::int = 250000 and (j #>> '{oldin,avans}')::int = 90000 and (j #>> '{keyin,avans}')::int = 0 from r), 'ko''rish: 160 000 → 250 000, avans 90 000 → 0');
select pg_temp.ok((select count(*) from public.azolik where yozilish_id = 1) = 2 and pg_temp.h(1, '2026-12-01') = 160000 and coalesce(current_setting('app.tarix_tahrir', true), '') = '', 'ko''rish hech narsani saqlamadi');
select pg_temp.ok((select j -> 'yopiq' = '[]' and j -> 'bosliq' = '[]' from r), 'yopiq oyga tegmaydi, bo''shliq yo''q');
-- PIN
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1077', '[{"id":1,"g":"G5","b":"2026-11-01","t":null}]')$$) like '%PIN kod kerak%', 'PIN siz saqlanmaydi');
delete from r; insert into r select pg_temp.tarix('I-1077', '[{"id":1,"g":"G5","b":"2026-11-01","t":null}]', '{"pin":"9999"}');
select pg_temp.ok((select j ->> 'pinXato' like '%4 ta urinish%' and j ->> 'kod' = 'PIN_XATO' from r) and (select xato from public.pin_tasdiq where session_id = '10000000-0000-0000-0000-000000000018') = 1
  and pg_temp.h(1, '2026-12-01') = 160000 and public.pin_ok(), 'xato PIN: saqlanmadi, urinish sanaldi, sessiya ochiq qoldi');
delete from r; insert into r select pg_temp.tarix('I-1077', '[{"id":1,"g":"G5","b":"2026-11-01","t":null}]', '{"pin":"ab12","izoh":"oraliq xato"}');
select pg_temp.ok((select (j ->> 'saqlandi')::boolean from r) and (select count(*) = 1 and bool_and(tugash is null) from public.azolik where yozilish_id = 1) and pg_temp.h(1, '2026-12-01') = 250000
  and (select avans = 0 and qarz = 0 from public.balans where yozilish_id = 1), 'to''g''ri PIN: saqlandi, dekabr 250 000, avans 0');
select pg_temp.ok((select xato from public.pin_tasdiq where session_id = '10000000-0000-0000-0000-000000000018') = 0, 'to''g''ri PIN urinishlar hisobini nolladi');
select pg_temp.ok((select jsonb_array_length(eski -> 'tarix') = 2 and jsonb_array_length(yangi -> 'tarix') = 1 and yangi ->> 'izoh' = 'oraliq xato' from public.amallar_jurnali where amal = 'Guruh tarixi tuzatildi' and yozuv_id = 'I-1077')
  and exists (select 1 from public.amallar_jurnali where jadval = 'azolik' and amal = 'DELETE'), 'jurnalda eski va yangi holat');
select pg_temp.ok(pg_temp.xatomi('delete from public.azolik where yozilish_id = 2') like '%taqiqlangan%', 'boshqa yo''l bilan qator o''chirilmaydi');

-- 2) Xato matnlari
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[{"g":"G5","b":"2026-11-01","t":"2026-12-12"},{"g":"G6","b":"2026-12-11","t":null}]', '{"tekshir":true}')$$) like 'Sanalar ustma-ust%13.12.2026%', 'ustma-ust sana aytiladi');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[{"g":"G5","b":"2026-11-01","t":null},{"g":"G6","b":"2026-12-11","t":null}]', '{"tekshir":true}')$$) like '1-qator tugamagan%', 'ochiq qatordan keyin yana qator');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[{"g":"G5","b":"2026-12-05","t":"2026-12-01"}]', '{"tekshir":true}')$$) like '%oldin', 'tugash boshlanishdan oldin');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[{"g":"G9","b":"2026-12-05","t":null}]', '{"tekshir":true}')$$) like '%guruh tanlanmagan', 'yo''q guruh');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[]', '{"tekshir":true}')$$) like 'Kamida%', 'bo''sh ro''yxat');
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_tarixsaqla('{"id":"I-1079","belgi":[],"qator":[{"g":"G5","b":"2026-11-01"}],"tekshir":true}')$$) like '%shu orada%', 'eskirgan oyna');
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1079', '[{"id":4,"g":"G5","b":"2026-11-01","t":"2026-12-10"},{"id":5,"g":"G6","b":"2026-12-11","t":null}]', '{"tekshir":true}')$$) = 'O''zgarish yo''q', 'o''zgarish yo''q');

-- 3) Guruh almashgan sana, bo'shliq, ketgan
select pg_temp.tarix('I-1079', '[{"id":4,"g":"G5","b":"2026-11-01","t":"2026-12-04"},{"id":5,"g":"G6","b":"2026-12-05","t":null}]', '{"pin":"ab12"}') \g /dev/null
select pg_temp.ok((select string_agg(guruh_id || ':' || boshlanish || ':' || coalesce(sabab, '-'), ' ' order by boshlanish) from public.azolik where yozilish_id = 3) = '1:2026-11-01:otdi 2:2026-12-05:-', 'guruh almashgan sana tuzatildi');
delete from r; insert into r select pg_temp.tarix('I-1078', '[{"id":3,"g":"G5","b":"2026-11-01","t":"2026-12-05"},{"g":"G5","b":"2026-12-20","t":null}]', '{"tekshir":true}');
select pg_temp.ok((select j #>> '{bosliq,0,b}' = '2026-12-06' and j #>> '{bosliq,0,t}' = '2026-12-19' from r), 'bo''shliq ko''rsatiladi');
select pg_temp.tarix('I-1078', '[{"id":3,"g":"G5","b":"2026-11-01","t":"2026-12-10"}]', '{"pin":"ab12"}') \g /dev/null
select pg_temp.ok((select holat = 'Ketgan' and ketgan_sana = '2026-12-10' from public.yozilishlar where id = 2) and (select sabab from public.azolik where yozilish_id = 2) = 'ketdi', 'oxirgi qator tugasa — ketgan');
select pg_temp.tarix('I-1078', '[{"id":3,"g":"G5","b":"2026-11-01","t":null}]', '{"pin":"ab12"}') \g /dev/null
select pg_temp.ok((select holat = 'Faol' and ketgan_sana is null from public.yozilishlar where id = 2) and pg_temp.h(2, '2026-12-01') = 250000, 'xato «ketdi» olib tashlandi — yana faol');

-- 4) Yopiq oy: sana
delete from r; insert into r select pg_temp.tarix('I-1080', '[{"id":6,"g":"G5","b":"2026-11-16","t":null}]', '{"tekshir":true}');
select pg_temp.ok((select j -> 'yopiq' = '["2026-11"]' and (j #>> '{keyin,oylar,2026-11,hisob}')::int < 250000 from r), 'yopiq noyabrga tegishi oldindan aytiladi');
create temp table boshqa as select * from public.oylik_hisob where yozilish_id <> 4;
select pg_temp.tarix('I-1080', '[{"id":6,"g":"G5","b":"2026-11-16","t":null}]', '{"pin":"ab12","izoh":"kech kelgan"}') \g /dev/null
select pg_temp.ok((select summa between 100000 and 150000 and yopilgan from public.oylik_hisob where yozilish_id = 4 and oy = '2026-11-01') and public.oy_yopiqmi('2026-11-01')
  and (select qoshilgan from public.yozilishlar where id = 4) = '2026-11-16' and not exists (select * from boshqa except select * from public.oylik_hisob), 'faqat shu bola: noyabr kamaydi, oy yopiq qoldi, boshqalar o''zgarmadi');

-- 5) Umumiy qayta hisob
create temp table s as select yozilish_id, oy, summa, yopilgan, zarar, kut_zarar, oqituvchi_id from public.oylik_hisob; select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(not exists (select * from s except select yozilish_id, oy, summa, yopilgan, zarar, kut_zarar, oqituvchi_id from public.oylik_hisob), 'umumiy qayta hisob natijani o''zgartirmaydi');

-- 6) Oyni ochish PIN bilan
select pg_temp.ok(pg_temp.xatomi($$select public.sayt_oyoch('{"oy":"2026-11","sabab":"tuzatish"}')$$) like '%PIN kod kerak%' and public.oy_yopiqmi('2026-11-01'), 'oy PIN siz ochilmaydi');
delete from r; insert into r select public.sayt_oyoch('{"oy":"2026-11","sabab":"tuzatish","pin":"xato"}');
select pg_temp.ok((select j ? 'pinXato' from r) and public.oy_yopiqmi('2026-11-01'), 'xato PIN bilan ochilmaydi');
delete from r; insert into r select public.sayt_oyoch('{"oy":"2026-11","sabab":"tuzatish","pin":"ab12","qism":true}');
select pg_temp.ok((select (j ->> 'qoldi')::int = 0 from r) and not public.oy_yopiqmi('2026-11-01'), 'to''g''ri PIN bilan ochildi');

-- 7) Huquq va 5 urinish
select pg_temp.kim(19) \g /dev/null
select pg_temp.ok(pg_temp.xatomi($$select pg_temp.tarix('I-1077', '[{"g":"G5","b":"2026-11-02","t":null}]', '{"pin":"ab12"}')$$) like '%faqat admin%', 'ustoz tuzata olmaydi');
select pg_temp.kim(18) \g /dev/null
select public.amal_pin('{"pin":"q"}') from generate_series(1, 4) \g /dev/null
delete from r; insert into r select public.amal_pin('{"pin":"q"}');
select pg_temp.ok((select j ->> 'kod' = 'KIRISH' from r) and not exists (select 1 from auth.sessions where id = '10000000-0000-0000-0000-000000000018'), '5 xato: sessiya yopildi');
select pg_temp.ok((public.amal_pin('{"pin":"ab12"}') ->> 'kod') = 'KIRISH', 'yopilgandan keyin to''g''ri PIN ham o''tmaydi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.amal_pin(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_tarixsaqla(jsonb)', 'execute'), 'huquqlar');
rollback;
