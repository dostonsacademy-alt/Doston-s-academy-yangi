-- DOSTON ACADEMY — 46-qism: ota-ona raqamlari har kuni bir marta tekshiriladi (03:17 Toshkent = 22:17 UTC)
select cron.schedule('ota-ona-tekshir', '17 22 * * *', $$select public.ota_ona_tekshir()$$);
