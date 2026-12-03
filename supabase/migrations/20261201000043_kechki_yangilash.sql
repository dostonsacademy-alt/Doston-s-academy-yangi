-- =====================================================================
--  DOSTON ACADEMY — 43-qism: reestr kechki xabari qotib qolmasin
--   • 23:00 da Kelajak edu yangilanmagan bo'lsa, xabar oxirgi ma'lumot bilan ogohlantirish bilan yoziladi (37-qism).
--     Endi keyingi Kelajak edu sinxronida (o'sha kun 19:00 dan keyin) o'sha xabar qayta hisoblanadi:
--     yangi bildirishnoma emas — eskisi almashtiriladi, ogohlantirish olib tashlanadi, «yangilandi» vaqti yoziladi,
--     adminning Telegram'iga yangilangan matn boradi. Faqat oxirgi 7 kun xabarlari.
--   • reestr_kechki(p_kun, p_majbur, p_yangila): p_yangila — almashtiriladigan bildirishnoma id si
-- =====================================================================

drop function if exists public.reestr_kechki(date, boolean);
create or replace function public.reestr_kechki(p_kun date default null, p_majbur boolean default false, p_yangila bigint default null) returns int
language plpgsql security definer set search_path = public as $$
declare
  b date := coalesce(p_kun, public.bugun());
  soat int := coalesce(nullif(current_setting('app.soat', true), '')::int, extract(hour from now() at time zone 'Asia/Tashkent')::int);
  kech int := coalesce(public.soz_son('REESTR_KECHKI_SOAT', 19)::int, 19);
  sinx timestamptz := (select max(vaqt) from public.kelajak_sinx where oy = public.oy_boshi(b));
  jami int; keldi int; kelm jsonb; belg jsonb; ketma jsonb; yetm jsonb; m text; sarl text; ogoh text; yangi text; oy date := public.oy_boshi(b);
  mal jsonb; adm record;
begin
  if p_yangila is null then
    if exists (select 1 from public.bot_ish where kun = b and turi = 'reestr_kechki') then return 0; end if;
    if not p_majbur and soat < kech then return 0; end if;
  end if;
  if b < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then return 0; end if;
  if p_yangila is null then insert into public.bot_ish (kun, turi) values (b, 'reestr_kechki'); end if;

  select count(*), count(*) filter (where r.holat = 2),
         jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak) || public.reestr_qator_holat(r.yozilish_id, oy, b)
                   order by r.vaqt nulls last, r.ism) filter (where r.holat = 1),
         jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak) || public.reestr_qator_holat(r.yozilish_id, oy, b)
                   order by r.vaqt nulls last, r.ism) filter (where r.holat = 0)
    into jami, keldi, kelm, belg from public.reestr_kun(b) r;
  if coalesce(jami, 0) = 0 then   -- bugun reestr darsi yo'q
    if p_yangila is not null then   -- qayta urinmasin: ogohlantirish olib tashlanadi
      update public.bildirishnomalar set malumot = (malumot - 'ogoh') || jsonb_build_object('yangilandi', now(), 'sinx', sinx) where id = p_yangila;
    end if;
    return 0;
  end if;
  select jsonb_agg(public.reestr_qator_json(r.kod, r.ism, r.tel, r.tel2, r.fan, r.guruh, r.vaqt, r.togarak)
                   || jsonb_build_object('soni', r.soni, 'sanalar', r.sanalar) order by r.soni desc, r.ism)
    into ketma from public.reestr_ketma(b) r;
  -- oy oxirigacha qolgan darslarga hammasiga kelsa ham rejani to'ldira olmaydiganlar
  select jsonb_agg(public.reestr_qator_json(i.kod, i.ism, i.tel, i.tel2, i.fan, i.guruh, i.vaqt, null)
                   || jsonb_build_object('keldi', h.keldi, 'reja', h.reja, 'qoldi', h.reja - h.keldi, 'imkon', h.qolgan, 'yetmaydi', h.reja - h.keldi - h.qolgan)
                   order by h.reja - h.keldi - h.qolgan desc, i.ism)
    into yetm from public.reestr_holat(oy, b) h cross join lateral public.reestr_bola(h.pinfl, h.yozilish_id, b) i
   where h.keldi < h.reja and h.keldi + h.qolgan < h.reja
     and exists (select 1 from public.yozilishlar y where y.id = h.yozilish_id and y.holat = 'Faol');

  if (p_majbur or p_yangila is not null) and (sinx is null or (sinx at time zone 'Asia/Tashkent') < b + make_time(kech, 0, 0)) then
    ogoh := 'Kelajak edu kechqurun yangilanmadi (oxirgi: ' || coalesce(to_char(sinx at time zone 'Asia/Tashkent', 'DD.MM HH24:MI'), 'yo''q')
            || ') — ma''lumot to''liq bo''lmasligi mumkin.';
  end if;
  if p_yangila is not null and ogoh is null then
    yangi := 'Yangilandi: Kelajak edu ' || to_char(sinx at time zone 'Asia/Tashkent', 'DD.MM HH24:MI') || ' ma''lumoti bilan qayta hisoblandi.';
  end if;
  sarl := case when kelm is null and belg is null then format('Reestr: bugun hamma keldi — %s / %s (%s)', keldi, jami, to_char(b, 'DD.MM'))
               else format('Reestr: bugun %s ta bola kelmadi (%s)', coalesce(jsonb_array_length(kelm), 0), to_char(b, 'DD.MM')) end;
  if p_yangila is not null then
    sarl := replace(replace(sarl, 'Reestr: bugun', 'Reestr: ' || to_char(b, 'DD.MM') || ' —'), ' (' || to_char(b, 'DD.MM') || ')', '') || ' · yangilandi';
  end if;
  m := concat_ws(E'\n\n',
         ogoh, yangi,
         format('Keldi: %s / %s', keldi, jami),
         'Kelmadi:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(kelm) x),
         'Kelajak edu''da hali belgilanmagan:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(belg) x),
         'Ketma-ket 2 va undan ko''p dars kelmagan:' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(ketma) x),
         'Oylik rejani to''ldira olmaydi (qolgan darslarning hammasiga kelsa ham):' || E'\n' || (select string_agg(public.reestr_qator_matn(x), E'\n') from jsonb_array_elements(yetm) x));
  mal := jsonb_strip_nulls(jsonb_build_object('tur', 'kechki', 'kun', b, 'jami', jami, 'keldi', keldi, 'sinx', sinx, 'ogoh', ogoh,
                                              'yangilandi', case when p_yangila is not null then now() end,
                                              'kelmadi', kelm, 'belgilanmagan', belg, 'ketma', ketma, 'yetmaydi', yetm));
  if p_yangila is null then
    insert into public.bildirishnomalar (turi, sarlavha, matn, havola, malumot) values ('reestr_kechki', sarl, left(m, 3500), '#/kelajak', mal);
  else
    update public.bildirishnomalar set sarlavha = sarl, matn = left(m, 3500), malumot = mal, oqildi = false where id = p_yangila;
    -- yangilash insert emas — «bot» trigger ishlamaydi, Telegram'ga shu yerda
    for adm in select telegram_id from public.xodimlar where rol = 'superadmin' and faol and ochirilgan_vaqt is null and telegram_id is not null loop
      perform public.xabar_qosh(adm.telegram_id, '🔄 ' || sarl || E'\n' || left(m, 3500), 'bildirishnoma');
    end loop;
  end if;
  return 1;
