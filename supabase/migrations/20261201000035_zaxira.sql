-- =====================================================================
--  DOSTON ACADEMY — 35-qism: zaxira nusxa (backup).
--  Har hafta (va admin «Hozir yuborish» bosganda) barcha jadvallar bitta JSON faylga (.json.gz) yig'iladi va
--  superadminlarning Telegram'iga hujjat bo'lib yuboriladi. Faylni Edge Function `zaxira` yuboradi
--  (pg_net fayl yubora olmaydi). Tiklash: supabase/zaxira_tikla.py (docs/ZAXIRA.md).
-- =====================================================================
create table public.zaxira_jurnal (
  id     bigserial primary key,
  vaqt   timestamptz not null default now(),
  kim    text not null,                       -- 'Haftalik (avtomatik)' yoki xodim ismi
  holat  text not null default 'boshlandi' check (holat in ('boshlandi', 'tayyorlanmoqda', 'yuborildi', 'xato')),
  hajm   int,                                 -- fayl hajmi (bayt, siqilgan)
  qator  int,                                 -- jami qatorlar
  xato   text,
  tugadi timestamptz
);
alter table public.zaxira_jurnal enable row level security;
revoke all on public.zaxira_jurnal from anon, authenticated;

-- Barcha public jadvallar: { dastur, versiya, vaqt, jadvallar: { nom: [qatorlar] }, soni: { nom: n } }
create or replace function public.zaxira_json() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t text; q jsonb; j jsonb := '{}'; s jsonb := '{}';
begin
  for t in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname = 'public' and c.relkind = 'r' order by c.relname loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from public.%I x', t) into q;
    j := j || jsonb_build_object(t, q);
    s := s || jsonb_build_object(t, jsonb_array_length(q));
  end loop;
  return jsonb_build_object('dastur', 'Doston Academy', 'versiya', 1, 'vaqt', now(),
                            'migratsiya', (select max(version) from supabase_migrations.schema_migrations),
                            'jadvallar', j, 'soni', s);
exception when undefined_table then   -- mahalliy sinovda supabase_migrations yo'q
  return jsonb_build_object('dastur', 'Doston Academy', 'versiya', 1, 'vaqt', now(), 'jadvallar', j, 'soni', s);
end $$;
revoke execute on function public.zaxira_json() from public, anon, authenticated;

-- Zaxirani boshlash: jurnalga yozadi va Edge Function'ni chaqiradi (u faylni yig'ib Telegram'ga yuboradi)
create or replace function public.zaxira_boshla(p_kim text) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if exists (select 1 from public.zaxira_jurnal where holat in ('boshlandi', 'tayyorlanmoqda') and vaqt > now() - interval '3 minutes') then
    perform public.xato('Zaxira hozir tayyorlanmoqda — bir daqiqadan keyin qarang');
  end if;
  if not exists (select 1 from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null) then
    perform public.xato('Botga ulangan superadmin yo''q — zaxira yuboriladigan Telegram topilmadi');
  end if;
  insert into public.zaxira_jurnal (kim) values (coalesce(nullif(trim(p_kim), ''), '?')) returning id into v_id;
  perform net.http_post(
    url := 'https://htrzsqsajcdffnjgunpl.supabase.co/functions/v1/zaxira',
    body := jsonb_build_object('id', v_id),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 60000);
  return v_id;
end $$;
revoke execute on function public.zaxira_boshla(text) from public, anon, authenticated;

-- Edge Function uchun (faqat service_role): jurnal yozuvi haqiqiy va yangi bo'lsa — fayl, bot tokeni va adminlar
create or replace function public.zaxira_tayyorla(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare z public.zaxira_jurnal; f jsonb; n int;
begin
  update public.zaxira_jurnal set holat = 'tayyorlanmoqda'
   where id = p_id and holat = 'boshlandi' and vaqt > now() - interval '10 minutes' returning * into z;
  if z.id is null then perform public.xato('Zaxira so''rovi topilmadi yoki eskirgan'); end if;
  f := public.zaxira_json();
  select coalesce(sum(v::int), 0) into n from jsonb_each_text(f -> 'soni') e(k, v);
  update public.zaxira_jurnal set qator = n where id = z.id;
  return jsonb_build_object(
    'token', public.tg_bot_token(),
    'chatlar', coalesce((select jsonb_agg(telegram_id) from public.xodimlar
                          where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null), '[]'),
    'nom', 'doston-zaxira-' || to_char(now() at time zone 'Asia/Tashkent', 'YYYY-MM-DD_HH24-MI') || '.json.gz',
    'izoh', '💾 ' || case when z.kim like 'Haftalik%' then 'Haftalik zaxira' else 'Zaxira (' || z.kim || ')' end
            || ' — ' || to_char(now() at time zone 'Asia/Tashkent', 'DD.MM.YYYY HH24:MI') || E'\n'
            || 'Jadvallar: ' || (select count(*) from jsonb_object_keys(f -> 'jadvallar')) || ', qatorlar: ' || public.som_m(n) || E'\n'
            || 'O''quvchilar: ' || coalesce(jsonb_array_length(f -> 'jadvallar' -> 'oquvchilar'), 0)
            || ', to''lovlar: ' || coalesce(jsonb_array_length(f -> 'jadvallar' -> 'tolovlar'), 0) || E'\n'
            || 'Faylni saqlab qo''ying — kerak bo''lsa shu fayldan tiklanadi.',
    'fayl', f);
end $$;

create or replace function public.zaxira_natija(p_id bigint, p_holat text, p_hajm int default null, p_xato text default null) returns void
language sql security definer set search_path = public as $$
  update public.zaxira_jurnal set holat = p_holat, hajm = p_hajm, xato = p_xato, tugadi = now() where id = p_id and holat = 'tayyorlanmoqda';
$$;

-- Sayt: Sozlamalar → «Zaxira nusxa» (faqat admin): ro'yxat, «Hozir yuborish», «Kompyuterga yuklab olish»
create or replace function public.sayt_zaxira(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_ism text;
begin
  perform public.sayt_admin(c);
  if p ->> 'amal' = 'yubor' then
    select ism into v_ism from public.xodimlar where id = (c ->> 'xodim')::uuid;
    perform public.zaxira_boshla(coalesce(v_ism, 'Admin'));
  end if;
  -- uzoq «tayyorlanmoqda» qolganlar — xato
  update public.zaxira_jurnal set holat = 'xato', xato = coalesce(xato, 'Javob kelmadi'), tugadi = now()
   where holat in ('boshlandi', 'tayyorlanmoqda') and vaqt < now() - interval '10 minutes';
  return jsonb_build_object(
    'adminlar', (select count(*) from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null),
    'jurnal', coalesce((select jsonb_agg(jsonb_build_object('id', z.id, 'vaqt', z.vaqt, 'kim', z.kim, 'holat', z.holat, 'hajm', z.hajm, 'qator', z.qator, 'xato', z.xato) order by z.id desc)
                          from (select * from public.zaxira_jurnal order by id desc limit 12) z), '[]'));
end $$;

create or replace function public.sayt_zaxirayukla(p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return public.zaxira_json();
end $$;

do $$ declare f text; begin
  foreach f in array array['public.zaxira_tayyorla(bigint)', 'public.zaxira_natija(bigint, text, int, text)'] loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
  foreach f in array array['public.sayt_zaxira(jsonb)', 'public.sayt_zaxirayukla(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
