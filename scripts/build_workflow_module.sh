#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"

cat > "$ROOT/resources/views/components/⚡workflow-board.blade.php" <<'BLADE'
<?php

use App\Models\WorkflowItem;
use App\Models\WorkflowTransition;
use Illuminate\Support\Facades\DB;
use Livewire\Component;

new class extends Component
{
    public string $newTitle = '';
    public string $newDescription = '';
    public array $items = [];
    public array $comments = [];
    public ?int $selectedItemId = null;
    public array $selectedHistory = [];
    public ?string $successMessage = null;

    public function mount(): void
    {
        $this->loadItems();
    }

    public function createItem(): void
    {
        $this->validate(['newTitle' => ['required', 'string', 'max:150'], 'newDescription' => ['nullable', 'string', 'max:2000']]);

        DB::transaction(function () {
            $item = WorkflowItem::create(['title' => $this->newTitle, 'description' => $this->newDescription ?: null, 'status' => 'draft']);
            WorkflowTransition::create([
                'workflow_item_id' => $item->id,
                'previous_status' => 'created',
                'new_status' => 'draft',
                'actor' => 'Demo Administrator',
                'comment' => 'Item created.',
                'transitioned_at' => now(),
            ]);
        });

        $this->reset('newTitle', 'newDescription');
        $this->loadItems();
        $this->successMessage = 'New workflow item created in Draft.';
    }

    public function transitionItem(int $itemId, string $targetStatus): void
    {
        $item = WorkflowItem::findOrFail($itemId);
        $allowed = [
            'draft' => ['pending_review'],
            'pending_review' => ['approved', 'rejected'],
            'approved' => ['archived'],
            'rejected' => ['draft'],
            'archived' => [],
        ];

        if (! in_array($targetStatus, $allowed[$item->status] ?? [], true)) {
            $this->addError('transition', "The {$item->status} state cannot transition directly to {$targetStatus}.");
            return;
        }

        DB::transaction(function () use ($item, $targetStatus) {
            $previous = $item->status;
            $item->update(['status' => $targetStatus]);
            WorkflowTransition::create([
                'workflow_item_id' => $item->id,
                'previous_status' => $previous,
                'new_status' => $targetStatus,
                'actor' => 'Demo Administrator',
                'comment' => blank($this->comments[$item->id] ?? null) ? null : $this->comments[$item->id],
                'transitioned_at' => now(),
            ]);
        });

        unset($this->comments[$item->id]);
        $this->loadItems();
        $this->selectItem($itemId);
        $this->successMessage = 'Status updated and transition history recorded.';
    }

    public function selectItem(int $id): void
    {
        $this->selectedItemId = $id;
        $this->selectedHistory = WorkflowTransition::where('workflow_item_id', $id)->latest('transitioned_at')->get()->map(fn (WorkflowTransition $transition) => [
            'from' => $transition->previous_status,
            'to' => $transition->new_status,
            'actor' => $transition->actor,
            'comment' => $transition->comment,
            'at' => $transition->transitioned_at->format('M j, Y H:i'),
        ])->all();
    }

    protected function loadItems(): void
    {
        $this->items = WorkflowItem::latest()->get()->map(fn (WorkflowItem $item) => [
            'id' => $item->id,
            'title' => $item->title,
            'description' => $item->description,
            'status' => $item->status,
            'created_by' => $item->created_by,
            'created_at' => $item->created_at->format('M j'),
        ])->all();
    }
};
?>

