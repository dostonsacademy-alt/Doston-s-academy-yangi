-- =====================================================================
--  DOSTON ACADEMY — BAZA, 15-qism: reestr tarifi har o'quvchiga alohida
--  • yozilishlar.reestr_tarif — o'quvchining oylik tarifi; bo'sh bo'lsa umumiy (reestr_narx, hozir 659 200).
--  • Yangi qo'shilgan (yoki reestrga o'tkazilgan) o'quvchiga avtomatik REESTR_NARX_YANGI (560 000) — trigger.
--  • sayt_reestrTarif — admin istalgan o'quvchining tarifini o'zgartiradi; pul darhol qayta hisoblanadi (yopilgan oylar o'zgarmaydi).
-- =====================================================================
alter table public.yozilishlar add column if not exists reestr_tarif bigint check (reestr_tarif is null or reestr_tarif > 0);
insert into public.sozlamalar (kalit, qiymat, izoh) values ('REESTR_NARX_YANGI', '560000', 'Yangi qo''shilgan reestr o''quvchilarning oylik tarifi')
on conflict (kalit) do nothing;

-- Yangi reestr o'quvchi — yangi tarif (ko'chirish paytida emas)
create or replace function public.reestr_tarif_trigger() returns trigger language plpgsql as $$
begin
  if current_setting('app.kochirish', true) = 'on' then return new; end if;
  if new.reestr and new.reestr_tarif is null and (tg_op = 'INSERT' or not old.reestr) then
    new.reestr_tarif := public.soz_son('REESTR_NARX_YANGI', 560000)::bigint;
  end if;
  return new;
end $$;
drop trigger if exists reestr_tarif on public.yozilishlar;
create trigger reestr_tarif before insert or update of reestr on public.yozilishlar for each row execute function public.reestr_tarif_trigger();
revoke execute on function public.reestr_tarif_trigger() from public, anon, authenticated;

create or replace function public.hisobla(p_y int) returns void
language plpgsql security definer set search_path = public as $$
declare
  y public.yozilishlar;
  bosh date := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01');
  joriy date := public.joriy_oy();
  kelgusi date := (public.joriy_oy() + interval '1 month')::date;
  yC numeric := public.soz_son('CHEGIRMA_YAXLITLASH', 10000);
  yP numeric := public.soz_son('PROPORSIYA_YAXLITLASH', 10000);
  yR numeric := public.soz_son('REESTR_YAXLITLASH', 1000);
  yU numeric := public.soz_son('ULUSH_YAXLITLASH', 1000);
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
    select tugash d from public.azolik where yozilish_id = p_y and sabab = 'ketdi' and tugash is not null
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
          if jami > 0 and rnarx > 0 then
            v_summa := public.yaxlit(rnarx::numeric * kel / jami, yR);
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
    insert into public.oylik_hisob (yozilish_id, oy, summa, guruh_id, oqituvchi_id, turi, dav_kel, dav_jami, ota_ona_qismi)
    values (p_y, m, v_summa,
            coalesce(asosiy, (select guruh_id from _kun where kun = mox)),
            case when coalesce(asosiy, (select guruh_id from _kun where kun = mox)) is not null
                 then public.guruh_oqituvchisi(coalesce(asosiy, (select guruh_id from _kun where kun = mox)), least(mox, greatest(public.bugun(), m))) end,
            case when y.reestr then 'reestr' else 'oddiy' end, kel, jami,
            case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end);
  end loop;
  update public.oylik_hisob set zarar = 0, eski_zarar = 0 where yozilish_id = p_y and not yopilgan;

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
      values (t.id, p_y, b_oy[i], ol, b_oqt[i], s, case when ulushli then kOy end);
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
end $$;

