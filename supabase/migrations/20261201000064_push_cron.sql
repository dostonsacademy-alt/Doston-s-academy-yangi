-- DOSTON ACADEMY — 64-qism: push eslatmalar har 5 daqiqada tekshiriladi (jim soatlar va takrorlanmaslik funksiyaning ichida)
select cron.schedule('push-eslatma', '*/5 * * * *', $$select push.eslat()$$);
