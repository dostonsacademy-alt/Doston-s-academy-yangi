-- =====================================================================
--  DOSTON ACADEMY — 51-qism: Kelajak edu yuborishidan keyingi hamma og'ir ish — fonda (har daqiqa, 50-qism cron)
--   Sabab: «reestr_xabar» triggeri (43-qism) yuborish ichida «ogohlantirish»li kechki xabarlarni qayta hisoblardi
--   (har biri ~2.7 soniya). Kengaytma so'rovi (anon) 3 soniyada uziladi → hammasi bekor bo'lardi, ogohlantirish
--   olib tashlanmasdi va keyingi yuborishda yana uzilardi (aylana) — 4-dekabrdan beri ma'lumot kelmadi.
--   Endi: kelajak_yukla faqat saqlaydi; kelajak_hisobla() (cron) har oyning oxirgi sinxroni uchun avvalgi trigger
--   ishini qiladi (Kelajak → jurnal, reja to'ldi, kechki xabar, ogohlantirishlarni yangilash), keyin reestr pulini hisoblaydi.
-- =====================================================================
drop trigger if exists reestr_xabar on public.kelajak_sinx;

-- avvalgi trigger tanasi (43-qism), yangi qator o'rniga — oy va sinxron vaqti
create or replace function public.kelajak_sinx_ishla(p_oy date, p_vaqt timestamptz) returns void
language plpgsql security definer set search_path = public as $$
declare r record; kech int := coalesce(public.soz_son('REESTR_KECHKI_SOAT', 19)::int, 19);
begin
  begin perform public.kelajak_davomatga(p_oy);
  exception when others then raise warning 'kelajak_davomatga: %', sqlerrm; end;
  for r in select b.id, (b.malumot ->> 'kun')::date kun from public.bildirishnomalar b
            where b.turi = 'reestr_kechki' and b.malumot ? 'ogoh' and b.malumot ? 'kun'
              and public.oy_boshi((b.malumot ->> 'kun')::date) = p_oy
              and (b.malumot ->> 'kun')::date >= public.bugun() - 7
              and (p_vaqt at time zone 'Asia/Tashkent') >= (b.malumot ->> 'kun')::date + make_time(kech, 0, 0)
            order by b.id loop
    begin perform public.reestr_kechki(r.kun, true, r.id);
    exception when others then raise warning 'reestr_kechki yangilash: %', sqlerrm; end;
  end loop;
  if p_oy = public.oy_boshi(public.bugun()) then
    begin perform public.reestr_toldi(null);
    exception when others then raise warning 'reestr_toldi: %', sqlerrm; end;
    begin perform public.reestr_kechki(null, false);
    exception when others then raise warning 'reestr_kechki: %', sqlerrm; end;
  end if;
end $$;
revoke execute on function public.kelajak_sinx_ishla(date, timestamptz) from public, anon, authenticated;

create or replace function public.kelajak_hisobla() returns int
language plpgsql security definer set search_path = public as $$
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
  if pul then for y in select id from public.yozilishlar where reestr loop perform public.hisobla(y); n := n + 1; end loop; end if;
  update public.kelajak_sinx set hisoblandi = now() where hisoblandi is null and id <= mx;
  return n;
end $$;
revoke execute on function public.kelajak_hisobla() from public, anon, authenticated;
