begin;

alter table public.expenses drop constraint expenses_status_check;
alter table public.expenses add check (status in ('draft', 'pending_approval', 'approved', 'rejected'));
alter table public.gl_accounts add unique (plantation_id, id);
alter table public.expenses add unique (plantation_id, id);

create table public.approval_decisions (
    expense_id uuid not null references public.approval_requests(expense_id),
    step smallint not null check (step between 1 and 2),
    reviewer_id uuid not null references auth.users(id),
    decision text not null check (decision in ('approved', 'rejected')),
    comment text not null check (length(comment) <= 2000 and (decision <> 'rejected' or btrim(comment) <> '')),
    decided_at timestamptz not null default now(),
    primary key (expense_id, step),
    unique (expense_id, reviewer_id),
    foreign key (expense_id, step, reviewer_id) references public.approval_candidates(expense_id, step, user_id)
);

create table public.financial_periods (
    plantation_id uuid not null references public.plantations(id),
    month_start date not null check (extract(day from month_start) = 1),
    is_open boolean not null default true,
    primary key (plantation_id, month_start)
);

-- Open the current calendar year for Akshara's pilot. Add other periods explicitly.
insert into public.financial_periods (plantation_id, month_start)
select p.id, month_start::date
from public.plantations p
cross join generate_series(
    date_trunc('year', current_date::timestamp),
    date_trunc('year', current_date::timestamp) + interval '11 months',
    interval '1 month'
) month_start
where p.name = 'Akshara Plantation' and p.fiscal_year_start_month = 1;

create table public.journal_entries (
    id uuid primary key default gen_random_uuid(),
    posting_number bigint generated always as identity unique,
    plantation_id uuid not null references public.plantations(id),
    expense_id uuid not null unique,
    entry_date date not null,
    period_start date not null check (period_start = date_trunc('month', entry_date::timestamp)::date),
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    description text not null,
    posted_by uuid not null references auth.users(id),
    posted_at timestamptz not null default now(),
    unique (plantation_id, id),
    foreign key (plantation_id, expense_id) references public.expenses(plantation_id, id),
    foreign key (plantation_id, period_start) references public.financial_periods(plantation_id, month_start)
);

create table public.journal_lines (
    plantation_id uuid not null,
    journal_id uuid not null,
    line_number smallint not null check (line_number > 0),
    account_id uuid not null,
    debit numeric(15,2) not null check (debit >= 0),
    credit numeric(15,2) not null check (credit >= 0),
    primary key (journal_id, line_number),
    check ((debit > 0) <> (credit > 0)),
    foreign key (plantation_id, journal_id) references public.journal_entries(plantation_id, id),
    foreign key (plantation_id, account_id) references public.gl_accounts(plantation_id, id)
);

alter table public.approval_decisions enable row level security;
alter table public.financial_periods enable row level security;
alter table public.journal_entries enable row level security;
alter table public.journal_lines enable row level security;
revoke all on public.approval_decisions, public.financial_periods, public.journal_entries, public.journal_lines
    from public, anon, authenticated;
grant select on public.approval_decisions, public.journal_entries, public.journal_lines to authenticated;

create policy read_own_expense_decisions on public.approval_decisions for select to authenticated using (
    exists (select 1 from public.expenses e where e.id = approval_decisions.expense_id)
);

create policy read_financial_entries on public.journal_entries for select to authenticated using (
    exists (select 1 from public.plantation_members m
        where m.plantation_id = journal_entries.plantation_id and m.role in ('owner', 'accountant'))
);

create policy read_financial_lines on public.journal_lines for select to authenticated using (
    exists (select 1 from public.journal_entries j where j.id = journal_lines.journal_id)
);

create function public.prevent_posted_journal_change() returns trigger
language plpgsql set search_path = '' as $$
begin
    raise exception 'Posted journals are immutable.' using errcode = '55000';
end;
$$;
create trigger immutable_journal_entries before update or delete on public.journal_entries
for each row execute function public.prevent_posted_journal_change();
create trigger immutable_journal_lines before update or delete on public.journal_lines
for each row execute function public.prevent_posted_journal_change();

