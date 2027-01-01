-- =====================================================================
--  DOSTON ACADEMY — 68-qism (foydalanuvchi so'rovi, 01.01.2027): reestr puli Kelajak edu hisobi bilan bir xil
--   • Kelajak edu har qatorni (bola + to'garak guruhi) alohida hisoblaydi: tarif × kelgan ÷ shu guruhning oydagi darslari, keyin qo'shadi.
--     Kunlar birlashtirilmaydi, yaxlitlanmaydi, to'liq tarifdan oshsa ham kesilmaydi (2026-dekabr jami bilan 1 so'mgacha tekshirilgan)
--   • «Chegaradan oshgan darslar»: hisoblansin / ajratilsin — reestr_chegara (oydan boshlab). Hozir hisoblanadi; ajratilsa bola uchun oyda to'liq tarifdan
--     ortig'i pulga qo'shilmaydi, lekin oylik_hisob.chegara_ortiq da alohida ko'rinadi
--   • Tarif yonida izoh: yozilishlar.reestr_tarif_izoh
--   • Reestrdan ketgan bolaning Kelajak edu puli zarar emas: davlatdan kutiladi
--  Noyabr va boshqa yopiq oylar o'zgarmaydi.
-- =====================================================================
alter table public.yozilishlar add column reestr_tarif_izoh text check (length(reestr_tarif_izoh) <= 200);
alter table public.oylik_hisob add column chegara_ortiq bigint not null default 0;
comment on column public.oylik_hisob.chegara_ortiq is 'Reestr: to''liq tarifdan oshgan qism. Chegara yoqilmagan bo''lsa summa ichida, yoqilgan bo''lsa summaga qo''shilmagan';

create table public.reestr_chegara (
  oydan date primary key check (oydan = date_trunc('month', oydan)::date),
  hisobla boolean not null,   -- true: oshgani ham hisoblanadi; false: ajratiladi (pulga qo'shilmaydi)
  kim uuid references public.xodimlar (id), vaqt timestamptz not null default now()
);
alter table public.reestr_chegara enable row level security;   -- siyosat yo'q: faqat quyidagi funksiyalar orqali
revoke all on public.reestr_chegara from public, anon, authenticated;
create trigger jurnal after insert or update or delete on public.reestr_chegara for each row execute function public.jurnal_trigger('oydan');

-- Shu oyda chegaradan oshgani pulga qo'shiladimi (yozilmagan bo'lsa — ha, Kelajak edu kabi)
create function public.chegara_hisobla(m date) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select hisobla from public.reestr_chegara where oydan <= m order by oydan desc limit 1), true) $$;

-- Kelajak edu hisobi: har qator alohida, kelgan ÷ shu qatordagi darslar. ulush — yig'indi (1 = to'liq tarif)
create function public.kelajak_ulush(m date) returns table (yozilish_id int, ulush numeric, kelgan int) language sql stable security definer set search_path = '' as $$
  select k.yozilish_id, sum(q.kel::numeric / q.um), sum(q.kel)::int
    from public.kelajak_moslik(m) k
    join public.kelajak_davomat d on d.oy = m and d.pinfl = k.pinfl and d.togarak_id = k.togarak_id and d.kelajak_id = k.kelajak_id
    cross join lateral (select count(*) filter (where h.h is not null) um, count(*) filter (where h.h = 2) kel
                          from jsonb_array_elements(d.holatlar) x cross join lateral (select public.kelajak_h((x ->> 's')::int) h) h) q
   where k.yozilish_id is not null and q.um > 0 group by k.yozilish_id $$;
