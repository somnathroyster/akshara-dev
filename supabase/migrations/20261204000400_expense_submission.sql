begin;

alter table public.expenses drop constraint expenses_status_check;
alter table public.expenses add check (status in ('draft', 'pending_approval'));
alter table public.expenses add column cost_center_id uuid;
alter table public.expenses add foreign key (plantation_id, cost_center_id)
    references public.cost_centers(plantation_id, id);
grant insert (cost_center_id), update (cost_center_id) on public.expenses to authenticated;

create table public.approval_rules (
    id uuid primary key default gen_random_uuid(),
    plantation_id uuid not null references public.plantations(id),
    minimum_exclusive numeric not null check (minimum_exclusive >= 0),
    maximum_inclusive numeric check (maximum_inclusive > minimum_exclusive),
    required_roles public.plantation_role[] not null,
    senior_only boolean not null default false,
    check (cardinality(required_roles) between 1 and 2),
    unique (plantation_id, minimum_exclusive)
);

create table public.approval_requests (
    expense_id uuid primary key references public.expenses(id),
    rule_id uuid not null references public.approval_rules(id),
    submitted_by uuid not null references auth.users(id),
    submitted_at timestamptz not null default now(),
    required_roles public.plantation_role[] not null,
    senior_only boolean not null
);

create table public.approval_candidates (
    expense_id uuid not null references public.approval_requests(expense_id),
    step smallint not null check (step between 1 and 2),
    user_id uuid not null references auth.users(id),
    primary key (expense_id, step, user_id)
);

alter table public.approval_rules enable row level security;
alter table public.approval_requests enable row level security;
alter table public.approval_candidates enable row level security;
revoke all on public.approval_rules, public.approval_requests, public.approval_candidates from public, anon, authenticated;
grant select on public.approval_requests to authenticated;

create policy read_own_approval_requests on public.approval_requests
for select to authenticated using (
    exists (select 1 from public.expenses e where e.id = approval_requests.expense_id)
);

insert into public.approval_rules (plantation_id, minimum_exclusive, maximum_inclusive, required_roles, senior_only)
select p.id, r.min_amount, r.max_amount, r.roles::public.plantation_role[], r.senior_only
from public.plantations p
cross join (values
    (0, 5000, array['manager'], false),
    (5000, 25000, array['owner'], false),
    (25000, 100000, array['manager','owner'], false),
    (100000, null, array['owner','owner'], true)
) r(min_amount, max_amount, roles, senior_only)
where p.currency = 'INR';

create function public.submit_expense(p_plantation_id uuid, p_expense_id uuid, p_version integer)
returns void language plpgsql security definer set search_path = '' as $$
declare
    actor uuid := auth.uid();
    expense public.expenses%rowtype;
    rule public.approval_rules%rowtype;
    first_step uuid[];
    second_step uuid[];
begin
    if actor is null then raise exception 'Expense unavailable.' using errcode = '42501'; end if;
    select e.* into expense from public.expenses e
    join public.plantation_members m on m.plantation_id = e.plantation_id and m.user_id = actor and m.is_active
    where e.id = p_expense_id and e.plantation_id = p_plantation_id and e.created_by = actor
    for update of e;
    if not found then raise exception 'Expense unavailable.' using errcode = '42501'; end if;
    if expense.status = 'pending_approval' then return; end if;
    if expense.status <> 'draft' or expense.version is distinct from p_version then
        raise exception 'The draft has changed.' using errcode = 'P0001', detail = 'stale';
    end if;
    if not exists (
        select 1 from public.expense_categories c
        where c.id = expense.category_id and c.plantation_id = expense.plantation_id and c.is_active
    ) then
        raise exception 'Select an active category.' using errcode = 'P0001', detail = 'category';
    end if;

    select r.* into rule from public.approval_rules r
    where r.plantation_id = expense.plantation_id
      and expense.amount > r.minimum_exclusive
      and (r.maximum_inclusive is null or expense.amount <= r.maximum_inclusive)
    order by r.minimum_exclusive desc limit 1;
    if not found then raise exception 'Approval rule unavailable.' using errcode = 'P0001', detail = 'rule'; end if;

    if 'manager'::public.plantation_role = any(rule.required_roles) and not exists (
        select 1 from public.cost_centers c
        where c.id = expense.cost_center_id and c.plantation_id = expense.plantation_id and c.is_active
    ) then
        raise exception 'Select an active cost center.' using errcode = 'P0001', detail = 'cost-center';
    end if;

    select array_agg(m.user_id) filter (where m.role = rule.required_roles[1]),
           array_agg(m.user_id) filter (where m.role = rule.required_roles[2])
    into first_step, second_step
    from public.plantation_members m
    where m.plantation_id = expense.plantation_id and m.is_active and m.user_id <> actor
      and (not rule.senior_only or m.is_senior_approver)
      and (m.role <> 'manager' or exists (
          select 1 from public.member_cost_centers s
          where s.plantation_id = m.plantation_id and s.user_id = m.user_id
            and s.cost_center_id = expense.cost_center_id
      ));
    if first_step is null or (cardinality(rule.required_roles) = 2 and not exists (
        select 1 from unnest(first_step) a(id) cross join unnest(second_step) b(id) where a.id <> b.id
    )) then
        raise exception 'Not enough eligible approvers.' using errcode = 'P0001', detail = 'reviewers';
    end if;

    insert into public.approval_requests (expense_id, rule_id, submitted_by, required_roles, senior_only)
    values (expense.id, rule.id, actor, rule.required_roles, rule.senior_only);
    insert into public.approval_candidates (expense_id, step, user_id)
    select expense.id, 1, id from unnest(first_step) ids(id)
    union all
    select expense.id, 2, id from unnest(second_step) ids(id);
    update public.expenses set status = 'pending_approval' where id = expense.id;
end;
$$;

revoke all on function public.submit_expense(uuid, uuid, integer) from public, anon;
grant execute on function public.submit_expense(uuid, uuid, integer) to authenticated;

alter policy read_own_draft_receipts on storage.objects using (
    bucket_id = 'expense-receipts' and exists (
        select 1 from public.expenses e
        where storage.objects.name = e.plantation_id::text || '/' || e.id::text || '/receipt'
          and e.created_by = (select auth.uid())
    )
);

commit;
