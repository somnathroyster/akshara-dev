# Database design

```mermaid
erDiagram
  PLANTATIONS ||--o{ PLANTATION_MEMBERS : grants
  USERS ||--o{ PLANTATION_MEMBERS : holds
  PLANTATIONS ||--o{ COST_CENTERS : contains
  PLANTATIONS ||--o{ GL_ACCOUNTS : owns
  PLANTATIONS ||--o{ VENDORS : owns
  PLANTATIONS ||--o{ FINANCIAL_PERIODS : closes
  PLANTATIONS ||--o{ APPROVAL_RULES : configures
  PLANTATIONS ||--o{ EXPENSES : owns
  GL_ACCOUNTS ||--o{ EXPENSE_CATEGORIES : maps
  EXPENSE_CATEGORIES ||--o{ EXPENSES : classifies
  COST_CENTERS o|--o{ EXPENSES : allocates
  VENDORS o|--o{ EXPENSES : supplies
  USERS ||--o{ EXPENSES : creates
  EXPENSES ||--o{ EXPENSE_ATTACHMENTS : includes
  EXPENSES ||--o{ APPROVAL_REQUESTS : submits
  APPROVAL_RULES ||--o{ APPROVAL_REQUESTS : routes
  APPROVAL_REQUESTS ||--o{ APPROVAL_STEPS : requires
  EXPENSES ||--o{ PAYMENTS : settles
  FINANCIAL_PERIODS ||--o{ JOURNAL_ENTRIES : groups
  JOURNAL_ENTRIES ||--|{ JOURNAL_LINES : contains
  GL_ACCOUNTS ||--o{ JOURNAL_LINES : receives
  EXPENSE_CATEGORIES ||--o{ BUDGETS : budgets
  PLANTATIONS ||--o{ AUDIT_LOGS : records
```

- `users` references Supabase `auth.users`. `plantation_members` uniquely identifies a user per plantation and keeps role and membership status. A separate membership scope table links managers to permitted cost centers.
- `cost_centers` supports parent-child grouping for divisions and plots. `expense_categories` references an active expense GL account. Vendors, categories, and accounts can be deactivated while preserving history.
- `expenses` stores a positive exact amount, currency, transaction date, category, optional vendor and cost center, creator, payment context, workflow state, and version. `expense_attachments` stores object keys, MIME type, size, and uploader.
- `approval_rules` has amount boundaries, optional category, priority, effective period, and version. Rule step definitions capture required role or named approver. `approval_requests` holds a resolved rule snapshot and a unique expense revision. `approval_steps` stores decisions, acting and assigned users, comments, and timestamps.
- `payments` stores the expense, amount, date, method, reference, authorization decision, and journal link. `journal_entries` has a unique plantation posting number, period, source, and optional unique reversal link. `journal_lines` links accounts and optional cost centers with exact debit and credit values.
- `budgets` records planned amounts by category, period, and optional cost center. `audit_logs` is append-only. `notification_outbox` tracks queued deliveries and retry state. `idempotency_keys` stores scoped keys, request fingerprints, and completed results.

Index expenses by plantation, status, date, and creator. Index approval pending queues by assigned user and status. Index journals by period and posting sequence, and lines by plantation and GL account. Use scoped unique constraints for posting sources and payment references where applicable.
