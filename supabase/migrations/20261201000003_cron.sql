-- =====================================================================
--  DOSTON ACADEMY — rejali ishlar (pg_cron). FAQAT Supabase'da (mahalliy sinovda ishlatilmaydi).
--  Vaqtlar UTC da: Toshkent = UTC+5.
-- =====================================================================
create extension if not exists pg_cron;

-- Har kecha 00:05 (Toshkent): darslar (joriy + keyingi oy), o'tgan oylarni yopish, hammasini qayta hisoblash
select cron.schedule('kunlik-ish', '5 19 * * *', $$select public.kunlik_ish()$$);
-- Har kuni 06:55 (Toshkent): yangi kun darslari tayyor bo'lsin (07:00 da ochiladi)
select cron.schedule('ertalab-darslar', '55 1 * * *', $$select public.hamma_darslar()$$);
