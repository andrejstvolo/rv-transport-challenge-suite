# RV Transport Coding Challenge Suite

A single Laravel application implementing **all five** requested practical challenges as cohesive, reviewable modules. The project demonstrates clean data modelling, explicit validation, stateful workflows, a responsive Livewire interface, practical error handling, sample data, and automated coverage.

> **Technology:** PHP 8.3+ · Laravel 12 · Livewire 4 · Tailwind CSS 4 · SQLite by default, with portable migrations for MySQL and PostgreSQL.

## Contents

| Area | Location |
|---|---|
| Dashboard and module navigation | `/` |
| Customer Import & Validation | `/imports` |
| Dynamic Form Builder | `/forms` |
| Approval Workflow | `/workflow` |
| Saved Filters | `/filters` |
| Notification Center | `/notifications` |
| Example CSV | `public/samples/customers.csv` |
| Tests | `tests/Feature/ChallengeSuiteTest.php` |
| Design scope | `docs/PROJECT_SCOPE.md` |

## Quick start

The project uses SQLite by default to make local review frictionless. The schema uses Laravel migrations and Eloquent conventions, so changing the connection to MySQL or PostgreSQL only requires updating the database variables in `.env`.

```bash
# 1. Install PHP dependencies
composer install

# 2. Create local configuration
cp .env.example .env
php artisan key:generate

# 3. Ensure SQLite database file exists
mkdir -p database
touch database/database.sqlite

# 4. Create schema and load review-ready demo data
php artisan migrate:fresh --seed

# 5. Install/build front-end assets
pnpm install
pnpm build

# 6. Run the application
php artisan serve
```

Open [http://127.0.0.1:8000](http://127.0.0.1:8000). For development asset hot reload, run `pnpm dev` in a second terminal rather than `pnpm build`.

### Tests

```bash
php artisan test
```

The test suite verifies page rendering, seeded review data, unique customer email enforcement, form relationships and response data, workflow history, JSON casts, and notification state handling.

## Challenge coverage

| Challenge | Delivered implementation |
|---|---|
| **1. Data Import & Validation** | CSV upload, strict header check, preview before persistence, line-level error details, format/date/duplicate validation, valid-row-only import, import summary and history. |
| **2. Dynamic Form Builder** | Form lifecycle, configurable text/textarea/number/date/checkbox/select fields, field options/defaults/required flags, form duplication/deletion, response submission, response editing and deletion. |
| **3. Approval Workflow** | Draft → Pending Review → Approved / Rejected → Archived flow, guarded transitions, comments, timestamps, actor attribution and append-only transition records. |
| **4. Saved Filters** | Reusable filters over a directory user dataset; Equals, Not Equals, Contains, Starts With, Greater Than and Less Than; root AND/OR plus an optional nested AND/OR group. |
| **5. Notification Center** | One/multiple/all-recipient creation, information/success/warning/error types, low-to-critical priority, read/unread controls, archive/delete actions, bulk visible-read action and filters. |

## Architecture and design choices

### One app, five isolated workflows

The reviewer can access each challenge independently from the navigation while benefiting from a single, consistent UI, validation style and database setup. Each challenge persists to dedicated tables and uses explicit Eloquent relationships. This makes the modules easy to test in isolation without making the repository feel like five unrelated sample folders.

### Database design

The schema is defined in `database/migrations/2026_08_12_172800_create_challenge_suite_tables.php`. Important design decisions include unique customer and directory email values, foreign keys with cascading deletion for form/import/workflow children, JSON columns for inherently dynamic structures such as row errors, saved filter definitions and form response data, and query indexes on status, timestamps and foreign keys.

### Validation and transactional writes

The customer preview reports row-level validation issues rather than failing the full batch. Importing is wrapped in a transaction and uses `firstOrCreate` on the email value as an additional persistence safeguard. Workflow state updates and their corresponding history records are likewise created together in a transaction. Dynamic form response validation is generated from the configured field types and `required` flags.

### UI and user experience

The interface is intentionally reviewer-friendly: every module has a short explanation, direct actions, meaningful empty states, inline feedback and seeded examples. Modules use Livewire for interactive server-rendered workflows; no extra SPA API layer is needed for this scope.

## Assumptions

The practical challenges describe an internal application rather than a multi-tenant production product. Accordingly, the project seeds a **Demo Administrator** context instead of implementing a complete authentication and role management flow. Administrator versus user capabilities are separated by module sections and method boundaries, ready for policies/gates to be added.

Country values accept country names as well as code-like values. CSV headers are deliberately strict to remove ambiguity during import. The field builder uses deterministic ordering instead of drag-and-drop ordering; drag-and-drop is a stated optional enhancement.

## Known limitations and next steps

| Topic | Deliberate scope decision | Production next step |
|---|---|---|
| Authentication | Seeded demo actor used for the assignment. | Add Laravel authentication, policies and role-based permissions. |
| CSV processing | Synchronous preview/import optimized for reviewable files. | Queue large imports and provide persisted progress events. |
| Form builder | Deterministic append ordering. | Add drag-and-drop sorting and conditional visibility rules. |
| Filters | One optional nested group demonstrates recursive logic. | Add unlimited nested groups and an expression-tree editor. |
| Notifications | Internal database center only, as requested. | Add queues, delivery channels, scheduling, expiration and real-time updates. |
| Pagination | Lists are capped at 100 items for the demo. | Add pagination and search for larger datasets. |

## AI-assisted development disclosure

AI tools were used for scaffolding, implementation acceleration, code review and documentation. The delivered application was subsequently checked through Laravel migration, Blade compilation, Vite production build and automated tests. The project is intentionally transparent about this workflow because modern engineering practice includes using appropriate development tools while retaining responsibility for architecture, validation, test coverage and final code quality.

## Repository hygiene

The repository excludes environment secrets, dependency directories and generated local artifacts through Laravel’s default `.gitignore`. Copy `.env.example` into `.env` for local use; do not commit credentials.
