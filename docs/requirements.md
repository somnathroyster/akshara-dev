# Coffee Plantation Expense and Ledger Management

The first release gives plantation staff a mobile-friendly way to capture expenses and receipts, gives managers and owners a review queue, and gives accountants a double-entry ledger and reports. The app supports multiple plantations and individual user accounts.

## Release scope

| Capability | Acceptance criteria |
| --- | --- |
| Access | Users sign in individually and see only plantations where they have active membership. The selected plantation determines their role and scope. |
| Expenses | Staff can create, edit, and submit their own drafts with a category, cost center, vendor if applicable, date, amount, payment details, and private receipt attachments. Categories and their GL mappings are configurable. |
| Approvals | Rules route by plantation, category, and amount. Approvers can approve or reject with a recorded decision. Rejection requires a reason. Resubmission preserves prior decisions and creates a new workflow revision. No submitter or expense creator can approve the expense. |
| Payments | Authorized staff record disbursements against posted expenses. Expense approval and owner authorization of disbursements are separate decisions. An accountant can record an authorized payment. The pilot supports one full settlement per expense. Already-paid purchases and employee reimbursements have distinct settlement paths. |
| Ledger | Expense approval and settlement create balanced entries. Authorized users post manual journals and correct posted entries through reversals. The ledger shows debit, credit, and running balances. |
| Reports | Dashboard shows cash, expenses, pending approvals, and sales. Reports cover cash book, trial balance, P&L, category and cost center expenses, outstanding payments, budget versus actual, and employee advances. Authorized users can export scoped CSVs. |
| Administration | Owners manage membership and approval rules. Owners and accountants manage categories. Maintain the chart of accounts, cost centers, vendors, and budgets per plantation. |
| Audit | Record actor, time, action, target, and relevant changes for workflow, financial, and administrative actions. |

## Role permissions

| Action | Owner | Manager | Supervisor | Accountant |
| --- | --- | --- | --- | --- |
| Create, edit own draft, submit | Yes | Yes | Yes | Yes |
| Decide expense approvals | Assigned steps | Assigned steps | No | No |
| Record payments | Yes | Disabled by default | No | Yes |
| Post or reverse manual journals | Yes | No | No | Yes |
| View and export financial reports | Plantation | Assigned scope | No | Plantation |
| Manage users and approval rules | Yes | No | No | No |
| Manage expense categories | Yes | No | No | Yes |

Supervisors can view their own expense history. Managers see approval work assigned to them and financial records within explicitly assigned cost centers. An expense routed to a manager must have a cost center. Role and assignment checks apply together.

## Approval policy examples

These thresholds are initial examples for INR plantations. Boundaries are continuous at cent precision.

| Amount | Required approvers |
| --- | --- |
| ≤ ₹5,000 | Manager |
| > ₹5,000 and ≤ ₹25,000 | Owner |
| > ₹25,000 and ≤ ₹100,000 | Manager and owner |
| > ₹100,000 | Two distinct designated owners or senior approvers |

Pavithra Prabhakar and Somenath Roy are the designated senior approvers for Akshara Plantation. Requests above ₹100,000 require two distinct eligible approvers.

A missing eligible route blocks submission with an actionable error. Delegation cannot grant more scope than the original assignment. Escalation routes cases to eligible reviewers and preserves the original approval requirement.

## Beyond first release

Offline expense drafts and receipt synchronization, payroll, inventory, production tracking, sales invoicing, weather, and AI features follow the core release. Cost per acre and cost per kilogram can start with manually supplied acreage and production totals.