<div class="space-y-7">
    <section class="border-b border-slate-200 pb-7">
        <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Challenge 3</p>
        <h1 class="mt-2 text-3xl font-bold tracking-tight">Approval workflow</h1>
        <p class="mt-2 max-w-3xl text-sm leading-6 text-slate-600">Items move only through permitted transitions. Every status change stores the previous state, next state, actor, timestamp and optional reviewer comment.</p>
    </section>

    @if ($successMessage)
        <div class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">{{ $successMessage }}</div>
    @endif
    @error('transition')<div class="rounded-xl border border-rose-200 bg-rose-50 px-4 py-3 text-sm text-rose-800">{{ $message }}</div>@enderror

    <section class="grid gap-6 xl:grid-cols-[minmax(0,1fr)_22rem]">
        <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <h2 class="font-bold text-slate-900">Create workflow item</h2>
            <form wire:submit="createItem" class="mt-4 grid gap-3 sm:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)_auto]">
                <div><input wire:model="newTitle" placeholder="Item title" class="w-full rounded-lg border-slate-300 text-sm focus:border-blue-500 focus:ring-blue-500" />@error('newTitle')<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div>
                <div><input wire:model="newDescription" placeholder="Description (optional)" class="w-full rounded-lg border-slate-300 text-sm focus:border-blue-500 focus:ring-blue-500" />@error('newDescription')<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div>
                <button class="rounded-lg bg-slate-950 px-4 py-2.5 text-sm font-semibold text-white hover:bg-slate-800">Create draft</button>
            </form>
        </div>

        <aside class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <h2 class="font-bold text-slate-900">Transition rules</h2>
            <ol class="mt-4 space-y-3 text-sm text-slate-600"><li><span class="font-semibold text-slate-800">Draft</span> → Pending Review</li><li><span class="font-semibold text-slate-800">Pending Review</span> → Approved or Rejected</li><li><span class="font-semibold text-slate-800">Approved</span> → Archived</li><li><span class="font-semibold text-slate-800">Rejected</span> → Draft</li></ol>
            <p class="mt-4 rounded-lg bg-amber-50 p-3 text-xs leading-5 text-amber-800">Direct Draft → Approved and Draft → Archived transitions are deliberately blocked.</p>
        </aside>
    </section>

    <section class="grid gap-4 xl:grid-cols-5">
        @foreach(['draft' => ['Draft', 'slate'], 'pending_review' => ['Pending review', 'amber'], 'approved' => ['Approved', 'emerald'], 'rejected' => ['Rejected', 'rose'], 'archived' => ['Archived', 'violet']] as $status => [$label, $color])
            @php($columnItems = collect($items)->where('status', $status))
            <div class="min-h-56 rounded-2xl border border-slate-200 bg-{{ $color }}-50/30 p-3">
                <div class="mb-3 flex items-center justify-between px-1"><h2 class="text-sm font-bold text-slate-800">{{ $label }}</h2><span class="rounded-full bg-white px-2 py-0.5 text-xs font-semibold text-slate-500">{{ $columnItems->count() }}</span></div>
                <div class="space-y-3">
                    @forelse($columnItems as $item)
                        <article class="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
                            <button wire:click="selectItem({{ $item['id'] }})" class="w-full text-left"><h3 class="font-semibold text-slate-900 hover:text-blue-700">{{ $item['title'] }}</h3>@if($item['description'])<p class="mt-1 line-clamp-2 text-xs leading-5 text-slate-600">{{ $item['description'] }}</p>@endif</button>
                            <p class="mt-3 text-xs text-slate-500">{{ $item['created_by'] }} · {{ $item['created_at'] }}</p>
                            @if($status !== 'archived')
                                <input wire:model="comments.{{ $item['id'] }}" placeholder="Optional transition comment" class="mt-3 w-full rounded-md border-slate-300 px-2 py-1.5 text-xs" />
                                <div class="mt-2 flex flex-wrap gap-2">
                                    @foreach(['draft' => ['pending_review' => 'Submit'], 'pending_review' => ['approved' => 'Approve', 'rejected' => 'Reject'], 'approved' => ['archived' => 'Archive'], 'rejected' => ['draft' => 'Return to draft']] as $from => $targets)
                                        @if($status === $from) @foreach($targets as $target => $action)<button wire:click="transitionItem({{ $item['id'] }}, '{{ $target }}')" class="rounded-md bg-slate-900 px-2.5 py-1.5 text-xs font-semibold text-white hover:bg-slate-700">{{ $action }}</button>@endforeach @endif
                                    @endforeach
                                </div>
                            @endif
                        </article>
                    @empty
                        <div class="rounded-xl border border-dashed border-slate-300 p-4 text-center text-xs text-slate-500">No items</div>
                    @endforelse
                </div>
            </div>
        @endforeach
    </section>

    @if($selectedItemId)
        <section class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <div class="flex items-center justify-between"><h2 class="font-bold text-slate-900">Transition history</h2><button wire:click="$set('selectedItemId', null); $set('selectedHistory', [])" class="text-sm font-semibold text-slate-500">Close</button></div>
            <div class="mt-5 space-y-4">@forelse($selectedHistory as $entry)<div class="flex gap-4"><div class="mt-1 h-3 w-3 shrink-0 rounded-full bg-blue-500 ring-4 ring-blue-50"></div><div><p class="text-sm font-semibold text-slate-800">{{ str($entry['from'])->replace('_', ' ')->title() }} <span class="mx-1 text-slate-400">→</span> {{ str($entry['to'])->replace('_', ' ')->title() }}</p><p class="mt-1 text-xs text-slate-500">{{ $entry['actor'] }} · {{ $entry['at'] }}</p>@if($entry['comment'])<p class="mt-2 rounded-lg bg-slate-50 px-3 py-2 text-sm text-slate-700">{{ $entry['comment'] }}</p>@endif</div></div>@empty<p class="text-sm text-slate-500">No history found.</p>@endforelse</div>
        </section>
    @endif
</div>
BLADE
