-- =====================================================================
--  DOSTON ACADEMY — 42-qism: Kelajak edu'dan «Fanga qo'shish» — guruhga oy boshidan
--   Kelajak'dagi birinchi darsi oyning 1-haftasida bo'lsa, bola guruhga oy boshidan yoziladi: Kelajak va guruh dars kunlari
--   farq qilsa ham (Du-Chor-Ju / Se-Pay-Sha) Kelajak'dagi 1-dars guruhning 1-darsiga tushadi.
--   Tuzatish: 02.12 da shu yo'l bilan qo'shilgan M-1046, M-1047 — guruhga 01.12 dan; davomat qayta tushiriladi.
-- =====================================================================
CREATE OR REPLACE FUNCTION public.sayt_kelajakqosh(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); j text := regexp_replace(coalesce(p ->> 'pinfl', ''), '\D', '', 'g'); kn text := coalesce(p ->> 'kunlar', '');
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); f public.fanlar; g public.guruhlar; oid int; y public.yozilishlar;
  boshqa public.yozilishlar; v_kod text; bosh date; n int; nomlar text; v_fish text := regexp_replace(trim(coalesce(p ->> 'fish', '')), '\s+', ' ', 'g');
begin
  perform public.sayt_admin(c);
  if length(j) <> 14 then perform public.xato('JSHSHIR noto''g''ri'); end if;
  select * into f from public.fanlar where id = (p ->> 'fan')::int and faol;
  if f.id is null then perform public.xato('Fanni tanlang'); end if;
  -- bola: JSHSHIR bo'yicha; yo'q bo'lsa — yangi o'quvchi
  select r.oquvchi_id into oid from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id and o.ochirilgan_vaqt is null where r.jshshir = j limit 1;
  if oid is null then
    if length(v_fish) < 3 then perform public.xato('Bola bizda yo''q — FISH ni yozing'); end if;
    insert into public.oquvchilar (fish) values (v_fish) returning id into oid;
    insert into public.reestr_malumot (oquvchi_id, jshshir) values (oid, j);
  end if;
  select * into boshqa from public.yozilishlar where oquvchi_id = oid and fan_id = f.id and holat = 'Faol' limit 1;
  if boshqa.id is not null then perform public.xato(f.nom || ' fanida bu bola bizda bor (' || boshqa.kod || ') — tanlovdan shu fanni tanlang'); end if;
  -- guruh: tanlangan yoki dars kunlari Kelajak'dagi kunlarga mos yagona guruh
  if coalesce(p ->> 'guruh', '') <> '' then
    select * into g from public.guruhlar where id = (p ->> 'guruh')::int and fan_id = f.id and holat = 'Faol';
  else
    select count(*), string_agg(nom, ', ') into n, nomlar from public.guruhlar where fan_id = f.id and holat = 'Faol' and public.kunlar_iso(dars_kunlari) = kn;
    if n = 1 then select * into g from public.guruhlar where fan_id = f.id and holat = 'Faol' and public.kunlar_iso(dars_kunlari) = kn; end if;
    if n > 1 then perform public.xato_kod('Bu kunlarda bir nechta guruh bor (' || nomlar || ') — guruhni tanlang', 'GURUH'); end if;
  end if;
  if g.id is null then perform public.xato_kod(f.nom || ' fanida shu kunlarda dars qiladigan guruh yo''q — guruhni tanlang', 'GURUH'); end if;
  -- boshlanish: berilgan sana yoki Kelajak'dagi shu kunlardagi birinchi dars (oy ichida);
  -- 42-qism: Kelajak'dagi birinchi dars oyning birinchi haftasida bo'lsa — oy boshidan (guruhning 1-darsi ham uniki)
  bosh := coalesce(nullif(p ->> 'sana', '')::date,
                   (select min((x ->> 'k')::date) from public.kelajak_davomat d cross join lateral jsonb_array_elements(d.holatlar) x
                     where d.oy = v_oy and d.pinfl = j and (x ->> 's')::int in (0, 1, 2, 3)
                       and (case when coalesce(p ->> 'togarak', '') <> '' then d.togarak_id = (p ->> 'togarak')::bigint else public.kelajak_kunlar(d.holatlar) = kn end)),
                   v_oy);
  if nullif(p ->> 'sana', '') is null and bosh < v_oy + 7 then bosh := v_oy; end if;
  perform pg_advisory_xact_lock(hashtext('kod_' || f.id));
  select f.id_harf || '-' || (coalesce(max(nullif(regexp_replace(kod, '\D', '', 'g'), '')::int), 1000) + 1) into v_kod from public.yozilishlar where fan_id = f.id;
  insert into public.yozilishlar (oquvchi_id, fan_id, kod, reestr, qoshilgan) values (oid, f.id, v_kod, true, bosh) returning * into y;
  -- tarif: bolaning boshqa reestr fanidagi bilan bir xil (bo'lsa)
  select * into boshqa from public.yozilishlar where oquvchi_id = oid and reestr and id <> y.id order by id limit 1;
  if boshqa.id is not null then update public.yozilishlar set reestr_tarif = boshqa.reestr_tarif where id = y.id; end if;
  insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, bosh);
  if coalesce(p ->> 'togarak', '') <> '' then   -- bola dialogi: shu to'garak yangi fanga
    insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id, kim) values (j, (p ->> 'togarak')::bigint, y.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  elsif kn <> '' then
    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, y.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'yozilishlar', 'Kelajak edu''dan fanga qo''shildi', v_kod, jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'boshlanish', bosh, 'kunlar', kn));
  perform public.hisobla(y.id);
  return jsonb_build_object('kod', v_kod, 'fan', f.nom, 'guruh', g.nom, 'boshlanish', bosh);
end $function$;

update public.yozilishlar set qoshilgan = '2026-12-01' where kod in ('M-1046', 'M-1047') and qoshilgan = '2026-12-02';
update public.azolik set boshlanish = '2026-12-01'
 where yozilish_id in (select id from public.yozilishlar where kod in ('M-1046', 'M-1047')) and boshlanish = '2026-12-02';
select public.kelajak_davomatga('2026-12-01');
grant execute on function public.sayt_kelajakqosh(jsonb) to authenticated;
