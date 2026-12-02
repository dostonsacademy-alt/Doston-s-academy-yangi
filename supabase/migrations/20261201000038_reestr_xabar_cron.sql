-- DOSTON ACADEMY — 38-qism: reestr xabarlari — har soat (soatni reestr_soatlik o'zi tekshiradi: ertalab 07:00, oxirgi muddat 23:00)
select cron.schedule('reestr-xabar', '1 * * * *', $$select public.reestr_soatlik()$$);
