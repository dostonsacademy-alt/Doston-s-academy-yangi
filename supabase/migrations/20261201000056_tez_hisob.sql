-- 56-qism (foydalanuvchi so'rovi, 24.12.2026): «Noyabrni qayta ochish» — canceling statement due to statement timeout
--   • hisobla(): vaqtinchalik jadval o'rniga massiv, Kelajak edu natijasi faqat pul oylari uchun va hammaga bir marta o'qiladi (natija o'zgarmaydi)
--   • oyni ochish / yopish / «Yangilash»: hamma o'quvchi bo'lib-bo'lib hisoblanadi, chala qolsa har daqiqadagi ish tugatadi
-- Qayta hisoblash navbati: hamma summa qayta hisoblanishi kerak bo'lganda ish bo'laklarga bo'linadi (bitta so'rov 8, Telegram ichida 3 soniyadan oshmaydi)
create table if not exists public.hisob_navbat (yozilish_id int primary key references public.yozilishlar (id) on delete cascade, vaqt timestamptz not null default clock_timestamp());
alter table public.hisob_navbat enable row level security;
revoke all on public.hisob_navbat from anon, authenticated;

-- Kelajak edu natijasi bir marta o'qiladi va shu tranzaksiya ichida hisobla() ga beriladi
create or replace function public.kelajak_kesh(p_yoq boolean default true) returns void language plpgsql security definer set search_path = public as $$
declare m date; kp date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); b date := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01');
begin
  for m in select generate_series(greatest(kp, b), public.joriy_oy(), interval '1 month')::date loop
    perform set_config('app.ky_' || to_char(m, 'YYYYMM'), case when p_yoq then
      (select coalesce(jsonb_object_agg(k.yozilish_id, jsonb_build_array(k.keldi, k.umumiy)), '{}')::text from public.kelajak_yozilish(m) k) else '' end, true);
  end loop;
end $$;

create or replace function public.hisobla_kop(p_ids int[]) returns int language plpgsql security definer set search_path = public as $$
declare y int; n int := 0;
begin
  perform public.kelajak_kesh(true);
  foreach y in array coalesce(p_ids, '{}') loop perform public.hisobla(y); n := n + 1; end loop;
  perform public.kelajak_kesh(false);
  return n;
end $$;

create or replace function public.hammasini_hisobla() returns int language sql security definer set search_path = public as $$
  select public.hisobla_kop(array(select id from public.yozilishlar order by id)) $$;

create or replace function public.hisob_navbatga() returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into public.hisob_navbat (yozilish_id) select id from public.yozilishlar order by id
    on conflict (yozilish_id) do update set vaqt = clock_timestamp();   -- navbatda bo'lsa ham — yangi ma'lumot bilan yana hisoblanadi
  select count(*) into n from public.hisob_navbat;
  return n;
end $$;

-- Navbatdan p_ms millisoniya ichida ulgurganicha hisoblaydi; nechta qolganini qaytaradi. Boshqa joyda ishlayotgan bo'lsa — kutmaydi
create or replace function public.hisob_navbat_ishla(p_ms int default 1500) returns int language plpgsql security definer set search_path = public as $$
declare r record; n int; t timestamptz := clock_timestamp();
begin
  if pg_try_advisory_xact_lock(hashtext('hisob_navbat')) and exists (select 1 from public.hisob_navbat) then
    perform public.kelajak_kesh(true);
    for r in select yozilish_id, vaqt from public.hisob_navbat order by yozilish_id loop
      perform public.hisobla(r.yozilish_id);
      delete from public.hisob_navbat where yozilish_id = r.yozilish_id and vaqt = r.vaqt;
      exit when clock_timestamp() - t > p_ms * interval '1 millisecond';
    end loop;
    perform public.kelajak_kesh(false);
  end if;
  select count(*) into n from public.hisob_navbat;
  return n;
end $$;

create or replace function public.oyni_muzlat(p_oy date, p_xodim uuid default null) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update public.oylik_hisob set yopilgan = true where oy = public.oy_boshi(p_oy) and not yopilgan;
  get diagnostics n = row_count;
  insert into public.oy_yopish (oy, yopdi) values (public.oy_boshi(p_oy), p_xodim) on conflict (oy) do nothing;
  return n;
end $$;

