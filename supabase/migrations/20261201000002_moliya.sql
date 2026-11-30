-- =====================================================================
--  DOSTON ACADEMY — BAZA, 2-qism: darslar jadvali va moliya hisobi
--  Qoidalar Moliya v11.0 (Google Apps Script) bilan bir xil:
--   • Butun oy faol — to'liq narx (chegirma CHEGIRMA_YAXLITLASH ga yaxlitlanadi)
--   • Oy o'rtasida kelgan / ketgan / guruh almashgan — faol kunlardagi dars kunlari soniga mutanosib
--     (PROPORSIYA_YAXLITLASH ga yaxlit). Qoldirilgan darslar ayirilmaydi.
--   • Ketgan OYI uchun pul 0; shu oygacha to'lanmagan qarz (eski qarz ham) — avtomatik zarar
--   • Reestr: REESTR_NARX × kelgan darslar ÷ oydagi rejadagi darslar (REESTR_YAXLITLASH)
--   • To'lov avval eski qarzni, keyin eng eski oyni yopadi (FIFO); ortgani — avans
--   • O'qituvchi ulushi faqat tushgan puldan, o'sha oyni o'qitgan ustozga; kech to'langan bo'lsa —
--     to'langan oyda beriladi. "Zarar" yozilgandan keyingi to'lovlardan ulush yo'q
--   • Yopilgan oy (hozirgi "Arxiv") summasi va o'qituvchisi o'zgarmaydi
-- =====================================================================

alter table public.azolik add column sabab text check (sabab in ('ketdi', 'otdi'));   -- tugash sababi: ketdi / boshqa guruhga o'tdi
alter table public.oylik_hisob
  add column eski_zarar     bigint not null default 0,    -- tizimdan oldingi qarzdan zarar (shu oyda yozilgan)
  add column ota_ona_qismi  bigint not null default 0;    -- reestr: ota-ona to'laydigan qism (hozir 0)

-- Har yozilishning qisqa balansi (hisobla() yozadi) — ro'yxatlar va bot uchun tez
create table public.balans (
  yozilish_id  int primary key references public.yozilishlar (id),
  hisob        bigint not null default 0,      -- o'tgan va joriy oylar hisobi
  tolangan     bigint not null default 0,      -- haqiqiy to'lovlar ("Zarar" emas)
  zarar        bigint not null default 0,      -- avtomatik + qo'lda
  avto_zarar   bigint not null default 0,
  qarz         bigint not null default 0,      -- to'lanmagan (zarardan keyin)
  qarz_oldin   bigint not null default 0,      -- joriy oydan oldingi (eski qarz ham)
  qarz_joriy   bigint not null default 0,
  qarz_oylar   text[] not null default '{}',   -- 'ESKI' yoki '2026-11'
  avans        bigint not null default 0,
  yangilangan  timestamptz not null default now()
);
alter table public.balans enable row level security;
revoke all on public.balans from anon, authenticated;
grant select on public.balans to authenticated;
create policy superadmin_oqish on public.balans for select to authenticated using (public.men_superadmin());

insert into public.sozlamalar (kalit, qiymat, izoh) values
  ('ULUSH_YAXLITLASH',     '1000',   'O''qituvchi ulushi yaxlitlanadi (so''m)'),
  ('REESTR_DAVOMAT_MANBA', '"sayt"', 'Reestr davomati: sayt yoki kelajak_edu')
on conflict (kalit) do nothing;

