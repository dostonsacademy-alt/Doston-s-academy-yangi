-- Sinov (68-qism): reestr puli Kelajak edu usulida, chegara tugmasi (oydan, PIN, yopiq oy), tarif izohi, ketgan bola puli, yangi fan tarifi
begin;
select set_config('app.bugun', '2026-12-31', true) \g /dev/null
update public.sozlamalar set qiymat = '"2026-11-01"' where kalit = 'BOSHLANISH_OYI';
insert into auth.users (id, email, encrypted_password) select ('00000000-0000-0000-0000-0000000000' || k)::uuid, 'r' || k || '@doston.local', 'x' from generate_series(41, 42) k;
insert into auth.sessions (id, user_id) select ('10000000-0000-0000-0000-0000000000' || k)::uuid, ('00000000-0000-0000-0000-0000000000' || k)::uuid from generate_series(41, 42) k;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M'), (2, 'Ingliz tili', 'I');
insert into public.reestr_narx (oydan, narx) values ('2026-11-01', 659200);
insert into public.xodimlar (id, auth_id, login, ism, rol, pin_xesh) select ('80000000-0000-0000-0000-0000000000' || k)::uuid, ('00000000-0000-0000-0000-0000000000' || k)::uuid, l, i, r, extensions.crypt('ab12', extensions.gen_salt('bf'))
  from (values (41, 'adm', 'Admin', 'superadmin'), (42, 'ust1', 'Ustoz1', 'oqituvchi')) z(k, l, i, r);
insert into public.pin_tasdiq (session_id, xodim_id, amal_qiladi) select ('10000000-0000-0000-0000-0000000000' || k)::uuid, ('80000000-0000-0000-0000-0000000000' || k)::uuid, now() + interval '1 hour' from generate_series(41, 42) k;
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values (1, 1, 1, 'GM', '80000000-0000-0000-0000-000000000042', '{2,4,6}'), (2, 1, 2, 'GI', '80000000-0000-0000-0000-000000000042', '{1,3,5}');
insert into public.oquvchilar (id, fish) values (1, 'Bir'), (2, 'Ikki'), (3, 'Uch'), (4, 'Tort');
insert into public.reestr_malumot (oquvchi_id, jshshir) select k, repeat(k::text, 14) from generate_series(1, 4) k;
insert into public.yozilishlar (id, oquvchi_id, fan_id, kod, qoshilgan, reestr) values (1, 1, 1, 'M-1', '2026-12-01', true), (2, 2, 1, 'M-2', '2026-12-01', true), (3, 3, 1, 'M-3', '2026-12-01', true), (4, 4, 2, 'I-4', '2026-12-01', true);
insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (1, 1, '2026-12-01'), (2, 1, '2026-12-01'), (3, 1, '2026-12-01'), (4, 2, '2026-12-01');
create or replace function pg_temp.ok(b boolean, m text) returns text language sql as $$ select case when b then 'PASS' else 'FAIL' end || '  ' || m $$;
create or replace function pg_temp.kim(k int) returns void language sql as $$ select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || k, true), set_config('request.jwt.claims', '{"session_id":"10000000-0000-0000-0000-0000000000' || k || '"}', true); $$;
create or replace function pg_temp.xatomi(q text) returns text language plpgsql as $$ begin execute q; return null; exception when others then return sqlerrm; end $$;
create or replace function pg_temp.s(y int, m date default '2026-12-01') returns bigint language sql as $$ select summa from public.oylik_hisob where yozilish_id = y and oy = m $$;
create or replace function pg_temp.q(y int) returns text language sql as $$ select qarz || '/' || avto_zarar || '/' || zarar from public.balans where yozilish_id = y $$;
select pg_temp.ok((select bool_and(reestr_tarif = 560000 and reestr_tarif_izoh like 'Yangi o''quvchi%') from public.yozilishlar), 'yangi o''quvchi: 560 000 va sababi yozilgan');
select pg_temp.kim(41) \g /dev/null
select public.sayt_reestrtarif('{"id":"M-1","tarif":"659200","izoh":"  Matematika   tarifi "}') \g /dev/null
select pg_temp.ok((select reestr_tarif = 659200 and reestr_tarif_izoh = 'Matematika tarifi' from public.yozilishlar where id = 1), 'tarif va izoh birga saqlanadi');
select public.sayt_reestrtarif('{"id":"M-3","tarif":"","izoh":""}') \g /dev/null
select pg_temp.ok((select reestr_tarif is null and reestr_tarif_izoh is null from public.yozilishlar where id = 3), 'umumiy tarif, izohsiz');
select pg_temp.ok(pg_temp.xatomi(format('select public.sayt_reestrtarif(%L)', jsonb_build_object('id', 'M-1', 'tarif', '659200', 'izoh', repeat('a', 201)))) like '%200 belgi%', 'juda uzun izoh rad etiladi');
-- Kelajak edu: toq 13, juft 14 dars. Har qator [togarak, kun turi, kelgan soni]
insert into public.kelajak_togarak (id, nom) values (500, 'Yosh matematiklar'), (501, 'Rus tili');
create or replace function pg_temp.h(dow int[], kel int, m date default '2026-12-01') returns jsonb language sql as $$
  select jsonb_agg(jsonb_build_object('k', to_char(d, 'YYYY-MM-DD'), 's', case when not x then 4 when n <= kel then 2 else 0 end) order by d)
    from (select d, x, count(*) filter (where x) over (order by d) n from (select d, extract(isodow from d)::int = any (dow) x from generate_series(m, m + interval '1 month - 1 day', interval '1 day') d) a) b $$;