revoke execute on function public.chegara_hisobla(date), public.kelajak_ulush(date) from public, anon, authenticated;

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
  rN int; kpul date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); ke int; kj int; ku numeric; kk int; ort bigint;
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
    v_summa := 0; kel := null; jami := null; rnarx := null; roo := 0; ort := 0;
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
          ke := null; kj := null; ku := null; kk := null;
          if m >= kpul then   -- turli kunlar bir martadan. Ko'p o'quvchi hisoblanayotganda oy bir marta o'qiladi (kelajak_kesh)
            kesh := nullif(current_setting('app.ky_' || to_char(m, 'YYYYMM'), true), '');
            if kesh is not null then ke := (kesh::jsonb -> p_y::text ->> 0)::int; kj := (kesh::jsonb -> p_y::text ->> 1)::int;
              ku := (kesh::jsonb -> p_y::text ->> 2)::numeric; kk := (kesh::jsonb -> p_y::text ->> 3)::int;
            else select ky.keldi, ky.umumiy into ke, kj from public.kelajak_yozilish(m) ky where ky.yozilish_id = p_y;
              select u.ulush, u.kelgan into ku, kk from public.kelajak_ulush(m) u where u.yozilish_id = p_y; end if;
          end if;
          if m >= kpul and coalesce(kj, 0) > 0 then
            kel := coalesce(kk, 0); jami := kj;   -- Kelajak edu: har guruhdagi kelgan darslar yig'indisi ÷ oylik reja
          elsif jami > 0 then rN := public.reestr_dars_soni(m); kel := least(kel, rN); jami := rN; end if;   -- davlat oyiga N dars uchun to'laydi
          if m >= kpul and coalesce(kj, 0) > 0 then   -- 68-qism: Kelajak edu usuli — yaxlitlanmaydi; to'liq tarifdan oshgani alohida yoziladi
            v_summa := round(coalesce(rnarx, 0) * coalesce(ku, 0)); ort := greatest(v_summa - coalesce(rnarx, 0), 0);
            if ort > 0 and not public.chegara_hisobla(m) then v_summa := rnarx; end if;
          elsif jami > 0 and rnarx > 0 then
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
    insert into public.oylik_hisob (yozilish_id, oy, summa, guruh_id, oqituvchi_id, turi, dav_kel, dav_jami, ota_ona_qismi, chegara_ortiq, yopilgan)
    values (p_y, m, v_summa,
            coalesce(asosiy, oxg),
            case when coalesce(asosiy, oxg) is not null
                 then public.guruh_oqituvchisi(coalesce(asosiy, oxg), least(mox, greatest(public.bugun(), m))) end,
            case when y.reestr then 'reestr' else 'oddiy' end, kel, jami,
            case when y.reestr then public.yaxlit(v_summa * coalesce(roo, 0) / 100, 1) else 0 end, ort,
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
      continue when y.reestr and i > 1 and b_oy[i] >= kpul;   -- 68-qism: Kelajak edu puli — davlat to'laydi, zarar emas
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

CREATE OR REPLACE FUNCTION public.kelajak_kesh(p_yoq boolean DEFAULT true)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare m date; kp date := coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); b date := coalesce((public.soz('BOSHLANISH_OYI') #>> '{}')::date, date '2026-10-01');
begin
  for m in select generate_series(greatest(kp, b), public.joriy_oy(), interval '1 month')::date loop
    perform set_config('app.ky_' || to_char(m, 'YYYYMM'), case when p_yoq then
      (select coalesce(jsonb_object_agg(k.yozilish_id, jsonb_build_array(k.keldi, k.umumiy, u.ulush, u.kelgan)), '{}')::text from public.kelajak_yozilish(m) k left join public.kelajak_ulush(m) u on u.yozilish_id = k.yozilish_id) else '' end, true);
  end loop;
end $function$;

CREATE OR REPLACE FUNCTION public.oy_tahlil(p_oy date, p_guruhlar integer[] DEFAULT NULL::integer[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  ox date := public.oy_oxiri(p_oy); b date := public.bugun(); narx bigint; res jsonb; seriya jsonb; rN int := public.reestr_dars_soni(p_oy); kp boolean := p_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01'); oshgan boolean := public.chegara_hisobla(p_oy);
begin
  select r.narx into narx from public.reestr_narx r where r.oydan <= p_oy order by r.oydan desc limit 1;
  narx := coalesce(narx, 0);
  with km as (   -- Kelajak edu (KELAJAK_PUL_OYI dan): yozilish bo'yicha umumiy / kelgan / kelmagan / o'tilgan
    select k.yozilish_id, k.umumiy jami, k.keldi kel, k.kelmadi yoq, k.otilgan, u.ulush, u.kelgan from public.kelajak_yozilish(p_oy) k left join public.kelajak_ulush(p_oy) u on u.yozilish_id = k.yozilish_id where kp),
  dars as (
    select d.*, public.dars_otildi(d.id) otdi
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
           count(*) filter (where not otdi and azo and sana >= b) kelgusi, rN n, null::numeric ul, null::int kg
      from (select distinct on (yid, guruh_id, sana) * from rd) x where not kp or yid not in (select yozilish_id from km) group by yid, guruh_id
    union all
    select km.yozilish_id, (select a.guruh_id from public.azolik a where a.yozilish_id = km.yozilish_id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= p_oy)
                             order by a.boshlanish desc, a.id desc limit 1),
           km.jami, km.kel, least(km.yoq, km.jami - km.kel), case when ox < b then 0 else greatest(km.jami - km.otilgan, 0) end, km.jami, coalesce(km.ulush, 0), coalesce(km.kelgan, 0) from km),
  rs as (
    select rt.*, coalesce(y.reestr_tarif, narx) tn, y.kod, o.fish ism, gr.fan, gr.guruh, coalesce(xx.ism, '') oqt,
           coalesce(y.reestr_tarif, narx)::numeric / nullif(rt.n, 0) w,
           case when rt.kel + rt.yoq > 0 then rt.kel::numeric / (rt.kel + rt.yoq) else 1 end rate
      from rt join public.yozilishlar y on y.id = rt.yid join public.oquvchilar o on o.id = y.oquvchi_id
      join gr on gr.id = rt.guruh_id left join public.xodimlar xx on xx.id = gr.oqituvchi_id
     where rt.kel + rt.yoq + rt.kelgusi > 0),
  rs1 as (select *, greatest(round(tn * ul) - tn, 0) ortiq,   -- ul: Kelajak edu usuli (kelajak_ulush); oshgani ajratilsa — to'liq tarifgacha
                 case when ul is null then round(w * least(kel, n)) when oshgan then round(tn * ul) else least(round(tn * ul), tn) end ish from rs),
  rs2 as (select *, round(w * (least(kel + yoq + kelgusi, n) - least(kel + kelgusi, n))) yoqs,
         greatest(round(w * least(kel + yoq + kelgusi, n)), case when ul is not null then ish end) maks,
         case when ul is null then round(w * least(kel + kelgusi * rate, n)) else greatest(ish, least(round(ish + w * kelgusi * rate), tn)) end prog from rs1)
  select jsonb_build_object(
    'guruh', coalesce((select jsonb_object_agg(gr.fan || '|' || gr.guruh, jsonb_build_object('fan', gr.fan, 'guruh', gr.guruh, 'jami', gr.jami, 'otilgan', gr.otilgan,
               'belgilangan', to_jsonb(gr.belgilangan), 'belgilanmagan', to_jsonb(gr.belgilanmagan),
               'r', jsonb_build_object('soni', (select count(*) from rs2 where rs2.guruh_id = gr.id), 'ish', (select coalesce(sum(ish), 0) from rs2 where rs2.guruh_id = gr.id),
                     'yoq', (select coalesce(sum(yoqs), 0) from rs2 where rs2.guruh_id = gr.id), 'maks', (select coalesce(sum(maks), 0) from rs2 where rs2.guruh_id = gr.id),
                     'prog', (select coalesce(sum(prog), 0) from rs2 where rs2.guruh_id = gr.id)))) from gr), '{}'),
    'talaba', coalesce((select jsonb_agg(jsonb_build_object('id', kod, 'ism', ism, 'fan', fan, 'guruh', guruh, 'oqt', oqt, 'kel', coalesce(kg, least(kel, n)), 'ortiq', coalesce(ortiq, 0), 'yoq', yoq, 'kelgusi', kelgusi, 'jami', n, 'kelajak', kp and yid in (select yozilish_id from km), 'darslar', jami,
               'ish', ish, 'yoqS', yoqs, 'maks', maks, 'prog', prog, 'foiz', case when kel + yoq > 0 then round(rate * 100) end) order by ism) from rs2), '[]'),
    'R', jsonb_build_object('soni', (select count(*) from rs2), 'ish', (select coalesce(sum(ish), 0) from rs2), 'yoq', (select coalesce(sum(yoqs), 0) from rs2),
                            'maks', (select coalesce(sum(maks), 0) from rs2), 'prog', (select coalesce(sum(prog), 0) from rs2), 'ortiq', (select coalesce(sum(ortiq), 0) from rs2), 'ortiqSoni', (select count(*) from rs2 where ortiq > 0)))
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
  return res || jsonb_build_object('oy', public.oy_matn(p_oy), 'kelajak', kp, 'oshgan', oshgan, 'seriya', case when kp then '[]'::jsonb else seriya end, 'kunlar', extract(day from ox)::int, 'narx', narx);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestr(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); tt jsonb; gl jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  tt := public.oy_tahlil(v_oy, case when adm then null else public.sayt_guruh_ids(c) end);
  select coalesce(jsonb_agg(v order by (v -> 'r' ->> 'yoq')::numeric desc), '[]') into gl from jsonb_each(tt -> 'guruh') e(k, v) where (v -> 'r' ->> 'soni')::int > 0;
  if not adm then
    return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', false, 'guruh', gl,
      'talaba', coalesce((select jsonb_agg(t - 'ish' - 'yoqS' - 'maks' - 'prog') from jsonb_array_elements(tt -> 'talaba') t), '[]'));
  end if;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', true, 'guruh', gl, 'talaba', tt -> 'talaba', 'R', tt -> 'R',
    'seriya', tt -> 'seriya', 'kunlar', tt -> 'kunlar', 'narx', tt -> 'narx', 'kelajak', tt -> 'kelajak', 'oshgan', tt -> 'oshgan', 'darsSoni', public.reestr_dars_soni(v_oy), 'kelajakSinx', (select max(vaqt) from public.kelajak_sinx), 'darsSoniOz', exists (select 1 from public.reestr_oy where oy = v_oy),
    'yopiq', public.oy_yopiqmi(v_oy), 'ulush', public.soz_son('REESTR_ULUSH', 30),
    'davlat', (select jsonb_build_object('kutilgan', coalesce(sum(h.summa), 0),
                 'tolangan', (select coalesce(sum(t.summa), 0) from public.tolov_taqsimot t join public.yozilishlar y on y.id = t.yozilish_id where t.oy = v_oy and y.reestr and t.tolov_id is not null),
                 'zarar', coalesce(sum(h.zarar), 0))
               from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id where h.oy = v_oy and y.reestr));
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrjadval(p jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  kp boolean;
  c jsonb := public.sayt_ctx(p); adm boolean := (c ->> 'admin')::boolean; gids int[] := public.sayt_guruh_ids(c);
  v_oy date := coalesce(public.oy_sana(p ->> 'oy'), public.joriy_oy()); ox date; narx bigint; q jsonb;
begin
  if v_oy > public.joriy_oy() then v_oy := public.joriy_oy(); end if;
  ox := public.oy_oxiri(v_oy); kp := v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01');
  select r.narx into narx from public.reestr_narx r where r.oydan <= v_oy order by r.oydan desc limit 1;
  with kq as materialized (   -- Kelajak edu qatorlari: har guruh alohida
    select k.yozilish_id yid, t.nom, k.kunlar, q.um, q.kel from public.kelajak_moslik(v_oy) k join public.kelajak_togarak t on t.id = k.togarak_id
      join public.kelajak_davomat d on d.oy = v_oy and d.pinfl = k.pinfl and d.togarak_id = k.togarak_id and d.kelajak_id = k.kelajak_id
      cross join lateral (select count(*) filter (where h.h is not null) um, count(*) filter (where h.h = 2) kel from jsonb_array_elements(d.holatlar) x cross join lateral (select public.kelajak_h((x ->> 's')::int) h) h) q
     where adm and kp and k.yozilish_id is not null and q.um > 0),
  yz as (
    select y.id, y.kod, o.fish, y.holat, y.ketgan_sana, f.nom fan, f.tartib, y.reestr_tarif, y.reestr_tarif_izoh
      from public.yozilishlar y join public.oquvchilar o on o.id = y.oquvchi_id and o.ochirilgan_vaqt is null
      join public.fanlar f on f.id = y.fan_id
     where y.reestr and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= ox and (a.tugash is null or a.tugash >= v_oy)
                                  and (adm or a.guruh_id = any (gids)))),
  -- o'quvchi a'zo bo'lgan kunlardagi darslar
  dr as (
    select yz.id yid, d.id dars_id, d.sana, d.guruh_id,
           case when v_oy >= coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') and v.manba <> 'kelajak_edu' then null else v.keldi end keldi,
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
      'kel', coalesce(case when kp then h.dav_kel end, (select count(*) from (select distinct on (dars_id) * from dr where dr.yid = yz.id) z where z.keldi)),
      'jami', coalesce(h.dav_jami, (select count(distinct dars_id) from dr where dr.yid = yz.id)),
      'summa', case when adm then h.summa end, 'tarif', case when adm then coalesce(yz.reestr_tarif, narx) end, 'oz', yz.reestr_tarif is not null,
      'izoh', case when adm then coalesce(yz.reestr_tarif_izoh, '') end, 'ortiq', case when adm then h.chegara_ortiq end,
      'qism', case when adm and kp then (select jsonb_agg(jsonb_build_array(kq.nom, kq.kunlar, kq.kel, kq.um, round(coalesce(yz.reestr_tarif, narx)::numeric * kq.kel / kq.um)) order by kq.nom, kq.kunlar) from kq where kq.yid = yz.id and kq.kel > 0) end) order by yz.tartib, g.nom, yz.fish), '[]')
    into q
    from yz
    left join lateral (select az.guruh_id from public.azolik az where az.yozilish_id = yz.id and az.boshlanish <= ox
                        order by az.boshlanish desc, az.id desc limit 1) ag on true
    left join public.guruhlar g on g.id = ag.guruh_id
    left join public.xodimlar x on x.id = g.oqituvchi_id
    left join public.oylik_hisob h on h.yozilish_id = yz.id and h.oy = v_oy;
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'oylar', public.oylar_ruyxati(), 'admin', adm, 'bugun', public.bugun(),
    'kunlar', extract(day from ox)::int, 'narx', case when adm then narx end, 'yangiTarif', case when adm then public.soz_son('REESTR_NARX_YANGI', 560000) end,
    'yopiq', exists (select 1 from public.oy_yopish where oy = v_oy), 'kelajak', kp, 'oshgan', public.chegara_hisobla(v_oy), 'qatorlar', q);