create or replace function public.oy_tahlil(p_oy date, p_guruhlar int[] default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  ox date := public.oy_oxiri(p_oy); b date := public.bugun(); narx bigint; res jsonb; seriya jsonb;
begin
  select r.narx into narx from public.reestr_narx r where r.oydan <= p_oy order by r.oydan desc limit 1;
  narx := coalesce(narx, 0);
  with dars as (
    select d.*, exists (select 1 from public.davomat v where v.dars_id = d.id and v.keldi) otdi
      from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and ox and (p_guruhlar is null or d.guruh_id = any (p_guruhlar))),
  gr as (
    select g.id, f.nom fan, g.nom guruh, g.oqituvchi_id,
           count(d.id) jami, count(d.id) filter (where d.otdi) otilgan,
           coalesce(array_agg(public.oy_matn(d.sana) || '-' || to_char(d.sana, 'DD') order by d.sana) filter (where d.otdi), '{}') belgilangan,
           coalesce(array_agg(to_char(d.sana, 'YYYY-MM-DD') order by d.sana) filter (where not d.otdi and d.sana < b
                     and exists (select 1 from public.azolik a where a.guruh_id = g.id and a.boshlanish <= d.sana and (a.tugash is null or a.tugash >= d.sana))), '{}') belgilanmagan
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
           count(*) filter (where not otdi and azo and sana >= b) kelgusi
      from (select distinct on (yid, guruh_id, sana) * from rd) x group by yid, guruh_id),
  rs as (
    select rt.*, y.kod, o.fish ism, gr.fan, gr.guruh, coalesce(xx.ism, '') oqt,
           coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.jami, 0) w,
           case when rt.kel + rt.yoq > 0 then rt.kel::numeric / (rt.kel + rt.yoq) else 1 end rate
      from rt join public.yozilishlar y on y.id = rt.yid join public.oquvchilar o on o.id = y.oquvchi_id
      join gr on gr.id = rt.guruh_id left join public.xodimlar xx on xx.id = gr.oqituvchi_id
     where rt.kel + rt.yoq + rt.kelgusi > 0),
  rs2 as (select *, round(w * kel) ish, round(w * yoq) yoqs, round(w * (kel + yoq + kelgusi)) maks, round(w * kel + w * kelgusi * rate) prog from rs)
  select jsonb_build_object(
    'guruh', coalesce((select jsonb_object_agg(gr.fan || '|' || gr.guruh, jsonb_build_object('fan', gr.fan, 'guruh', gr.guruh, 'jami', gr.jami, 'otilgan', gr.otilgan,
               'belgilangan', to_jsonb(gr.belgilangan), 'belgilanmagan', to_jsonb(gr.belgilanmagan),
               'r', jsonb_build_object('soni', (select count(*) from rs2 where rs2.guruh_id = gr.id), 'ish', (select coalesce(sum(ish), 0) from rs2 where rs2.guruh_id = gr.id),
                     'yoq', (select coalesce(sum(yoqs), 0) from rs2 where rs2.guruh_id = gr.id), 'maks', (select coalesce(sum(maks), 0) from rs2 where rs2.guruh_id = gr.id),
                     'prog', (select coalesce(sum(prog), 0) from rs2 where rs2.guruh_id = gr.id)))) from gr), '{}'),
    'talaba', coalesce((select jsonb_agg(jsonb_build_object('id', kod, 'ism', ism, 'fan', fan, 'guruh', guruh, 'oqt', oqt, 'kel', kel, 'yoq', yoq, 'kelgusi', kelgusi, 'jami', jami,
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
  k as (select sana, sum(tn::numeric / jami) filter (where keldi) e, sum(tn::numeric / jami) filter (where otdi and not coalesce(keldi, false)) qq,
               sum(tn::numeric / jami) p from rd group by sana),
  c as (select sana, sum(coalesce(e, 0)) over w e, sum(coalesce(qq, 0)) over w qq, (select sum(p) from k) jp from k window w as (order by sana))
  select coalesce(jsonb_agg(jsonb_build_object('kun', extract(day from sana)::int, 'ish', round(e), 'maks', round(jp),
           'prog', round(e + (jp - e - qq) * case when e + qq > 0 then e / (e + qq) else 1 end)) order by sana), '[]')
    into seriya from c where sana <= b;
  return res || jsonb_build_object('oy', public.oy_matn(p_oy), 'seriya', seriya, 'kunlar', extract(day from ox)::int, 'narx', narx);
end $$;

create or replace function public.sayt_reestrJadval(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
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
    'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'qatorlar', q);
end $$;

-- Tarifni o'zgartirish: p { id: kod, tarif: so'm | '' (umumiy tarifga qaytarish) }
create or replace function public.sayt_reestrTarif(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; t bigint := nullif(regexp_replace(coalesce(p ->> 'tarif', ''), '\D', '', 'g'), '')::bigint;
begin
  perform public.sayt_admin(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null or not y.reestr then perform public.xato('Reestr o''quvchi topilmadi'); end if;
  if t is not null and (t < 10000 or t > 10000000) then perform public.xato('Tarif so''mda bo''lsin (masalan 560000)'); end if;
  update public.yozilishlar set reestr_tarif = t where id = y.id;
  perform public.hisobla(y.id);
  return jsonb_build_object('tarif', coalesce(t, (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1)),
    'summa', (select summa from public.oylik_hisob where yozilish_id = y.id and oy = public.joriy_oy()));
end $$;

create or replace function public.sayt_sozlamalar(p jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('versiya', '2.0', 'fanHolat', '[]'::jsonb,
    'soz', jsonb_build_object(
      'SAYT_PIN_DAQIQA', public.soz('SAYT_PIN_DAQIQA') #>> '{}', 'DARS_OCHILISH_SOATI', public.soz('DARS_OCHILISH_SOATI') #>> '{}',
      'REESTR_NARX', (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1),
      'REESTR_ULUSH', public.soz('REESTR_ULUSH') #>> '{}', 'MARKAZ_NOMI', public.soz('MARKAZ_NOMI') #>> '{}', 'MARKAZ_TELEFON', public.soz('MARKAZ_TELEFON') #>> '{}',
      'QARZ_ESLATMA_KUNLARI', (select string_agg(x, ', ') from jsonb_array_elements_text(public.soz('BOT_QARZ_KUNLARI')) x),
      'KUNLIK_SOAT', public.soz('BOT_KUNLIK_SOAT') #>> '{}', 'CHEGIRMA_YAXLITLASH', public.soz('CHEGIRMA_YAXLITLASH') #>> '{}',
      'OTA_ONA_AVTO_TASDIQ', coalesce(public.soz('OTA_ONA_AVTO_TASDIQ') #>> '{}', 'true'),
      'REESTR_NARX_YANGI', coalesce(public.soz('REESTR_NARX_YANGI') #>> '{}', '560000')),
    'fanlar', (select jsonb_agg(jsonb_build_object('fan', nom, 'harf', id_harf, 'sayt', true) order by tartib) from public.fanlar where faol),
    'filiallar', (select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'faol', faol) order by id) from public.filiallar));
end $$;

create or replace function public.sayt_sozSaqla(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); k text; v text;
begin
  perform public.sayt_admin(c);
  for k, v in select key, value from jsonb_each_text(coalesce(p -> 'soz', '{}')) loop
    case k
      when 'SAYT_PIN_DAQIQA' then
        if v !~ '^\d+$' or v::int not between 5 and 1440 then perform public.xato('PIN muddati 5 daqiqadan 24 soatgacha'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = k;
      when 'DARS_OCHILISH_SOATI' then
        if v !~ '^\d{1,2}:\d{2}$' then perform public.xato('Vaqtni 07:00 ko''rinishida yozing'); end if;
        update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      when 'REESTR_NARX' then
        insert into public.reestr_narx (oydan, narx) values (public.joriy_oy(), round(v::numeric)) on conflict (oydan) do update set narx = excluded.narx;
      when 'REESTR_ULUSH', 'CHEGIRMA_YAXLITLASH' then update public.sozlamalar set qiymat = to_jsonb(v::numeric) where kalit = k;
      when 'KUNLIK_SOAT' then update public.sozlamalar set qiymat = to_jsonb(v::int) where kalit = 'BOT_KUNLIK_SOAT';
      when 'QARZ_ESLATMA_KUNLARI' then
        update public.sozlamalar set qiymat = (select coalesce(jsonb_agg(x::int order by x::int), '[]') from regexp_split_to_table(v, '[^0-9]+') x where x <> '' and x::int between 1 and 31)
         where kalit = 'BOT_QARZ_KUNLARI';
      when 'REESTR_NARX_YANGI' then
        if v !~ '^\d+$' or v::bigint not between 10000 and 10000000 then perform public.xato('Yangi reestr tarifi: so''mda, masalan 560000'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::bigint), 'Yangi qo''shilgan reestr o''quvchilarning oylik tarifi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'OTA_ONA_AVTO_TASDIQ' then
        if v not in ('true', 'false') then perform public.xato('Ha yoki yo''q'); end if;
        insert into public.sozlamalar (kalit, qiymat, izoh) values (k, to_jsonb(v::boolean), 'Ota-ona telefoni bazadagiga mos kelsa — darhol ulanadi')
        on conflict (kalit) do update set qiymat = excluded.qiymat;
      when 'MARKAZ_NOMI', 'MARKAZ_TELEFON' then update public.sozlamalar set qiymat = to_jsonb(v) where kalit = k;
      else perform public.xato('Bu sozlamani o''zgartirib bo''lmaydi: ' || k);
    end case;
  end loop;
  return '{}';
end $$;

grant execute on function public.sayt_reestrTarif(jsonb) to authenticated;
revoke execute on function public.sayt_reestrTarif(jsonb) from public, anon;

-- Mini App: tarifni ham o'zgartirish
create or replace function public.mini_soro(p_init text, p_amal text, p jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare t public.tg_foydalanuvchilar := public.tg_foyd(p_init); x public.xodimlar; a text := lower(coalesce(p_amal, '')); r jsonb;
begin
  select * into x from public.xodimlar where telegram_id = t.telegram_id and faol and ochirilgan_vaqt is null;
  if x.id is null then perform public.xato_kod('Siz xodim sifatida ulanmagansiz', 'KIRISH'); end if;
  if a <> all (array['men', 'bosh', 'guruhlar', 'jurnal', 'belgila', 'oquvchilar', 'oquvchi', 'qarzdorlar', 'oquvchisaqla', 'moliyasaqla',
                     'guruhsaqla', 'testlar', 'testqosh', 'tolovlar', 'tolovqosh', 'tolovbekor', 'statistika', 'reestr', 'oqituvchilar',
                     'oqituvchisaqla', 'oylikber', 'oyligim', 'foydalanuvchilar', 'sozlamalar', 'jurnallog', 'sorovlar', 'sorovhal',
                     'bildirishnomalar', 'yangila', 'reestrjadval', 'reestrbelgila', 'ulushtafsil', 'kassaoquvchilar', 'reestrtarif']) then
    perform public.xato_kod('Bu amal Mini App''da yo''q — saytdan foydalaning', 'RUXSAT');
  end if;
  perform set_config('app.tg_xodim', x.id::text, true);
  execute format('select public.%I($1)', 'sayt_' || a) into r using coalesce(p, '{}'::jsonb) - '_tg';
  perform set_config('app.tg_xodim', '', true);
  return r;
end $$;
