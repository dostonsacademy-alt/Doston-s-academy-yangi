-- 53-qism (foydalanuvchi so'rovi, 24.12.2026): ketgan o'quvchining qarzi va tarixi; bildirishnomalar 4 kunlik
--   • ketgan oyi endi 0 emas: oylik narx × kelgan darslari ÷ oydagi darslar (KETGAN_HISOB_OYI dan, avvalgi oylar eski qoida bilan qoladi)
--   • to'lanmagan qarz avtomatik zarar bo'lmaydi: qarzdorlar ro'yxatidan chiqadi va «tasdiq kutmoqda» bo'lib turadi (hisob-kitobi ko'rinadi)
--   • admin tasdiqlasa — «Zarar» yozuvi (tolovlar, zarar_oy bilan) qo'shiladi; uni To'lovlar sahifasida bekor qilib, ortga qaytarsa bo'ladi
--   • qo'ng'iroqchada oxirgi 4 kun qoladi, eskilari har kecha o'chiriladi
alter table public.oylik_hisob add column if not exists kut_zarar bigint not null default 0;
alter table public.oylik_hisob add column if not exists kut_eski bigint not null default 0;
alter table public.tolovlar add column if not exists zarar_oy date;
alter table public.tolovlar drop constraint if exists tolovlar_zarar_oy;
alter table public.tolovlar add constraint tolovlar_zarar_oy check (zarar_oy is null or usul = 'Zarar');
comment on column public.oylik_hisob.kut_zarar is 'Ketgan o''quvchining shu oy uchun to''lanmagan puli — admin tasdig''ini kutmoqda (zarar ichida emas)';
comment on column public.oylik_hisob.kut_eski is 'Shu: oldingi (tizimdan oldingi) qarz qismi, ketgan oyi qatorida';
comment on column public.tolovlar.zarar_oy is 'Ketgan o''quvchi qarzini zararga o''tkazish: faqat shu oygacha bo''lgan qarzni yopadi';
comment on column public.balans.avto_zarar is 'Ketgan o''quvchining tasdiq kutayotgan qarzi (zarar ichida emas, qarz ichida ham emas)';
insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('KETGAN_HISOB_OYI', '"2026-12-01"', 'Shu oydan boshlab ketgan oyi kelgan darslariga mutanosib hisoblanadi (oldingi oylar — 0)'),
  ('BILDIRISHNOMA_KUN', '4', 'Qo''ng''iroqchada necha kunlik bildirishnoma turadi (bugun ham kiradi)')
on conflict (kalit) do nothing;

-- ---------------------------------------------------------------- Hisob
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
  tolangan bigint := 0; avans bigint := 0; avto bigint := 0; z_jami bigint := 0; zq bigint; x bigint;
  kpro date := coalesce((public.soz('KETGAN_HISOB_OYI') #>> '{}')::date, date '2026-12-01'); ketgan_oyi boolean;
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
    ketgan_oyi := ket_oy is not null and ket_oy = m;
    if asosiy is not null and (not ketgan_oyi or m >= kpro) then   -- 53-qism: ketgan oyi ham hisoblanadi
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
          if ketgan_oyi then   -- ketgan oyi: narx × kelgan darslari ÷ oydagi darslar («Keldi» belgisi qaysi kuni bo'lsa ham)
            select count(*) into kel from public.davomat v join public.darslar d on d.id = v.dars_id
             where v.yozilish_id = p_y and v.keldi and d.holat = 'rejada' and d.sana between m and mox;
            select dars_kunlari into hA from public.guruhlar where id = asosiy;
            select count(*) into jami from _kun where coalesce(array_length(hA, 1), 0) = 0 or extract(dow from kun)::smallint = any (hA);
            kel := least(kel, jami);
            v_summa := case when jami > 0 then public.yaxlit(sof * kel / jami, yP) else 0 end;
          elsif not exists (select 1 from _kun where guruh_id is null) then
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
  update public.oylik_hisob set zarar = 0, eski_zarar = 0, kut_zarar = 0, kut_eski = 0 where yozilish_id = p_y;

  -- ---------- 2) FIFO: avval eski qarz, keyin o'tgan va joriy oylar
  delete from public.tolov_taqsimot where yozilish_id = p_y;
  b_oy := array[null::date]; b_q := array[greatest(y.oldingi_qarz, 0)]; b_oqt := array[null::uuid];
  for qator in select * from public.oylik_hisob where yozilish_id = p_y and oy <= joriy order by oy loop
    b_oy := b_oy || qator.oy; b_q := b_q || qator.summa; b_oqt := b_oqt || qator.oqituvchi_id;
  end loop;
  n := array_length(b_oy, 1);
  select min(tl.sana) into z_sana from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar' and tl.zarar_oy is null;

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

  -- ---------- 3) Zarar yozuvlari (admin yozgan yoki tasdiqlagan): qolgan qarzdan ko'p emas.
  --            zarar_oy bor bo'lsa (ketgan o'quvchi) — faqat shu oygacha: qaytib kelsa, keyingi oylar qarziga o'tib ketmaydi
  for t in select tl.summa, tl.zarar_oy from public.tolovlar tl where tl.yozilish_id = p_y and not tl.bekor and tl.usul = 'Zarar' order by tl.sana, tl.id loop
    zq := t.summa;
    for i in 1 .. n loop
      exit when zq <= 0;
      continue when i > 1 and t.zarar_oy is not null and b_oy[i] > t.zarar_oy;
      x := least(zq, b_q[i]);
      continue when x <= 0;
      if i = 1 then update public.oylik_hisob set eski_zarar = eski_zarar + x where yozilish_id = p_y
                       and oy = (select coalesce(max(oy) filter (where oy = t.zarar_oy), min(oy)) from public.oylik_hisob where yozilish_id = p_y);
      else update public.oylik_hisob set zarar = zarar + x where yozilish_id = p_y and oy = b_oy[i]; end if;
      b_q[i] := b_q[i] - x; zq := zq - x; z_jami := z_jami + x;
    end loop;
  end loop;

  -- ---------- 4) Ketgan: ketgan oyigacha to'lanmagani (eski qarz ham) — qarzdan chiqadi, admin tasdig'ini kutadi
  if ket_oy is not null then
    for i in 1 .. n loop
      continue when b_q[i] <= 0 or not (i = 1 or b_oy[i] <= ket_oy);
      avto := avto + b_q[i];
      if i = 1 then update public.oylik_hisob set kut_eski = kut_eski + b_q[i] where yozilish_id = p_y
                       and oy = (select coalesce(max(oy) filter (where oy = ket_oy), min(oy)) from public.oylik_hisob where yozilish_id = p_y);
      else update public.oylik_hisob set kut_zarar = kut_zarar + b_q[i] where yozilish_id = p_y and oy = b_oy[i]; end if;
      b_q[i] := 0;
    end loop;
  end if;

  -- ---------- 5) Balans
  insert into public.balans as b (yozilish_id, hisob, tolangan, zarar, avto_zarar, qarz, qarz_oldin, qarz_joriy, qarz_oylar, avans, yangilangan)
  select p_y,
         (select coalesce(sum(h.summa), 0) from public.oylik_hisob h where h.yozilish_id = p_y and h.oy <= joriy),
         tolangan, z_jami, avto,
         (select coalesce(sum(v), 0) from unnest(b_q) v),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] is null or b_oy[k] <> joriy),
         (select coalesce(sum(b_q[k]), 0) from generate_subscripts(b_q, 1) k where b_oy[k] = joriy),
         (select coalesce(array_agg(coalesce(to_char(b_oy[k], 'YYYY-MM'), 'ESKI') order by k), '{}') from generate_subscripts(b_q, 1) k where b_q[k] > 0),
         avans, now()
  on conflict (yozilish_id) do update set hisob = excluded.hisob, tolangan = excluded.tolangan, zarar = excluded.zarar, avto_zarar = excluded.avto_zarar,
    qarz = excluded.qarz, qarz_oldin = excluded.qarz_oldin, qarz_joriy = excluded.qarz_joriy, qarz_oylar = excluded.qarz_oylar,
    avans = excluded.avans, yangilangan = excluded.yangilangan;
