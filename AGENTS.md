# Coffee Plantation Ledger

This directory is a standalone application project within the SFDev workspace. Keep its changes inside this directory.

Use the requirements, architecture, data model, and backlog in `docs/` as the project reference. Keep expense, approval, payment, accounting, and reporting modules separate.

Enforce identity, plantation scope, and financial permissions on the server and at the database boundary. Use exact monetary arithmetic. Post journals atomically and correct posted entries via reversals. Preserve prior approval decisions and require idempotency for posting and payment operations.

Keep secrets out of source and use sample data for development. Verify role isolation, self-approval prevention, concurrent financial transitions, and ledger integrity before merging changes that touch those controls.
