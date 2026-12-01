-- ================================================================ Kengaytma → baza
-- Kengaytma (anon kalit bilan) chaqiradi; ruxsat — saytda olingan sinxron kaliti (bazada faqat xeshi saqlanadi)
create or replace function public.kelajak_yukla(p_kalit text, p_oy text, p_items jsonb, p_token_tugash timestamptz default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare m date := public.oy_sana(p_oy); n int := 0; y int;
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if not exists (select 1 from public.kelajak_kalit where faol and xesh = encode(extensions.digest(coalesce(p_kalit, ''), 'sha256'), 'hex')) then
    perform public.xato_kod('Kalit noto''g''ri yoki eskirgan — saytdagi «Kelajak edu» sahifasidan yangi kalit oling', 'KALIT');
  end if;
  if m is null or m < coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()) or m > public.joriy_oy() then
    return jsonb_build_object('oy', p_oy, 'otkazildi', 'bu oy kerak emas');
  end if;
  if public.oy_yopiqmi(m) then return jsonb_build_object('oy', public.oy_matn(m), 'otkazildi', 'oy yopilgan — o''zgarmaydi'); end if;
  if jsonb_typeof(p_items) is distinct from 'array' then perform public.xato('Ma''lumot noto''g''ri'); end if;

  insert into public.kelajak_togarak as t (id, nom, yonalish, turi)
  select distinct on ((i ->> 'extraActivityId')::bigint) (i ->> 'extraActivityId')::bigint, coalesce(i ->> 'extraActivityName', '?'), i ->> 'spStudyFieldName', i ->> 'spExtraActivityName'
    from jsonb_array_elements(p_items) i where i ->> 'extraActivityId' is not null
  on conflict (id) do update set nom = excluded.nom, yonalish = excluded.yonalish, turi = excluded.turi, oxirgi = now();

  delete from public.kelajak_davomat where oy = m;
  insert into public.kelajak_davomat (oy, pinfl, togarak_id, kelajak_id, fish, holatlar)
  select distinct on (regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint)
         m, regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint, (i ->> 'id')::bigint, i ->> 'fullName',
         coalesce((select jsonb_agg(jsonb_build_object('s', (x ->> 'attendanceStatus')::int, 'k', left(x ->> 'markedAt', 10)) order by x ->> 'markedAt')
                     from jsonb_array_elements(coalesce(i -> 'dayAttendanceDTOs', '[]')) x), '[]')
    from jsonb_array_elements(p_items) i
   where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  get diagnostics n = row_count;

  if m >= pul then for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop; end if;
  insert into public.kelajak_sinx (oy, soni, token_tugash) values (m, n, p_token_tugash);
  return jsonb_build_object('oy', public.oy_matn(m), 'soni', n, 'pul', m >= pul,
                            'moslandi', (select count(*) from public.kelajak_moslik(m) k where k.yozilish_id is not null));
end $$;

-- ================================================================ Sayt: «Kelajak edu» sahifasi (admin)
create or replace function public.sayt_kelajak(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
        tarif bigint := (select narx from public.reestr_narx where oydan <= v_oy order by oydan desc limit 1);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy),
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'guruhlar', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom || ' · ' || f.nom) order by f.tartib, g.nom), '[]')
                   from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'guruh', t.guruh_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'togarak', t.nom, 'togarakId', t.id, 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', case when y.id is null or k.umumiy = 0 then null when k.keldi >= k.umumiy then coalesce(y.reestr_tarif, tarif)
                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k.keldi / k.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end,
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'togarak' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id
                   left join public.yozilishlar y on y.id = k.yozilish_id left join public.oquvchilar o on o.id = y.oquvchi_id
                   left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = v_oy
                  where d.oy = v_oy),
    -- bizda reestr, lekin Kelajak edu'da topilmadi
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and not exists (select 1 from public.kelajak_moslik(v_oy) k where k.yozilish_id = t.id)));
end $$;

-- Yangi sinxron kaliti (eskisi bekor bo'ladi). Kalit faqat bir marta ko'rsatiladi.
create or replace function public.sayt_kelajakkalit(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); k text := encode(extensions.gen_random_bytes(18), 'hex');
begin
  perform public.sayt_admin(c);
  update public.kelajak_kalit set faol = false where faol;
  insert into public.kelajak_kalit (xesh, yaratdi) values (encode(extensions.digest(k, 'sha256'), 'hex'), (c ->> 'xodim')::uuid);
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id) values ((c ->> 'xodim')::uuid, 'kelajak_kalit', 'Yangi kalit', null);
  return jsonb_build_object('kalit', k);
end $$;

-- To'garakni bizdagi guruhga biriktirish (guruh bo'sh — biriktirilmagan)
create or replace function public.sayt_kelajakmos(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); t public.kelajak_togarak; g int := nullif(p ->> 'guruh', '')::int; y int;
begin
  perform public.sayt_admin(c);
  select * into t from public.kelajak_togarak where id = (p ->> 'togarak')::bigint;
  if t.id is null then perform public.xato('To''garak topilmadi'); end if;
  if g is not null and not exists (select 1 from public.guruhlar where id = g) then perform public.xato('Guruh topilmadi'); end if;
  update public.kelajak_togarak set guruh_id = g where id = t.id;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_togarak', 'Guruhga biriktirildi', t.id::text, jsonb_build_object('guruh_id', t.guruh_id), jsonb_build_object('guruh_id', g, 'nom', t.nom));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $$;

grant execute on function public.kelajak_yukla(text, text, jsonb, timestamptz) to anon, authenticated;
revoke execute on function public.kelajak_yukla(text, text, jsonb, timestamptz) from public;
do $$ declare f text; begin
  foreach f in array array['public.sayt_kelajak(jsonb)', 'public.sayt_kelajakkalit(jsonb)', 'public.sayt_kelajakmos(jsonb)'] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
