begin;

create type public.gl_account_type as enum ('asset', 'liability', 'equity', 'revenue', 'expense');

create table public.gl_accounts (
    id uuid primary key default gen_random_uuid(),
    plantation_id uuid not null references public.plantations(id),
    code text not null check (code = btrim(code) and code <> ''),
    name text not null check (length(btrim(name)) > 0),
    account_type public.gl_account_type not null,
    is_active boolean not null default true,
    unique (plantation_id, code),
    unique (plantation_id, id, account_type),
    unique (plantation_id, id, is_active)
);

create table public.expense_categories (
    id uuid primary key default gen_random_uuid(),
    plantation_id uuid not null references public.plantations(id),
    code text not null check (code = btrim(code) and code <> ''),
    name text not null check (length(btrim(name)) > 0),
    gl_account_id uuid not null,
    is_active boolean not null default true,
    required_account_type public.gl_account_type generated always as ('expense'::public.gl_account_type) stored,
    required_account_active boolean generated always as (case when is_active then true end) stored,
    unique (plantation_id, code),
    foreign key (plantation_id, gl_account_id, required_account_type)
        references public.gl_accounts (plantation_id, id, account_type),
    foreign key (plantation_id, gl_account_id, required_account_active)
        references public.gl_accounts (plantation_id, id, is_active)
);

create index expense_categories_gl_account_idx on public.expense_categories (plantation_id, gl_account_id);

alter table public.gl_accounts enable row level security;
alter table public.expense_categories enable row level security;

revoke all on public.gl_accounts, public.expense_categories from public, anon, authenticated;
grant select on public.gl_accounts, public.expense_categories to authenticated;
grant insert (plantation_id, code, name, account_type, is_active),
    update (code, name, is_active) on public.gl_accounts to authenticated;
grant insert (plantation_id, code, name, gl_account_id, is_active),
    update (code, name, gl_account_id, is_active) on public.expense_categories to authenticated;

create policy read_accounts on public.gl_accounts for select to authenticated using (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = gl_accounts.plantation_id and m.role in ('owner', 'accountant')
    )
);

create policy create_accounts on public.gl_accounts for insert to authenticated with check (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = gl_accounts.plantation_id and m.role in ('owner', 'accountant')
    )
);

create policy update_accounts on public.gl_accounts for update to authenticated using (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = gl_accounts.plantation_id and m.role in ('owner', 'accountant')
    )
);

create policy read_categories on public.expense_categories for select to authenticated using (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = expense_categories.plantation_id
          and (expense_categories.is_active or m.role in ('owner', 'accountant'))
    )
);

create policy create_categories on public.expense_categories for insert to authenticated with check (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = expense_categories.plantation_id and m.role in ('owner', 'accountant')
    )
);

create policy update_categories on public.expense_categories for update to authenticated using (
    exists (
        select 1 from public.plantation_members m
        where m.plantation_id = expense_categories.plantation_id and m.role in ('owner', 'accountant')
    )
);

commit;
