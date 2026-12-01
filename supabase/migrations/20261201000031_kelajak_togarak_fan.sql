-- =====================================================================
--  DOSTON ACADEMY — 31-qism: Kelajak edu — bola bo'yicha har to'garak qaysi bizdagi fanga (ism ustiga bosib tanlanadi).
--  Kelajak'dagi alohida fanlar bizda bitta fan ham, alohida fanlar ham bo'lishi mumkin; bizda yo'q bo'lsa — guruhga qo'shiladi.
--  Yasalgan: supabase/kochirish/yamoq_0031.py
-- =====================================================================
create table public.kelajak_fan_bir (
  pinfl       text   not null,
  togarak_id  bigint not null references public.kelajak_togarak (id),
  yozilish_id int    not null references public.yozilishlar (id),
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  primary key (pinfl, togarak_id)
);
alter table public.kelajak_fan_bir enable row level security;
revoke all on public.kelajak_fan_bir from anon, authenticated;

-- Bola + to'garak bo'yicha (hamma kunlari): umumiy — qatorlarning eng kattasi, kelgan / kelmagan — turli kunlar
create or replace function public.kelajak_tg(m date)
returns table (pinfl text, togarak_id bigint, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, d.togarak_id, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.togarak_id, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2, 3),
       kelm as (select e.pinfl, e.togarak_id, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2, 3 except select * from kel),
       u as (select d.pinfl, d.togarak_id, max(d.umumiy) umumiy from d group by 1, 2)
  select u.pinfl, u.togarak_id, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl and kelm.togarak_id = u.togarak_id),
               u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl and kel.togarak_id = u.togarak_id), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_tg(date) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.kelajak_moslik(m date)
 RETURNS TABLE(pinfl text, togarak_id bigint, kelajak_id bigint, kunlar text, yozilish_id integer, qolda boolean, umumiy integer, keldi integer, kelmadi integer, otilgan integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with d as (select d.*, s.*, public.kelajak_kunlar(d.holatlar) kunlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, r.jshshir,
                     public.kunlar_iso((select g.dars_kunlari from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                         where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)
                                         order by a.boshlanish desc, a.id desc limit 1)) gk
                from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
               where y.reestr and r.jshshir is not null
                 and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id, d.kelajak_id, d.kunlar,
         coalesce((select f.yozilish_id from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id and f.yozilish_id in (select ry.id from ry)),
                  (select b.yozilish_id from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar and b.yozilish_id in (select ry.id from ry)),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl and ry.gk = d.kunlar having count(*) = 1),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1
                      and (select count(distinct d2.kunlar) from d d2 where d2.pinfl = d.pinfl and d2.kunlar <> '') = 1)),
         exists (select 1 from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id)
           or exists (select 1 from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar),
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d where d.kunlar <> ''
$function$;

CREATE OR REPLACE FUNCTION public.sayt_kelajakbir(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); j text := p ->> 'pinfl'; kn text := coalesce(p ->> 'kunlar', ''); yz public.yozilishlar; y int;
begin
  perform public.sayt_admin(c);
  if coalesce(p ->> 'togarak', '') <> '' then   -- to'garak bo'yicha (bola dialogi)
    if coalesce(p ->> 'kod', '') = '' then
      delete from public.kelajak_fan_bir where pinfl = j and togarak_id = (p ->> 'togarak')::bigint;
    else
      select y2.* into yz from public.yozilishlar y2 join public.reestr_malumot r on r.oquvchi_id = y2.oquvchi_id where y2.kod = p ->> 'kod' and r.jshshir = j and y2.reestr;
      if yz.id is null then perform public.xato('Bu o''quvchida bunday reestr fani yo''q'); end if;
      insert into public.kelajak_fan_bir (pinfl, togarak_id, yozilish_id, kim) values (j, (p ->> 'togarak')::bigint, yz.id, (c ->> 'xodim')::uuid)
      on conflict (pinfl, togarak_id) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
    end if;
  elsif coalesce(p ->> 'kod', '') = '' then
    delete from public.kelajak_bir_kun where pinfl = j and kunlar = kn;
  else
    select y2.* into yz from public.yozilishlar y2 join public.reestr_malumot r on r.oquvchi_id = y2.oquvchi_id
     where y2.kod = p ->> 'kod' and r.jshshir = j and y2.reestr;
    if yz.id is null then perform public.xato('Bu o''quvchida bunday reestr fani yo''q'); end if;
    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, kn, yz.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_bir_kun', 'Kelajak fani tanlandi', kn, jsonb_build_object('kod', p ->> 'kod'));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true);
end $function$;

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
  -- boshlanish: berilgan sana yoki Kelajak'dagi shu kunlardagi birinchi dars (oy ichida)
  bosh := coalesce(nullif(p ->> 'sana', '')::date,
                   (select min((x ->> 'k')::date) from public.kelajak_davomat d cross join lateral jsonb_array_elements(d.holatlar) x
                     where d.oy = v_oy and d.pinfl = j and (x ->> 's')::int in (0, 1, 2, 3)
                       and (case when coalesce(p ->> 'togarak', '') <> '' then d.togarak_id = (p ->> 'togarak')::bigint else public.kelajak_kunlar(d.holatlar) = kn end)),
                   v_oy);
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
                     'tg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from public.kelajak_tg(v_oy) g where g.pinfl = d.pinfl and g.togarak_id = d.togarak_id),
                     'tgQolda', (select f.yozilish_id is not null from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id),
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

-- (sayt_kelajakbir / sayt_kelajakqosh / sayt_kelajak ruxsatlari o'zgarmaydi)

