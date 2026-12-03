-- Sinov: admin o'zi ham o'qituvchi — alohida o'qituvchi logini admin guruhlariga bog'lanadi
begin;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.xodimlar (id, login, ism, rol, auth_id) values
  ('78000000-0000-0000-0000-000000000001', 'boss', 'Bosh Ustoz', 'superadmin', '78000000-0000-0000-0000-0000000000a1'),
  ('78000000-0000-0000-0000-000000000002', 'boss-2', 'Bosh Ustoz', 'oqituvchi', '78000000-0000-0000-0000-0000000000a2'),
  ('78000000-0000-0000-0000-000000000003', 'ustoz', 'Oddiy Ustoz', 'oqituvchi', '78000000-0000-0000-0000-0000000000a3');
insert into public.guruhlar (id, filial_id, fan_id, nom, oqituvchi_id, dars_kunlari) values
  (1, 1, 1, 'B1', '78000000-0000-0000-0000-000000000001', '{2,4,6}'), (2, 1, 1, 'B2', '78000000-0000-0000-0000-000000000001', '{1,3,5}'),
  (3, 1, 1, 'U1', '78000000-0000-0000-0000-000000000003', '{1,3,5}');
select setval('guruhlar_id_seq', 100) \g /dev/null
-- admin sessiyasi o'rniga: sayt_ctx ni almashtirmasdan, foysaqla ichidagi tekshiruvni chetlash uchun admin kontekstini beramiz
create or replace function pg_temp.ctx(x uuid) returns void language sql as $$ select set_config('app.tg_xodim', x::text, true) $$;
select pg_temp.ctx('78000000-0000-0000-0000-000000000001') \g /dev/null
select case when public.sayt_ctx('{}') ->> 'admin' = 'true' then 'PASS' else 'FAIL' end || '  admin konteksti';
-- o'z guruhlari bor o'qituvchi adminga bog'lanmaydi (guruhlar yo'qolmasin)
do $$ begin perform public.sayt_foysaqla('{"login":"ustoz","rol":"oqituvchi","oqituvchi":"Bosh Ustoz","faol":true}'); raise notice 'FAIL  o''z guruhi bor login bog''landi';
exception when others then raise notice 'PASS  o''z guruhi bor login bog''lanmadi: %', left(sqlerrm, 40); end $$;
-- o'qituvchini boshqa oddiy o'qituvchiga bog'lab bo'lmaydi (e'tiborsiz)
select public.sayt_foysaqla('{"login":"boss-2","rol":"oqituvchi","oqituvchi":"Oddiy Ustoz","faol":true}') \g /dev/null
select case when (select oqt_uchun from public.xodimlar where login = 'boss-2') is null then 'PASS' else 'FAIL' end || '  oddiy o''qituvchiga bog''lanmaydi';
-- boss-2 ning o'z guruhi yo'q — bog'lanadi
select public.sayt_foysaqla('{"login":"boss-2","rol":"oqituvchi","oqituvchi":"Bosh Ustoz","faol":true}') \g /dev/null
select case when (select oqt_uchun::text || '|' || ism from public.xodimlar where login = 'boss-2') = '78000000-0000-0000-0000-000000000001|Bosh Ustoz (o''qituvchi)'
            then 'PASS' else 'FAIL' end || '  o''qituvchi logini admin bilan bog''landi';
-- bog'langan login bilan kirganda — admin guruhlari, o'qituvchi huquqi
select pg_temp.ctx('78000000-0000-0000-0000-000000000002') \g /dev/null
select case when public.sayt_ctx('{}') ->> 'admin' = 'false' and public.sayt_ctx('{}') ->> 'oqt' = '78000000-0000-0000-0000-000000000001'
             and (select array_agg(g order by g) from unnest(public.sayt_guruh_ids(public.sayt_ctx('{}'))) g) = '{1,2}' then 'PASS' else 'FAIL' end
       || '  o''qituvchi logini: B1, B2 guruhlari, admin emas';
-- admin «o'qituvchi sifatida» — asl xodim tanlanadi
select pg_temp.ctx('78000000-0000-0000-0000-000000000001') \g /dev/null
select case when public.sayt_ctx('{"sifatida":"Bosh Ustoz"}') ->> 'oqt' = '78000000-0000-0000-0000-000000000001' then 'PASS' else 'FAIL' end || '  admin o''qituvchi sifatida — o''z guruhlari';
select case when (select x ->> 'bogliq' from jsonb_array_elements(public.sayt_foydalanuvchilar() -> 'foy') x where x ->> 'login' = 'boss-2') = 'boss'
             and not (public.sayt_foydalanuvchilar() -> 'oqituvchilar') ? 'Bosh Ustoz (o''qituvchi)' then 'PASS' else 'FAIL' end || '  Xodimlar ro''yxatida bog''lanish ko''rinadi';
-- yangi guruh «Bosh Ustoz» ga — asl xodimga yoziladi
select public.sayt_guruhsaqla('{"yangi":true,"fan":"Matematika","guruh":"B3","kunlar":"Du, Chor, Ju","oqt":"Bosh Ustoz"}') \g /dev/null
select case when (select oqituvchi_id from public.guruhlar where nom = 'B3') = '78000000-0000-0000-0000-000000000001' then 'PASS' else 'FAIL' end || '  yangi guruh asl xodimga';
-- bog'lanishni olish
select public.sayt_foysaqla('{"login":"boss-2","rol":"oqituvchi","oqituvchi":"","faol":true}') \g /dev/null
select case when (select oqt_uchun from public.xodimlar where login = 'boss-2') is null then 'PASS' else 'FAIL' end || '  bog''lanish olindi';
rollback;
