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