end $function$;

CREATE OR REPLACE FUNCTION public.sayt_reestrtarif(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c jsonb := public.sayt_ctx(p); y public.yozilishlar; t bigint := nullif(regexp_replace(coalesce(p ->> 'tarif', ''), '\D', '', 'g'), '')::bigint; iz text := nullif(regexp_replace(trim(coalesce(p ->> 'izoh', '')), '\s+', ' ', 'g'), '');
begin
  perform public.sayt_admin(c);
  select * into y from public.yozilishlar where kod = p ->> 'id';
  if y.id is null or not y.reestr then perform public.xato('Reestr o''quvchi topilmadi'); end if;
  if t is not null and (t < 10000 or t > 10000000) then perform public.xato('Tarif so''mda bo''lsin (masalan 560000)'); end if;
  if length(iz) > 200 then perform public.xato('Izoh 200 belgidan oshmasin'); end if;
  update public.yozilishlar set reestr_tarif = t, reestr_tarif_izoh = iz where id = y.id;
  perform public.hisobla(y.id);
  return jsonb_build_object('izoh', coalesce(iz, ''), 'tarif', coalesce(t, (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1)),
    'summa', (select summa from public.oylik_hisob where yozilish_id = y.id and oy = public.joriy_oy()));
end $function$;

CREATE OR REPLACE FUNCTION public.reestr_tarif_trigger()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if current_setting('app.kochirish', true) = 'on' then return new; end if;
  if new.reestr and new.reestr_tarif is null and (tg_op = 'INSERT' or not old.reestr) then
    new.reestr_tarif := public.soz_son('REESTR_NARX_YANGI', 560000)::bigint;
    new.reestr_tarif_izoh := coalesce(new.reestr_tarif_izoh, 'Yangi o''quvchi: avtomatik tarif. Kelajak edu''dagi summa bilan solishtiring');
  end if;
  return new;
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
  boshqa public.yozilishlar; v_kod text; bosh date; n int; nomlar text; v_tarif bigint; v_umum bigint := (select narx from public.reestr_narx where oydan <= public.joriy_oy() order by oydan desc limit 1); v_nom text; v_fish text := regexp_replace(trim(coalesce(p ->> 'fish', '')), '\s+', ' ', 'g');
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
  -- boshlanish: berilgan sana yoki Kelajak'dagi shu kunlardagi birinchi dars (oy ichida);
  -- 42-qism: Kelajak'dagi birinchi dars oyning birinchi haftasida bo'lsa — oy boshidan (guruhning 1-darsi ham uniki)
  bosh := coalesce(nullif(p ->> 'sana', '')::date,
                   (select min((x ->> 'k')::date) from public.kelajak_davomat d cross join lateral jsonb_array_elements(d.holatlar) x
                     where d.oy = v_oy and d.pinfl = j and (x ->> 's')::int in (0, 1, 2, 3)
                       and (case when coalesce(p ->> 'togarak', '') <> '' then d.togarak_id = (p ->> 'togarak')::bigint else public.kelajak_kunlar(d.holatlar) = kn end)),
                   v_oy);
  if nullif(p ->> 'sana', '') is null and bosh < v_oy + 7 then bosh := v_oy; end if;
  perform pg_advisory_xact_lock(hashtext('kod_' || f.id));
  select f.id_harf || '-' || (coalesce(max(nullif(regexp_replace(kod, '\D', '', 'g'), '')::int), 1000) + 1) into v_kod from public.yozilishlar where fan_id = f.id;
  insert into public.yozilishlar (oquvchi_id, fan_id, kod, reestr, qoshilgan) values (oid, f.id, v_kod, true, bosh) returning * into y;
  -- 68-qism: tarif — Kelajak edu'dagi shu to'garakda ko'pchilikniki (tarif to'garakka qarab farq qiladi); topilmasa bolaning boshqa reestr fanidagi
  if coalesce(p ->> 'togarak', '') <> '' then
    select coalesce(z.reestr_tarif, v_umum), min(tg.nom) into v_tarif, v_nom from public.kelajak_moslik(v_oy) k join public.yozilishlar z on z.id = k.yozilish_id join public.kelajak_togarak tg on tg.id = k.togarak_id
     where k.togarak_id = (p ->> 'togarak')::bigint and z.id <> y.id group by 1 order by count(distinct z.id) desc, 1 desc limit 1;
  end if;
  if v_tarif is not null then
    update public.yozilishlar set reestr_tarif = nullif(v_tarif, v_umum), reestr_tarif_izoh = left('Kelajak edu''dagi «' || v_nom || '» to''garagidagi boshqa bolalarniki bilan bir xil', 200) where id = y.id;
  else
    select * into boshqa from public.yozilishlar where oquvchi_id = oid and reestr and id <> y.id order by id limit 1;
    if boshqa.id is not null then update public.yozilishlar set reestr_tarif = boshqa.reestr_tarif, reestr_tarif_izoh = left('Bolaning ' || boshqa.kod || ' dagi tarifi bilan bir xil', 200) where id = y.id; end if;
  end if;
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
        oshgan boolean := public.chegara_hisobla(v_oy);
