begin;

alter table public.expense_categories add unique (plantation_id, id);

create table public.expenses (
    id uuid primary key default gen_random_uuid(),
    plantation_id uuid not null references public.plantations(id),
    category_id uuid not null,
    created_by uuid not null default auth.uid(),
    expense_date date not null,
    description text not null check (length(btrim(description)) between 1 and 2000),
    amount numeric not null check (amount > 0 and amount < 10000000000000 and scale(amount) <= 2),
    currency text not null,
    payment_method text not null check (payment_method in ('cash', 'bank_transfer', 'card', 'credit', 'other')),
    status text not null default 'draft' check (status = 'draft'),
    version integer not null default 1 check (version > 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    foreign key (plantation_id, category_id) references public.expense_categories(plantation_id, id),
    foreign key (plantation_id, created_by) references public.plantation_members(plantation_id, user_id)
);

create index expenses_owner_idx on public.expenses (plantation_id, created_by, expense_date desc);

create function public.set_expense_draft_fields() returns trigger
language plpgsql set search_path = '' as $$
begin
    if tg_op = 'INSERT' then
        select p.currency into new.currency from public.plantations p where p.id = new.plantation_id;
    else
        new.version := old.version + 1;
        new.updated_at := now();
    end if;
    if tg_op = 'INSERT' or new.category_id is distinct from old.category_id then
        if not exists (
            select 1 from public.expense_categories c
            where c.plantation_id = new.plantation_id and c.id = new.category_id and c.is_active
        ) then
            raise exception 'Select an active expense category.' using errcode = '23514';
        end if;
    end if;
    return new;
end;
$$;

create trigger set_expense_draft_fields before insert or update on public.expenses
for each row execute function public.set_expense_draft_fields();

alter table public.expenses enable row level security;
revoke all on public.expenses from public, anon, authenticated;
grant select on public.expenses to authenticated;
grant insert (plantation_id, category_id, expense_date, description, amount, payment_method),
    update (category_id, expense_date, description, amount, payment_method)
    on public.expenses to authenticated;

create policy read_own_expenses on public.expenses for select to authenticated using (
    created_by = (select auth.uid()) and exists (
        select 1 from public.plantation_members m where m.plantation_id = expenses.plantation_id
    )
);

create policy create_own_drafts on public.expenses for insert to authenticated with check (
    created_by = (select auth.uid()) and status = 'draft' and exists (
        select 1 from public.plantation_members m where m.plantation_id = expenses.plantation_id
    )
);

create policy update_own_drafts on public.expenses for update to authenticated using (
    created_by = (select auth.uid()) and status = 'draft' and exists (
        select 1 from public.plantation_members m where m.plantation_id = expenses.plantation_id
    )
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('expense-receipts', 'expense-receipts', false, 4194304,
        array['application/pdf', 'image/jpeg', 'image/png', 'image/webp']);

create policy read_own_draft_receipts on storage.objects for select to authenticated using (
    bucket_id = 'expense-receipts' and exists (
        select 1 from public.expenses e
        where storage.objects.name = e.plantation_id::text || '/' || e.id::text || '/receipt'
          and e.status = 'draft' and e.created_by = (select auth.uid())
    )
);

create policy upload_own_draft_receipts on storage.objects for insert to authenticated with check (
    bucket_id = 'expense-receipts' and exists (
        select 1 from public.expenses e
        where storage.objects.name = e.plantation_id::text || '/' || e.id::text || '/receipt'
          and e.status = 'draft' and e.created_by = (select auth.uid())
    )
);

create policy update_own_draft_receipts on storage.objects for update to authenticated using (
    bucket_id = 'expense-receipts' and exists (
        select 1 from public.expenses e
        where storage.objects.name = e.plantation_id::text || '/' || e.id::text || '/receipt'
          and e.status = 'draft' and e.created_by = (select auth.uid())
    )
);

commit;
