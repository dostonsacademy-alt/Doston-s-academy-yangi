-- =====================================================================
--  DOSTON ACADEMY — 21-qism: Kelajak edu — to'garak FANGA biriktiriladi (Matematika / Ingliz tili), istisno — o'quvchi bo'yicha;
--  bir o'quvchining bir to'garakda bir nechta qatori saqlanadi; holat 0 (dars bor, belgilanmagan) ham umumiy darslarga kiradi.
--  Yasalgan: supabase/kochirish/yamoq_0021.py
-- =====================================================================
update public.sozlamalar set qiymat = '{"keldi":[2],"kelmadi":[1],"rejada":[0,3]}',
       izoh = 'Kelajak edu attendanceStatus: 2 keldi, 1 kelmadi, 3 dars bor (hali o''tilmagan), 0 dars bor (belgilanmagan), 4 dars yo''q'
 where kalit = 'KELAJAK_HOLAT';

alter table public.kelajak_togarak add column fan_id int references public.fanlar (id);
update public.kelajak_togarak t set fan_id = g.fan_id from public.guruhlar g where g.id = t.guruh_id;

-- bir to'garakda bir nechta qator (har xil yozuv) — hammasi saqlanadi
update public.kelajak_davomat set kelajak_id = 0 where kelajak_id is null;
alter table public.kelajak_davomat alter column kelajak_id set not null, alter column kelajak_id set default 0;
alter table public.kelajak_davomat drop constraint kelajak_davomat_pkey;
alter table public.kelajak_davomat add primary key (oy, pinfl, togarak_id, kelajak_id);

-- istisno: shu o'quvchining shu to'garagi bizdagi qaysi reestr yozilishiga (barcha oylar uchun)
create table public.kelajak_biriktirish (
  pinfl       text   not null,
  togarak_id  bigint not null references public.kelajak_togarak (id),
  yozilish_id int    not null references public.yozilishlar (id),
  kim         uuid references public.xodimlar (id),
  vaqt        timestamptz not null default now(),
  primary key (pinfl, togarak_id)
);
alter table public.kelajak_biriktirish enable row level security;
revoke all on public.kelajak_biriktirish from anon, authenticated;

-- Moslash: 1) qo'lda biriktirilgan; 2) to'garak fani bo'yicha (o'quvchining shu fandagi reestr yozilishi);
--          3) o'quvchining shu oyda bitta reestr yozilishi bo'lsa — o'sha
drop function public.kelajak_moslik(date);
create function public.kelajak_moslik(m date)
returns table (pinfl text, togarak_id bigint, kelajak_id bigint, yozilish_id int, qolda boolean, umumiy int, keldi int, kelmadi int, otilgan int)
language sql stable security definer set search_path = public as $$
  with d as (select d.*, t.fan_id, s.* from public.kelajak_davomat d join public.kelajak_togarak t on t.id = d.togarak_id
             cross join lateral public.kelajak_son(d.holatlar) s where d.oy = m),
       ry as (select y.id, y.fan_id, r.jshshir from public.yozilishlar y join public.reestr_malumot r on r.oquvchi_id = y.oquvchi_id
              where y.reestr and r.jshshir is not null
                and exists (select 1 from public.azolik a where a.yozilish_id = y.id and a.boshlanish <= public.oy_oxiri(m) and (a.tugash is null or a.tugash >= m)))
  select d.pinfl, d.togarak_id, d.kelajak_id,
         coalesce((select b.yozilish_id from public.kelajak_biriktirish b where b.pinfl = d.pinfl and b.togarak_id = d.togarak_id
                      and b.yozilish_id in (select ry.id from ry)),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl and ry.fan_id = d.fan_id having count(*) = 1),
                  (select min(ry.id) from ry where ry.jshshir = d.pinfl having count(*) = 1)),
         exists (select 1 from public.kelajak_biriktirish b where b.pinfl = d.pinfl and b.togarak_id = d.togarak_id),
         d.umumiy, d.keldi, d.kelmadi, d.otilgan
    from d
$$;
revoke execute on function public.kelajak_moslik(date) from public, anon, authenticated;