-- Sayt: boshlangan qayta hisoblashni davom ettiradi (qoldi = 0 bo'lguncha qayta chaqiriladi)
create or replace function public.sayt_hisobdavom(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform public.sayt_admin(public.sayt_ctx(p));
  return jsonb_build_object('jami', (select count(*) from public.yozilishlar), 'qoldi', public.hisob_navbat_ishla(1500));
end $$;

revoke execute on function public.kelajak_kesh(boolean), public.hisobla_kop(int[]), public.hammasini_hisobla(), public.hisob_navbatga(), public.hisob_navbat_ishla(int), public.oyni_muzlat(date, uuid), public.sayt_hisobdavom(jsonb) from public, anon, authenticated;
grant execute on function public.sayt_hisobdavom(jsonb) to authenticated;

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
  gk int[]; oxg int; kesh text;   -- gk: oyning har kuni qaysi guruhda faol (1-element — oyning 1-kuni)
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
    select array_agg((select a.guruh_id from public.azolik a
                      where a.yozilish_id = p_y and a.boshlanish <= m + k and (a.tugash is null or a.tugash >= m + k)
                        and (y.holat <> 'Ketgan' or m + k <= y.ketgan_sana)        -- ketgan kunidan keyin faol emas
                      order by a.boshlanish desc, a.id desc limit 1) order by k) into gk
      from generate_series(0, mox - m) k;
    oxg := gk[mox - m + 1]; asosiy := null;
    select u.g into asosiy from unnest(gk) with ordinality u(g, k) where u.g is not null group by u.g order by count(*) desc, min(u.k) limit 1;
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
          ke := null; kj := null;
          if m >= kpul then   -- turli kunlar bir martadan. Ko'p o'quvchi hisoblanayotganda oy bir marta o'qiladi (kelajak_kesh)
            kesh := nullif(current_setting('app.ky_' || to_char(m, 'YYYYMM'), true), '');
            if kesh is not null then ke := (kesh::jsonb -> p_y::text ->> 0)::int; kj := (kesh::jsonb -> p_y::text ->> 1)::int;
            else select ky.keldi, ky.umumiy into ke, kj from public.kelajak_yozilish(m) ky where ky.yozilish_id = p_y; end if;
          end if;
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
            select count(*) into jami from generate_subscripts(gk, 1) k where coalesce(array_length(hA, 1), 0) = 0 or extract(dow from m + k - 1)::smallint = any (hA);
            kel := least(kel, jami);
            v_summa := case when jami > 0 then public.yaxlit(sof * kel / jami, yP) else 0 end;
          elsif array_position(gk, null) is null then
            v_summa := sof;
          else
            select dars_kunlari into hA from public.guruhlar where id = asosiy;
            if coalesce(array_length(hA, 1), 0) > 0 then
              select count(*) into jami from generate_subscripts(gk, 1) k where extract(dow from m + k - 1)::smallint = any (hA);
              select count(*) into bor from unnest(gk) with ordinality k(guruh_id, n) left join public.guruhlar g on g.id = k.guruh_id
               where k.guruh_id is not null
                 and extract(dow from m + k.n::int - 1)::smallint = any (case when coalesce(array_length(g.dars_kunlari, 1), 0) > 0 then g.dars_kunlari else hA end);
            else
              select count(*), count(u.g) into jami, bor from unnest(gk) u(g);
            end if;
            v_summa := case when jami > 0 then public.yaxlit(sof * least(bor::numeric / jami, 1), yP) else 0 end;
            jami := null; bor := null;
          end if;
        end if;
      end if;
    end if;
    insert into public.oylik_hisob (yozilish_id, oy, summa, guruh_id, oqituvchi_id, turi, dav_kel, dav_jami, ota_ona_qismi, yopilgan)
    values (p_y, m, v_summa,
            coalesce(asosiy, oxg),
            case when coalesce(asosiy, oxg) is not null
                 then public.guruh_oqituvchisi(coalesce(asosiy, oxg), least(mox, greatest(public.bugun(), m))) end,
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
    when 'oqituvchi_ulush' then perform public.hisob_navbatga(); perform public.hisob_navbat_ishla(1500);   -- qolgani bir daqiqada orqa fonda
    when 'reestr_narx' then
      perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  end case;
  return null;
end $function$;

CREATE OR REPLACE FUNCTION public.kelajak_hisobla()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare mx bigint; r record; y int; n int := 0; pul boolean := false;
        kp date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
begin
  if not pg_try_advisory_xact_lock(hashtext('kelajak_hisobla')) then return 0; end if;
  select max(id) into mx from public.kelajak_sinx where hisoblandi is null;
  if mx is null then return 0; end if;
  -- har oy uchun faqat oxirgi sinxron (bir daqiqada bir nechta kelgan bo'lsa)
  for r in select distinct on (oy) oy, vaqt from public.kelajak_sinx where hisoblandi is null and id <= mx order by oy, id desc loop
    perform public.kelajak_sinx_ishla(r.oy, r.vaqt);
    pul := pul or r.oy >= kp;
  end loop;
  if pul then n := public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id)); end if;
  update public.kelajak_sinx set hisoblandi = now() where hisoblandi is null and id <= mx;
  return n;
end $function$;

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
  perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  return jsonb_build_object('ok', true, 'kod', yz.kod);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_kelajakmos(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); t public.kelajak_togarak; f int := nullif(p ->> 'fan', '')::int; y int;
begin
  perform public.sayt_admin(c);
  select * into t from public.kelajak_togarak where id = (p ->> 'togarak')::bigint;
  if t.id is null then perform public.xato('To''garak topilmadi'); end if;
  if f is not null and not exists (select 1 from public.fanlar where id = f) then perform public.xato('Fan topilmadi'); end if;
  update public.kelajak_togarak set fan_id = f where id = t.id;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'kelajak_togarak', 'Fanga biriktirildi', t.id::text, jsonb_build_object('fan_id', t.fan_id), jsonb_build_object('fan_id', f, 'nom', t.nom));
  perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  return jsonb_build_object('ok', true);
end $function$;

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
  perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrdars(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); n int := nullif(p ->> 'soni', '')::int; y int;
begin
  perform public.sayt_admin(c);
  if v_oy is null or v_oy > public.joriy_oy() then perform public.xato('Oy noto''g''ri'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato_kod(public.oy_nomi(v_oy) || ' yopilgan — dars sonini o''zgartirib bo''lmaydi', 'OY_YOPIQ'); end if;
  if n is null or n not between 1 and 31 then perform public.xato('Dars soni 1 dan 31 gacha bo''lsin'); end if;
  insert into public.reestr_oy (oy, dars_soni, kim) values (v_oy, n, (c ->> 'xodim')::uuid)
  on conflict (oy) do update set dars_soni = excluded.dars_soni, kim = excluded.kim, vaqt = now();
  perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'soni', n,
    'summa', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h join public.yozilishlar yz on yz.id = h.yozilish_id where h.oy = v_oy and yz.reestr));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_yangila(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p);