end $function$;

CREATE OR REPLACE FUNCTION public.hisob_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare y int;
begin
  if current_setting('app.kochirish', true) = 'on' then return null; end if;   -- ko'chirish paytida — oxirida bir marta
  case tg_table_name
    when 'tolovlar', 'narxlar', 'azolik' then
      if tg_op <> 'INSERT' then perform public.hisobla(old.yozilish_id); end if;
      if tg_op <> 'DELETE' and (tg_op = 'INSERT' or new.yozilish_id <> old.yozilish_id) then perform public.hisobla(new.yozilish_id); end if;
      if tg_op = 'UPDATE' and new.yozilish_id = old.yozilish_id then null; end if;
    when 'yozilishlar' then perform public.hisobla(new.id);
    when 'davomat' then
      if exists (select 1 from public.yozilishlar where id = coalesce(new.yozilish_id, old.yozilish_id) and (reestr or holat = 'Ketgan')) then
        perform public.hisobla(coalesce(new.yozilish_id, old.yozilish_id));
      end if;
    when 'darslar' then
      for y in select distinct a.yozilish_id from public.azolik a join public.yozilishlar z on z.id = a.yozilish_id
                where a.guruh_id = new.guruh_id and z.reestr loop perform public.hisobla(y); end loop;
    when 'guruhlar' then
      for y in select distinct yozilish_id from public.azolik where guruh_id = new.id loop perform public.hisobla(y); end loop;
    when 'oqituvchi_ulush' then perform public.hammasini_hisobla();
    when 'reestr_narx' then
      for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); end loop;
  end case;
  return null;
end $function$;

-- ---------------------------------------------------------------- O'quvchi ko'rinishi: holat «kut» (tasdiq kutmoqda) / «zarar»
create or replace view public.talaba_v with (security_invoker = false) as
 SELECT y.id,
    y.kod,
    o.id AS oquvchi_id,
    o.fish AS ism,
    f.nom AS fan,
    y.fan_id,
    y.reestr,
    y.holat,
    (y.holat = 'Ketgan'::text) AS ketgan,
    y.ketgan_sana,
    y.qoshilgan AS qosh,
    COALESCE(o.ota_ona_tel, ''::text) AS tel,
    a.guruh_id,
    g.nom AS guruh,
    g.filial_id,
    g.oqituvchi_id AS oqt_id,
    COALESCE(x.ism, ''::text) AS oqt,
    y.oldingi_qarz AS oldingi,
    COALESCE(b.qarz, (0)::bigint) AS qarz,
    COALESCE(b.avans, (0)::bigint) AS avans,
    COALESCE(b.hisob, (0)::bigint) AS hisob,
    COALESCE(b.tolangan, (0)::bigint) AS tol,
    COALESCE(b.zarar, (0)::bigint) AS zarar,
    COALESCE(b.qarz_oldin, (0)::bigint) AS qold,
    COALESCE(b.qarz_joriy, (0)::bigint) AS qjor,
    COALESCE(b.qarz_oylar, '{}'::text[]) AS qoylar,
        CASE
            WHEN y.reestr THEN 'reestr'::text
            WHEN (COALESCE(b.qarz, (0)::bigint) > 0) THEN 'qarz'::text
            WHEN (COALESCE(b.avto_zarar, (0)::bigint) > 0) THEN 'kut'::text
            WHEN ((y.holat = 'Ketgan'::text) AND (COALESCE(b.zarar, (0)::bigint) > 0)) THEN 'zarar'::text
            ELSE 'toladi'::text
        END AS tolov,
    COALESCE(b.avto_zarar, (0)::bigint) AS kut
   FROM ((((((yozilishlar y
     JOIN oquvchilar o ON (((o.id = y.oquvchi_id) AND (o.ochirilgan_vaqt IS NULL))))
     JOIN fanlar f ON ((f.id = y.fan_id)))
     LEFT JOIN LATERAL ( SELECT az.guruh_id
           FROM azolik az
          WHERE (az.yozilish_id = y.id)
          ORDER BY (az.tugash IS NULL) DESC, az.boshlanish DESC, az.id DESC
         LIMIT 1) a ON (true))
     LEFT JOIN guruhlar g ON ((g.id = a.guruh_id)))
     LEFT JOIN xodimlar x ON ((x.id = g.oqituvchi_id)))
     LEFT JOIN balans b ON ((b.yozilish_id = y.id)));

-- Oylar bo'yicha to'liq hisob-kitob (ketgandan keyin ham turadi): hisob, to'langan, zarar, tasdiq kutayotgani, qolgani
create or replace function public.oy_hisobi(p_y int) returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select oy, sum(summa) s from public.tolov_taqsimot where yozilish_id = p_y and not avans group by oy),
       q as (
         select 0 tr, null::date oy, greatest(y.oldingi_qarz, 0) hisob, coalesce((select s from t where t.oy is null), 0) tol,
                (select coalesce(sum(eski_zarar), 0) from public.oylik_hisob where yozilish_id = p_y) zarar,
                (select coalesce(sum(kut_eski), 0) from public.oylik_hisob where yozilish_id = p_y) kut, null::int kel, null::int jami, null::numeric narx, null::numeric cheg, false yopiq
           from public.yozilishlar y where y.id = p_y and y.oldingi_qarz > 0
         union all
         select 1, h.oy, h.summa, coalesce((select s from t where t.oy = h.oy), 0), h.zarar, h.kut_zarar, h.dav_kel, h.dav_jami, n.narx, n.chegirma_foiz, h.yopilgan
           from public.oylik_hisob h left join lateral (select narx, chegirma_foiz from public.narxlar n where n.yozilish_id = p_y and n.oydan <= h.oy order by n.oydan desc limit 1) n on true
          where h.yozilish_id = p_y and h.oy <= public.joriy_oy())
  select coalesce(jsonb_agg(jsonb_build_object('oy', coalesce(public.oy_matn(oy), 'ESKI'), 'hisob', hisob, 'tol', tol, 'zarar', zarar, 'kut', kut,
           'qoldi', greatest(hisob - tol - zarar - kut, 0), 'kel', kel, 'jami', jami, 'narx', narx, 'cheg', cheg, 'yopiq', yopiq) order by tr, oy), '[]') from q $$;
