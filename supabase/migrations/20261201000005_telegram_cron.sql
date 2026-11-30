-- =====================================================================
--  Telegram xabarlari navbati — har daqiqada yuboriladi (pg_net + pg_cron). FAQAT Supabase'da.
-- =====================================================================
create extension if not exists pg_net;
select cron.schedule('telegram-navbat', '* * * * *', $$select public.navbat_yubor()$$);
