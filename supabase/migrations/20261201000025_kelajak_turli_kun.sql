-- =====================================================================
--  DOSTON ACADEMY — 25-qism: Kelajak edu — kelgan kunlar o'quvchi + fan bo'yicha bir martadan (turli sanalar).
--  Kelajak edu bir kunni ikki to'garakda bir vaqtda yozadi (noyabr: 183 ta kelgan kunning 159 tasi takror) —
--  qatorlar qo'shilsa ikki barobar chiqardi. Yasalgan: supabase/kochirish/yamoq_0025.py
-- =====================================================================
create or replace function public.kelajak_yozilish(m date)
returns table (yozilish_id int, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with k as (select coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}') j),
       r as (select km.yozilish_id, km.umumiy, d.holatlar from public.kelajak_moslik(m) km
               join public.kelajak_davomat d on d.oy = m and d.pinfl = km.pinfl and d.togarak_id = km.togarak_id and d.kelajak_id = km.kelajak_id
              where km.yozilish_id is not null),
       e as (select r.yozilish_id, (x ->> 's')::int s, x ->> 'k' kun from r cross join lateral jsonb_array_elements(r.holatlar) x),
       kun as (select e.yozilish_id,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k)) kel,
                      count(distinct e.kun) filter (where e.s in (select jsonb_array_elements_text(j -> 'kelmadi')::int from k)
                                                      and not exists (select 1 from e e2 where e2.yozilish_id = e.yozilish_id and e2.kun = e.kun
                                                                       and e2.s in (select jsonb_array_elements_text(j -> 'keldi')::int from k))) kelm
                 from e group by 1),
       u as (select r.yozilish_id, max(r.umumiy) umumiy from r group by 1)
  select u.yozilish_id, u.umumiy, least(coalesce(kun.kel, 0), u.umumiy)::int,
         least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy))::int,
         (least(coalesce(kun.kel, 0), u.umumiy) + least(coalesce(kun.kelm, 0), u.umumiy - least(coalesce(kun.kel, 0), u.umumiy)))::int
    from u left join kun on kun.yozilish_id = u.yozilish_id
$$;
revoke execute on function public.kelajak_yozilish(date) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.hisobla(p_y integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  y public.yozilishlar;
  bosh date := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01');
  joriy date := public.joriy_oy();
  kelgusi date := (public.joriy_oy() + interval '1 month')::date;
  yC numeric := public.soz_son('CHEGIRMA_YAXLITLASH', 10000);
  yP numeric := public.soz_son('PROPORSIYA_YAXLITLASH', 10000);
  yR numeric := public.soz_son('REESTR_YAXLITLASH', 1000);
  yU numeric := public.soz_son('ULUSH_YAXLITLASH', 1000);
  rN int; kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); ke int; kj int;
  m date; mox date; ket_oy date; asosiy int; qator public.oylik_hisob;
  asos bigint; cheg numeric; sof numeric; v_summa bigint; hA smallint[]; jami int; bor int; kel int; rnarx bigint; roo numeric;
  -- FIFO "savat": 1-element — eski qarz
  b_oy date[]; b_q bigint[]; b_oqt uuid[]; b_reestr boolean := false; n int; i int;
  t record; qoldi bigint; ol bigint; pOy date; kOy date; z_sana date; ulushli boolean; s bigint;
  tolangan bigint := 0; avans bigint := 0; avto bigint := 0; z_jami bigint; zq bigint; x bigint; qarz bigint;
