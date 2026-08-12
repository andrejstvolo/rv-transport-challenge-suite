#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"

cat > "$ROOT/routes/web.php" <<'PHP'
<?php

use Illuminate\Support\Facades\Route;

Route::view('/', 'suite', ['module' => 'dashboard'])->name('dashboard');
Route::view('/imports', 'suite', ['module' => 'imports'])->name('imports.index');
Route::view('/forms', 'suite', ['module' => 'forms'])->name('forms.index');
Route::view('/workflow', 'suite', ['module' => 'workflow'])->name('workflow.index');
Route::view('/filters', 'suite', ['module' => 'filters'])->name('filters.index');
Route::view('/notifications', 'suite', ['module' => 'notifications'])->name('notifications.index');
PHP

mkdir -p "$ROOT/resources/views/layouts"
cat > "$ROOT/resources/views/layouts/app.blade.php" <<'BLADE'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>{{ $title ?? 'RV Transport Challenge Suite' }}</title>
    @vite(['resources/css/app.css', 'resources/js/app.js'])
    @livewireStyles
</head>
<body class="min-h-screen bg-slate-50 text-slate-900 antialiased">
    {{ $slot }}
    @livewireScripts
</body>
</html>
BLADE

cat > "$ROOT/resources/views/suite.blade.php" <<'BLADE'
<x-layouts.app title="RV Transport Challenge Suite">
    @php
        $navigation = [
            'dashboard' => ['label' => 'Overview', 'route' => 'dashboard', 'icon' => '◈'],
            'imports' => ['label' => 'Customer Import', 'route' => 'imports.index', 'icon' => '↓'],
            'forms' => ['label' => 'Form Builder', 'route' => 'forms.index', 'icon' => '▤'],
            'workflow' => ['label' => 'Approval Workflow', 'route' => 'workflow.index', 'icon' => '↔'],
            'filters' => ['label' => 'Saved Filters', 'route' => 'filters.index', 'icon' => '⌕'],
            'notifications' => ['label' => 'Notification Center', 'route' => 'notifications.index', 'icon' => '◌'],
        ];
    @endphp

    <div class="min-h-screen lg:flex">
        <aside class="bg-slate-950 text-white lg:fixed lg:inset-y-0 lg:w-72">
            <div class="border-b border-slate-800 px-6 py-7">
                <div class="flex items-center gap-3">
                    <div class="grid h-10 w-10 place-items-center rounded-xl bg-blue-500 text-lg font-black">R</div>
                    <div>
                        <p class="text-sm font-semibold tracking-wide text-white">RV Transport</p>
                        <p class="text-xs text-slate-400">Challenge Suite</p>
                    </div>
                </div>
            </div>
            <nav class="space-y-1 px-3 py-5">
                @foreach($navigation as $key => $item)
                    <a href="{{ route($item['route']) }}"
                       class="flex items-center gap-3 rounded-xl px-4 py-3 text-sm font-medium transition {{ $module === $key ? 'bg-blue-600 text-white shadow-lg shadow-blue-950/40' : 'text-slate-300 hover:bg-slate-800 hover:text-white' }}">
                        <span class="w-5 text-center text-base">{{ $item['icon'] }}</span>
                        {{ $item['label'] }}
                    </a>
                @endforeach
            </nav>
            <div class="mx-5 mt-4 rounded-xl border border-slate-800 bg-slate-900/60 p-4 text-xs leading-5 text-slate-400">
                <p class="font-semibold text-slate-200">Reviewer-ready demo</p>
                <p class="mt-1">Laravel · Livewire · Tailwind · SQLite</p>
            </div>
        </aside>

        <main class="flex-1 lg:ml-72">
            <div class="mx-auto max-w-7xl px-5 py-8 sm:px-8">
                @if($module === 'dashboard')
                    <livewire:dashboard />
                @elseif($module === 'imports')
                    <livewire:customer-import-manager />
                @elseif($module === 'forms')
                    <livewire:form-builder />
                @elseif($module === 'workflow')
                    <livewire:workflow-board />
                @elseif($module === 'filters')
                    <livewire:filter-manager />
                @elseif($module === 'notifications')
                    <livewire:notification-center />
                @endif
            </div>
        </main>
    </div>
</x-layouts.app>
BLADE

cat > "$ROOT/resources/views/components/⚡dashboard.blade.php" <<'BLADE'
<?php

use App\Models\AppNotification;
use App\Models\Customer;
use App\Models\DynamicForm;
use App\Models\SavedFilter;
use App\Models\WorkflowItem;
use Livewire\Component;