begin
  perform public.sayt_admin(c);
  perform public.hamma_darslar();
  if not coalesce((p ->> 'qism')::boolean, false) then return jsonb_build_object('hisoblandi', public.hammasini_hisobla()); end if;
  return jsonb_build_object('jami', public.hisob_navbatga(), 'qoldi', public.hisob_navbat_ishla(1500));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyoch(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); sabab text := trim(coalesce(p ->> 'sabab', '')); n int;
begin
  perform public.sayt_admin(c);
  if not public.oy_yopiqmi(v_oy) then perform public.xato('Bu oy yopilmagan'); end if;
  if length(sabab) < 3 then perform public.xato('Nima uchun ochilayotganini yozing'); end if;
  delete from public.oy_yopish where oy = v_oy;
  update public.oylik_hisob set yopilgan = false where oy = v_oy;
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values ((c ->> 'xodim')::uuid, 'oy_yopish', 'Oy qayta ochildi', public.oy_matn(v_oy), null, jsonb_build_object('sabab', sabab));
  n := public.hisob_navbatga();
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'jami', n, 'qoldi', public.hisob_navbat_ishla(1500));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_oyyop(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); n int;
begin
  perform public.sayt_admin(c);
  if v_oy is null then perform public.xato('Oy tanlanmagan'); end if;
  if v_oy >= public.joriy_oy() then perform public.xato('Faqat tugagan oyni yopish mumkin'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato(public.oy_nomi(v_oy) || ' allaqachon yopilgan'); end if;
  if coalesce((p ->> 'qism')::boolean, false) then
    -- avval hamma qayta hisoblanadi (bo'lib-bo'lib), tugagach oy muzlatiladi; chala qolsa — oy ochiqligicha turadi
    if not coalesce((p ->> 'davom')::boolean, false) then perform public.hisob_navbatga(); end if;
    n := public.hisob_navbat_ishla(1500);
    if n > 0 then return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'yopildi', false, 'jami', (select count(*) from public.yozilishlar), 'qoldi', n); end if;
    n := public.oyni_muzlat(v_oy, (c ->> 'xodim')::uuid);
  else n := public.oyni_yop(v_oy, (c ->> 'xodim')::uuid); end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'nom', public.oy_nomi(v_oy), 'qator', n, 'yopildi', true, 'qoldi', 0);
end $function$;

CREATE OR REPLACE FUNCTION public.oyni_yop(p_oy date, p_xodim uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_oy >= public.joriy_oy() then perform public.xato('Faqat o''tgan oyni yopish mumkin'); end if;
  perform public.hammasini_hisobla();
  return public.oyni_muzlat(p_oy, p_xodim);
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
    'hisobQoldi', (select count(*) from public.hisob_navbat),   -- hali qayta hisoblanayotgan o'quvchilar
    'yangilandi', now(), 'versiya', '2.0');
end $function$;

