# Architecture

Use Next.js App Router, TypeScript, Tailwind CSS, and a responsive PWA. Keep expense, approval, payment, accounting, and reporting logic in separate modules in one application. Use Supabase Auth, PostgreSQL, and private Supabase Storage. Target Vercel for application hosting and Resend for email when those services are configured.

```mermaid
flowchart LR
  User[Mobile or desktop browser] --> App[Next.js pages and REST routes]
  App --> Auth[Supabase Auth]
  App --> Service[Domain services]
  Service --> DB[(PostgreSQL with RLS)]
  Service --> Files[Private receipt storage]
  DB --> Outbox[Notification outbox]
  Outbox --> Mail[Email delivery]
```

## Request and data boundaries

- The server derives actor identity from a verified Supabase session and checks active plantation membership, role, and cost-center scope for each operation. RLS provides a second boundary for direct Supabase access. Default-deny financial table writes and expose narrowly authorized database functions for state changes.
- Use authenticated database calls for user actions. Each privileged function checks actor and scope explicitly, uses qualified object names and a fixed search path, and grants execute only to the intended roles. Keep service-role credentials server-side for isolated background tasks.
- Use PostgreSQL NUMERIC for amounts and pass decimal strings across the API. Store a functional currency per plantation and reject postings in another currency until exchange-rate and gain/loss handling are designed.
- Apply composite plantation-scoped foreign keys to tenant-owned references. Use row locks for workflow and payment transitions and a version field for draft edits. Scope idempotency keys by actor, plantation, and operation. Replay the original response for identical inputs and reject a reused key with changed inputs.
- Store receipt objects privately. Authorize signed downloads against the expense and attachment record. Enforce size and MIME restrictions, support camera uploads, and clean up abandoned object uploads.
- Keep financial data out of service worker caches. Any later offline queue accepts drafts only; approval and posting require server confirmation.

## Expense and accounting lifecycle

1. An authorized user creates a draft and submits it after validation. Resolve and snapshot the approval rule and eligible reviewer assignments.
2. Each decision locks the expense and current workflow revision, verifies eligibility, and records the decision. Reject returns the expense for revision. Final approval posts the recognition journal in the same transaction.
3. An unpaid vendor bill debits the mapped expense GL and credits Accounts Payable. An employee-paid expense credits Employee Reimbursements Payable. A purchase already paid with plantation funds credits Cash or Bank and links the recorded disbursement without a second payment.
4. An authorized payment settles the relevant liability and credits Cash or Bank. Payment authorization is separate from expense approval. Lock the expense before validating the outstanding amount to prevent overpayment.
5. Manual posting and reversals use the same database posting routine. Validate an open financial period, at least two nonzero lines, exactly one side per line, and equal debit and credit totals. Assign the posting number atomically. Posted headers and lines are immutable; a reversal links to the original and swaps debits and credits in an open period.

Financial status, journal posting, audit writes, and notification outbox records commit together where applicable. A retryable worker sends email after commit. Escalation jobs can advance notification timing without granting approval rights.

## API and screens

| Area | Screens | API |
| --- | --- | --- |
| Access | Login, plantation picker, administration | Supabase Auth, membership and settings routes |
| Expenses | Dashboard, expense capture and history | GET/POST /api/expenses, PATCH /api/expenses/:id, POST /api/expenses/:id/submit |
| Approvals and payments | Review queue, expense detail, payment workbench | GET /api/approvals/pending, POST /api/expenses/:id/approve, /reject, /pay |
| Accounting | General ledger, journal entry and reversal | GET /api/ledger, POST /api/journals, POST /api/journals/:id/reverse |
| Reporting | Expense, cash flow, trial balance and financial reports | GET /api/reports/expenses, /cashflow, /trial-balance and scoped CSV exports |

## Pilot defaults

- Use INR and a January–December fiscal year with monthly posting periods.
- Assign managers explicit cost centers. Require a cost center for manager-routed expenses. Owners and accountants have plantation-wide financial visibility.
- Pavithra Prabhakar and Somenath Roy are the designated senior approvers for Akshara Plantation. Delegation is time-limited, preserves role and cost-center constraints, and records both the original assignee and the acting reviewer. Continue to enforce distinct approvers and forbid self-approval. If no eligible reviewer is available, keep an existing request pending and notify the owner.
- Require owner authorization for each disbursement. Accountants record authorized payments. Manager payment authority is disabled by default and requires an explicit owner-configured ceiling and cost-center scope.
- Allow one full settlement per expense in the pilot. Revisit installment support if partial supplier payments are routine.
- Keep receipts private and retain them for two years from the expense date.

The pilot plantation is Akshara Plantation. Somenath Roy and Pavithra Prabhakar are its initial owners. Configure operational cost centers and manager assignments when those are available.

## Production readiness

An authorized setup administrator creates the plantation and assigns its initial owners through verified invitations. The owner can then invite staff and grant plantation-scoped roles. Self-service sign-up grants no ownership.

Separate staging and production Supabase projects, storage buckets, and credentials. Run the full expense-to-payment workflow in staging with sample data. Before using real data, set and document acceptable data loss and recovery time, configure backups for the database and receipt objects, and test restoration into an isolated environment. Verify ledger balances, outstanding payables, approval history, and receipt retrieval after restoration.
