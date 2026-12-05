begin;

create type public.plantation_role as enum ('owner', 'manager', 'supervisor', 'accountant');

create table public.plantations (
    id uuid primary key default gen_random_uuid(),
    name text not null check (length(btrim(name)) > 0),
    currency text not null default 'INR' check (currency ~ '^[A-Z]{3}$'),
    fiscal_year_start_month smallint not null default 1 check (fiscal_year_start_month between 1 and 12),
    receipt_retention_years smallint not null default 2 check (receipt_retention_years > 0),
    created_at timestamptz not null default now()
);

create table public.plantation_members (
    plantation_id uuid not null references public.plantations(id),
    user_id uuid not null references auth.users(id),
    role public.plantation_role not null,
    is_active boolean not null default true,
    is_senior_approver boolean not null default false,
    primary key (plantation_id, user_id),
    check (not is_senior_approver or role = 'owner')
);

create index plantation_members_user_idx on public.plantation_members (user_id, plantation_id);

create table public.cost_centers (
    id uuid primary key default gen_random_uuid(),
    plantation_id uuid not null references public.plantations(id),
    parent_id uuid,
    name text not null check (length(btrim(name)) > 0),
    is_active boolean not null default true,
    unique (plantation_id, id),
    unique (plantation_id, name),
    check (parent_id <> id),
    foreign key (plantation_id, parent_id) references public.cost_centers(plantation_id, id)
);

create table public.member_cost_centers (
    plantation_id uuid not null,
    user_id uuid not null,
    cost_center_id uuid not null,
    primary key (plantation_id, user_id, cost_center_id),
    foreign key (plantation_id, user_id) references public.plantation_members(plantation_id, user_id),
    foreign key (plantation_id, cost_center_id) references public.cost_centers(plantation_id, id)
);

alter table public.plantations enable row level security;
alter table public.plantation_members enable row level security;
alter table public.cost_centers enable row level security;
alter table public.member_cost_centers enable row level security;

revoke all on public.plantations, public.plantation_members, public.cost_centers, public.member_cost_centers
    from public, anon, authenticated;
grant select on public.plantations, public.plantation_members, public.cost_centers, public.member_cost_centers
    to authenticated;

create policy read_own_membership on public.plantation_members
    for select to authenticated using (user_id = (select auth.uid()) and is_active);

create policy read_member_plantation on public.plantations
    for select to authenticated using (
        exists (select 1 from public.plantation_members m where m.plantation_id = plantations.id)
    );

create policy read_own_cost_center_assignment on public.member_cost_centers
    for select to authenticated using (
        user_id = (select auth.uid())
        and exists (
            select 1 from public.plantation_members m
            where m.plantation_id = member_cost_centers.plantation_id
        )
    );

create policy read_accessible_cost_center on public.cost_centers
    for select to authenticated using (
        exists (
            select 1 from public.plantation_members m
            where m.plantation_id = cost_centers.plantation_id
              and (
                  m.role <> 'manager'
                  or exists (
                      select 1 from public.member_cost_centers s
                      where s.plantation_id = cost_centers.plantation_id
                        and s.cost_center_id = cost_centers.id
                  )
              )
        )
    );

commit;
