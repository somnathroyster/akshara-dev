# Implementation backlog

| Order | Deliverable | Verification |
| --- | --- | --- |
| 1 | Scaffold Next.js app and Supabase migrations with tenant-owned tables, roles, constraints and seed chart of accounts | Apply migrations from scratch and validate cross-plantation foreign keys |
| 2 | Individual sign-in, plantation selection, membership administration and RLS | Two plantations and all four roles demonstrate isolation in UI and direct API calls |
| 3 | Expense master data, draft CRUD and private receipt upload | Mobile capture works, stale edits are rejected, and unauthorized receipt access fails |
| 4 | Configurable approvals, thresholds, category overrides, rejection, resubmission and delegation | Threshold boundaries and concurrent decisions behave consistently; self-approval and duplicate approvers fail |
| 5 | Atomic journal posting, period controls, expense recognition and reversals | Test capital, fertilizer on credit, supplier settlement and coffee sales; bank closes at ₹135,000 for the guide's sample |
| 6 | Payment approval, recording, reimbursements and already-paid expenses | Retries do not double-post; simultaneous attempts cannot overpay |
| 7 | Dashboard, running ledger, trial balance, reports and CSV | Reconcile report totals to the ledger and test export scope |
| 8 | Audit, notifications, escalation and operations | Retry notification failures, verify audit completeness, exercise backup restoration and complete UAT |

Build against the pilot defaults in the architecture document. Provision Somenath Roy and Pavithra Prabhakar as owners and senior approvers during setup. Keep invitation addresses in deployment configuration. Calculate receipt retention from the expense date. Use representative sample data and keep approval and posting online for the first release.
