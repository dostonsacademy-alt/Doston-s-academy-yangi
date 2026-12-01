-- Reestr sahifasi: «bu oy davlat necha dars uchun to'laydi» (admin; yopilgan oyda o'zgarmaydi)
create or replace function public.sayt_reestrdars(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); n int := nullif(p ->> 'soni', '')::int; y int;
begin
  perform public.sayt_admin(c);
  if v_oy is null or v_oy > public.joriy_oy() then perform public.xato('Oy noto''g''ri'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato_kod(public.oy_nomi(v_oy) || ' yopilgan — dars sonini o''zgartirib bo''lmaydi', 'OY_YOPIQ'); end if;
  if n is null or n not between 1 and 31 then perform public.xato('Dars soni 1 dan 31 gacha bo''lsin'); end if;
  insert into public.reestr_oy (oy, dars_soni, kim) values (v_oy, n, (c ->> 'xodim')::uuid)
  on conflict (oy) do update set dars_soni = excluded.dars_soni, kim = excluded.kim, vaqt = now();
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'soni', n,
    'summa', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h join public.yozilishlar yz on yz.id = h.yozilish_id where h.oy = v_oy and yz.reestr));
end $$;
revoke execute on function public.sayt_reestrdars(jsonb) from public, anon;
grant execute on function public.sayt_reestrdars(jsonb) to authenticated;

select public.hammasini_hisobla();
