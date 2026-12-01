-- =====================================================================
--  DOSTON ACADEMY — 22-qism: reestr davomati faqat Kelajak edu'dan (KELAJAK_PUL_OYI dan, 2026-12):
--  jurnalda va reestr jadvalida belgilanmaydi (vazifa / test — saytda), reestr hisoboti Kelajak edu sonlaridan,
--  «belgilanmagan dars» faqat oddiy o'quvchilar bo'yicha, «Kelajak edu yangilanmagan» eslatmasi.
--  Yasalgan: supabase/kochirish/yamoq_0022.py
-- =====================================================================

CREATE OR REPLACE FUNCTION public.oy_tahlil(p_oy date, p_guruhlar integer[] DEFAULT NULL::integer[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  ox date := public.oy_oxiri(p_oy); b date := public.bugun(); narx bigint; res jsonb; seriya jsonb; rN int := public.reestr_dars_soni(p_oy); kp boolean := p_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  select r.narx into narx from public.reestr_narx r where r.oydan <= p_oy order by r.oydan desc limit 1;
  narx := coalesce(narx, 0);
  with km as (   -- Kelajak edu (KELAJAK_PUL_OYI dan): yozilish bo'yicha umumiy / kelgan / kelmagan / o'tilgan
    select k.yozilish_id, max(k.umumiy) jami, least(sum(k.keldi), max(k.umumiy)) kel, sum(k.kelmadi) yoq, least(sum(k.otilgan), max(k.umumiy)) otilgan
      from public.kelajak_moslik(p_oy) k where kp and k.yozilish_id is not null group by 1),
  dars as (
    select d.*, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
      from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  gr as (
    select g.id, f.nom fan, g.nom guruh, g.oqituvchi_id,
           count(d.id) jami, count(d.id) filter (where d.otdi) otilgan,
           coalesce(array_agg(public.oy_matn(d.sana) || '-' || to_char(d.sana, 'DD') order by d.sana) filter (where d.otdi), '{}') belgilangan,
           coalesce(array_agg(to_char(d.sana, 'YYYY-MM-DD') order by d.sana) filter (where not d.otdi and d.sana < b
                     and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                                and (not kp or not exists (select 1 from public.yozilishlar yy where yy.id = a.yozilish_id and yy.reestr)))), '{}') belgilanmagan
      from public.guruhlar g join public.fanlar f on f.id = g.fan_id join dars d on d.guruh_id = g.id group by g.id, f.nom, g.nom),
  -- reestr o'quvchilar: har dars bo'yicha holat
  rd as (
    select y.id yid, d.guruh_id, d.sana, d.otdi, gr.jami, v.keldi,
           exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = d.guruh_id and a.boshlanish <= d.sana
                    and (a.tugash is null or a.tugash >= d.sana) and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)) azo
      from public.yozilishlar y
      join public.azolik a0 on a0.yozilish_id = y.id and a0.boshlanish <= ox and (a0.tugash is null or a0.tugash >= p_oy)
      join dars d on d.guruh_id = a0.guruh_id
      join gr on gr.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where y.reestr),
  rt as (
    select yid, guruh_id, max(jami) jami,
           count(*) filter (where keldi) kel,
           count(*) filter (where otdi and azo and not coalesce(keldi, false)) yoq,
           count(*) filter (where not otdi and azo and sana >= b) kelgusi, rN n
      from (select distinct on (yid, guruh_id, sana) * from rd) x where not kp or yid not in (select yozilish_id from km) group by yid, guruh_id
    union all
    select km.yozilish_id, (select a.guruh_id from public.azolik a where a.yozilish_id = km.yozilish_id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= p_oy)
                             order by a.boshlanish desc, a.id desc limit 1),
           km.jami, km.kel, least(km.yoq, km.jami - km.kel), greatest(km.jami - km.otilgan, 0), km.jami from km),
  rs as (
    select rt.*, y.kod, o.fish ism, gr.fan, gr.guruh, coalesce(xx.ism, '') oqt,
           coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.n, 0) w,
           case when rt.kel + rt.yoq > 0 then rt.kel::numeric / (rt.kel + rt.yoq) else 1 end rate
      from rt join public.yozilishlar y on y.id = rt.yid join public.oquvchilar o on o.id = y.oquvchi_id
      join gr on gr.id = rt.guruh_id left join public.xodimlar xx on xx.id = gr.oqituvchi_id
     where rt.kel + rt.yoq + rt.kelgusi > 0),
  rs2 as (select *, round(w * least(kel, n)) ish, round(w * (least(kel + yoq + kelgusi, n) - least(kel + kelgusi, n))) yoqs,
         round(w * least(kel + yoq + kelgusi, n)) maks, round(w * least(kel + kelgusi * rate, n)) prog from rs)
  select jsonb_build_object(
    'guruh', coalesce((select jsonb_object_agg(gr.fan || '|' || gr.guruh, jsonb_build_object('fan', gr.fan, 'guruh', gr.guruh, 'jami', gr.jami, 'otilgan', gr.otilgan,
               'belgilangan', to_jsonb(gr.belgilangan), 'belgilanmagan', to_jsonb(gr.belgilanmagan),
               'r', jsonb_build_object('soni', (select count(*) from rs2 where rs2.guruh_id = gr.id), 'ish', (select coalesce(sum(ish), 0) from rs2 where rs2.guruh_id = gr.id),
                     'yoq', (select coalesce(sum(yoqs), 0) from rs2 where rs2.guruh_id = gr.id), 'maks', (select coalesce(sum(maks), 0) from rs2 where rs2.guruh_id = gr.id),
                     'prog', (select coalesce(sum(prog), 0) from rs2 where rs2.guruh_id = gr.id)))) from gr), '{}'),
    'talaba', coalesce((select jsonb_agg(jsonb_build_object('id', kod, 'ism', ism, 'fan', fan, 'guruh', guruh, 'oqt', oqt, 'kel', least(kel, n), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', n, 'kelajak', kp and yid in (select yozilish_id from km), 'darslar', jami,
               'ish', ish, 'yoqS', yoqs, 'maks', maks, 'prog', prog, 'foiz', case when kel + yoq > 0 then round(rate * 100) end) order by ism) from rs2), '[]'),
    'R', jsonb_build_object('soni', (select count(*) from rs2), 'ish', (select coalesce(sum(ish), 0) from rs2), 'yoq', (select coalesce(sum(yoqs), 0) from rs2),
                            'maks', (select coalesce(sum(maks), 0) from rs2), 'prog', (select coalesce(sum(prog), 0) from rs2)))
  into res;
  -- kunlik chiziq: ishlangan, prognoz (o'sha kungi holat bo'yicha), maksimal
  with rd as (
    select d.sana, d.guruh_id, v.keldi, (select count(*) from public.darslar d2 where d2.guruh_id = d.guruh_id and d2.holat = 'rejada' and d2.sana between p_oy and ox) jami,
           exists (select 1 from public.davomat v2 where v2.dars_id = d.id and v2.keldi) otdi, y.id yid, coalesce(y.reestr_tarif, narx) tn
      from public.darslar d join public.azolik a on a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and y.reestr and (y.holat <> 'Ketgan' or d.sana <= y.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = y.id
     where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  k as (select sana, sum(tn::numeric / rN) filter (where keldi) e, sum(tn::numeric / rN) filter (where otdi and not coalesce(keldi, false)) qq,
               sum(tn::numeric / rN) p from rd group by sana),
  c as (select sana, sum(coalesce(e, 0)) over w e, sum(coalesce(qq, 0)) over w qq, (select sum(p) from k) jp from k window w as (order by sana))
  select coalesce(jsonb_agg(jsonb_build_object('kun', extract(day from sana)::int, 'ish', round(e), 'maks', round(jp),
           'prog', round(e + (jp - e - qq) * case when e + qq > 0 then e / (e + qq) else 1 end)) order by sana), '[]')
    into seriya from c where sana <= b;
  return res || jsonb_build_object('oy', public.oy_matn(p_oy), 'kelajak', kp, 'seriya', case when kp then '[]'::jsonb else seriya end, 'kunlar', extract(day from ox)::int, 'narx', narx);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_jurnal(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh'); oy date; ox date; b date := public.bugun();
  vz jsonb := coalesce(public.soz('VAZN'), '{"davomat":1,"vazifa":1,"test":1}'); r jsonb; kp boolean;
begin
  oy := coalesce(public.oy_sana(p ->> 'oy'),
                 (select max(public.oy_boshi(sana)) from public.darslar where guruh_id = g.id and sana <= b),
                 public.joriy_oy());
  ox := public.oy_oxiri(oy);
  kp := oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');   -- reestr davomati Kelajak edu'dan
  with km as (select k.yozilish_id, least(sum(k.keldi), max(k.umumiy)) kel, max(k.umumiy) jami
                from public.kelajak_moslik(oy) k where kp and k.yozilish_id is not null group by 1),
       dars as (select d.*, public.dars_ochiq(d) ochiq, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
                  from public.darslar d where d.guruh_id = g.id and d.holat = 'rejada' and d.sana between oy and ox),
       tst as (select * from public.testlar where guruh_id = g.id and not bekor and sana between oy and ox),
       yz as (select distinct y.id, y.kod, o.fish, y.reestr, y.holat, y.ketgan_sana
                from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id
               where exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.guruh_id = g.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= oy))
                  or exists (select 1 from public.davomat v join dars d on d.id = v.dars_id where v.yozilish_id = y.id)),
       hujayra as (
         select yz.id yid, d.id did, d.sana, d.ochiq, d.otdi, v.keldi, v.vazifa,
                exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.boshlanish <= d.sana
                         and (a.tugash is null or a.tugash >= d.sana) and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)) azo
           from yz cross join dars d left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id),
       nat as (
         select yz.id yid,
                case when yz.reestr and kp then (select km.kel::numeric / nullif(km.jami, 0) from km where km.yozilish_id = yz.id)
                     when yz.reestr then (select count(*) filter (where keldi)::numeric / nullif((select count(*) from dars), 0) from hujayra h where h.yid = yz.id)
                     else (select count(*) filter (where keldi)::numeric / nullif(count(*) filter (where otdi and (azo or keldi is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) end dav,
                (select count(*) filter (where vazifa)::numeric / nullif(count(*) filter (where otdi and (azo or vazifa is not null)), 0) from hujayra h where h.yid = yz.id and h.otdi) vaz,
                (select sum(tb.ball) / nullif(sum(t.max_ball), 0) from tst t join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id) tes
           from yz),
       nat2 as (select n.*, (coalesce(dav * (vz ->> 'davomat')::numeric, 0) + coalesce(vaz * (vz ->> 'vazifa')::numeric, 0) + coalesce(tes * (vz ->> 'test')::numeric, 0))
                    / nullif((case when dav is null then 0 else (vz ->> 'davomat')::numeric end) + (case when vaz is null then 0 else (vz ->> 'vazifa')::numeric end)
                           + (case when tes is null then 0 else (vz ->> 'test')::numeric end), 0) um from nat n)
  select jsonb_build_object(
    'fan', p ->> 'fan', 'guruh', g.nom, 'oqt', coalesce((select ism from public.xodimlar where id = g.oqituvchi_id), ''),
    'kunlar', (select string_agg((array['Yak','Du','Se','Chor','Pay','Ju','Sha'])[k + 1], ', ' order by (k + 6) % 7) from unnest(g.dars_kunlari) k),
    'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
    'oylar', (select coalesce(jsonb_agg(m order by m), '[]') from (select distinct public.oy_matn(sana) m from public.darslar where guruh_id = g.id and holat = 'rejada') z),
    'bugun', b, 'admin', (c ->> 'admin')::boolean, 'oy', public.oy_matn(oy), 'yopiq', public.oy_yopiqmi(oy), 'kelajak', kp,
    'darslar', coalesce((select jsonb_agg(jsonb_build_object('d', id * 2, 'v', id * 2 + 1, 'sana', sana, 'ochiq', ochiq) order by sana) from dars), '[]'),
    'testlar', coalesce((select jsonb_agg(jsonb_build_object('c', -id, 'nom', coalesce(nom, 'T'), 'max', max_ball, 'izoh', to_char(sana, 'DD.MM.YYYY') || ' — ' || trim_scale(max_ball) || ' ta savol',
                 'ochiq', sana <= b) order by sana, id) from tst), '[]'),
    'natija', '[{"c":1,"nom":"Davomat %"},{"c":2,"nom":"Vazifa %"},{"c":3,"nom":"Test %"},{"c":4,"nom":"Umumiy %"},{"c":5,"nom":"O''sish"}]'::jsonb,
    'qatorlar', coalesce((select jsonb_agg(jsonb_build_object(
        'id', yz.kod, 'ism', yz.fish, 'reestr', yz.reestr,
        'faol', yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null),
        'belgi', case when yz.holat = 'Ketgan' then 'ketgan · ' || to_char(yz.ketgan_sana, 'DD.MM.YYYY')
                      when not exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null) then
                        coalesce((select 'o''tdi → ' || g2.nom || ' (' || to_char(a2.boshlanish, 'DD.MM.YYYY') || ')' from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                   where a2.yozilish_id = yz.id and a2.tugash is null order by a2.boshlanish desc limit 1), 'guruhdan chiqqan')
                      else '' end,
        'D', (select jsonb_agg(case when h.ochiq and (h.azo or h.keldi is not null) then (case when coalesce(h.keldi, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'V', (select jsonb_agg(case when h.ochiq and (h.azo or h.vazifa is not null) then (case when coalesce(h.vazifa, false) then 1 else 0 end) end order by h.sana) from hujayra h where h.yid = yz.id),
        'T', (select coalesce(jsonb_agg(coalesce(to_jsonb(tb.ball), '""'::jsonb) order by t.sana, t.id), '[]') from tst t left join public.test_ballari tb on tb.test_id = t.id and tb.yozilish_id = yz.id),
        'K', case when kp and yz.reestr then coalesce((select jsonb_build_array(km.kel, km.jami) from km where km.yozilish_id = yz.id), '[null,null]'::jsonb) end,
        'N', jsonb_build_array(n.dav, n.vaz, n.tes, n.um, null))
      -- hozir shu guruhda o'qiyotganlar tepada, boshqa guruhga o'tgan / ketganlar oxirida (shu oy tugaguncha)
      order by (yz.holat = 'Faol' and exists (select 1 from public.azolik a where a.yozilish_id = yz.id and a.guruh_id = g.id and a.tugash is null)) desc, yz.fish)
      from yz join nat2 n on n.yid = yz.id), '[]'))
  into r;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_belgila(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); g public.guruhlar := public.sayt_guruh(c, p ->> 'fan', p ->> 'guruh');
  o jsonb; yid int; col bigint; d public.darslar; t public.testlar; soni int := 0; ychk record; kim uuid := (c ->> 'xodim')::uuid;
begin
  for o in select * from jsonb_array_elements(coalesce(p -> 'ozg', '[]')) loop
    select id, holat, ketgan_sana, reestr into ychk from public.yozilishlar where kod = o ->> 'id';
    yid := ychk.id;
    if yid is null then perform public.xato('O''quvchi topilmadi: ' || (o ->> 'id')); end if;
    col := (o ->> 'c')::bigint;
    if col > 0 then
      select * into d from public.darslar where id = col / 2 and guruh_id = g.id;
      if d.id is null then perform public.xato('Dars topilmadi'); end if;
      if not public.dars_ochiq(d) then perform public.xato('Bu dars hali ochilmagan — dars kuni soat 07:00 da ochiladi'); end if;
      if not exists (select 1 from public.azolik a where a.yozilish_id = yid and a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))
         and not exists (select 1 from public.davomat v where v.dars_id = d.id and v.yozilish_id = yid) then
        perform public.xato('O''quvchi o''sha kuni bu guruhda emas');
      end if;
      if col % 2 = 0 and ychk.reestr and d.sana >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then
        perform public.xato('Reestr o''quvchi davomati Kelajak edu''dan olinadi — saytda belgilanmaydi');
      end if;
      if col % 2 = 0 then
        insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = kim, vaqt = now(), manba = 'sayt';
      else
        insert into public.davomat (dars_id, yozilish_id, vazifa, belgilagan) values (d.id, yid, (o ->> 'v')::boolean, kim)
        on conflict (dars_id, yozilish_id) do update set vazifa = excluded.vazifa, belgilagan = kim, vaqt = now(), manba = 'sayt';
      end if;
    else
      select * into t from public.testlar where id = -col and guruh_id = g.id and not bekor;
      if t.id is null then perform public.xato('Test topilmadi'); end if;
      if t.sana > public.bugun() then perform public.xato('Test kuni hali kelmagan'); end if;
      if coalesce(o ->> 'v', '') = '' then
        delete from public.test_ballari where test_id = t.id and yozilish_id = yid;
      else
        if (o ->> 'v')::numeric < 0 or (o ->> 'v')::numeric > t.max_ball then perform public.xato(format('Ball 0 dan %s gacha bo''lsin', t.max_ball)); end if;
        insert into public.test_ballari (test_id, yozilish_id, ball, belgilagan) values (t.id, yid, (o ->> 'v')::numeric, kim)
        on conflict (test_id, yozilish_id) do update set ball = excluded.ball, belgilagan = kim, vaqt = now();
      end if;
    end if;
    soni := soni + 1;
  end loop;
  return jsonb_build_object('soni', soni);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrbelgila(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; y public.yozilishlar; s date; gid int; d public.darslar;
  v_keldi boolean := (p ->> 'keldi')::boolean; h public.oylik_hisob;
begin
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null or not y.reestr then perform public.xato('Reestr o''quvchi topilmadi'); end if;
  begin s := (p ->> 'sana')::date; exception when others then s := null; end;
  if s is null or v_keldi is null then perform public.xato('Sana va holat kerak'); end if;
  if s > public.bugun() then perform public.xato('Kelgusi kunni belgilab bo''lmaydi'); end if;
  if s >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then perform public.xato('Bu oydan reestr davomati Kelajak edu''dan olinadi — saytda belgilanmaydi'); end if;
  if exists (select 1 from public.oy_yopish where oy = public.oy_boshi(s)) then perform public.xato('Bu oy yopilgan — davomatni o''zgartirib bo''lmaydi'); end if;
  if y.holat = 'Ketgan' and s > y.ketgan_sana then perform public.xato('O''quvchi bu kunda ketgan edi'); end if;
  select a.guruh_id into gid from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= s and (a.tugash is null or a.tugash >= s)
   order by a.boshlanish desc, a.id desc limit 1;
  if gid is null then perform public.xato('O''quvchi bu kuni guruhda emas edi'); end if;
  if not adm and not gid = any (public.sayt_guruh_ids(c)) then perform public.xato_kod('Bu guruh sizniki emas', 'RUXSAT'); end if;
  select * into d from public.darslar where guruh_id = gid and sana = s and holat = 'rejada';
  if d.id is null then perform public.xato('Bu kuni guruhda dars yo''q'); end if;
  insert into public.davomat (dars_id, yozilish_id, keldi, belgilagan) values (d.id, y.id, v_keldi, (c ->> 'xodim')::uuid)
  on conflict (dars_id, yozilish_id) do update set keldi = excluded.keldi, belgilagan = excluded.belgilagan, vaqt = now(), manba = 'sayt';
  select * into h from public.oylik_hisob where yozilish_id = y.id and oy = public.oy_boshi(s);
  return jsonb_build_object('kel', h.dav_kel, 'jami', h.dav_jami, 'summa', case when adm then h.summa end);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrjadval(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); ox date; narx bigint; q jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  ox := public.oy_oxiri(v_oy);
  select r.narx into narx from public.reestr_narx r where r.oydan <= v_oy order by r.oydan desc limit 1;
  with yz as (
    select y.id, y.kod, o.fish, y.holat, y.ketgan_sana, f.nom fan, f.tartib, y.reestr_tarif
      from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
      join public.fanlar f on f.id = y.fan_id
     where y.reestr and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
                                  and (adm or a.guruh_id = any (gids)))),
  -- o'quvchi a'zo bo'lgan kunlardagi darslar
  dr as (
    select yz.id yid, d.id dars_id, d.sana, d.guruh_id, v.keldi,
           exists (select 1 from public.davomat w where w.dars_id = d.id and w.keldi) otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada'
                           and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
                           and (yz.holat <> 'Ketgan' or d.sana <= yz.ketgan_sana)
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id)
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', yz.kod, 'ism', yz.fish, 'fan', yz.fan, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'ketgan', yz.holat = 'Ketgan',
      -- kun raqami → [keldi (true/false/null), dars o'tilganmi]
      'k', coalesce((select jsonb_object_agg(extract(day from z.sana)::int::text, jsonb_build_array(z.keldi, z.otildi))
                       from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z), '{}'),
      'kel', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi),
      'jami', coalesce(h.dav_jami, (select count(distinct dars_id) from dr where dr.yid = yz.id)),
      'summa', case when adm then h.summa end, 'tarif', case when adm then coalesce(yz.reestr_tarif, narx) end, 'oz', yz.reestr_tarif is not null) order by yz.tartib, g.nom, yz.fish), '[]')
    into q
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.oylik_hisob h on h.yozilish_id = yz.id and h.oy = v_oy;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', adm, 'bugun', public.bugun(),
    'kunlar', extract(day from ox)::int, 'narx', case when adm then narx end, 'yangiTarif', case when adm then public.soz_son('REESTR_NARX_YANGI', 560000) end,
    'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'kelajak', v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'), 'qatorlar', q);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyyopish(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); b date := public.bugun();
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('joriy', public.oy_matn(public.joriy_oy()), 'oylar', coalesce((
    select jsonb_agg(jsonb_build_object(
      'oy', public.oy_matn(m), 'nom', public.oy_nomi(m), 'joriy', m = public.joriy_oy(),
      'yopiq', y.oy is not null, 'yopdi', coalesce(x.ism, case when y.oy is not null then 'avtomatik' end), 'vaqt', y.vaqt,
      'hisob', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.oy = m),
      'zarar', (select coalesce(sum(h.zarar + h.eski_zarar), 0) from public.oylik_hisob h where h.oy = m),
      'tushgan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.oy = m and t.tolov_id is not null),
      'belgilanmagan', coalesce((select jsonb_agg(jsonb_build_object('fan', z.fan, 'guruh', z.guruh, 'soni', z.n) order by z.fan, z.guruh) from (
          select f.nom fan, g.nom guruh, count(*) n
            from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
           where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m) and d.sana < b
             and not exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)
             and exists (select 1 from public.azolik a where a.guruh_id = d.guruh_id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana)
                          and (m < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') or not exists (select 1 from public.yozilishlar yy where yy.id = a.yozilish_id and yy.reestr)))
           group by f.nom, g.nom) z), '[]'),
      'kelajakSinx', (select max(s.vaqt) from public.kelajak_sinx s where s.oy = m),
      'narxsiz', (select count(*) from public.oylik_hisob h join public.yozilishlar yz on yz.id = h.yozilish_id
                   where h.oy = m and h.guruh_id is not null and not yz.reestr
                     and not exists (select 1 from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= m and n.narx > 0)))
      order by m desc)
    from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') g(mm)
    cross join lateral (select g.mm::date m) mm
    left join public.oy_yopish y on y.oy = mm.m
    left join public.xodimlar x on x.id = y.yopdi), '[]'));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_bosh(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := least(coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()), public.joriy_oy()); b date := public.bugun(); v_tahlil jsonb; r jsonb; diq jsonb := '[]';
