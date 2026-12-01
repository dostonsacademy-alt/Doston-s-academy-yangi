-- =====================================================================
--  DOSTON ACADEMY — 27-qism: bitta bola bazada ikki marta bo'lsa — birlashtirish (Kelajak edu «Biriktirish»da so'raladi).
--  Hech narsa o'chirilmaydi: ikkinchi yozuvning fanlari (yozilishlar — to'lov, davomat, guruh bilan) asosiy yozuvga o'tadi,
--  ikkinchi yozuv «o'chirilgan» deb belgilanadi (ochirilgan_vaqt), amallar jurnaliga yoziladi.
-- =====================================================================
create or replace function public.oquvchi_birlashtir(p_asosiy int, p_qoshiladi int, p_xodim uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare a public.oquvchilar; b public.oquvchilar; takror text;
begin
  select * into a from public.oquvchilar where id = p_asosiy and ochirilgan_vaqt is null;
  select * into b from public.oquvchilar where id = p_qoshiladi and ochirilgan_vaqt is null;
  if a.id is null or b.id is null or a.id = b.id then perform public.xato('Birlashtiriladigan o''quvchi topilmadi'); end if;
  select string_agg(f.nom, ', ') into takror from public.yozilishlar ya join public.yozilishlar yb on yb.fan_id = ya.fan_id and yb.oquvchi_id = b.id and yb.holat = 'Faol'
    join public.fanlar f on f.id = ya.fan_id where ya.oquvchi_id = a.id and ya.holat = 'Faol';
  if takror is not null then
    perform public.xato('Ikkalasi ham ' || takror || ' fanida faol — bitta bola bo''lmasa kerak. Avval ortiqchasini «Ketgan» qiling');
  end if;
  update public.yozilishlar set oquvchi_id = a.id where oquvchi_id = b.id;
  update public.oquvchilar set ota_ona_tel = coalesce(a.ota_ona_tel, b.ota_ona_tel), qoshimcha_tel = coalesce(a.qoshimcha_tel, b.qoshimcha_tel),
         tugilgan_sana = coalesce(a.tugilgan_sana, b.tugilgan_sana) where id = a.id;
  update public.ota_ona_farzand f set oquvchi_id = a.id where f.oquvchi_id = b.id
     and not exists (select 1 from public.ota_ona_farzand f2 where f2.ota_ona_id = f.ota_ona_id and f2.oquvchi_id = a.id);
  insert into public.reestr_malumot (oquvchi_id, jshshir) select a.id, r.jshshir from public.reestr_malumot r where r.oquvchi_id = b.id and r.jshshir is not null
  on conflict (oquvchi_id) do nothing;
  update public.oquvchilar set ochirilgan_vaqt = now(), izoh = trim(coalesce(izoh, '') || ' Birlashtirildi → ' || a.fish || ' (id ' || a.id || ')') where id = b.id;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values (p_xodim, 'oquvchilar', 'Birlashtirildi', a.id::text, jsonb_build_object('id', b.id, 'fish', b.fish), jsonb_build_object('id', a.id, 'fish', a.fish));
end $$;
revoke execute on function public.oquvchi_birlashtir(int, int, uuid) from public, anon, authenticated;

create or replace function public.sayt_kelajakulash(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); j text := regexp_replace(coalesce(p ->> 'pinfl', ''), '\D', '', 'g'); yz public.yozilishlar; eski text; boshqa text; t bigint; y int;
begin
  perform public.sayt_admin(c);
  if length(j) <> 14 then perform public.xato('JSHSHIR noto''g''ri'); end if;
  select * into yz from public.yozilishlar where kod = p ->> 'kod';
  if yz.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if not yz.reestr then perform public.xato('Bu o''quvchi bizda reestr emas — avval o''quvchi kartasida «Reestr» ni belgilang'); end if;
  select string_agg(o.fish, ', ') into boshqa from public.reestr_malumot r join public.oquvchilar o on o.id = r.oquvchi_id where r.jshshir = j and r.oquvchi_id <> yz.oquvchi_id;
  if boshqa is not null then
    -- bitta bola bazada ikki marta (ism biroz farq qiladi): admin tasdiqlasa — birlashtiriladi (JSHSHIR'li yozuv asosiy qoladi)
    if not coalesce((p ->> 'birlashtir')::boolean, false) then
      perform public.xato_kod('Bu JSHSHIR boshqa o''quvchiga yozilgan: ' || boshqa || '. Bitta bola bo''lsa — birlashtirilsinmi?', 'BIRLASHTIR');
    end if;
    perform public.oquvchi_birlashtir((select r.oquvchi_id from public.reestr_malumot r where r.jshshir = j and r.oquvchi_id <> yz.oquvchi_id limit 1),
                                      yz.oquvchi_id, (c ->> 'xodim')::uuid);
    select * into yz from public.yozilishlar where id = yz.id;
  end if;
  select jshshir into eski from public.reestr_malumot where oquvchi_id = yz.oquvchi_id;
  if eski is not null and eski <> j and not coalesce((p ->> 'majbur')::boolean, false) then
    perform public.xato_kod('Bu o''quvchida boshqa JSHSHIR yozilgan (' || eski || '). Almashtirilsinmi?', 'JSHSHIR_BOR');
  end if;
  insert into public.reestr_malumot (oquvchi_id, jshshir) values (yz.oquvchi_id, j) on conflict (oquvchi_id) do update set jshshir = excluded.jshshir;
  if (select count(*) from public.yozilishlar where oquvchi_id = yz.oquvchi_id and reestr) > 1 or coalesce((p ->> 'hammasi')::boolean, true) then
    for t in select distinct togarak_id from public.kelajak_davomat where pinfl = j loop
      insert into public.kelajak_biriktirish (pinfl, togarak_id, yozilish_id, kim) values (j, t, yz.id, (c ->> 'xodim')::uuid)
      on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
    end loop;
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_biriktirish', 'Kelajak edu bolasi biriktirildi', yz.kod, jsonb_build_object('kod', yz.kod));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true, 'kod', yz.kod);
end $$;
