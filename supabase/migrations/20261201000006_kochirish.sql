-- =====================================================================
--  Google Sheets'dan ko'chirish uchun yordamchilar (qayta-qayta ishga tushirsa bo'ladi)
-- =====================================================================
-- Ko'chirish paytida (app.kochirish = on) jurnalga yozilmaydi va hisob triggerlari ishlamaydi
create or replace function public.jurnal_trigger() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if current_setting('app.kochirish', true) = 'on' then return coalesce(new, old); end if;
  k := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end ->> coalesce(tg_argv[0], 'id');
  insert into public.amallar_jurnali (xodim_id, jadval, amal, yozuv_id, eski, yangi)
  values (public.joriy_xodim_id(), tg_table_name, tg_op, k,
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end $$;

-- Eski ko'chirilgan ma'lumotni tozalaydi (xodimlar, foydalanuvchilar, so'rovlar va sozlamalar QOLADI).
-- Faqat bazaning egasi chaqiradi (sayt / Mini App'dan chaqirib bo'lmaydi).
create or replace function public.kochirish_tozala() returns void
language plpgsql security definer set search_path = public as $$
begin
  truncate public.test_ballari, public.testlar, public.davomat, public.darslar, public.tolov_taqsimot, public.oylik_hisob, public.balans,
           public.tolovlar, public.narxlar, public.azolik, public.reestr_davomat_tashqi, public.reestr_malumot, public.oyliklar, public.oy_yopish,
           public.guruh_oqituvchi, public.oqituvchi_ulush restart identity;
  truncate public.ota_ona_farzand, public.ota_ona_matn_sorov restart identity;
  truncate public.yozilishlar, public.oquvchilar, public.guruhlar restart identity cascade;
end $$;
revoke execute on function public.kochirish_tozala() from public, anon, authenticated;