end $$;

-- Sinxrondan keyin: avval ogohlantirish bilan yozilgan kechki xabarlar (shu oy, oxirgi 7 kun, sinxron o'sha kun 19:00 dan keyin) qayta hisoblanadi
create or replace function public.kelajak_sinx_xabar() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record; kech int := coalesce(public.soz_son('REESTR_KECHKI_SOAT', 19)::int, 19);
begin
  begin perform public.kelajak_davomatga(new.oy);
  exception when others then raise warning 'kelajak_davomatga: %', sqlerrm; end;
  for r in select b.id, (b.malumot ->> 'kun')::date kun from public.bildirishnomalar b
            where b.turi = 'reestr_kechki' and b.malumot ? 'ogoh' and b.malumot ? 'kun'
              and public.oy_boshi((b.malumot ->> 'kun')::date) = new.oy
              and (b.malumot ->> 'kun')::date >= public.bugun() - 7
              and (new.vaqt at time zone 'Asia/Tashkent') >= (b.malumot ->> 'kun')::date + make_time(kech, 0, 0)
            order by b.id loop
    begin perform public.reestr_kechki(r.kun, true, r.id);
    exception when others then raise warning 'reestr_kechki yangilash: %', sqlerrm; end;
  end loop;
  if new.oy = public.oy_boshi(public.bugun()) then
    begin perform public.reestr_toldi(null);
    exception when others then raise warning 'reestr_toldi: %', sqlerrm; end;
    begin perform public.reestr_kechki(null, false);
    exception when others then raise warning 'reestr_kechki: %', sqlerrm; end;
  end if;
  return new;
end $$;

revoke execute on function public.reestr_kechki(date, boolean, bigint), public.kelajak_sinx_xabar() from public, anon, authenticated;