begin
  perform public.sayt_admin(c);
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'pul', v_oy >= pul, 'pulOyi', public.oy_matn(pul), 'yopiq', public.oy_yopiqmi(v_oy), 'oylar', public.oylar_ruyxati(), 'oshgan', oshgan,
    'kalit', exists (select 1 from public.kelajak_kalit where faol),
    'sinx', (select jsonb_build_object('vaqt', s.vaqt, 'oy', public.oy_matn(s.oy), 'soni', s.soni, 'tokenTugash', s.token_tugash) from public.kelajak_sinx s order by s.id desc limit 1),
    'oySinx', (select max(vaqt) from public.kelajak_sinx where oy = v_oy),
    'fanlar', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'nom', f.nom) order by f.tartib, f.id), '[]') from public.fanlar f where f.faol),
    -- «Fanga qo'shish» uchun: faol guruhlar (fan, dars kunlari ISO)
    'guruhlarK', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'nom', g.nom, 'fan', g.fan_id, 'kunlar', public.kunlar_iso(g.dars_kunlari),
                   'oqt', coalesce((select x.ism from public.xodimlar x where x.id = g.oqituvchi_id), '')) order by g.nom), '[]') from public.guruhlar g where g.holat = 'Faol'),
    'togaraklar', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nom', t.nom, 'turi', coalesce(t.turi, ''), 'fan', t.fan_id,
                     'soni', (select count(*) from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy),
                     -- Kelajak edu'dagi «Oyni yopish» jadvali (80 foiz) bilan solishtirish uchun: qatorlar yig'indisi, chegarasiz
                     'bola', zz.bola, 'summa', zz.summa, 'bosh', zz.bosh) order by t.nom, t.id), '[]')
                     from public.kelajak_togarak t cross join lateral (
                       select count(distinct k.yozilish_id) filter (where q.kel > 0) bola, coalesce(round(sum(coalesce(y.reestr_tarif, tarif)::numeric * q.kel / nullif(q.um, 0)) filter (where y.id is not null)), 0) summa,
                              coalesce(sum(q.kel) filter (where y.id is null), 0) bosh
                         from public.kelajak_moslik(v_oy) k left join public.yozilishlar y on y.id = k.yozilish_id
                         join public.kelajak_davomat d on d.oy = v_oy and d.pinfl = k.pinfl and d.togarak_id = k.togarak_id and d.kelajak_id = k.kelajak_id
                         cross join lateral (select count(*) filter (where h.h is not null) um, count(*) filter (where h.h = 2) kel from jsonb_array_elements(d.holatlar) x cross join lateral (select public.kelajak_h((x ->> 's')::int) h) h) q
                        where k.togarak_id = t.id) zz
                     where exists (select 1 from public.kelajak_davomat d where d.togarak_id = t.id and d.oy = v_oy)),
    'qatorlar', (with tg as materialized (select * from public.kelajak_tg(v_oy)), kg as materialized (select * from public.kelajak_guruh(v_oy)),
                      kp as materialized (select * from public.kelajak_pinfl(v_oy)), ky as materialized (select * from public.kelajak_yozilish(v_oy)), ku as materialized (select * from public.kelajak_ulush(v_oy)),
                      km as materialized (select * from public.kelajak_moslik(v_oy))
                 select coalesce(jsonb_agg(jsonb_build_object(
                     'fish', d.fish, 'pinfl', d.pinfl, 'togarak', t.nom, 'togarakId', t.id, 'qolda', k.qolda, 'kunlar', k.kunlar,
                     'tg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from tg g where g.pinfl = d.pinfl and g.togarak_id = d.togarak_id),
                     'tgQolda', (select f.yozilish_id is not null from public.kelajak_fan_bir f where f.pinfl = d.pinfl and f.togarak_id = d.togarak_id),
                     'kg', (select jsonb_build_object('umumiy', g.umumiy, 'keldi', g.keldi, 'kelmadi', g.kelmadi) from kg g where g.pinfl = d.pinfl and g.kunlar = k.kunlar),
                     'variant', (select coalesce(jsonb_agg(jsonb_build_object('kod', y2.kod, 'fan', f2.nom,
                                     'guruh', (select g2.nom || ' · ' || public.kunlar_matn(g2.dars_kunlari) from public.azolik a2 join public.guruhlar g2 on g2.id = a2.guruh_id
                                                where a2.yozilish_id = y2.id and a2.tugash is null order by a2.boshlanish desc limit 1)) order by f2.tartib), '[]')
                                   from public.reestr_malumot r2 join public.yozilishlar y2 on y2.oquvchi_id = r2.oquvchi_id and y2.reestr and y2.holat = 'Faol'
                                   join public.fanlar f2 on f2.id = y2.fan_id where r2.jshshir = d.pinfl), 'umumiy', k.umumiy, 'keldi', k.keldi, 'kelmadi', k.kelmadi, 'otilgan', k.otilgan,
                     'kod', y.kod, 'ism', o.fish, 'fan', (select nom from public.fanlar where id = y.fan_id), 'guruh', (select g.nom from public.azolik a join public.guruhlar g on g.id = a.guruh_id
                                                            where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(v_oy) and (a.tugash is null or a.tugash >= v_oy) order by a.boshlanish desc limit 1),
                     -- 37-qism: shu qatordagi dars kunlari va holati: [kun, holat] (4 — dars yo'q — kirmaydi)
                     'hl', (select coalesce(jsonb_agg(jsonb_build_array(left(x ->> 'k', 10), (x ->> 's')::int) order by x ->> 'k'), '[]') from jsonb_array_elements(d.holatlar) x
                             where (x ->> 's')::int in (select jsonb_array_elements_text(j)::int from jsonb_each(coalesce(public.soz('KELAJAK_HOLAT'), '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}')) e(n, j))),
                     'saytKel', h.dav_kel, 'saytJami', h.dav_jami, 'summa', h.summa,
                     'kelajakSumma', (select case when oshgan then round(coalesce(y.reestr_tarif, tarif) * k2.ulush) else least(round(coalesce(y.reestr_tarif, tarif) * k2.ulush), coalesce(y.reestr_tarif, tarif)) end
                                       from ku k2 where k2.yozilish_id = y.id),
                     'ortiq', (select greatest(round(coalesce(y.reestr_tarif, tarif) * k2.ulush) - coalesce(y.reestr_tarif, tarif), 0) from ku k2 where k2.yozilish_id = y.id),
                     -- yozilish bo'yicha (turli kunlar bir martadan): birlashgan qator uchun
                     'shaxs', (select jsonb_build_object('umumiy', s.umumiy, 'keldi', s.keldi, 'kelmadi', s.kelmadi) from kp s where s.pinfl = d.pinfl),
                     'yoz', (select jsonb_build_object('umumiy', k3.umumiy, 'keldi', k3.keldi, 'kelmadi', k3.kelmadi, 'kelgan', (select u.kelgan from ku u where u.yozilish_id = y.id)) from ky k3 where k3.yozilish_id = y.id),
                     'holat', case when y.id is not null then 'ok'
                                   when not exists (select 1 from public.reestr_malumot r where r.jshshir = d.pinfl) then 'jshshir' else 'fan' end)
                   order by (y.id is null) desc, d.fish), '[]')
                   from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
                   join km k on k.pinfl = d.pinfl and k.togarak_id = d.togarak_id and k.kelajak_id = d.kelajak_id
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
                  and t.id not in (select k.yozilish_id from public.kelajak_moslik(v_oy) k where k.yozilish_id is not null)));
