-- Chala qolgan qayta hisoblash (sahifa yopib qo'yilsa ham) bir daqiqa ichida tugatiladi
select cron.schedule('hisob-navbat', '* * * * *', $$select public.hisob_navbat_ishla(20000) where exists (select 1 from public.hisob_navbat)$$);