begin
  v_tahlil := public.oy_tahlil(v_oy, case when adm then null else gids end);
  -- belgilanmagan darslar
  select coalesce(jsonb_agg(jsonb_build_object('tur', 'davomat', 'sarl', format('%s · %s: %s ta dars belgilanmagan', v ->> 'guruh', v ->> 'fan', jsonb_array_length(v -> 'belgilanmagan')),
           'matn', 'Sanalar: ' || (select string_agg(to_char(x::date, 'DD.MM'), ', ') from jsonb_array_elements_text(v -> 'belgilanmagan') x) || '. Reestr o''quvchilari puli shu darslarga bog''liq.',
           'havola', '#/jurnal/' || (v ->> 'fan') || '/' || (v ->> 'guruh'))), '[]')
    into diq from jsonb_each(v_tahlil -> 'guruh') e(k, v) where jsonb_array_length(v -> 'belgilanmagan') > 0;
  if adm then
    diq := coalesce((select jsonb_agg(jsonb_build_object('tur', 'oy', 'sarl', public.oy_nomi(m::date) || ' oyi hali yopilmagan',
             'matn', 'Oy yopilsa — shu oy davomati, testlari, narxlari va guruh o''zgarishlari muzlatiladi, summalar boshqa o''zgarmaydi '
                     || '(kech kelgan to''lovlar baribir shu oy qarziga tushadi). Avval tekshiring, keyin yoping.',
             'havola', '#/oyyopish?oy=' || public.oy_matn(m::date)) order by m)
           from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy() - interval '1 month', interval '1 month') m
          where not exists (select 1 from public.oy_yopish y where y.oy = m::date)), '[]') || diq;
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'jshshir', 'sarl', count(*) || ' ta reestr o''quvchining JSHSHIR yozilmagan',
             'matn', 'Kelajak edu davomati JSHSHIR orqali topiladi: ' || string_agg(t.ism, ', '), 'havola', '#/oquvchilar?f=jshshirsiz'))
           from public.talaba_v t where t.reestr and not t.ketgan
            and not exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null) having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'kelajak',
             'sarl', case when s.v is null then 'Kelajak edu hali yangilanmagan' else 'Kelajak edu ' || (public.bugun() - (s.v at time zone 'Asia/Tashkent')::date) || ' kundan beri yangilanmagan' end,
             'matn', 'Reestr davomati va puli Kelajak edu''dan olinadi. Kompyuterda kelajak.uzedu.uz ga kiring — kengaytma o''zi yangilaydi.', 'havola', '#/kelajak'))
           from (select max(vaqt) v from public.kelajak_sinx) s
          where exists (select 1 from public.kelajak_kalit where faol) and (s.v is null or s.v < now() - interval '3 days')), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'guruh', 'sarl', g.nom || ' · ' || f.nom || ': o''qituvchi biriktirilmagan', 'matn', '', 'havola', '#/guruhlar'))
                              from public.guruhlar g join public.fanlar f on f.id = g.fan_id where g.oqituvchi_id is null and g.holat = 'Faol'), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'narx', 'sarl', count(*) || ' ta o''quvchining oylik narxi yozilmagan',
                              'matn', string_agg(t.ism, ', ') || ' — pul 0 hisoblanyapti', 'havola', '#/oquvchilar?f=narxsiz'))
                              from public.talaba_v t where not t.ketgan and not t.reestr
                               and coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= v_oy order by n.oydan desc limit 1), 0) = 0
                              having count(*) > 0), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta ulanish so''rovi kutilmoqda', 'matn', 'O''qituvchi / ota-ona Mini App orqali ulanmoqchi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda') z having count(*) > 0), '[]');
  end if;
  with tl as (select * from public.talaba_v where adm or guruh_id = any (gids)),
       faol as (select * from tl where not ketgan)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'yopiq', public.oy_yopiqmi(v_oy), 'bugun', b, 'faol', (select count(*) from faol),
    'fanSoni', coalesce((select jsonb_object_agg(fan, n) from (select fan, count(*) n from faol group by fan) z), '{}'),
    'yangi', (select count(*) from tl where qosh >= v_oy and qosh > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)), 'ketdi', (select count(*) from tl where ketgan and ketgan_sana >= v_oy),
    'guruhSoni', (select count(*) from public.guruhlar where holat = 'Faol' and (adm or id = any (gids))),
    'bugungi', coalesce((select jsonb_agg(jsonb_build_object('fan', f.nom, 'guruh', g.nom, 'oqt', coalesce(x.ism, ''), 'vaqt', coalesce(to_char(g.dars_vaqti, 'HH24:MI'), ''),
                 'soni', (select count(*) from faol where faol.guruh_id = g.id),
                 'belgilandi', exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi)) order by g.dars_vaqti)
               from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id left join public.xodimlar x on x.id = g.oqituvchi_id
              where d.sana = b and d.holat = 'rejada' and (adm or g.id = any (gids))), '[]'),
    'diqqat', diq, 'yangilandi', now())
  into r;
  if adm then
    r := r || jsonb_build_object('reestr', (v_tahlil -> 'R') || jsonb_build_object('oy', public.oy_matn(v_oy)));
    with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
         tq as (select t.*, tl.sana, tl.usul from public.tolov_taqsimot t join public.tolovlar tl on tl.id = t.tolov_id where not tl.bekor),
         kassa as (select sana, usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by 1, 2),
         qd as (select * from public.talaba_v where qarz > 0 and not reestr and not ketgan)
    select r || jsonb_build_object(
      'moliya', jsonb_build_object(
          'kutilma', (select coalesce(sum(summa - zarar), 0) from h),
          'tolandi', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
          'kassa', (select coalesce(sum(s), 0) from kassa),
          'eski', (select coalesce(sum(summa), 0) from tq where oy is null and not avans and sana between v_oy and public.oy_oxiri(v_oy)),
          'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy),
          'ulush', (select coalesce(sum(ulush), 0) from public.tolov_taqsimot where ulush_oyi = v_oy)),
      'qarzdor', jsonb_build_object('soni', (select count(*) from qd), 'summa', (select coalesce(sum(qarz), 0) from qd)),
      'bugunKassa', coalesce((select jsonb_object_agg(usul, s) from kassa where sana = b), '{}'),
      'kunlikKassa', (select jsonb_agg(coalesce((select sum(s) from kassa where kassa.sana = d::date), 0) order by d) from generate_series(v_oy, public.oy_oxiri(v_oy), interval '1 day') d),
      'haftaKassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between b - 6 and b),
      'oqtBerish', (select coalesce(sum((public.ledger(x.id) -> -1 ->> 'qoldiq')::bigint), 0) from public.xodimlar x
                     where exists (select 1 from public.tolov_taqsimot t where t.oqituvchi_id = x.id) or exists (select 1 from public.oyliklar o where o.oqituvchi_id = x.id)),
      'qarzGuruh', coalesce((select jsonb_agg(z order by (z ->> 'summa')::bigint desc) from (
                     select jsonb_build_object('fan', fan, 'guruh', guruh, 'oqt', oqt, 'soni', count(*), 'summa', sum(qarz)) z from qd group by fan, guruh, oqt order by sum(qarz) desc limit 6) q), '[]'))
    into r;
  else
    select r || jsonb_build_object(
      'reestr', jsonb_build_object('oy', public.oy_matn(v_oy), 'soni', jsonb_array_length(v_tahlil -> 'talaba'),
                 'foiz', (select round(avg((t ->> 'foiz')::numeric)) from jsonb_array_elements(v_tahlil -> 'talaba') t where t ->> 'foiz' is not null)),
      'oqtHisob', (select l from jsonb_array_elements(public.ledger((c ->> 'oqt')::uuid)) l where l ->> 'oy' = public.oy_matn(v_oy)),
      'qarzSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz > 0),
      'toladiSoni', (select count(*) from public.talaba_v where guruh_id = any (gids) and not ketgan and not reestr and qarz <= 0))
    into r;
  end if;
  return r;
end $function$;