begin
  select * into y from public.yozilishlar where id = p_y;
  if y.id is null then return; end if;
  b_reestr := y.reestr;

  -- Ketgan oyi: oxirgi "ketdi" sanasi (a'zolik yoki yozilish)
  select public.oy_boshi(max(d)) into ket_oy from (
    select a.tugash d from public.azolik a where a.yozilish_id = p_y and a.sabab = 'ketdi' and a.tugash is not null
       and not exists (select 1 from public.azolik a2 where a2.yozilish_id = p_y and a2.id <> a.id and a2.boshlanish >= a.tugash)
    union all select y.ketgan_sana where y.holat = 'Ketgan') q;

  -- ---------- 1) Oylik hisob
  delete from public.oylik_hisob where yozilish_id = p_y and not yopilgan;
  for m in select generate_series(bosh, kelgusi, interval '1 month')::date loop
    if exists (select 1 from public.oylik_hisob where yozilish_id = p_y and oy = m) then continue; end if;   -- yopilgan oy
    mox := public.oy_oxiri(m);
    -- har kun qaysi guruhda faol
    create temp table if not exists _kun (kun date, guruh_id int) on commit drop;
    truncate _kun;
    insert into _kun
    select k::date, (select a.guruh_id from public.azolik a
                      where a.yozilish_id = p_y and a.boshlanish <= k::date and (a.tugash is null or a.tugash >= k::date)
                        and (y.holat <> 'Ketgan' or k::date <= y.ketgan_sana)        -- ketgan kunidan keyin faol emas
                      order by a.boshlanish desc, a.id desc limit 1)
      from generate_series(m, mox, interval '1 day') k;
    select guruh_id into asosiy from _kun where guruh_id is not null group by guruh_id order by count(*) desc, min(kun) limit 1;
    v_summa := 0; kel := null; jami := null; rnarx := null; roo := 0;
    if asosiy is not null and not (ket_oy is not null and ket_oy = m) then
      if y.reestr then
        if m <= joriy then
          select coalesce(sum(case when v.keldi then 1 else 0 end), 0) into kel
            from public.davomat v join public.darslar d on d.id = v.dars_id
           where v.yozilish_id = p_y and d.holat = 'rejada' and d.sana between m and mox;
          select coalesce(max(c), 0) into jami from (
            select count(*) c from public.darslar d
             where d.holat = 'rejada' and d.sana between m and mox
               and d.guruh_id in (select guruh_id from public.azolik a where a.yozilish_id = p_y and a.boshlanish <= mox and (a.tugash is null or a.tugash >= m))
             group by d.guruh_id) q;
          select narx, ota_ona_foiz into rnarx, roo from public.reestr_narx where oydan <= m order by oydan desc limit 1;
          rnarx := coalesce(y.reestr_tarif, rnarx);   -- o'quvchining o'z tarifi (yangi qo'shilganlar — boshqa narxda)
          select ky.keldi, ky.umumiy into ke, kj from public.kelajak_yozilish(m) ky where ky.yozilish_id = p_y;   -- turli kunlar bir martadan
          if m >= kpul and coalesce(kj, 0) > 0 then
            kel := least(ke, kj); jami := kj;   -- Kelajak edu: kelgan ÷ umumiy darslar (sanalarga qaralmaydi)
          elsif jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi
          if jami > 0 and rnarx > 0 then
            v_summa := case when kel >= jami then rnarx else public.yaxlit(rnarx::numeric * kel / jami, yR) end;
          end if;
        end if;
      else
        select narx, chegirma_foiz into asos, cheg from public.narxlar where yozilish_id = p_y and oydan <= m order by oydan desc limit 1;
        if coalesce(asos, 0) > 0 then
          sof := case when cheg > 0 then public.yaxlit(asos * (1 - cheg / 100), yC) else asos end;
          if not exists (select 1 from _kun where guruh_id is null) then
            v_summa := sof;
          else
            select dars_kunlari into hA from public.guruhlar where id = asosiy;
            if coalesce(array_length(hA, 1), 0) > 0 then
              select count(*) into jami from _kun where extract(dow from kun)::smallint = any (hA);
              select count(*) into bor from _kun k left join public.guruhlar g on g.id = k.guruh_id
               where k.guruh_id is not null
                 and extract(dow from k.kun)::smallint = any (case when coalesce(array_length(g.dars_kunlari, 1), 0) > 0 then g.dars_kunlari else hA end);
            else
              select count(*), count(guruh_id) into jami, bor from _kun;
            end if;
            v_summa := case when jami > 0 then public.yaxlit(sof * least(bor::numeric / jami, 1), yP) else 0 end;
            jami := null; bor := null;
          end if;
        end if;
      end if;
    end if;
    insert into public.oylik_hisob (yozilish_id, oy, summa, guruh_id, oqituvchi_id, turi, dav_kel, dav_jami, ota_ona_qismi, yopilgan)
    values (p_y, m, v_summa,
            coalesce(asosiy, (select guruh_id from _kun where kun = mox)),
            case when coalesce(asosiy, (select guruh_id from _kun where kun = mox)) is not null
                 then public.guruh_oqituvchisi(coalesce(asosiy, (select guruh_id from _kun where kun = mox)), least(mox, greatest(public.bugun(), m))) end,
            case when y.reestr then 'reestr' else 'oddiy' end, kel, jami,
            case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end,
            exists (select 1 from public.oy_yopish oyy where oyy.oy = m));
  end loop;
  update public.oylik_hisob set zarar = 0, eski_zarar = 0 where yozilish_id = p_y;

  -- ---------- 2) FIFO: avval eski qarz, keyin o'tgan va joriy oylar
  delete from public.tolov_taqsimot where yozilish_id = p_y;
  b_oy := array[null::date]; b_q := array[greatest(y.oldingi_qarz, 0)]; b_oqt := array[null::uuid];
  for qator in select * from public.oylik_hisob where yozilish_id = p_y and oy <= joriy order by oy loop
    b_oy := b_oy || qator.oy; b_q := b_q || qator.summa; b_oqt := b_oqt || qator.oqituvchi_id;
  end loop;
  n := array_length(b_oy, 1);
  select min(tl.sana) into z_sana from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar';

  for t in
    select null::bigint id, bosh sana, -y.oldingi_qarz summa, false haqiqiy where y.oldingi_qarz < 0   -- oldindan to'langan (avans)
    union all
    select tl.id, tl.sana, tl.summa, true from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul <> 'Zarar'
    order by 2, 1 nulls first
  loop
    qoldi := t.summa; pOy := public.oy_boshi(t.sana);
    if t.haqiqiy then tolangan := tolangan + t.summa; end if;
    for i in 1 .. n loop
      exit when qoldi <= 0;
      continue when b_q[i] <= 0;
      ol := least(qoldi, b_q[i]);
      b_q[i] := b_q[i] - ol; qoldi := qoldi - ol;
      if i = 1 then
        insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, summa) values (t.id, p_y, null, ol);
        continue;
      end if;
      ulushli := t.haqiqiy and not (z_sana is not null and t.sana >= z_sana);
      kOy := greatest(pOy, b_oy[i]);
      s := case when ulushli and b_oqt[i] is not null then public.yaxlit(ol * public.ulush_foiz(b_oqt[i], b_oy[i], b_reestr) / 100, yU) else 0 end;
      insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, summa, oqituvchi_id, ulush, ulush_oyi)
      values (t.id, p_y, b_oy[i], ol, b_oqt[i], s, case when ulushli then b_oy[i] end);
    end loop;
    if qoldi > 0 then
      avans := avans + qoldi;
      insert into public.tolov_taqsimot (tolov_id, yozilish_id, oy, avans, summa) values (t.id, p_y, null, true, qoldi);
    end if;
  end loop;

  -- ---------- 3) Ketgan: ketgan oyigacha to'lanmagani (eski qarz ham) — avtomatik zarar
  if ket_oy is not null then
    for i in 1 .. n loop
      continue when b_q[i] <= 0 or not (i = 1 or b_oy[i] <= ket_oy);
      avto := avto + b_q[i];
      if i = 1 then update public.oylik_hisob set eski_zarar = eski_zarar + b_q[i] where yozilish_id = p_y and oy = ket_oy;
      else update public.oylik_hisob set zarar = zarar + b_q[i] where yozilish_id = p_y and oy = b_oy[i]; end if;
      b_q[i] := 0;
    end loop;
  end if;

  -- ---------- 4) Qo'lda zarar ("Zarar" usuli): qolgan qarzdan ko'p emas
  select coalesce(sum(tl.summa), 0) into z_jami from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar';
  select coalesce(sum(v), 0) into qarz from unnest(b_q) v;
  zq := least(z_jami, qarz);
  for i in 1 .. n loop
    exit when zq <= 0;
    x := least(zq, b_q[i]);
    continue when x <= 0;
    if i = 1 then update public.oylik_hisob set eski_zarar = eski_zarar + x where yozilish_id = p_y and oy = (select min(oy) from public.oylik_hisob where yozilish_id = p_y);
    else update public.oylik_hisob set zarar = zarar + x where yozilish_id = p_y and oy = b_oy[i]; end if;
    b_q[i] := b_q[i] - x; zq := zq - x;
  end loop;

  -- ---------- 5) Balans
  insert into public.balans as b (yozilish_id, hisob, tolangan, zarar, avto_zarar, qarz, qarz_oldin, qarz_joriy, qarz_oylar, avans, yangilangan)
  select p_y,
         (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.yozilish_id = p_y and h.oy <= joriy),
         tolangan, avto + least(z_jami, qarz), avto,
         (select coalesce(sum(v), 0) from unnest(b_q) v),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] is null or b_oy[k] <> joriy),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] = joriy),
         (select coalesce(array_agg(coalesce(to_char(b_oy[k], 'YYYY-MM'), 'ESKI') order by k), '{}') from generate_subscripts(b_q, 1) k where b_q[k] > 0),
         avans, now()
  on conflict (yozilish_id) do update set hisob = excluded.hisob, tolangan = excluded.tolangan, zarar = excluded.zarar, avto_zarar = excluded.avto_zarar,
    qarz = excluded.qarz, qarz_oldin = excluded.qarz_oldin, qarz_joriy = excluded.qarz_joriy, qarz_oylar = excluded.qarz_oylar,
    avans = excluded.avans, yangilangan = excluded.yangilangan;
end $function$;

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
    select k.yozilish_id, k.umumiy jami, k.keldi kel, k.kelmadi yoq, k.otilgan from public.kelajak_yozilish(p_oy) k where kp),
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
  with km as (select k.yozilish_id, k.keldi kel, k.umumiy jami from public.kelajak_yozilish(oy) k where kp),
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
    'yoqlar', (select coalesce(jsonb_agg(jsonb_build_object('kod', t.kod, 'ism', t.ism, 'guruh', coalesce(t.guruh, ''), 'fan', t.fan,
                   'jshshir', exists (select 1 from public.reestr_malumot r where r.oquvchi_id = t.oquvchi_id and r.jshshir is not null)) order by t.ism), '[]')
                 from public.talaba_v t where t.reestr and not t.ketgan
                  and not exists (select 1 from public.kelajak_moslik(v_oy) k where k.yozilish_id = t.id)));
end $function$;

