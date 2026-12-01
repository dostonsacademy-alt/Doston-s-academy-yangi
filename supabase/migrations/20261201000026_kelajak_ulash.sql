-- =====================================================================
--  DOSTON ACADEMY — 26-qism: Kelajak edu — har qator alohida (tartib raqami bilan); JSHSHIRsiz qatorni bizdagi o'quvchiga biriktirish.
--  Yasalgan: supabase/kochirish/yamoq_0026.py
-- =====================================================================
-- Shaxs (JSHSHIR) bo'yicha: umumiy — qatorlarning eng kattasi, kelgan / kelmagan — turli kunlar
create or replace function public.kelajak_pinfl(m date)
returns table (pinfl text, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2),
       kelm as (select e.pinfl, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2
                except select * from kel),
       u as (select d.pinfl, max(d.umumiy) umumiy from d group by 1)
  select u.pinfl, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl), u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_pinfl(date) from public, anon, authenticated;

-- Kelajak edu'dagi bolani (JSHSHIR) bizdagi reestr o'quvchi + fanga biriktirish: JSHSHIR yoziladi; bolaning bizda ikki reestr fani bo'lsa —
-- uning hamma to'garaklari tanlangan fanga (Kelajak edu bir kunni ikki to'garakda yozadi — bizda bitta fan bo'lishi mumkin)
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
  if boshqa is not null then perform public.xato('Bu JSHSHIR boshqa o''quvchiga yozilgan: ' || boshqa); end if;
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
revoke execute on function public.sayt_kelajakulash(jsonb) from public, anon;
grant execute on function public.sayt_kelajakulash(jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.kelajak_yukla(p_kalit text, p_oy text, p_items jsonb, p_token_tugash timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  -- har qator alohida: items[].id — o'quvchi raqami (bir o'quvchining hamma qatorida bir xil), shuning uchun kalit — qator tartibi
  select m, regexp_replace(i ->> 'pinfl', '\D', '', 'g'), (i ->> 'extraActivityId')::bigint, tartib, i ->> 'fullName',
         coalesce((select jsonb_agg(jsonb_build_object('s', (x ->> 'attendanceStatus')::int, 'k', left(x ->> 'markedAt', 10)) order by x ->> 'markedAt')
                     from jsonb_array_elements(coalesce(i -> 'dayAttendanceDTOs', '[]')) x), '[]')
    from jsonb_array_elements(p_items) with ordinality q(i, tartib)
   where coalesce(regexp_replace(i ->> 'pinfl', '\D', '', 'g'), '') <> '' and i ->> 'extraActivityId' is not null;
  get diagnostics n = row_count;

  if m >= pul then for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop; end if;
  insert into public.kelajak_sinx (oy, soni, token_tugash) values (m, n, p_token_tugash);
  return jsonb_build_object('oy', public.oy_matn(m), 'soni', n, 'pul', m >= pul,
                            'moslandi', (select count(*) from public.kelajak_moslik(m) k where k.yozilish_id is not null));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_kelajak(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy());
        pul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
        tarif bigint := (select narx from public.reestr_narx where oydan <= v_oy order by oydan desc limit 1);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy),
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'fanlar', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom) order by f.tartib, f.id), '[]') from public.fanlar f where f.faol),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'fan', t.fan_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda,
                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom) order by f2.tartib), '[]')
                                   from public.reestr_malumot r2 join public.yozilishlar y2 on y2.oquvchi_id = r2.oquvchi_id and y2.reestr and y2.holat = 'Faol'
                                   join public.fanlar f2 on f2.id = y2.fan_id where r2.jshshir = d.pinfl), 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'fan', (select nom from public.fanlar where id = y.fan_id), 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', (select case when k2.umumiy = 0 then null when k2.keldi >= k2.umumiy then coalesce(y.reestr_tarif, tarif)
                                          else public.yaxlit(coalesce(y.reestr_tarif, tarif)::numeric * k2.keldi / k2.umumiy, public.soz_son('REESTR_YAXLITLASH', 1000)) end
                                       from public.kelajak_yozilish(v_oy) k2 where k2.yozilish_id = y.id),
                     -- yozilish bo'yicha (turli kunlar bir martadan): birlashgan qator uchun
                     'shaxs', (select jsonb_build_object('umumiy', s.umumiy, 'keldi', s.keldi, 'kelmadi', s.kelmadi) from public.kelajak_pinfl(v_oy) s where s.pinfl = d.pinfl),
                     'yoz', (select jsonb_build_object('umumiy', k3.umumiy, 'keldi', k3.keldi, 'kelmadi', k3.kelmadi) from public.kelajak_yozilish(v_oy) k3 where k3.yozilish_id = y.id),
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'fan' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join public.kelajak_moslik(v_oy) k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id and k.kelajak_id = d.kelajak_id
                   left join public.yozilishlar y on y.id = k.yozilish_id left join public.oquvchilar o on o.id = y.oquvchi_id
                   left join public.oylik_hisob h on h.yozilish_id = y.id and h.oy = v_oy
                  where d.oy = v_oy),
    -- bizda reestr, lekin Kelajak edu'da topilmadi
    -- biriktirish uchun: bizdagi faol reestr o'quvchilar
    'nomzodlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                   from public.talaba_v t where t.reestr and not t.ketgan),
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and not exists (select 1 from public.kelajak_moslik(v_oy) k where k.yozilish_id = t.id)));
end $function$;

