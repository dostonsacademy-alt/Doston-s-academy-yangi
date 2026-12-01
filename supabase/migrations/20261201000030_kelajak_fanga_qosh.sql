-- =====================================================================
--  DOSTON ACADEMY — 30-qism: Kelajak edu'dagi fan bizda yo'q bo'lsa — «Fanga qo'shish»:
--  admin fanni tanlaydi → bola shu fanga reestr bo'lib yoziladi, dars kunlari mos guruhga avtomatik qo'shiladi
--  (boshlanish — Kelajak'dagi birinchi dars kuni), tarif — bolaning boshqa reestr fanidagi bilan bir xil; bola bizda yo'q bo'lsa — yangi o'quvchi.
-- =====================================================================
create or replace function public.sayt_kelajakqosh(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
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
  -- boshlanish: berilgan sana yoki Kelajak'dagi shu kunlardagi birinchi dars (oy ichida)
  bosh := coalesce(nullif(p ->> 'sana', '')::date,
                   (select min((x ->> 'k')::date) from public.kelajak_davomat d cross join lateral jsonb_array_elements(d.holatlar) x
                     where d.oy = v_oy and d.pinfl = j and public.kelajak_kunlar(d.holatlar) = kn and (x ->> 's')::int in (0, 1, 2, 3)),
                   v_oy);
  perform pg_advisory_xact_lock(hashtext('kod_' || f.id));
  select f.id_harf || '-' || (coalesce(max(nullif(regexp_replace(kod, '\D', '', 'g'), '')::int), 1000) + 1) into v_kod from public.yozilishlar where fan_id = f.id;
  insert into public.yozilishlar (oquvchi_id, fan_id, kod, reestr, qoshilgan) values (oid, f.id, v_kod, true, bosh) returning * into y;
  -- tarif: bolaning boshqa reestr fanidagi bilan bir xil (bo'lsa)
  select * into boshqa from public.yozilishlar where oquvchi_id = oid and reestr and id <> y.id order by id limit 1;
  if boshqa.id is not null then update public.yozilishlar set reestr_tarif = boshqa.reestr_tarif where id = y.id; end if;
  insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, bosh);
  if kn <> '' then
    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, y.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'yozilishlar', 'Kelajak edu''dan fanga qo''shildi', v_kod, jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'boshlanish', bosh, 'kunlar', kn));
  perform public.hisobla(y.id);
  return jsonb_build_object('kod', v_kod, 'fan', f.nom, 'guruh', g.nom, 'boshlanish', bosh);
end $$;
revoke execute on function public.sayt_kelajakqosh(jsonb) from public, anon;
grant execute on function public.sayt_kelajakqosh(jsonb) to authenticated;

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
    -- «Fanga qo'shish» uchun: faol guruhlar (fan, dars kunlari ISO)
    'guruhlarK', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom, 'fan', g.fan_id, 'kunlar', public.kunlar_iso(g.dars_kunlari),
                   'oqt', coalesce((select x.ism from public.xodimlar x where x.id = g.oqituvchi_id), '')) order by g.nom), '[]') from public.guruhlar g where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'fan', t.fan_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda, 'kunlar', k.kunlar,
                     'kg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_guruh(v_oy) g where g.pinfl = d.pinfl and g.kunlar = k.kunlar),
                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom,
                                     'guruh', (select g2.nom || ' · ' || public.kunlar_matn(g2.dars_kunlari) from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                                where a2.yozilish_id = y2.id and a2.tugash is null order by a2.boshlanish desc limit 1)) order by f2.tartib), '[]')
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

