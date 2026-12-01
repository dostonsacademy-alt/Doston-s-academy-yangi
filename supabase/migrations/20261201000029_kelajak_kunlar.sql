-- =====================================================================
--  DOSTON ACADEMY — 29-qism: Kelajak edu — fan dars kunlari bo'yicha (to'garak nomi muhim emas).
--  Kelajak edu bir fanni 2–3 to'garak qatorida yuritadi, bir kunni ikki to'garakda yozadi; lekin har fanning o'z dars kunlari bor
--  (masalan ingliz tili Du-Chor-Ju, matematika Se-Pay-Sha). Shuning uchun moslash: bola (JSHSHIR) + dars kunlari → bizdagi reestr fani.
--  Yasalgan: supabase/kochirish/yamoq_0029.py
-- =====================================================================
-- Kelajak qatorining dars kunlari (ISO: 1 Du … 7 Ya), masalan '135'
create or replace function public.kelajak_kunlar(h jsonb) returns text
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j)
  select coalesce(string_agg(distinct extract(isodow from (x ->> 'k')::date)::text, '' order by extract(isodow from (x ->> 'k')::date)::text), '')
    from jsonb_array_elements(coalesce(h, '[]')) x, k
   where (x ->> 's')::int in (select jsonb_array_elements_text(j -> 'keldi')::int union select jsonb_array_elements_text(j -> 'kelmadi')::int
                              union select jsonb_array_elements_text(j -> 'rejada')::int)
$$;
-- guruh dars kunlari (0 Ya … 6 Sha) → ISO matn ('135')
create or replace function public.kunlar_iso(k smallint[]) returns text
language sql immutable set search_path = public as $$
  select coalesce(string_agg(distinct (case when x = 0 then 7 else x end)::text, '' order by (case when x = 0 then 7 else x end)::text), '') from unnest(k) x
$$;

-- Qo'lda: bola + dars kunlari → bizdagi reestr yozilish
create table public.kelajak_bir_kun (
  pinfl       text not null,
  kunlar      text not null,
  yozilish_id int  not null references public.yozilishlar (id),
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  primary key (pinfl, kunlar)
);
alter table public.kelajak_bir_kun enable row level security;
revoke all on public.kelajak_bir_kun from anon, authenticated;

-- Moslash: 1) qo'lda (bola + kunlar); 2) bolaning guruhi shu kunlarda dars qiladigan yagona reestr fani;
--          3) bolaning bitta reestr fani va Kelajak'da bitta kunlar to'plami bo'lsa — o'sha
drop function public.kelajak_moslik(date);
create function public.kelajak_moslik(m date)
returns table (pinfl text, togarak_id bigint, kelajak_id bigint, kunlar text, yozilish_id int, qolda boolean, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with d as (select d.*, s.*, public.kelajak_kunlar(d.holatlar) kunlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, r.jshshir,
                     public.kunlar_iso((select g.dars_kunlari from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                         where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)
                                         order by a.boshlanish desc, a.id desc limit 1)) gk
                from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
               where y.reestr and r.jshshir is not null
                 and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id, d.kelajak_id, d.kunlar,
         coalesce((select b.yozilish_id from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar and b.yozilish_id in (select ry.id from ry)),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl and ry.gk = d.kunlar having count(*) = 1),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1
                      and (select count(distinct d2.kunlar) from d d2 where d2.pinfl = d.pinfl and d2.kunlar <> '') = 1)),
         exists (select 1 from public.kelajak_bir_kun b where b.pinfl = d.pinfl and b.kunlar = d.kunlar),
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d where d.kunlar <> ''
$$;
revoke execute on function public.kelajak_moslik(date) from public, anon, authenticated;

-- Bola + dars kunlari bo'yicha: umumiy (qatorlarning eng kattasi), kelgan / kelmagan (turli kunlar)
create or replace function public.kelajak_guruh(m date)
returns table (pinfl text, kunlar text, umumiy int, keldi int, kelmadi int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       d as (select d.pinfl, public.kelajak_kunlar(d.holatlar) kunlar, s.umumiy, d.holatlar from public.kelajak_davomat d cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       e as (select d.pinfl, d.kunlar, (x ->> 's')::int s, x ->> 'k' kun from d cross join lateral jsonb_array_elements(d.holatlar) x),
       kel as (select e.pinfl, e.kunlar, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k) group by 1, 2, 3),
       kelm as (select e.pinfl, e.kunlar, e.kun from e where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k) group by 1, 2, 3 except select * from kel),
       u as (select d.pinfl, d.kunlar, max(d.umumiy) umumiy from d where d.kunlar <> '' group by 1, 2)
  select u.pinfl, u.kunlar, u.umumiy,
         least((select count(*) from kel where kel.pinfl = u.pinfl and kel.kunlar = u.kunlar), u.umumiy)::int,
         least((select count(*) from kelm where kelm.pinfl = u.pinfl and kelm.kunlar = u.kunlar),
               u.umumiy - least((select count(*) from kel where kel.pinfl = u.pinfl and kel.kunlar = u.kunlar), u.umumiy))::int
    from u
$$;
revoke execute on function public.kelajak_guruh(date) from public, anon, authenticated;

-- Qo'lda tanlash: bola (JSHSHIR) + dars kunlari → bizdagi reestr fani (kod bo'sh — avtomatik)
create or replace function public.sayt_kelajakbir(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); j text := p ->> 'pinfl'; kn text := coalesce(p ->> 'kunlar', ''); yz public.yozilishlar; y int;
begin
  perform public.sayt_admin(c);
  if coalesce(p ->> 'kod', '') = '' then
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
end $$;

CREATE OR REPLACE FUNCTION public.sayt_kelajakulash(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  -- faqat shu dars kunlaridagi fan (bolaning boshqa kunlardagi fani — alohida tanlanadi)
  if coalesce(p ->> 'kunlar', '') <> '' then
    insert into public.kelajak_bir_kun (pinfl, kunlar, yozilish_id, kim) values (j, p ->> 'kunlar', yz.id, (c ->> 'xodim')::uuid)
    on conflict (pinfl, kunlar) do update set yozilish_id = excluded.yozilish_id, kim = excluded.kim, vaqt = now();
  end if;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_biriktirish', 'Kelajak edu bolasi biriktirildi', yz.kod, jsonb_build_object('kod', yz.kod));
  for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  return jsonb_build_object('ok', true, 'kod', yz.kod);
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

revoke execute on function public.sayt_kelajakbir(jsonb) from public, anon;
grant execute on function public.sayt_kelajakbir(jsonb) to authenticated;