insert into public.kelajak_davomat (oy, pinfl, togarak_id, kelajak_id, fish, holatlar) values
  ('2026-12-01', repeat('1', 14), 500, 1, 'Bir', pg_temp.h('{2,4,6}', 12)), ('2026-12-01', repeat('1', 14), 500, 2, 'Bir', pg_temp.h('{1,3,5}', 4)),
  ('2026-12-01', repeat('2', 14), 500, 3, 'Ikki', pg_temp.h('{2,4,6}', 3)), ('2026-12-01', repeat('3', 14), 500, 4, 'Uch', pg_temp.h('{2,4,6}', 14)),
  ('2026-12-01', repeat('4', 14), 501, 5, 'Tort', pg_temp.h('{1,3,5}', 2)), ('2026-12-01', repeat('4', 14), 500, 6, 'Tort', pg_temp.h('{2,4,6}', 1));
insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id) select repeat(k::text, 14), 500, k from generate_series(1, 3) k union all select repeat('4', 14), 501, 4;
select public.hisobla(id) from public.yozilishlar \g /dev/null
create temp table bir as select yozilish_id, oy, summa, chegara_ortiq, dav_kel, dav_jami from public.oylik_hisob;
select pg_temp.ok(pg_temp.s(1) = round(659200 * (12 / 14.0 + 4 / 13.0)) and (select chegara_ortiq = pg_temp.s(1) - 659200 and dav_kel = 16 and dav_jami = 14 from public.oylik_hisob where yozilish_id = 1 and oy = '2026-12-01'), 'ikki guruh alohida hisoblanib qo''shildi, oshgani ham: ' || pg_temp.s(1));
select pg_temp.ok(pg_temp.s(2) = 120000 and pg_temp.s(3) = 659200 and pg_temp.s(4) = round(560000 * 2 / 13.0), 'kam kelgan, to''liq kelgan, yaxlitlanmagan: ' || pg_temp.s(2) || ' ' || pg_temp.s(3) || ' ' || pg_temp.s(4));
select public.hammasini_hisobla() \g /dev/null
select pg_temp.ok(not exists (select yozilish_id, oy, summa, chegara_ortiq, dav_kel, dav_jami from public.oylik_hisob except select * from bir), 'bittalab va hammasi birga hisoblash bir xil');
select pg_temp.ok((select (t ->> 'summa')::bigint = pg_temp.s(1) + pg_temp.s(2) + pg_temp.s(3) and (t ->> 'bosh')::int = 1 and (t ->> 'bola')::int = 3 from jsonb_array_elements(public.sayt_kelajak('{"oy":"2026-12"}') -> 'togaraklar') t where (t ->> 'id')::int = 500), 'Kelajak edu sahifasi: to''garak jami, biriktirilmagan 1 dars ko''rinadi');
select pg_temp.ok((select (r ->> 'kel')::int = 16 and jsonb_array_length(r -> 'qism') = 2 and r ->> 'izoh' = 'Matematika tarifi' and (r ->> 'ortiq')::bigint > 0 from jsonb_array_elements(public.sayt_reestrjadval('{"oy":"2026-12"}') -> 'qatorlar') r where r ->> 'id' = 'M-1'), 'davomat jadvali: guruhlar bo''yicha hisob va izoh');
-- Chegara tugmasi
select pg_temp.ok(pg_temp.xatomi('select public.sayt_reestrchegara(''{"oy":"2026-12","hisobla":false}'')') like '%PIN%', 'PINsiz o''tmaydi');
select pg_temp.ok(public.sayt_reestrchegara('{"oy":"2026-12","hisobla":false,"pin":"xato1"}') ? 'pinXato' and pg_temp.s(1) > 659200, 'xato PIN: hech narsa o''zgarmadi');
select public.sayt_reestrchegara('{"oy":"2026-12","hisobla":false,"pin":"ab12"}') \g /dev/null
select pg_temp.ok(pg_temp.s(1) = 659200 and (select chegara_ortiq from public.oylik_hisob where yozilish_id = 1 and oy = '2026-12-01') = round(659200 * (12 / 14.0 + 4 / 13.0)) - 659200 and pg_temp.s(2) = 120000, 'ajratildi: pul to''liq tarifda, oshgani alohida yozilgan');
select pg_temp.ok((select (x -> 'R' ->> 'ish')::bigint = pg_temp.s(1) + pg_temp.s(2) + pg_temp.s(3) + pg_temp.s(4) and (x ->> 'oshgan') = 'false' and (x -> 'R' ->> 'ortiqSoni')::int = 1 from (select public.sayt_reestr('{"oy":"2026-12"}') x) q), 'Reestr sahifasi: jami balans bilan bir xil');
select public.sayt_reestrchegara('{"oy":"2026-12","hisobla":true,"pin":"ab12"}') \g /dev/null
select pg_temp.ok(pg_temp.s(1) = (select summa from bir where yozilish_id = 1 and oy = '2026-12-01') and (select (x -> 'R' ->> 'ish')::bigint = (x -> 'davlat' ->> 'kutilgan')::bigint from (select public.sayt_reestr('{"oy":"2026-12"}') x) q), 'qaytarildi: yana hisoblanadi');
select pg_temp.ok(pg_temp.xatomi('select public.sayt_reestrchegara(''{"oy":"2026-11","hisobla":false,"pin":"ab12"}'')') is not null, 'Kelajak edu''dan oldingi oyga yozilmaydi');
select pg_temp.kim(42) \g /dev/null
select pg_temp.ok(pg_temp.xatomi('select public.sayt_reestrchegara(''{"oy":"2026-12","hisobla":false,"pin":"ab12"}'')') like '%faqat admin%', 'ustozga yopiq');
select pg_temp.ok((select bool_and(not (r ? 'qism') or r ->> 'qism' is null) and bool_and(r ->> 'izoh' is null and r ->> 'ortiq' is null) from jsonb_array_elements(public.sayt_reestrjadval('{"oy":"2026-12"}') -> 'qatorlar') r), 'ustoz summa va izohni ko''rmaydi');
select pg_temp.kim(41) \g /dev/null
-- Yangi fan Kelajak edu'dan qo'shilsa: tarif shu to'garakdagi ko'pchilikniki, bolaning boshqa fanidagi emas
update public.yozilishlar set reestr_tarif = 659200 where id = 2;
select public.sayt_kelajakqosh(jsonb_build_object('pinfl', repeat('4', 14), 'fan', 1, 'togarak', 500, 'guruh', 1, 'oy', '2026-12')) \g /dev/null
select pg_temp.ok((select coalesce(reestr_tarif, 659200) = 659200 and reestr_tarif_izoh like '%Yosh matematiklar%' from public.yozilishlar where oquvchi_id = 4 and fan_id = 1), 'yangi matematika fani: 659 200, sababi yozilgan');
-- Ketgan reestr bola: puli zarar emas, davlatdan kutiladi
update public.yozilishlar set holat = 'Ketgan', ketgan_sana = '2026-12-20' where id = 2;
select pg_temp.ok(pg_temp.q(2) = round(659200 * 3 / 14.0) || '/0/0', 'ketgan reestr bola: davlatdan kutiladi, zarar tasdig''i so''ralmaydi: ' || pg_temp.q(2));
insert into public.tolovlar (yozilish_id, sana, summa, usul) values (2, '2026-12-31', round(659200 * 3 / 14.0), 'Davlat');
select pg_temp.ok(pg_temp.q(2) = '0/0/0', 'davlat to''lagach nol');
-- Yopiq oy
select set_config('app.bugun', '2027-01-05', true) \g /dev/null
select public.oyni_yop('2026-12-01') \g /dev/null
select pg_temp.ok(pg_temp.xatomi('select public.sayt_reestrchegara(''{"oy":"2026-12","hisobla":false,"pin":"ab12"}'')') like '%yopilgan%', 'yopiq oyga tegmaydi');
insert into public.kelajak_davomat (oy, pinfl, togarak_id, kelajak_id, fish, holatlar) values ('2027-01-01', repeat('1', 14), 500, 1, 'Bir', pg_temp.h('{2,4,6}', 12, '2027-01-01')), ('2027-01-01', repeat('1', 14), 500, 2, 'Bir', pg_temp.h('{1,3,5}', 6, '2027-01-01'));
select public.sayt_reestrchegara('{"oy":"2027-01","hisobla":false,"pin":"ab12"}') \g /dev/null
select pg_temp.ok(pg_temp.s(1, '2027-01-01') = 659200 and pg_temp.s(1) = (select summa from bir where yozilish_id = 1 and oy = '2026-12-01') and public.chegara_hisobla('2026-12-01') and not public.chegara_hisobla('2027-02-01'), 'yanvardan ajratildi, yopiq dekabr o''zgarmadi');
select pg_temp.ok(not has_function_privilege('authenticated', 'public.kelajak_ulush(date)', 'execute') and not has_table_privilege('authenticated', 'public.reestr_chegara', 'select') and has_function_privilege('authenticated', 'public.sayt_reestrchegara(jsonb)', 'execute') and not has_function_privilege('anon', 'public.sayt_reestrchegara(jsonb)', 'execute'), 'ruxsatlar');
rollback;