-- ---------------------------------------------------------------- Sana yordamchilari (Toshkent vaqti)
-- app.bugun — faqat sinov uchun (sanani qo'lda berish); oddiy ishda bo'sh
create or replace function public.bugun() returns date language sql stable as $$
  select coalesce(nullif(current_setting('app.bugun', true), '')::date, (now() at time zone 'Asia/Tashkent')::date)
$$;
create or replace function public.oy_boshi(d date) returns date language sql immutable as $$ select date_trunc('month', d)::date $$;
create or replace function public.oy_oxiri(d date) returns date language sql immutable as $$ select (date_trunc('month', d) + interval '1 month - 1 day')::date $$;
create or replace function public.joriy_oy() returns date language sql stable as $$ select public.oy_boshi(public.bugun()) $$;
create or replace function public.soz_son(k text, std numeric) returns numeric
language sql stable security definer set search_path = public as $$ select coalesce((public.soz(k) #>> '{}')::numeric, std) $$;
create or replace function public.yaxlit(x numeric, q numeric) returns bigint language sql immutable as $$ select (round(x / q) * q)::bigint $$;

-- Guruhning shu kundagi o'qituvchisi (tarixdan; bo'lmasa — hozirgisi)
create or replace function public.guruh_oqituvchisi(g int, d date) returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select oqituvchi_id from public.guruh_oqituvchi where guruh_id = g and boshlanish <= d and (tugash is null or tugash >= d) order by boshlanish desc limit 1),
    (select oqituvchi_id from public.guruhlar where id = g))
$$;

-- O'qituvchi ulushi % (shu oyda amal qilgan)
create or replace function public.ulush_foiz(o uuid, m date, reestr boolean) returns numeric
language sql stable security definer set search_path = public as $$
  select case when reestr then coalesce(
      (select reestr_ulush_foiz from public.oqituvchi_ulush where xodim_id = o and oydan <= m and reestr_ulush_foiz is not null order by oydan desc limit 1),
      public.soz_son('REESTR_ULUSH', 30))
    else coalesce((select ulush_foiz from public.oqituvchi_ulush where xodim_id = o and oydan <= m order by oydan desc limit 1), 0) end
$$;

