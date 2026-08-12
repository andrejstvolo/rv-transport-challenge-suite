#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"

cat > "$ROOT/resources/views/components/⚡filter-manager.blade.php" <<'BLADE'
<?php

use App\Models\DirectoryUser;
use App\Models\SavedFilter;
use Illuminate\Database\Eloquent\Builder;
use Livewire\Component;

new class extends Component
{
    public string $filterName = '';
    public string $rootLogic = 'and';
    public array $rules = [['field' => 'status', 'operator' => 'equals', 'value' => 'active']];
    public bool $nestedEnabled = false;
    public string $nestedLogic = 'or';
    public array $nestedRules = [['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania']];
    public ?int $editingFilterId = null;
    public array $savedFilters = [];
    public array $results = [];
    public ?string $successMessage = null;

    public function mount(): void
    {
        $this->loadSavedFilters();
        $this->execute();
    }

    public function addRule(): void
    {
        $this->rules[] = ['field' => 'status', 'operator' => 'equals', 'value' => 'active'];
    }

    public function removeRule(int $index): void
    {
        unset($this->rules[$index]);
        $this->rules = array_values($this->rules);
    }

    public function addNestedRule(): void
    {
        $this->nestedRules[] = ['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania'];
    }

    public function removeNestedRule(int $index): void
    {
        unset($this->nestedRules[$index]);
        $this->nestedRules = array_values($this->nestedRules);
    }

    public function execute(): void
    {
        $definition = $this->definition();
        $query = DirectoryUser::query();
        $this->applyDefinition($query, $definition);
        $this->results = $query->latest()->take(100)->get()->map(fn (DirectoryUser $user) => [
            'name' => $user->name,
            'email' => $user->email,
            'status' => $user->status,
            'country' => $user->country,
            'created_at' => $user->created_at->format('Y-m-d'),
        ])->all();
    }

    public function saveFilter(): void
    {
        $this->validate(['filterName' => ['required', 'string', 'max:120']]);
        $definition = $this->definition();

        if ($this->editingFilterId) {
            SavedFilter::findOrFail($this->editingFilterId)->update(['name' => $this->filterName, 'definition' => $definition]);
            $this->successMessage = 'Saved filter updated.';
        } else {
            $filter = SavedFilter::create(['name' => $this->filterName, 'definition' => $definition]);
            $this->editingFilterId = $filter->id;
            $this->successMessage = 'Filter saved for reuse.';
        }

        $this->loadSavedFilters();
        $this->execute();
    }

    public function loadFilter(int $id): void
    {
        $filter = SavedFilter::findOrFail($id);
        $definition = $filter->definition;
        $this->editingFilterId = $filter->id;
        $this->filterName = $filter->name;
        $this->rootLogic = $definition['logic'] ?? 'and';
        $this->rules = array_values(array_filter($definition['rules'] ?? [], fn ($rule) => isset($rule['field'])));
        $group = collect($definition['rules'] ?? [])->first(fn ($rule) => isset($rule['rules']));
        $this->nestedEnabled = (bool) $group;
        $this->nestedLogic = $group['logic'] ?? 'or';
        $this->nestedRules = $group['rules'] ?? [['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania']];
        $this->execute();
        $this->successMessage = 'Saved filter loaded and executed.';
    }

    public function startNew(): void
    {
        $this->reset('filterName', 'editingFilterId');
        $this->rootLogic = 'and';
        $this->rules = [['field' => 'status', 'operator' => 'equals', 'value' => 'active']];
        $this->nestedEnabled = false;
        $this->nestedLogic = 'or';
        $this->nestedRules = [['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania']];
        $this->successMessage = null;
        $this->execute();
    }

    public function duplicateFilter(int $id): void
    {
        $source = SavedFilter::findOrFail($id);
        $copy = $source->replicate(['name']);
        $copy->name = $source->name.' (copy)';
        $copy->save();
        $this->loadSavedFilters();
        $this->loadFilter($copy->id);
        $this->successMessage = 'Filter duplicated.';
    }

    public function deleteFilter(int $id): void
    {
        SavedFilter::findOrFail($id)->delete();
        if ($this->editingFilterId === $id) {
            $this->startNew();
        }
        $this->loadSavedFilters();
        $this->successMessage = 'Filter deleted.';
    }

    protected function definition(): array
    {
        $rules = array_values($this->rules);
        if ($this->nestedEnabled && $this->nestedRules !== []) {
            $rules[] = ['logic' => $this->nestedLogic, 'rules' => array_values($this->nestedRules)];
        }

        return ['logic' => $this->rootLogic, 'rules' => $rules];
    }

    protected function applyDefinition(Builder $query, array $definition): void
    {
        $logic = strtolower($definition['logic'] ?? 'and') === 'or' ? 'orWhere' : 'where';
        $query->where(function (Builder $group) use ($definition, $logic) {
            foreach ($definition['rules'] ?? [] as $rule) {
                if (isset($rule['rules'])) {
                    $group->{$logic}(function (Builder $nested) use ($rule) {
                        $this->applyDefinition($nested, $rule);
                    });
                    continue;
                }

                $field = in_array($rule['field'] ?? '', ['name', 'email', 'status', 'country', 'created_at'], true) ? $rule['field'] : 'status';
                $operator = $rule['operator'] ?? 'equals';
                $value = $rule['value'] ?? '';
                $method = $logic;

                match ($operator) {
                    'equals' => $group->{$method}($field, '=', $value),
                    'not_equals' => $group->{$method}($field, '!=', $value),
                    'contains' => $group->{$method}($field, 'like', '%'.$value.'%'),
                    'starts_with' => $group->{$method}($field, 'like', $value.'%'),
                    'greater_than' => $field === 'created_at' ? $group->{$method}($field, '>', $value) : $group->{$method}($field, '>', $value),
                    'less_than' => $field === 'created_at' ? $group->{$method}($field, '<', $value) : $group->{$method}($field, '<', $value),
                    default => $group->{$method}($field, '=', $value),
                };
            }
        });
    }

    protected function loadSavedFilters(): void
    {
        $this->savedFilters = SavedFilter::latest()->get()->map(fn (SavedFilter $filter) => [
            'id' => $filter->id,
            'name' => $filter->name,
            'created_by' => $filter->created_by,
            'updated_at' => $filter->updated_at->format('M j, Y'),
        ])->all();
    }
};
?>