end $function$;

CREATE OR REPLACE FUNCTION public.reestr_toldi(p_kun date DEFAULT NULL::date)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare b date := coalesce(p_kun, public.bugun()); oy date := public.oy_boshi(b); q jsonb; n int;
begin
  if b < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then return 0; end if;
  with yangi as (
    select h.*, i.* from public.reestr_holat(oy, b) h cross join lateral public.reestr_bola(h.pinfl, h.yozilish_id, b) i
     where h.keldi >= h.reja
       and not exists (select 1 from public.bot_ish w where w.kun = oy and w.turi = 'reestr_toldi:' || h.yozilish_id)),
       yoz as (insert into public.bot_ish (kun, turi) select oy, 'reestr_toldi:' || yozilish_id from yangi returning 1)
  select jsonb_agg(public.reestr_qator_json(y.kod, y.ism, y.tel, y.tel2, y.fan, y.guruh, y.vaqt, null)
                   || jsonb_build_object('keldi', y.reja, 'reja', y.reja, 'qoldi', 0, 'ortiq', y.keldi - y.reja, 'imkon', y.qolgan) order by y.ism),
         count(*) + 0 * (select count(*) from yoz)
    into q, n from yangi y;
  if coalesce(n, 0) = 0 then return 0; end if;
  insert into public.bildirishnomalar (turi, sarlavha, matn, havola, malumot)
  values ('reestr_toldi', format('Reestr: %s ta bolaning %s oylik davomati to''ldi', n, lower(public.oy_nomi(oy))),
          left(case when public.chegara_hisobla(oy) then 'Oylik reja to''ldi. Bu oyda keyingi darslar ham pulga qo''shiladi:' else 'Bu oyda keyingi darslar pulga qo''shilmaydi (reja to''ldi):' end || E'\n'
               || (select string_agg(public.reestr_qator_matn(x) || case when (x ->> 'imkon')::int > 0 then ' — oyda yana ' || (x ->> 'imkon') || ' dars bor' else '' end, E'\n')
                     from jsonb_array_elements(q) x), 3500), '#/kelajak',
          jsonb_build_object('tur', 'toldi', 'kun', b, 'oshgan', public.chegara_hisobla(oy), 'qatorlar', q));
  return 1;