-- =====================================================================
--  DARSLAR: guruh jadvalidan avtomatik
-- =====================================================================
-- Guruh uchun [dan, gacha] oralig'ida dars kunlarini yaratadi; jadval o'zgargan bo'lsa — kelgusi
-- (davomati yo'q) mos kelmaydigan darslar "bekor", qayta mos kelganlari tiklanadi.
create or replace function public.guruh_darslari(p_guruh int, p_dan date default null, p_gacha date default null) returns int
language plpgsql security definer set search_path = public as $$
declare g public.guruhlar; dan date; gacha date; n int;
begin
  select * into g from public.guruhlar where id = p_guruh;
  if g.id is null then return 0; end if;
  dan := coalesce(p_dan, public.joriy_oy());
  gacha := coalesce(p_gacha, public.oy_oxiri((public.joriy_oy() + interval '1 month')::date));
  -- jadvalga mos kelmay qolgan kelgusi darslar (belgisi yo'q) — bekor
  update public.darslar d set holat = 'bekor', izoh = 'jadval o''zgardi'
   where d.guruh_id = g.id and d.sana >= public.bugun() and d.holat = 'rejada'
     and not (extract(dow from d.sana)::smallint = any (g.dars_kunlari) and g.holat = 'Faol')
     and not exists (select 1 from public.davomat v where v.dars_id = d.id);
  -- jadvalga qayta mos kelganlar — tiklanadi
  update public.darslar d set holat = 'rejada', izoh = null
   where d.guruh_id = g.id and d.sana >= public.bugun() and d.holat = 'bekor' and d.izoh = 'jadval o''zgardi'
     and extract(dow from d.sana)::smallint = any (g.dars_kunlari) and g.holat = 'Faol';
  if g.holat <> 'Faol' then return 0; end if;
  insert into public.darslar (guruh_id, sana)
  select g.id, k::date from generate_series(dan, gacha, interval '1 day') k
   where extract(dow from k)::smallint = any (g.dars_kunlari)
  on conflict (guruh_id, sana) do nothing;
  get diagnostics n = row_count;
  return n;
end $$;

-- Barcha faol guruhlar: joriy va keyingi oy darslari (har kuni cron)
create or replace function public.hamma_darslar() returns int
language plpgsql security definer set search_path = public as $$
declare g int; n int := 0;
begin
  for g in select id from public.guruhlar where holat = 'Faol' loop n := n + public.guruh_darslari(g); end loop;
  return n;
end $$;

-- =====================================================================
--  HISOBLASH: bitta yozilish (o'quvchi-fan) uchun oylik hisob, taqsimot, balans
-- =====================================================================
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

create or replace function public.hammasini_hisobla() returns int
language plpgsql security definer set search_path = public as $$
declare y int; n int := 0;
begin
  for y in select id from public.yozilishlar order by id loop perform public.hisobla(y); n := n + 1; end loop;
  return n;
end $$;

-- =====================================================================
--  OYNI YOPISH (hozirgi "Arxiv"): o'tgan oylar summasi va o'qituvchisi muzlatiladi
-- =====================================================================
create or replace function public.oyni_yop(p_oy date, p_xodim uuid default null) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if p_oy >= public.joriy_oy() then perform public.xato('Faqat o''tgan oyni yopish mumkin'); end if;
  perform public.hammasini_hisobla();
  update public.oylik_hisob set yopilgan = true where oy = public.oy_boshi(p_oy) and not yopilgan;
  get diagnostics n = row_count;
  insert into public.oy_yopish (oy, yopdi) values (public.oy_boshi(p_oy), p_xodim) on conflict (oy) do nothing;
  return n;
end $$;

-- Har kuni: joriy oydan oldingi yopilmagan oylar yopiladi (Moliya'dagi kabi avtomatik)
create or replace function public.kunlik_ish() returns jsonb
language plpgsql security definer set search_path = public as $$
declare m date; d int; n int := 0;
begin
  d := public.hamma_darslar();
  for m in select distinct oy from public.oylik_hisob where oy < public.joriy_oy() and not yopilgan order by oy loop
    n := n + public.oyni_yop(m);
  end loop;
  perform public.hammasini_hisobla();
  return jsonb_build_object('darslar', d, 'yopildi', n);
end $$;

-- =====================================================================
--  TRIGGERLAR: o'zgarishda faqat tegishli yozilish(lar) qayta hisoblanadi
-- =====================================================================
create or replace function public.hisob_trigger() returns trigger
language plpgsql security definer set search_path = public as $$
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
      if exists (select 1 from public.yozilishlar where id = coalesce(new.yozilish_id, old.yozilish_id) and reestr) then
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
end $$;

create trigger hisob after insert or update on public.tolovlar for each row execute function public.hisob_trigger();
create trigger hisob after insert or update or delete on public.narxlar for each row execute function public.hisob_trigger();
create trigger hisob after insert or update on public.azolik for each row execute function public.hisob_trigger();
create trigger hisob after insert or update of reestr, oldingi_qarz, holat, ketgan_sana, qoshilgan on public.yozilishlar for each row execute function public.hisob_trigger();
create trigger hisob after insert or update on public.davomat for each row execute function public.hisob_trigger();
create trigger hisob after update of holat on public.darslar for each row execute function public.hisob_trigger();
create trigger hisob after update of dars_kunlari on public.guruhlar for each row execute function public.hisob_trigger();
create trigger hisob after insert or update or delete on public.oqituvchi_ulush for each row execute function public.hisob_trigger();
create trigger hisob after insert or update or delete on public.reestr_narx for each row execute function public.hisob_trigger();

-- Guruh: o'qituvchi tarixi va darslar o'zi yuritiladi
create or replace function public.guruh_trigger() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('app.kochirish', true) = 'on' then return null; end if;
  if tg_op = 'INSERT' or new.oqituvchi_id is distinct from old.oqituvchi_id then
    update public.guruh_oqituvchi set tugash = public.bugun() - 1
     where guruh_id = new.id and tugash is null and boshlanish < public.bugun();
    delete from public.guruh_oqituvchi where guruh_id = new.id and tugash is null and boshlanish >= public.bugun();
    if new.oqituvchi_id is not null then
      insert into public.guruh_oqituvchi (guruh_id, oqituvchi_id, boshlanish) values (new.id, new.oqituvchi_id, public.bugun());
    end if;
  end if;
  if tg_op = 'INSERT' or new.dars_kunlari is distinct from old.dars_kunlari or new.holat is distinct from old.holat then
    perform public.guruh_darslari(new.id);
  end if;
  return null;
end $$;
create trigger guruh_tarix after insert or update on public.guruhlar for each row execute function public.guruh_trigger();

grant execute on function public.bugun(), public.joriy_oy(), public.oy_boshi(date), public.oy_oxiri(date) to authenticated;