<div class="space-y-7">
    <section class="border-b border-slate-200 pb-7">
        <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Challenge 4</p>
        <h1 class="mt-2 text-3xl font-bold tracking-tight">Saved filters</h1>
        <p class="mt-2 max-w-3xl text-sm leading-6 text-slate-600">Build reusable data filters without SQL. The query definition supports comparison operators, root-level AND/OR logic and an optional nested AND/OR group.</p>
    </section>

    @if ($successMessage)<div class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">{{ $successMessage }}</div>@endif

    <section class="grid gap-6 xl:grid-cols-[minmax(0,1fr)_19rem]">
        <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <div class="flex flex-col gap-4 border-b border-slate-200 pb-5 sm:flex-row sm:items-center sm:justify-between"><div><h2 class="font-bold text-slate-900">{{ $editingFilterId ? 'Edit saved filter' : 'Build a filter' }}</h2><p class="mt-1 text-sm text-slate-500">Dataset: Name, Email, Status, Country and Created At.</p></div><button wire:click="startNew" class="rounded-lg border border-slate-300 px-3 py-2 text-sm font-semibold text-slate-700 hover:bg-slate-50">New filter</button></div>
            <div class="mt-5 flex flex-col gap-3 sm:flex-row"><input wire:model="filterName" placeholder="Filter name" class="flex-1 rounded-lg border-slate-300 text-sm" />@error('filterName')<p class="text-xs text-rose-600">{{ $message }}</p>@enderror<select wire:model="rootLogic" class="rounded-lg border-slate-300 text-sm"><option value="and">Match ALL rules (AND)</option><option value="or">Match ANY rule (OR)</option></select></div>

            <div class="mt-5 space-y-3">
                <p class="text-xs font-semibold uppercase tracking-wide text-slate-500">Root rule group</p>
                @foreach($rules as $index => $rule)
                    <div class="grid gap-2 rounded-xl bg-slate-50 p-3 sm:grid-cols-[9rem_10rem_minmax(0,1fr)_auto]"><select wire:model="rules.{{ $index }}.field" class="rounded-lg border-slate-300 text-sm"><option value="name">Name</option><option value="email">Email</option><option value="status">Status</option><option value="country">Country</option><option value="created_at">Created At</option></select><select wire:model="rules.{{ $index }}.operator" class="rounded-lg border-slate-300 text-sm"><option value="equals">Equals</option><option value="not_equals">Not equals</option><option value="contains">Contains</option><option value="starts_with">Starts with</option><option value="greater_than">Greater than</option><option value="less_than">Less than</option></select><input wire:model="rules.{{ $index }}.value" placeholder="Value" class="rounded-lg border-slate-300 text-sm" /><button wire:click="removeRule({{ $index }})" @disabled(count($rules) === 1) class="rounded-lg px-2 text-sm font-semibold text-rose-600 disabled:opacity-30">Remove</button></div>
                @endforeach
                <button wire:click="addRule" class="rounded-lg border border-dashed border-slate-300 px-3 py-2 text-sm font-semibold text-slate-600 hover:border-blue-400 hover:text-blue-700">+ Add root rule</button>
            </div>

            <div class="mt-6 rounded-xl border border-slate-200 p-4"><label class="flex items-center gap-2 text-sm font-semibold text-slate-800"><input type="checkbox" wire:model.live="nestedEnabled" class="rounded border-slate-300 text-blue-600"> Add a nested rule group</label><p class="mt-1 text-xs text-slate-500">Demonstrates parenthesized conditions: <code>(A AND B) OR (C AND D)</code>.</p>@if($nestedEnabled)<div class="mt-4 rounded-lg bg-blue-50 p-3"><div class="flex items-center justify-between"><p class="text-sm font-semibold text-blue-900">Nested group</p><select wire:model="nestedLogic" class="rounded-lg border-blue-200 bg-white text-sm"><option value="and">Match ALL nested rules</option><option value="or">Match ANY nested rules</option></select></div><div class="mt-3 space-y-2">@foreach($nestedRules as $index => $rule)<div class="grid gap-2 sm:grid-cols-[9rem_10rem_minmax(0,1fr)_auto]"><select wire:model="nestedRules.{{ $index }}.field" class="rounded-lg border-blue-200 text-sm"><option value="name">Name</option><option value="email">Email</option><option value="status">Status</option><option value="country">Country</option><option value="created_at">Created At</option></select><select wire:model="nestedRules.{{ $index }}.operator" class="rounded-lg border-blue-200 text-sm"><option value="equals">Equals</option><option value="not_equals">Not equals</option><option value="contains">Contains</option><option value="starts_with">Starts with</option><option value="greater_than">Greater than</option><option value="less_than">Less than</option></select><input wire:model="nestedRules.{{ $index }}.value" class="rounded-lg border-blue-200 text-sm" placeholder="Value" /><button wire:click="removeNestedRule({{ $index }})" @disabled(count($nestedRules) === 1) class="text-sm font-semibold text-rose-600 disabled:opacity-30">Remove</button></div>@endforeach</div><button wire:click="addNestedRule" class="mt-3 text-sm font-semibold text-blue-700">+ Add nested rule</button></div>@endif</div>

            <div class="mt-6 flex flex-wrap gap-3"><button wire:click="execute" class="rounded-lg bg-slate-950 px-4 py-2.5 text-sm font-semibold text-white hover:bg-slate-800">Run filter</button><button wire:click="saveFilter" class="rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white hover:bg-blue-700">{{ $editingFilterId ? 'Save changes' : 'Save filter' }}</button></div>
        </div>

        <aside class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"><h2 class="font-bold text-slate-900">Saved filters</h2><div class="mt-4 space-y-2">@forelse($savedFilters as $filter)<div class="rounded-xl border border-slate-200 p-3"><button wire:click="loadFilter({{ $filter['id'] }})" class="w-full text-left"><p class="text-sm font-semibold text-slate-800">{{ $filter['name'] }}</p><p class="mt-1 text-xs text-slate-500">{{ $filter['created_by'] }} · {{ $filter['updated_at'] }}</p></button><div class="mt-3 flex gap-3 text-xs font-semibold"><button wire:click="duplicateFilter({{ $filter['id'] }})" class="text-blue-700">Duplicate</button><button wire:click="deleteFilter({{ $filter['id'] }})" wire:confirm="Delete this saved filter?" class="text-rose-600">Delete</button></div></div>@empty<p class="text-sm text-slate-500">No saved filters yet.</p>@endforelse</div></aside>
    </section>

    <section class="rounded-2xl border border-slate-200 bg-white shadow-sm"><div class="flex items-center justify-between border-b border-slate-200 p-5"><div><h2 class="font-bold text-slate-900">Filter results</h2><p class="mt-1 text-sm text-slate-500">{{ count($results) }} matching directory user(s), capped at 100.</p></div><button wire:click="execute" class="text-sm font-semibold text-blue-700">Refresh</button></div><div class="overflow-x-auto"><table class="w-full min-w-[650px] text-left text-sm"><thead class="bg-slate-50 text-xs uppercase tracking-wide text-slate-500"><tr><th class="px-5 py-3">Name</th><th class="px-5 py-3">Email</th><th class="px-5 py-3">Status</th><th class="px-5 py-3">Country</th><th class="px-5 py-3">Created</th></tr></thead><tbody class="divide-y divide-slate-100">@forelse($results as $user)<tr><td class="px-5 py-4 font-medium text-slate-900">{{ $user['name'] }}</td><td class="px-5 py-4 text-slate-600">{{ $user['email'] }}</td><td class="px-5 py-4"><span class="rounded-full px-2 py-1 text-xs font-semibold {{ $user['status'] === 'active' ? 'bg-emerald-100 text-emerald-700' : 'bg-slate-100 text-slate-600' }}">{{ $user['status'] }}</span></td><td class="px-5 py-4 text-slate-700">{{ $user['country'] }}</td><td class="px-5 py-4 text-slate-500">{{ $user['created_at'] }}</td></tr>@empty<tr><td colspan="5" class="px-5 py-10 text-center text-sm text-slate-500">No users match the active filter.</td></tr>@endforelse</tbody></table></div></section>
</div>
BLADE
