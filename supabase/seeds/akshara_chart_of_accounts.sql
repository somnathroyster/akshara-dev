-- Run in the Akshara staging project's SQL Editor after applying the chart migration.
-- Existing account and category rows are preserved on reruns.
begin;

do $$
declare
    estate_id uuid;
begin
    select id into strict estate_id from public.plantations where name = 'Akshara Plantation';

    insert into public.gl_accounts (plantation_id, code, name, account_type)
    values
        (estate_id, '1000', 'Cash in Hand', 'asset'),
        (estate_id, '1100', 'Bank Account', 'asset'),
        (estate_id, '1200', 'Employee Advances', 'asset'),
        (estate_id, '1300', 'Inventory', 'asset'),
        (estate_id, '2000', 'Accounts Payable', 'liability'),
        (estate_id, '2100', 'Employee Reimbursements Payable', 'liability'),
        (estate_id, '3000', 'Owner Capital', 'equity'),
        (estate_id, '4000', 'Coffee Sales', 'revenue'),
        (estate_id, '5000', 'Labor Expenses', 'expense'),
        (estate_id, '5100', 'Fertilizer Expenses', 'expense'),
        (estate_id, '5200', 'Transportation Expenses', 'expense'),
        (estate_id, '5300', 'Equipment Maintenance', 'expense')
    on conflict (plantation_id, code) do nothing;

    insert into public.expense_categories (plantation_id, code, name, gl_account_id)
    select estate_id, starter.code, starter.name, account.id
    from (values
        ('labor', 'Labor', '5000'),
        ('fertilizer', 'Fertilizer', '5100'),
        ('transport', 'Transport', '5200'),
        ('equipment', 'Equipment Maintenance', '5300')
    ) as starter(code, name, account_code)
    join public.gl_accounts account on account.plantation_id = estate_id and account.code = starter.account_code
    on conflict (plantation_id, code) do nothing;
end;
$$;

commit;

select c.name as category, a.code as account_code, a.name as ledger_account, c.is_active
from public.expense_categories c
join public.plantations p on p.id = c.plantation_id
join public.gl_accounts a on a.id = c.gl_account_id and a.plantation_id = c.plantation_id
where p.name = 'Akshara Plantation'
order by a.code;
