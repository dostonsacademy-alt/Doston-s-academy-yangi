-- DOSTON ACADEMY — 50-qism: Kelajak edu ma'lumoti kelgach reestr puli qayta hisoblanadi — har daqiqada tekshiriladi
select cron.schedule('kelajak-hisobla', '* * * * *', $$select public.kelajak_hisobla()$$);