create function public.check_journal_balance() returns trigger
language plpgsql set search_path = '' as $$
declare
    target_id uuid;
begin
    if tg_table_name = 'journal_entries' then target_id := new.id;
    else target_id := new.journal_id;
    end if;
    if not exists (
        select 1 from public.journal_lines l where l.journal_id = target_id
        group by l.journal_id having count(*) >= 2 and sum(l.debit) = sum(l.credit)
    ) then
        raise exception 'Journal must have balanced debit and credit lines.' using errcode = '23514';
    end if;
    return null;
end;
$$;
create constraint trigger balance_new_journal after insert on public.journal_entries
    deferrable initially deferred for each row execute function public.check_journal_balance();
create constraint trigger balance_new_line after insert on public.journal_lines
    deferrable initially deferred for each row execute function public.check_journal_balance();

-- The exact same eligibility check is used for the queue, receipt access, and decisions.
create function public.can_review_expense(p_expense_id uuid, p_step integer, p_plantation_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
    select exists (
        select 1 from public.expenses e
        join public.approval_requests r on r.expense_id = e.id
        join public.approval_candidates c on c.expense_id = e.id and c.step = p_step
        join public.plantation_members m on m.plantation_id = e.plantation_id and m.user_id = c.user_id
        where e.id = p_expense_id and e.plantation_id = p_plantation_id and e.status = 'pending_approval'
          and m.user_id = auth.uid() and m.is_active and m.user_id <> e.created_by and m.user_id <> r.submitted_by
          and m.role = r.required_roles[p_step] and (not r.senior_only or m.is_senior_approver)
          and p_step = 1 + (select count(*) from public.approval_decisions d where d.expense_id = e.id)
          and not exists (select 1 from public.approval_decisions d where d.expense_id = e.id and d.reviewer_id = m.user_id)
          and (m.role <> 'manager' or exists (
              select 1 from public.member_cost_centers s
              where s.plantation_id = m.plantation_id and s.user_id = m.user_id and s.cost_center_id = e.cost_center_id
          ))
    );
$$;
revoke all on function public.can_review_expense(uuid, integer, uuid) from public, anon;
grant execute on function public.can_review_expense(uuid, integer, uuid) to authenticated;

create function public.pending_expense_reviews(p_plantation_id uuid)
returns table (expense_id uuid, expense_date date, description text, amount numeric, currency text,
    payment_method text, category text, cost_center text, step integer, total_steps integer)
language sql stable security definer set search_path = '' as $$
    select e.id, e.expense_date, e.description, e.amount, e.currency, e.payment_method, c.name, s.name,
        candidate.step::integer, cardinality(r.required_roles)
    from public.approval_candidates candidate
    join public.approval_requests r on r.expense_id = candidate.expense_id
    join public.expenses e on e.id = candidate.expense_id
    join public.expense_categories c on c.id = e.category_id and c.plantation_id = e.plantation_id
    left join public.cost_centers s on s.id = e.cost_center_id and s.plantation_id = e.plantation_id
    where candidate.user_id = auth.uid() and e.plantation_id = p_plantation_id
      and public.can_review_expense(e.id, candidate.step, e.plantation_id)
    order by r.submitted_at, e.id;
$$;
revoke all on function public.pending_expense_reviews(uuid) from public, anon;
grant execute on function public.pending_expense_reviews(uuid) to authenticated;

create policy read_review_receipts on storage.objects for select to authenticated using (
    bucket_id = 'expense-receipts'
    and case when name ~ '^([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/){2}receipt$' then
        public.can_review_expense(split_part(name, '/', 2)::uuid, 1, split_part(name, '/', 1)::uuid)
        or public.can_review_expense(split_part(name, '/', 2)::uuid, 2, split_part(name, '/', 1)::uuid)
    else false end
);

create function public.review_expense(p_plantation_id uuid, p_expense_id uuid, p_step integer, p_decision text, p_comment text)
returns text language plpgsql security definer set search_path = '' as $$
declare
    actor uuid := auth.uid();
    expense public.expenses%rowtype;
    request public.approval_requests%rowtype;
    prior public.approval_decisions%rowtype;
    review_comment text := btrim(coalesce(p_comment, ''));
    period date;
    debit_account uuid;
    credit_account uuid;
    offset_code text;
    offset_type public.gl_account_type;
    entry_id uuid;
begin
    if actor is null or not exists (
        select 1 from public.plantation_members m where m.plantation_id = p_plantation_id and m.user_id = actor and m.is_active
    ) then raise exception 'Review unavailable.' using errcode = '42501'; end if;
    if p_decision is null or p_decision not in ('approved', 'rejected') or length(review_comment) > 2000
        or (p_decision = 'rejected' and review_comment = '') then
        raise exception 'Enter a valid decision and reason.' using errcode = 'P0001', detail = 'comment';
    end if;

    select * into expense from public.expenses e
    where e.id = p_expense_id and e.plantation_id = p_plantation_id for update;
    if not found then raise exception 'Review unavailable.' using errcode = '42501'; end if;
    select * into prior from public.approval_decisions d where d.expense_id = expense.id and d.step = p_step;
    if found and prior.reviewer_id = actor and prior.decision = p_decision and prior.comment = review_comment then
        return expense.status;
    end if;
    if not public.can_review_expense(expense.id, p_step, expense.plantation_id) then
        raise exception 'Review unavailable.' using errcode = '42501';
    end if;
    select * into strict request from public.approval_requests r where r.expense_id = expense.id;

    insert into public.approval_decisions (expense_id, step, reviewer_id, decision, comment)
    values (expense.id, p_step, actor, p_decision, review_comment);
    if p_decision = 'rejected' then
        update public.expenses set status = 'rejected' where id = expense.id;
        return 'rejected';
    end if;
    if p_step < cardinality(request.required_roles) then return 'pending_approval'; end if;

    period := date_trunc('month', expense.expense_date::timestamp)::date;
    perform 1 from public.financial_periods f
    where f.plantation_id = expense.plantation_id and f.month_start = period and f.is_open for share;
    if not found then raise exception 'Posting period is unavailable.' using errcode = 'P0001', detail = 'period'; end if;

    select c.gl_account_id into debit_account from public.expense_categories c
    join public.gl_accounts a on a.id = c.gl_account_id and a.plantation_id = c.plantation_id
    where c.id = expense.category_id and c.plantation_id = expense.plantation_id
      and c.is_active and a.is_active for share of c, a;
    offset_code := case expense.payment_method
        when 'credit' then '2000' when 'cash' then '1000'
        when 'bank_transfer' then '1100' when 'card' then '1100' end;
    offset_type := case when expense.payment_method = 'credit' then 'liability' else 'asset' end;
    if offset_code is null then
        raise exception 'Payment method has no posting account.' using errcode = 'P0001', detail = 'payment';
    end if;
    select a.id into credit_account from public.gl_accounts a
    where a.plantation_id = expense.plantation_id and a.code = offset_code
      and a.account_type = offset_type and a.is_active for share;
    if debit_account is null or credit_account is null then
        raise exception 'Posting account is unavailable.' using errcode = 'P0001', detail = 'account';
    end if;

    insert into public.journal_entries (plantation_id, expense_id, entry_date, period_start, currency, description, posted_by)
    values (expense.plantation_id, expense.id, expense.expense_date, period, expense.currency, expense.description, actor)
    returning id into entry_id;
    insert into public.journal_lines (plantation_id, journal_id, line_number, account_id, debit, credit)
    values (expense.plantation_id, entry_id, 1, debit_account, expense.amount, 0),
           (expense.plantation_id, entry_id, 2, credit_account, 0, expense.amount);
    update public.expenses set status = 'approved' where id = expense.id;
    return 'approved';
end;
$$;
revoke all on function public.review_expense(uuid, uuid, integer, text, text) from public, anon;
grant execute on function public.review_expense(uuid, uuid, integer, text, text) to authenticated;

commit;
