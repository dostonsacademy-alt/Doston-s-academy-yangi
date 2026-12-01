-- Sinov: zaxira — barcha jadvallar JSON da, so'rov jurnali, Edge Function uchun tayyorlash (faqat yangi so'rov), natija
begin;
insert into public.filiallar (id, nom) values (1, 'Markaziy');
insert into public.fanlar (id, nom, id_harf) values (1, 'Matematika', 'M');
insert into public.oquvchilar (id, fish) values (901, 'Aliyev Vali');
insert into public.xodimlar (id, login, ism, rol, telegram_id) values ('80000000-0000-0000-0000-000000000001', 'admin8', 'Admin', 'superadmin', 8101);
insert into vault.decrypted_secrets values ('telegram_bot_token', '123:ABC') on conflict (name) do update set decrypted_secret = excluded.decrypted_secret;

select case when (public.zaxira_json() -> 'soni' ->> 'oquvchilar')::int = 1
             and public.zaxira_json() -> 'jadvallar' -> 'oquvchilar' -> 0 ->> 'fish' = 'Aliyev Vali'
             and public.zaxira_json() -> 'jadvallar' ? 'tolovlar' then 'PASS' else 'FAIL' end || '  zaxira_json: barcha jadvallar';

select public.zaxira_boshla('Sinov') as zid \gset
select case when (select holat from public.zaxira_jurnal where id = :zid) = 'boshlandi' then 'PASS' else 'FAIL' end || '  zaxira_boshla: jurnalga yozildi';
do $$ begin perform public.zaxira_boshla('Yana'); raise notice 'FAIL  ketma-ket ikkinchi zaxira'; exception when others then raise notice 'PASS  ketma-ket ikkinchi: %', sqlerrm; end $$;

select public.zaxira_tayyorla(:zid) as t \gset
select case when (:'t'::jsonb ->> 'token') = '123:ABC' and (:'t'::jsonb -> 'chatlar') = '[8101]'
             and (:'t'::jsonb ->> 'nom') like 'doston-zaxira-%.json.gz' and (:'t'::jsonb ->> 'izoh') like '%Zaxira (Sinov)%O''quvchilar: 1%'
            then 'PASS' else 'FAIL' end || '  zaxira_tayyorla: token, adminlar, fayl nomi, izoh';
do $$ begin perform public.zaxira_tayyorla((select max(id) from public.zaxira_jurnal)); raise notice 'FAIL  takror tayyorla';
exception when others then raise notice 'PASS  bir so''rov bir marta: %', sqlerrm; end $$;
do $$ begin perform public.zaxira_tayyorla(999999); raise notice 'FAIL  begona id';
exception when others then raise notice 'PASS  begona id: %', sqlerrm; end $$;

select public.zaxira_natija(:zid, 'yuborildi', 12345, null);
select case when (select holat || hajm from public.zaxira_jurnal where id = :zid) = 'yuborildi12345' then 'PASS' else 'FAIL' end || '  zaxira_natija';
select case when not has_function_privilege('authenticated', 'public.zaxira_tayyorla(bigint)', 'execute')
             and not has_function_privilege('anon', 'public.zaxira_json()', 'execute')
             and has_function_privilege('service_role', 'public.zaxira_tayyorla(bigint)', 'execute') then 'PASS' else 'FAIL' end || '  huquqlar: faqat service_role';
rollback;
