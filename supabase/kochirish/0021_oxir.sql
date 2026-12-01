-- To'garakni fanga biriktirish (bo'sh — biriktirilmagan)
create or replace function public.sayt_kelajakmos(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); t public.kelajak_togarak; f int := nullif(p ->> 'fan', '')::int; y int;
begin
  perform public.sayt_admin(c);
  select * into t from public.kelajak_togarak where id = (p ->> 'togarak')::bigint;
  if t.id is null then perform public.xato('To''garak topilmadi'); end if;
  if f is not null and not exists (select 1 from public.fanlar where id = f) then perform public.xato('Fan topilmadi'); end if;
  update public.kelajak_togarak set fan_id = f where id = t.id;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_togarak', 'Fanga biriktirildi', t.id::text, jsonb_build_object('fan_id', t.fan_id), jsonb_build_object('fan_id', f, 'nom', t.nom));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $$;

-- Istisno: shu o'quvchining shu to'garagi — bizdagi qaysi reestr fani (kod bo'sh — avtomatik)
create or replace function public.sayt_kelajakbir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); j text := p ->> 'pinfl'; tg bigint := (p ->> 'togarak')::bigint; yz public.yozilishlar; y int;
begin
  perform public.sayt_admin(c);
  if coalesce(p ->> 'kod', '') = '' then
    delete from public.kelajak_biriktirish where pinfl = j and togarak_id = tg;
  else
    select y2.* into yz from public.yozilishlar y2 join public.reestr_malumot r on r.oquvchi_id = y2.oquvchi_id
     where y2.kod = p ->> 'kod' and r.jshshir = j and y2.reestr;
    if yz.id is null then perform public.xato('Bu o''quvchida bunday reestr fani yo''q'); end if;
    insert into public.kelajak_biriktirish (pinfl, togarak_id, yozilish_id, kim) values (j, tg, yz.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_biriktirish', 'O''quvchi to''garagi biriktirildi', tg::text, jsonb_build_object('kod', p ->> 'kod'));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $$;
revoke execute on function public.sayt_kelajakbir(jsonb) from public, anon;
grant execute on function public.sayt_kelajakbir(jsonb) to authenticated;