end $function$;

CREATE OR REPLACE FUNCTION public.dav_oy(p_oy date)
 RETURNS TABLE(yozilish_id integer, foiz numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with otilgan as materialized (
    select d.id, d.guruh_id, d.sana from public.darslar d where d.holat = 'rejada' and d.sana between p_oy and public.oy_oxiri(p_oy) and public.dars_otildi(d.id)),
  qator as (
    select a.yozilish_id yid, o.id from otilgan o join public.azolik a on a.guruh_id = o.guruh_id and a.boshlanish <= o.sana and (a.tugash is null or a.tugash >= o.sana)
      join public.yozilishlar y on y.id = a.yozilish_id and not y.reestr and (y.holat <> 'Ketgan' or o.sana <= y.ketgan_sana)
    union
    select v.yozilish_id, o.id from otilgan o join public.davomat v on v.dars_id = o.id join public.yozilishlar y on y.id = v.yozilish_id and not y.reestr)
  select q.yid, round(count(*) filter (where v.keldi)::numeric / nullif(count(*), 0), 4)
    from qator q left join public.davomat v on v.dars_id = q.id and v.yozilish_id = q.yid group by q.yid
  union all
  select h.yozilish_id, round(least(h.dav_kel, h.dav_jami)::numeric / nullif(h.dav_jami, 0), 4) from public.oylik_hisob h
   join public.yozilishlar y on y.id = h.yozilish_id and y.reestr where h.oy = p_oy and h.dav_jami > 0
$function$;

-- «Chegaradan oshgan darslar» tugmasi: tanlangan oydan boshlab. Yopiq oyga yozilmaydi, har safar PIN
create function public.sayt_reestrchegara(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $function$
declare c jsonb := public.sayt_ctx(p); v_oy date := public.oy_sana(p ->> 'oy'); ha boolean := (p ->> 'hisobla')::boolean; px jsonb;
begin
  perform public.sayt_admin(c);
  if v_oy is null or v_oy > public.joriy_oy() or ha is null then perform public.xato('Oy noto''g''ri'); end if;
  if v_oy < coalesce((public.soz('KELAJAK_PUL_OYI') #>> '{}')::date, date '2099-01-01') then perform public.xato('Bu oyda reestr puli Kelajak edu bo''yicha hisoblanmagan'); end if;
  if public.oy_yopiqmi(v_oy) then perform public.xato_kod(public.oy_nomi(v_oy) || ' yopilgan: keyingi oyni tanlang yoki oyni qayta oching', 'OY_YOPIQ'); end if;
  px := public.amal_pin(p); if px is not null then return px; end if;
  delete from public.reestr_chegara where oydan > v_oy;
  insert into public.reestr_chegara (oydan, hisobla, kim) values (v_oy, ha, (c ->> 'xodim')::uuid) on conflict (oydan) do update set hisobla = excluded.hisobla, kim = excluded.kim, vaqt = now();
  perform public.hisobla_kop(array(select id from public.yozilishlar where reestr order by id));
  return jsonb_build_object('oy', public.oy_matn(v_oy), 'hisobla', ha,
    'summa', (select coalesce(sum(h.summa), 0) from public.oylik_hisob h join public.yozilishlar y on y.id = h.yozilish_id and y.reestr where h.oy = v_oy),
    'ortiq', (select coalesce(sum(h.chegara_ortiq), 0) from public.oylik_hisob h where h.oy = v_oy));
end $function$;
revoke execute on function public.sayt_reestrchegara(jsonb) from public, anon;
grant execute on function public.sayt_reestrchegara(jsonb) to authenticated;
