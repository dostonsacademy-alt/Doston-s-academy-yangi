-- DOSTON ACADEMY — 34-qism: bot xabarlari jadvali (pg_cron, UTC): kechki — 20:00 Toshkent, ertalabki — 10:00 Toshkent
select cron.schedule('bot-kechki', '0 15 * * *', $$select public.bot_kechki()$$);
select cron.schedule('bot-ertalab', '0 5 * * *', $$select public.bot_ertalab()$$);
