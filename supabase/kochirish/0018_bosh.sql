-- =====================================================================
--  DOSTON ACADEMY — 18-qism: o'qituvchi ulushi — to'lov qaysi oy uchun bo'lsa o'sha oyga (kech to'lansa ham);
--  reestr — har oy uchun dars soni (davlat N ta dars uchun to'laydi)
--  summa = tarif × min(keldi, N) ÷ N. Oyda 12 ta dars bo'lsa, N = 13 da 12/13 — davlat kam beradi.
--  Yasalgan: supabase/kochirish/yamoq_0018.py
-- =====================================================================
create table public.reestr_oy (
  oy         date primary key check (extract(day from oy) = 1),
  dars_soni  int  not null check (dars_soni between 1 and 31),
  kim        uuid references public.xodimlar (id),
  vaqt       timestamptz not null default now()
);
alter table public.reestr_oy enable row level security;
revoke all on public.reestr_oy from anon, authenticated;
create trigger jurnal after insert or update or delete on public.reestr_oy for each row execute function public.jurnal_trigger('oy');

create or replace function public.reestr_dars_soni(m date) returns int
language sql stable security definer set search_path = public as $$
  select greatest(coalesce((select dars_soni from public.reestr_oy where oy = public.oy_boshi(m)), public.soz_son('REESTR_DARS_SONI', 13)::int), 1)
$$;
revoke execute on function public.reestr_dars_soni(date) from public, anon, authenticated;