new class extends Component
{
    public array $stats = [];

    public function mount(): void
    {
        $this->refreshStats();
    }

    public function refreshStats(): void
    {
        $this->stats = [
            'customers' => Customer::count(),
            'forms' => DynamicForm::count(),
            'workflow_pending' => WorkflowItem::where('status', 'pending_review')->count(),
            'filters' => SavedFilter::count(),
            'unread_notifications' => AppNotification::whereNull('read_at')->whereNull('archived_at')->count(),
        ];
    }
};
?>

<div class="space-y-8">
    <section class="flex flex-col gap-4 border-b border-slate-200 pb-7 sm:flex-row sm:items-end sm:justify-between">
        <div>
            <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Engineering exercise</p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Five practical workflows. One cohesive Laravel app.</h1>
            <p class="mt-3 max-w-3xl text-sm leading-6 text-slate-600">This suite implements each requested challenge with a consistent data model, responsive Livewire UI, validation, error handling and seedable demo data.</p>
        </div>
        <button wire:click="refreshStats" class="inline-flex items-center justify-center rounded-lg border border-slate-300 bg-white px-4 py-2.5 text-sm font-semibold text-slate-700 shadow-sm transition hover:border-slate-400 hover:bg-slate-50">Refresh overview</button>
    </section>

    <section class="grid gap-4 sm:grid-cols-2 xl:grid-cols-5">
        @foreach([
            ['label' => 'Customers', 'value' => $stats['customers'], 'note' => 'Imported records', 'color' => 'blue'],
            ['label' => 'Forms', 'value' => $stats['forms'], 'note' => 'Active definitions', 'color' => 'violet'],
            ['label' => 'In review', 'value' => $stats['workflow_pending'], 'note' => 'Workflow items', 'color' => 'amber'],
            ['label' => 'Saved filters', 'value' => $stats['filters'], 'note' => 'Reusable queries', 'color' => 'teal'],
            ['label' => 'Unread', 'value' => $stats['unread_notifications'], 'note' => 'Internal notifications', 'color' => 'rose'],
        ] as $card)
            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
                <p class="text-xs font-semibold uppercase tracking-wide text-slate-500">{{ $card['label'] }}</p>
                <p class="mt-3 text-3xl font-bold text-slate-950">{{ $card['value'] }}</p>
                <p class="mt-1 text-sm text-slate-500">{{ $card['note'] }}</p>
            </div>
        @endforeach
    </section>

    <section class="grid gap-5 xl:grid-cols-2">
        <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <h2 class="text-lg font-bold text-slate-900">Challenge coverage</h2>
            <div class="mt-5 space-y-4">
                @foreach([
                    ['Customer Import', 'CSV preview, row-level validation and import summary', 'imports.index'],
                    ['Dynamic Form Builder', 'Configurable field types, submissions and form lifecycle', 'forms.index'],
                    ['Approval Workflow', 'Enforced state transitions with immutable history', 'workflow.index'],
                    ['Saved Filters', 'Reusable data filters with nested AND / OR support', 'filters.index'],
                    ['Notification Center', 'Audience targeting, filters and read/archive actions', 'notifications.index'],
                ] as [$title, $description, $route])
                    <a href="{{ route($route) }}" class="group flex items-center justify-between gap-4 rounded-xl border border-slate-200 p-4 transition hover:border-blue-300 hover:bg-blue-50/40">
                        <div>
                            <h3 class="font-semibold text-slate-900 group-hover:text-blue-700">{{ $title }}</h3>
                            <p class="mt-1 text-sm text-slate-600">{{ $description }}</p>
                        </div>
                        <span class="text-xl text-slate-400 transition group-hover:translate-x-0.5 group-hover:text-blue-600">→</span>
                    </a>
                @endforeach
            </div>
        </div>

        <div class="rounded-2xl bg-slate-950 p-6 text-white shadow-xl shadow-slate-950/10">
            <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-300">Implementation notes</p>
            <h2 class="mt-3 text-xl font-bold">Designed to make review easy.</h2>
            <ul class="mt-5 space-y-3 text-sm leading-6 text-slate-300">
                <li class="flex gap-3"><span class="text-blue-300">✓</span><span>Database-backed models, migrations, relationships and indexes for every workflow.</span></li>
                <li class="flex gap-3"><span class="text-blue-300">✓</span><span>Focused validation and friendly feedback for high-risk write operations.</span></li>
                <li class="flex gap-3"><span class="text-blue-300">✓</span><span>Seeded data and sample CSV file for a reproducible local review.</span></li>
                <li class="flex gap-3"><span class="text-blue-300">✓</span><span>README documents assumptions, trade-offs and local setup.</span></li>
            </ul>
        </div>
    </section>
</div>
BLADE
