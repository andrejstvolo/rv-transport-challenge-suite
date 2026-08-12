# RV Transport Coding Challenge Suite

## Purpose

This repository will present all five requested coding challenges as one coherent Laravel application rather than five disconnected prototypes. Each module is independently accessible from a dashboard and uses shared conventions for authorization, validation, error handling, responsive UI, documentation, and seeded demo data.

## Technology stack

| Layer | Choice |
|---|---|
| Server-side framework | Laravel, latest stable release compatible with PHP 8.3+ |
| Interactive UI | Laravel Livewire |
| Styling | Tailwind CSS |
| Database | SQLite for zero-friction local evaluation; MySQL and PostgreSQL compatibility documented |
| Testing | PHPUnit or Pest feature and unit tests |
| Version control | Git, with a private GitHub repository |

## Application modules

| Module | Core functionality |
|---|---|
| Customer Import | CSV upload, pre-import preview, row validation, valid-row import, skipped-row diagnostics, and import summary/history. |
| Form Builder | Administrator form and field creation, select options, public submission, response editing, duplicate/delete actions, and submission management. |
| Approval Workflow | Draft, review, approval, rejection, and archive transitions with enforceable rules and immutable status history. |
| Saved Filters | Reusable user filters over a demo users dataset, supporting field operators plus nested AND/OR groups. |
| Notification Center | Recipient-targeted internal notifications with type, priority, read state, archive/delete actions, filtering, and bulk-style administration. |

## Common implementation standards

The application will use Form Request validation, transactions around write-heavy operations, Eloquent relationships, database constraints where appropriate, policy-ready authorization boundaries, meaningful empty states, accessible form labels, and a consistent dashboard interface. All demo data will be created by seeders and no external credentials will be required.

## Submission contents

The finished repository will include the application source, migrations, factories/seeders, focused tests, `.env.example`, a sample import CSV, and a README covering setup, module usage, assumptions, design choices, known limitations, and an AI-use disclosure that explains the development workflow transparently.

## Deliberate trade-offs

The product will be evaluated locally and focuses on maintainability rather than production deployment. SQLite is the default because it removes setup friction for reviewers; the schema and queries will remain portable to MySQL and PostgreSQL. Authentication will use a seeded demonstration administrator and user context unless a full login system is required for a specific flow.
