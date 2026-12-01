-- DOSTON ACADEMY — 36-qism: haftalik zaxira — har yakshanba 22:00 (Toshkent) = 17:00 UTC
select cron.schedule('zaxira-haftalik', '0 17 * * 0', $$select public.zaxira_boshla('Haftalik (avtomatik)')$$);
-- Kechki bot xabarlari — Sozlamalar → «Kunlik xulosa soati» (BOT_KUNLIK_SOAT, Toshkent vaqti) da; har soat tekshiriladi
select cron.unschedule('bot-kechki');
select cron.schedule('bot-kechki', '0 * * * *',
  $$select public.bot_kechki() where extract(hour from now() at time zone 'Asia/Tashkent') = coalesce((public.soz('BOT_KUNLIK_SOAT') #>> '{}')::int, 20)$$);