revoke execute on function public.oy_hisobi(int) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.talaba_json(t talaba_v, adm boolean, oy date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''), 'holat', t.holat, 'ketgan', t.ketgan,
           'ketganSana', coalesce(t.ketgan_sana::text, ''), 'tel', t.tel, 'reestr', t.reestr, 'qosh', t.qosh, 'tolov', t.tolov,
           'qOylar', to_jsonb(t.qoylar),
           'bot', (select count(*) from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
                    where f.oquvchi_id = t.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol))
       || case when adm then jsonb_build_object('oqt', t.oqt, 'och', false, 'oldingi', t.oldingi, 'hisob', t.hisob, 'tol', t.tol, 'zarar', t.zarar, 'kut', t.kut,
           'qarz', t.qarz, 'avans', t.avans, 'qOld', t.qold, 'qJor', t.qjor,
           'narx0', coalesce((select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0),
           'cheg', coalesce((select n.chegirma_foiz from public.narxlar n where n.yozilish_id = t.id and n.oydan <= oy order by n.oydan desc limit 1), 0)) else '{}' end
$function$;

CREATE OR REPLACE FUNCTION public.sayt_oquvchi(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; t public.talaba_v; oy date := public.joriy_oy(); oylar date[];
begin
  select * into t from public.talaba_v where kod = p ->> 'id';
  if t.id is null or not (adm or t.guruh_id = any (public.sayt_guruh_ids(c))) then perform public.xato('O''quvchi topilmadi'); end if;
  select array_agg(m::date order by m) into oylar from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, oy), oy + interval '1 month', interval '1 month') m;
  return jsonb_build_object(
    't', public.talaba_json(t, adm, oy) || jsonb_build_object(
          'tarix', (select coalesce(jsonb_agg(jsonb_build_array(a.boshlanish, g.nom, 'Faol') order by a.boshlanish), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id)
                || (select coalesce(jsonb_agg(jsonb_build_array(a.tugash, g.nom, 'Ketgan')), '[]') from public.azolik a join public.guruhlar g on g.id = a.guruh_id where a.yozilish_id = t.id and a.sabab = 'ketdi'),
          'dav', (select coalesce(jsonb_object_agg(public.oy_matn(m), (select foiz from public.dav_oy(m) d where d.yozilish_id = t.id)), '{}') from unnest(oylar) m),
          'oyHisob', case when adm then public.oy_hisobi(t.id) end,
          'ch', case when adm then (select coalesce(jsonb_object_agg(public.oy_matn(h.oy), h.summa), '{}') from public.oylik_hisob h where h.yozilish_id = t.id) end,
          'narx', case when adm then (select jsonb_object_agg(public.oy_matn(m), (select n.narx from public.narxlar n where n.yozilish_id = t.id and n.oydan <= m order by n.oydan desc limit 1)) from unnest(oylar) m) end),
    'tolovlar', case when adm then coalesce((select jsonb_agg(jsonb_build_object('sana', tl.sana, 'summa', tl.summa, 'usul', tl.usul, 'izoh', coalesce(tl.izoh, ''), 'bekor', tl.bekor,
                   'taq', (select string_agg(case when tq.avans then 'avans ' when tq.oy is null then 'eski qarz ' else to_char(tq.oy, 'MM.YYYY') || ': ' end || tq.summa, ', ')
                             from public.tolov_taqsimot tq where tq.tolov_id = tl.id)) order by tl.sana, tl.id)
                 from public.tolovlar tl where tl.yozilish_id = t.id), '[]') end,
    'oylar', (select jsonb_agg(public.oy_matn(m) order by m) from unnest(oylar) m), 'joriy', public.oy_matn(oy));
end $function$;

-- ---------------------------------------------------------------- Qarzdorlar: ketganlar alohida — tasdiq kutayotgan zarar
CREATE OR REPLACE FUNCTION public.sayt_qarzdorlar(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c); oy date := public.joriy_oy();
begin
  return jsonb_build_object('admin', adm, 'joriy', public.oy_matn(oy),
    'tal', coalesce((select jsonb_agg(public.talaba_json(t, adm, oy) order by t.fan, t.guruh, t.qarz desc)
             from public.talaba_v t where t.qarz > 0 and (adm or (t.guruh_id = any (gids) and not t.ketgan))), '[]'))
    || case when adm then jsonb_build_object(
         'kut', coalesce((select jsonb_agg(public.talaba_json(t, adm, oy) || jsonb_build_object('oyHisob', public.oy_hisobi(t.id)) order by t.ketgan_sana desc, t.ism)
                  from public.talaba_v t where t.kut > 0), '[]'),
         'zararlar', coalesce((select jsonb_agg(z order by (z ->> 'q')::bigint desc) from (
                  select jsonb_build_object('q', tl.id, 'sana', tl.sana, 'summa', tl.summa, 'amalda', b.zarar, 'id', y.kod, 'ism', o.fish, 'kim', coalesce(x.ism, '')) z
                    from public.tolovlar tl join public.yozilishlar y on y.id = tl.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
                    left join public.balans b on b.yozilish_id = y.id left join public.xodimlar x on x.id = tl.qabul_qildi
                   where tl.zarar_oy is not null and not tl.bekor order by tl.id desc limit 50) q), '[]')) else '{}' end;
end $function$;

-- Admin tasdig'i: kutayotgan qarz «Zarar» ga o'tadi. Summa ekrandagidan farq qilsa (shu orada to'lov tushgan) — to'xtaydi. Takror bosilsa ikkinchi marta yozilmaydi
create or replace function public.sayt_zarartasdiq(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare c jsonb := public.sayt_ctx(p); r record; y public.yozilishlar; k bigint; n int := 0; jami bigint := 0; v_oy date;
begin
  perform public.sayt_admin(c);
  if jsonb_typeof(p -> 'royxat') is distinct from 'array' or jsonb_array_length(p -> 'royxat') = 0 then perform public.xato('O''quvchi tanlanmagan'); end if;
  for r in select distinct on (q ->> 'id') q ->> 'id' kod, (q ->> 'summa')::bigint summa from jsonb_array_elements(p -> 'royxat') q order by q ->> 'id' loop
    select * into y from public.yozilishlar where kod = r.kod for update;
    if y.id is null then perform public.xato('O''quvchi topilmadi: ' || coalesce(r.kod, '')); end if;
    perform public.hisobla(y.id);
    select avto_zarar into k from public.balans where yozilish_id = y.id;
    if coalesce(k, 0) = 0 then perform public.xato_kod(r.kod || ': tasdiq kutayotgan qarz yo''q (to''langan, tasdiqlangan yoki o''quvchi qaytgan). Sahifani yangilang', 'ESKIRGAN'); end if;
    if k is distinct from r.summa then perform public.xato_kod(format('%s: summa o''zgargan — hozir %s so''m. Sahifani yangilab, qayta tasdiqlang', r.kod, public.som_m(k)), 'ESKIRGAN'); end if;
    select max(oy) into v_oy from public.oylik_hisob where yozilish_id = y.id and (kut_zarar > 0 or kut_eski > 0);
    insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi, zarar_oy)
    values (y.id, public.bugun(), k, 'Zarar', 'Ketgan o''quvchi qarzi: zarar tasdiqlandi', (c ->> 'xodim')::uuid, v_oy);
    n := n + 1; jami := jami + k;
  end loop;
  return jsonb_build_object('soni', n, 'summa', jami);
end $$;
revoke execute on function public.sayt_zarartasdiq(jsonb) from public, anon;
grant execute on function public.sayt_zarartasdiq(jsonb) to authenticated;

-- To'lov: «Zarar» ketganga — tasdiq bilan bir xil; chekda qarz yashirilmaydi
CREATE OR REPLACE FUNCTION public.tolovqosh_(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; v_usul text := coalesce(nullif(p ->> 'usul', ''), 'Naqd'); s bigint := round(nullif(p ->> 'summa', '')::numeric);
  tid bigint; b public.balans; oo record; v_fish text; kassir boolean := coalesce((c ->> 'kassir')::boolean, false); v_sana date; v_zoy date;
begin
  perform public.sayt_kassa(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  if v_usul not in ('Naqd', 'Karta', 'Click', 'Payme', 'O''tkazma', 'Davlat', 'Zarar') then perform public.xato('To''lov usuli noto''g''ri'); end if;
  if kassir and v_usul in ('Davlat', 'Zarar') then perform public.xato_kod('«' || v_usul || '» ni faqat admin yozadi', 'RUXSAT'); end if;
  v_sana := case when kassir then public.bugun() else coalesce(nullif(p ->> 'sana', '')::date, public.bugun()) end;
  if v_sana > public.bugun() then perform public.xato('Sana kelajakda bo''lmasin'); end if;
  if v_usul = 'Zarar' then
    select * into b from public.balans where yozilish_id = y.id;
    s := coalesce(s, nullif(b.qarz, 0), b.avto_zarar);
    if coalesce(b.avto_zarar, 0) > 0 then select max(oy) into v_zoy from public.oylik_hisob where yozilish_id = y.id and (kut_zarar > 0 or kut_eski > 0); end if;
  end if;
  if s is null or s <= 0 then perform public.xato('Summani yozing'); end if;
  if s > 100000000 then perform public.xato('Summa juda katta'); end if;
  insert into public.tolovlar (yozilish_id, sana, summa, usul, izoh, qabul_qildi, zarar_oy)
  values (y.id, v_sana, s, v_usul, nullif(trim(coalesce(p ->> 'izoh', '')), ''), (c ->> 'xodim')::uuid, v_zoy) returning id into tid;
  -- ota-onaga chek (tasdiqlangan va Mini App'da "To'lov cheki"ni o'chirmagan bo'lsa)
  if v_usul <> 'Zarar' then
    select * into b from public.balans where yozilish_id = y.id;
    select fish into v_fish from public.oquvchilar where id = y.oquvchi_id;
    for oo in select a.telegram_id from public.ota_ona_farzand f join public.ota_onalar a on a.id = f.ota_ona_id
               where f.oquvchi_id = y.oquvchi_id and f.holat = 'tasdiqlangan' and a.faol loop   -- chek har doim boradi
      perform public.xabar_qosh(oo.telegram_id, format(E'🧾 To''lov cheki — %s\n\n👤 %s\n📚 %s\n💵 Summa: %s so''m (%s)\n📅 Sana: %s%s\n\n%s',
        coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'), v_fish, (select nom from public.fanlar where id = y.fan_id),
        replace(to_char(s, 'FM999G999G999'), ',', ' '), v_usul, to_char(v_sana, 'DD.MM.YYYY'),
        coalesce(E'\n🗂 ' || (select string_agg(case when t.avans then 'avans' when t.oy is null then 'eski qarz' else to_char(t.oy, 'MM.YYYY') || ' uchun' end
                                              || ': ' || replace(to_char(t.summa, 'FM999G999G999'), ',', ' '), ', ' order by t.id) from public.tolov_taqsimot t where t.tolov_id = tid), ''),
        case when coalesce(b.qarz, 0) + coalesce(b.avto_zarar, 0) > 0 then '❗ Qolgan qarz: ' || replace(to_char(b.qarz + b.avto_zarar, 'FM999G999G999'), ',', ' ') || ' so''m' else '✅ Qarz yo''q. Rahmat!' end), 'tolov');
    end loop;
  end if;
  return jsonb_build_object('qator', tid, 'summa', s,
    'oqt', coalesce((select string_agg(distinct x.ism, ', ') from public.tolov_taqsimot t join public.xodimlar x on x.id = t.oqituvchi_id where t.tolov_id = tid), ''),
    'taq', coalesce((select string_agg(case when t.avans then 'avans ' when t.oy is null then 'eski qarz ' else to_char(t.oy, 'MM.YYYY') || ': ' end || t.summa, ', ' order by t.id)
                     from public.tolov_taqsimot t where t.tolov_id = tid), ''));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_kassaoquvchilar(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_kassa(c);
  return jsonb_build_object('tal', coalesce((select jsonb_agg(jsonb_build_object('id', t.kod, 'ism', t.ism, 'fan', t.fan, 'guruh', coalesce(t.guruh, ''),
             'ketgan', t.ketgan, 'reestr', t.reestr, 'qarz', t.qarz, 'kut', t.kut, 'avans', t.avans, 'tolov', t.tolov) order by t.ketgan, t.ism)
           from public.talaba_v t), '[]'));
end $function$;

-- O'quvchini saqlash: ketganda / qaytganda pul nima bo'lgani javobda
CREATE OR REPLACE FUNCTION public.sayt_oquvchisaqla(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); f public.fanlar; g public.guruhlar; y public.yozilishlar; oid int; v_kod text;
  v_fish text := regexp_replace(trim(coalesce(p ->> 'fish', '')), '\s+', ' ', 'g'); v_tel text := public.tel_norm(p ->> 'tel');
  v_holat text := case when p ->> 'holat' = 'Ketgan' then 'Ketgan' else 'Faol' end;
  v_qosh date := coalesce(nullif(p ->> 'qosh', '')::date, public.bugun()); v_otish date := coalesce(nullif(p ->> 'otishSana', '')::date, public.bugun());
  v_ket date := coalesce(nullif(p ->> 'ketgan', '')::date, public.bugun()); v_narx numeric := nullif(p ->> 'narx', '')::numeric; joriy_az public.azolik; v_takror text;
begin
  perform public.sayt_admin(c);
  if v_tel is null and trim(coalesce(p ->> 'tel', '')) <> '' then perform public.xato('Telefon raqami noto''g''ri: 9 xonali yoki +998 bilan yozing'); end if;
  select * into f from public.fanlar where nom = p ->> 'fan';
  if f.id is null then perform public.xato('Fan topilmadi'); end if;
  if length(v_fish) < 3 then perform public.xato('FISH to''liq yozilmagan'); end if;
  select * into g from public.guruhlar where fan_id = f.id and nom = p ->> 'guruh' and holat = 'Faol';
  if g.id is null then perform public.xato('Guruh tanlanmagan'); end if;

  if coalesce(p ->> 'id', '') = '' then
    -- ---------- yangi
    select string_agg(t.guruh || ' (' || t.kod || ')', ', ') into v_takror from public.talaba_v t
     where t.fan_id = f.id and not t.ketgan and public.ism_norm(t.ism) = public.ism_norm(v_fish);
    if v_takror is not null and not coalesce((p ->> 'majbur')::boolean, false) then
      perform public.xato_kod(format('%s da shu ismli faol o''quvchi bor: %s. Baribir qo''shilsinmi?', f.nom, v_takror), 'TAKROR');
    end if;
    -- bola boshqa fanda bor bo'lsa (ism + telefon) — o'sha shaxs
    select o.id into oid from public.oquvchilar o where public.ism_norm(o.fish) = public.ism_norm(v_fish) and v_tel is not null
       and (public.tel_norm(o.ota_ona_tel) = v_tel or public.tel_norm(o.qoshimcha_tel) = v_tel)
       and not exists (select 1 from public.yozilishlar z where z.oquvchi_id = o.id and z.fan_id = f.id and z.holat = 'Faol') limit 1;
    if oid is null then insert into public.oquvchilar (fish, ota_ona_tel) values (v_fish, v_tel) returning id into oid; end if;
    perform pg_advisory_xact_lock(hashtext('kod_' || f.id));
    select f.id_harf || '-' || (coalesce(max(nullif(regexp_replace(kod, '\D', '', 'g'), '')::int), 1000) + 1) into v_kod from public.yozilishlar where fan_id = f.id;
    insert into public.yozilishlar (oquvchi_id, fan_id, kod, reestr, qoshilgan) values (oid, f.id, v_kod, coalesce((p ->> 'reestr')::boolean, false), v_qosh) returning * into y;
    if not y.reestr and v_narx is not null then
      insert into public.narxlar (yozilish_id, oydan, narx) values (y.id, greatest(public.oy_boshi(v_qosh), coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.oy_boshi(v_qosh))), round(v_narx));
    end if;
    insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, v_qosh);
    perform public.jshshir_yoz(oid, p ->> 'jshshir', y.reestr, coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
    return jsonb_build_object('id', v_kod, 'yangi', true, 'guruhVaraq', 'darhol');
  end if;

  -- ---------- tahrir
  select * into y from public.yozilishlar where kod = p ->> 'id' and fan_id = f.id for update;
  if y.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  update public.oquvchilar set fish = v_fish, ota_ona_tel = case when p ? 'tel' then v_tel else ota_ona_tel end where id = y.oquvchi_id;   -- 45-qism: bo'sh — o'chiriladi
  if v_qosh <> y.qoshilgan then
    update public.yozilishlar set qoshilgan = v_qosh where id = y.id;
    update public.azolik set boshlanish = v_qosh where id = (select id from public.azolik where yozilish_id = y.id order by boshlanish, id limit 1)
       and (tugash is null or tugash >= v_qosh);
  end if;
  if coalesce((p ->> 'reestr')::boolean, false) <> y.reestr then update public.yozilishlar set reestr = not y.reestr where id = y.id; end if;
  select * into joriy_az from public.azolik where yozilish_id = y.id and tugash is null order by boshlanish desc limit 1;

  if v_holat = 'Ketgan' then
    if y.holat <> 'Ketgan' or y.ketgan_sana is distinct from v_ket then
      update public.azolik set tugash = greatest(boshlanish, v_ket), sabab = 'ketdi' where yozilish_id = y.id and (tugash is null or sabab = 'ketdi' and tugash = y.ketgan_sana);
      update public.yozilishlar set holat = 'Ketgan', ketgan_sana = v_ket where id = y.id;
    end if;
  else
    if y.holat = 'Ketgan' then   -- qaytib keldi
      update public.yozilishlar set holat = 'Faol', ketgan_sana = null where id = y.id;
      insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, greatest(v_otish, y.ketgan_sana + 1));
    elsif joriy_az.id is null or joriy_az.guruh_id <> g.id then   -- guruh almashdi
      if joriy_az.id is not null then
        if v_otish <= joriy_az.boshlanish then perform public.xato('Guruhga o''tgan sana eski guruhga qo''shilgan sanadan keyin bo''lsin'); end if;
        update public.azolik set tugash = v_otish - 1, sabab = 'otdi' where id = joriy_az.id;
      end if;
      insert into public.azolik (yozilish_id, guruh_id, boshlanish) values (y.id, g.id, v_otish);
    end if;
  end if;
  perform public.jshshir_yoz(y.oquvchi_id, p ->> 'jshshir', coalesce((p ->> 'reestr')::boolean, false), coalesce((p ->> 'birlashtir')::boolean, false), (c ->> 'xodim')::uuid);
  return jsonb_build_object('id', y.kod, 'yangi', false, 'guruhVaraq', 'darhol')
    || (select jsonb_build_object('ketdi', v_holat = 'Ketgan' and y.holat <> 'Ketgan', 'qaytdi', v_holat <> 'Ketgan' and y.holat = 'Ketgan', 'kut', b.avto_zarar, 'zarar', b.zarar, 'qarz', b.qarz)
          from public.balans b where b.yozilish_id = y.id);
end $function$;

-- ---------------------------------------------------------------- Hisobotlar: tasdiqlanmagan qarz zarar emas — alohida ko'rinadi
CREATE OR REPLACE FUNCTION public.foyda_oy(m date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m),
       t as (select t.*, y.reestr from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = m and t.tolov_id is not null),
       tr as (select r, (select coalesce(sum(summa), 0) from h where h.reestr = r) hisob, (select coalesce(sum(zarar), 0) from h where h.reestr = r) zarar, (select coalesce(sum(kut_zarar), 0) from h where h.reestr = r) kut,
                     (select coalesce(sum(summa), 0) from t where t.reestr = r) tushgan,
                     (select coalesce(sum(round((h.summa - h.zarar) * public.ulush_foiz(h.oqituvchi_id, m, r) / 100)), 0) from h where h.reestr = r and h.oqituvchi_id is not null) ulush_k,
                     (select coalesce(sum(ulush), 0) from t where t.reestr = r) ulush_a
                from unnest(array[false, true]) r),
       x as (select coalesce(sum(summa), 0) s from public.xarajatlar where oy = m and not bekor)
  select jsonb_build_object('oy', public.oy_matn(m), 'yopiq', public.oy_yopiqmi(m),
    'oddiy', (select jsonb_build_object('hisob', hisob, 'zarar', zarar, 'kut', kut, 'kutilma', hisob - zarar, 'tushgan', tushgan, 'ulushK', ulush_k, 'ulushA', ulush_a) from tr where not r),
    'reestr', (select jsonb_build_object('hisob', hisob, 'zarar', zarar, 'kut', kut, 'kutilma', hisob - zarar, 'tushgan', tushgan, 'ulushK', ulush_k, 'ulushA', ulush_a) from tr where r),
    'xarajat', (select s from x),
    'foydaK', (select sum(hisob - zarar - ulush_k) from tr) - (select s from x),
    'foydaA', (select sum(tushgan - ulush_a) from tr) - (select s from x))
$function$;

CREATE OR REPLACE FUNCTION public.sayt_statistika(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); r jsonb;
begin
  perform public.sayt_admin(c);
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  with h as (select h.*, y.reestr from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and not y.reestr),
       t as (select t.* from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and not y.reestr and t.tolov_id is not null),
       oq as (select x.id, x.ism, (select coalesce(sum(summa - zarar), 0) from h where h.oqituvchi_id = x.id) k, (select coalesce(sum(summa), 0) from t where t.oqituvchi_id = x.id) tl
                from public.xodimlar x where exists (select 1 from public.oylik_hisob hh where hh.oqituvchi_id = x.id) or exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
              union all
              select null, '(o''qituvchisiz)', k, tl from (select (select coalesce(sum(summa - zarar), 0) from h where h.oqituvchi_id is null) k,
                                                                  (select coalesce(sum(summa), 0) from t where t.oqituvchi_id is null) tl) z where k <> 0 or tl <> 0),
       kassa as (select usul, sum(summa) s from public.tolovlar where not bekor and usul <> 'Zarar' and sana between v_oy and public.oy_oxiri(v_oy) group by usul)
  select jsonb_build_object(
    'oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(),
    'oqt', coalesce((select jsonb_agg(jsonb_build_object('nm', ism, 'kutilma', k, 'tolandi', tl, 'tolanmadi', greatest(k - tl, 0), 'foiz', case when k > 0 then round(tl * 100.0 / k) end) order by ism) from oq), '[]'),
    'jami', (select jsonb_build_object('nm', 'UMUMIY', 'kutilma', sum(k), 'tolandi', sum(tl), 'tolanmadi', greatest(sum(k) - sum(tl), 0), 'foiz', case when sum(k) > 0 then round(sum(tl) * 100.0 / sum(k)) end) from oq),
    'J', jsonb_build_object('eski', (select coalesce(sum(tq.summa), 0) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                                     where tq.oy is null and not tq.avans and not tl.bekor and tl.sana between v_oy and public.oy_oxiri(v_oy)),
                            'zarar', (select coalesce(sum(zarar + eski_zarar), 0) from public.oylik_hisob where oy = v_oy),
                            'kut', (select coalesce(sum(kut_zarar), 0) from h), 'kassa', (select coalesce(sum(s), 0) from kassa)),
    'ledger', coalesce((select jsonb_agg((select l from jsonb_array_elements(public.ledger(oq.id)) l where l ->> 'oy' = public.oy_matn(v_oy)) || jsonb_build_object('nm', oq.ism) order by oq.ism) from oq where oq.id is not null), '[]'),
    'usul', coalesce((select jsonb_object_agg(usul, s) from kassa), '{}'),
    'fanlar', (select jsonb_agg(jsonb_build_object('fan', f.nom,
                 'faol', (select count(*) from public.talaba_v v where v.fan_id = f.id and not v.ketgan),
                 'reestr', (select count(*) from public.talaba_v v where v.fan_id = f.id and not v.ketgan and v.reestr),
                 'yangi', (select count(*) from public.yozilishlar y where y.fan_id = f.id and y.qoshilgan between v_oy and public.oy_oxiri(v_oy) and y.qoshilgan > coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy)),
                 'ketdi', (select count(*) from public.yozilishlar y where y.fan_id = f.id and y.ketgan_sana between v_oy and public.oy_oxiri(v_oy))) order by f.tartib) from public.fanlar f where f.faol),
    'dinamika', (select jsonb_agg(jsonb_build_object('oy', public.oy_matn(m::date),
                   'kutilma', (select coalesce(sum(h.summa - h.zarar), 0) from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m::date and not y.reestr),
                   'tolandi', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = m::date and not y.reestr and t.tolov_id is not null),
                   'kassa', (select coalesce(sum(summa), 0) from public.tolovlar where not bekor and usul <> 'Zarar' and sana between m::date and public.oy_oxiri(m::date)),
                   'reestr', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = m::date and y.reestr)) order by m)
                 from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy), public.joriy_oy(), interval '1 month') m),
    'rUlush', public.soz_son('REESTR_ULUSH', 30))
  into r;
  return r;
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
    diq := coalesce((select jsonb_build_array(jsonb_build_object('tur', 'zarar', 'sarl', count(*) || ' ta ketgan o''quvchi qarzi tasdiq kutmoqda: ' || public.som_m(sum(t.kut)) || ' so''m',
                              'matn', 'Hisob-kitobini ko''rib, zararga o''tkazing yoki to''lovini yozing', 'havola', '#/qarzdorlar?b=kut'))
                              from public.talaba_v t where t.kut > 0 having count(*) > 0), '[]') || diq;
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'oqt', 'sarl', x.ism || ': "Ulush %" yozilmagan', 'matn', 'Oyligi 0 hisoblanyapti', 'havola', '#/oqituvchilar'))
                              from public.xodimlar x where x.faol and exists (select 1 from public.guruhlar g where g.oqituvchi_id = x.id)
                               and not exists (select 1 from public.oqituvchi_ulush u where u.xodim_id = x.id)), '[]');
    diq := diq || coalesce((select jsonb_agg(jsonb_build_object('tur', 'takror', 'sarl', 'Takror: ' || z.ism || ' (' || z.fan || ')', 'matn', z.qayer)) from (
                              select min(t.ism) ism, t.fan, string_agg(coalesce(t.guruh, '—') || ' (' || t.kod || ')', ', ') qayer
                                from public.talaba_v t where not t.ketgan group by t.fan, lower(t.ism) having count(*) > 1) z), '[]');
    diq := diq || coalesce((select jsonb_build_array(jsonb_build_object('tur', 'xato', 'sarl', count(*) || ' ta so''rov kutilmoqda', 'matn', 'Botga ulanish yoki kursga yozilish arizasi', 'havola', '#/sorovlar'))
                              from (select id from public.xodim_ulanish where holat = 'kutilmoqda' union all select id from public.ota_ona_farzand where holat = 'kutilmoqda'
                                    union all select id from public.ota_ona_matn_sorov where holat = 'kutilmoqda'
                                    union all select id from public.kurs_ariza where holat = 'kutilmoqda') z having count(*) > 0), '[]');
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
                 'belgilandi', public.dars_otildi(d.id)) order by g.dars_vaqti)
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
          'kut', (select coalesce(sum(kut_zarar), 0) from h),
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
      'kut', (select coalesce(sum(h.kut_zarar + h.kut_eski), 0) from public.oylik_hisob h where h.oy = m),
      'tushgan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t where t.oy = m and t.tolov_id is not null),
      'belgilanmagan', coalesce((select jsonb_agg(jsonb_build_object('fan', z.fan, 'guruh', z.guruh, 'soni', z.n) order by z.fan, z.guruh) from (
          select f.nom fan, g.nom guruh, count(*) n
            from public.darslar d join public.guruhlar g on g.id = d.guruh_id join public.fanlar f on f.id = g.fan_id
           where d.holat = 'rejada' and d.sana between m and public.oy_oxiri(m) and d.sana < b
             and not public.dars_otildi(d.id)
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

CREATE OR REPLACE FUNCTION public.sayt_ulushtafsil(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; oid uuid; v_ism text;
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy());
begin
  if adm and nullif(p ->> 'ism', '') is not null then
    select id, ism into oid, v_ism from public.xodimlar where ism = p ->> 'ism' and faol order by (rol = 'oqituvchi') desc limit 1;
  else
    oid := coalesce((c ->> 'oqt')::uuid, (c ->> 'xodim')::uuid);
    select ism into v_ism from public.xodimlar where id = oid;
  end if;
  if oid is null then perform public.xato('O''qituvchi topilmadi'); end if;
  return jsonb_build_object('ism', v_ism, 'oy', public.oy_matn(v_oy),
    'foiz', public.ulush_foiz(oid, v_oy, false), 'rFoiz', public.ulush_foiz(oid, v_oy, true),
    -- shu oyda berilishi kerak bo'lgan ulushlar (to'lov qaysi oy uchun bo'lsa ham — pul shu oyda tushgan)
    'qatorlar', coalesce((select jsonb_agg(jsonb_build_object(
        'ism', o.fish, 'kod', y.kod, 'fan', f.nom, 'reestr', y.reestr, 'sana', tl.sana, 'usul', tl.usul,
        'uchun', case when t.avans then 'avans' when t.oy is null then 'eski' else public.oy_matn(t.oy) end,
        'summa', t.summa, 'ulush', t.ulush, 'foiz', round(t.ulush * 100.0 / nullif(t.summa, 0)))
        order by y.reestr, o.fish, tl.sana, t.id)
      from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
      join public.fanlar f on f.id = y.fan_id left join public.tolovlar tl on tl.id = t.tolov_id
     where t.oqituvchi_id = oid and t.ulush_oyi = v_oy and t.ulush <> 0), '[]'),
    -- shu oy uchun hisoblangan, lekin hali to'lanmagan — to'langanda ulush qo'shiladi
    'kutilmoqda', coalesce((select jsonb_agg(jsonb_build_object('ism', z.fish, 'kod', z.kod, 'fan', z.fan, 'reestr', z.reestr,
        'hisob', z.summa, 'tolandi', z.tolandi, 'qoldi', z.summa - z.tolandi - z.zarar,
        'kutilganUlush', public.yaxlit((z.summa - z.tolandi - z.zarar) * public.ulush_foiz(oid, v_oy, z.reestr) / 100, 1000)) order by z.reestr, z.fish)
      from (select o.fish, y.kod, f.nom fan, y.reestr, h.summa, h.zarar + h.kut_zarar zarar,
                   coalesce((select sum(tq.summa) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                              where tq.yozilish_id = y.id and tq.oy = v_oy and not tl.bekor and tl.usul <> 'Zarar'), 0) tolandi
              from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id join public.oquvchilar o on o.id = y.oquvchi_id
              join public.fanlar f on f.id = y.fan_id
             where h.oqituvchi_id = oid and h.oy = v_oy and h.summa > 0) z
     where z.summa - z.tolandi - z.zarar > 0), '[]'));
end $function$;

-- ---------------------------------------------------------------- Ota-ona: ketgan bolaning tarixi ham ochiladi (oxirgi o'qigan oyi), qarz yashirilmaydi
CREATE OR REPLACE FUNCTION public.mini_farzand(p_init text, p_oquvchi integer, p_oy text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  oo public.ota_onalar := public.mini_ota_ona_(p_init); o public.oquvchilar; b date := public.bugun();
  v_oy date := coalesce(public.oy_sana(p_oy), public.joriy_oy()); ox date; boshi date; fanlar jsonb;
begin
  if not exists (select 1 from public.ota_ona_farzand where ota_ona_id = oo.id and oquvchi_id = p_oquvchi and holat = 'tasdiqlangan') then
    perform public.xato('Bu o''quvchi sizga biriktirilmagan (yoki hali tasdiqlanmagan)');
  end if;
  select * into o from public.oquvchilar where id = p_oquvchi and ochirilgan_vaqt is null;
  if o.id is null then perform public.xato('O''quvchi topilmadi'); end if;
  boshi := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, v_oy);
  if v_oy < boshi or v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  -- hozirgi oyda hech qayerda o'qimayapti — ma'lumot yo'q deb turmasin, oxirgi o'qigan oyi ochilsin
  if nullif(p_oy, '') is null and not exists (select 1 from public.yozilishlar y where y.oquvchi_id = o.id and (y.holat = 'Faol' or y.ketgan_sana >= v_oy)) then
    v_oy := greatest(boshi, coalesce((select public.oy_boshi(max(y.ketgan_sana)) from public.yozilishlar y where y.oquvchi_id = o.id and y.holat = 'Ketgan'), v_oy));
  end if;
  ox := public.oy_oxiri(v_oy);

  with yz as (
    select y.*, f.nom fan from public.yozilishlar y join public.fanlar f on f.id = y.fan_id
     where y.oquvchi_id = o.id and (y.holat = 'Faol' or y.ketgan_sana >= v_oy)
       and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox)),
  -- oydagi darslar (a'zo bo'lgan kunlari), faqat bugungacha va o'tilganlari (kimdir belgilangan)
  dr as (
    select yz.id yid, d.id dars_id, d.sana, g.nom guruh, case when kel.k and v.manba <> 'kelajak_edu' then null else v.keldi end keldi, v.vazifa,
           case when kel.k then coalesce(v.manba = 'kelajak_edu', false) else public.dars_otildi(d.id) end otildi
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.darslar d on d.guruh_id = a.guruh_id and d.holat = 'rejada' and d.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox), b)
      join public.guruhlar g on g.id = d.guruh_id
      left join public.davomat v on v.dars_id = d.id and v.yozilish_id = yz.id
      cross join lateral (select yz.reestr and v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') k) kel),
  ts as (
    select yz.id yid, tt.id, tt.sana, coalesce(tt.nom, 'Test') nom, tt.max_ball, tb.ball,
           (select round(avg(tb2.ball / tt.max_ball) * 100) from public.test_ballari tb2 where tb2.test_id = tt.id) guruh_foiz,
           (select count(*) + 1 from public.test_ballari tb3 where tb3.test_id = tt.id and tb3.ball > tb.ball) orin,
           (select count(*) from public.test_ballari tb4 where tb4.test_id = tt.id) soni
      from yz join public.azolik a on a.yozilish_id = yz.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
      join public.testlar tt on tt.guruh_id = a.guruh_id and not tt.bekor and tt.sana between greatest(v_oy, a.boshlanish) and least(ox, coalesce(a.tugash, ox))
      left join public.test_ballari tb on tb.test_id = tt.id and tb.yozilish_id = yz.id)
  select coalesce(jsonb_agg(jsonb_build_object(
      'kod', yz.kod, 'fan', yz.fan, 'reestr', yz.reestr, 'holat', yz.holat, 'ketganSana', yz.ketgan_sana,
      'guruh', g.nom, 'oqituvchi', coalesce(x.ism, ''), 'kunlar', coalesce(public.kunlar_matn(g.dars_kunlari), ''), 'vaqt', to_char(g.dars_vaqti, 'HH24:MI'),
      'darslar', coalesce((select jsonb_agg(jsonb_build_object('sana', dr.sana, 'keldi', dr.keldi, 'vazifa', dr.vazifa, 'otildi', dr.otildi) order by dr.sana)
                             from (select distinct on (dars_id) * from dr where dr.yid = yz.id) dr), '[]'),
      'kel', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi),
      'otilgan', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.otildi),
      'vazifa', (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.vazifa),
      'testlar', coalesce((select jsonb_agg(jsonb_build_object('sana', ts.sana, 'nom', ts.nom, 'max', ts.max_ball, 'ball', ts.ball,
                             'foiz', case when ts.ball is not null then round(ts.ball / ts.max_ball * 100) end, 'guruhFoiz', ts.guruh_foiz,
                             'orin', case when ts.ball is not null then ts.orin end, 'soni', ts.soni) order by ts.sana, ts.id)
                             from ts where ts.yid = yz.id), '[]'),
      'ozlashtirish', (select round(avg(ts.ball / ts.max_ball) * 100) from ts where ts.yid = yz.id and ts.ball is not null),
      'tolov', case when yz.reestr then jsonb_build_object('reestr', true) else jsonb_build_object(
          'narx', (select n.narx from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= v_oy order by n.oydan desc limit 1),
          'cheg', (select n.chegirma_foiz from public.narxlar n where n.yozilish_id = yz.id and n.oydan <= v_oy order by n.oydan desc limit 1),
          'hisob', (select h.summa from public.oylik_hisob h where h.yozilish_id = yz.id and h.oy = v_oy),
          'tolandi', coalesce((select sum(tq.summa) from public.tolov_taqsimot tq join public.tolovlar tl on tl.id = tq.tolov_id
                                where tq.yozilish_id = yz.id and tq.oy = v_oy and not tl.bekor and tl.usul <> 'Zarar'), 0),
          'qarz', coalesce(bl.qarz, 0) + coalesce(bl.avto_zarar, 0), 'avans', coalesce(bl.avans, 0), 'qarzOylar', case when coalesce(bl.avto_zarar, 0) > 0
                          then (select jsonb_agg(q ->> 'oy') from jsonb_array_elements(public.oy_hisobi(yz.id)) q where (q ->> 'kut')::bigint > 0) else to_jsonb(coalesce(bl.qarz_oylar, '{}')) end,
          'oxirgi', coalesce((select jsonb_agg(jsonb_build_object('sana', tl.sana, 'summa', tl.summa, 'usul', tl.usul) order by tl.sana desc, tl.id desc)
                               from (select * from public.tolovlar tl where tl.yozilish_id = yz.id and not tl.bekor and tl.usul <> 'Zarar'
                                      order by tl.sana desc, tl.id desc limit 5) tl), '[]')) end
    ) order by yz.fan), '[]')
    into fanlar
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.balans bl on bl.yozilish_id = yz.id;

  return jsonb_build_object('id', o.id, 'fish', o.fish, 'oy', public.oy_matn(v_oy), 'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select jsonb_agg(public.oy_matn(m::date) order by m desc) from generate_series(boshi, public.joriy_oy(), interval '1 month') m),
    'fanlar', fanlar, 'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'markazTel', coalesce(public.soz('MARKAZ_TELEFON') #>> '{}', ''));
end $function$;

-- ---------------------------------------------------------------- Bildirishnomalar: oxirgi 4 kun (bugun va undan oldingi 3 kun)
create or replace function public.bildirishnoma_chegara() returns timestamptz language sql stable security definer set search_path = public as $$
  select (public.bugun() - (greatest(coalesce(public.soz_son('BILDIRISHNOMA_KUN', 4)::int, 4), 1) - 1))::timestamp at time zone 'Asia/Tashkent' $$;
create or replace function public.bildirishnoma_tozala() returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from public.bildirishnomalar where vaqt < public.bildirishnoma_chegara();
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.bildirishnoma_chegara(), public.bildirishnoma_tozala() from public, anon, authenticated;
CREATE OR REPLACE FUNCTION public.sayt_bildirishnomalar(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  if coalesce((p ->> 'oqildi')::boolean, false) then update public.bildirishnomalar set oqildi = true where not oqildi; end if;
  return jsonb_build_object(
    'oqilmagan', (select count(*) from public.bildirishnomalar where not oqildi and vaqt >= public.bildirishnoma_chegara()),
    'royxat', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'turi', turi, 'sarlavha', sarlavha, 'matn', coalesce(matn, ''), 'havola', coalesce(havola, ''),
                 'oqildi', oqildi, 'vaqt', vaqt, 'malumot', malumot) order by id desc)
                 from (select * from public.bildirishnomalar where vaqt >= public.bildirishnoma_chegara() and ((p ->> 'turi') is null or turi like (p ->> 'turi') || '%') order by id desc limit 60) b), '[]'));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_men(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  return jsonb_build_object(
    'foy', jsonb_build_object('login', c ->> 'login', 'ism', c ->> 'ism',
                              'rol', case c ->> 'rol' when 'superadmin' then 'admin' when 'kassir' then 'kassir' else 'oqituvchi' end, 'oqituvchi', c ->> 'ism'),
    'sifatida', c ->> 'sifatida', 'admin', (c ->> 'admin')::boolean, 'kassir', coalesce((c ->> 'kassir')::boolean, false), 'oqt', c ->> 'oqt_ism',
    -- superadmin o'zi ham o'qituvchimi (o'z guruhlari bor) — Admin / O'qituvchi almashtirgichi
    'menOqt', c ->> 'rol' = 'superadmin' and exists (select 1 from public.guruhlar g where g.oqituvchi_id = (c ->> 'xodim')::uuid and g.holat = 'Faol'),
    'markaz', coalesce(public.soz('MARKAZ_NOMI') #>> '{}', 'Doston''s Academy'),
    'oqituvchilar', case when c ->> 'rol' = 'superadmin' then
        coalesce((select jsonb_agg(ism order by ism) from (select distinct x.ism from public.xodimlar x join public.guruhlar g on g.oqituvchi_id = x.id where x.faol) z), '[]') else '[]' end,
    'fanlar', (select coalesce(jsonb_agg(nom order by tartib, id), '[]') from public.fanlar where faol),
    'filiallar', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nom', nom) order by id), '[]') from public.filiallar where faol),
    'joriy', public.oy_matn(public.joriy_oy()),
    'oylar', (select coalesce(jsonb_agg(public.oy_matn(m::date) order by m), '[]') from generate_series(coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, public.joriy_oy()), public.joriy_oy(), interval '1 month') m),
    'yopiq', (select coalesce(jsonb_agg(public.oy_matn(oy) order by oy), '[]') from public.oy_yopish),
    'kelajakSinx', case when c ->> 'rol' = 'superadmin' then (select max(vaqt) from public.kelajak_sinx) end,
    'pinDaqiqa', coalesce((public.soz('SAYT_PIN_DAQIQA') #>> '{}')::int, 60),
    'sorovSoni', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.xodim_ulanish where holat = 'kutilmoqda')
                   + (select count(*) from public.ota_ona_farzand where holat = 'kutilmoqda') + (select count(*) from public.ota_ona_matn_sorov where holat = 'kutilmoqda')
                   + (select count(*) from public.kurs_ariza where holat = 'kutilmoqda') else 0 end,
    'bildirishnoma', case when c ->> 'rol' = 'superadmin' then (select count(*) from public.bildirishnomalar where not oqildi and vaqt >= public.bildirishnoma_chegara()) else 0 end,
    'yangilandi', now(), 'versiya', '2.0');
end $function$;

CREATE OR REPLACE FUNCTION public.kunlik_ish()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m date; d int; n int := 0;
begin
  d := public.hamma_darslar();
  -- oy avtomatik yopilmaydi: admin «Oyni yopish» sahifasida tasdiqlaydi
  perform public.hammasini_hisobla();
  perform public.bildirishnoma_tozala();
  delete from public.amal_kalitlari where vaqt < now() - interval '30 days';
  return jsonb_build_object('darslar', d, 'yopildi', n);
end $function$;

-- ---------------------------------------------------------------- Mavjud ma'lumot: yangi qoida bilan qayta hisob, eski bildirishnomalar tozalanadi
select public.hammasini_hisobla();
select public.bildirishnoma_tozala();
