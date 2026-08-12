#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"

cat > "$ROOT/resources/views/components/⚡notification-center.blade.php" <<'BLADE'
<?php

use App\Models\AppNotification;
use App\Models\DirectoryUser;
use Livewire\Component;

new class extends Component
{
    public string $title = '';
    public string $message = '';
    public string $type = 'information';
    public string $priority = 'normal';
    public string $recipientMode = 'one';
    public string $recipientInput = '';
    public string $filterType = 'all';
    public string $filterPriority = 'all';
    public string $filterRead = 'active';
    public array $notifications = [];
    public array $recipientDirectory = [];
    public ?string $successMessage = null;

    public function mount(): void
    {
        $this->recipientDirectory = DirectoryUser::orderBy('name')->get()->map(fn (DirectoryUser $user) => ['name' => $user->name, 'email' => $user->email])->all();
        $this->refreshNotifications();
    }

    public function createNotification(): void
    {
        $this->validate([
            'title' => ['required', 'string', 'max:140'],
            'message' => ['required', 'string', 'max:2000'],
            'type' => ['required', 'in:information,success,warning,error'],
            'priority' => ['required', 'in:low,normal,high,critical'],
            'recipientMode' => ['required', 'in:one,multiple,all'],
            'recipientInput' => [$this->recipientMode === 'all' ? 'nullable' : 'required', 'string', 'max:1000'],
        ]);

        $recipients = match ($this->recipientMode) {
            'all' => DirectoryUser::pluck('email')->all(),
            'multiple' => array_values(array_unique(array_filter(array_map('trim', preg_split('/[\r\n,;]+/', $this->recipientInput))))),
            default => [trim($this->recipientInput)],
        };

        if ($recipients === []) {
            $this->addError('recipientInput', 'No recipients were found. Seed directory users or enter at least one recipient.');
            return;
        }

        foreach ($recipients as $recipient) {
            AppNotification::create([
                'title' => $this->title,
                'message' => $this->message,
                'type' => $this->type,
                'priority' => $this->priority,
                'recipient' => $recipient,
            ]);
        }

        $count = count($recipients);
        $this->reset('title', 'message', 'recipientInput');
        $this->type = 'information';
        $this->priority = 'normal';
        $this->recipientMode = 'one';
        $this->refreshNotifications();
        $this->successMessage = "Notification created for {$count} recipient(s).";
    }

    public function updatedFilterType(): void { $this->refreshNotifications(); }
    public function updatedFilterPriority(): void { $this->refreshNotifications(); }
    public function updatedFilterRead(): void { $this->refreshNotifications(); }

    public function markRead(int $id): void
    {
        AppNotification::findOrFail($id)->update(['read_at' => now()]);
        $this->refreshNotifications();
    }

    public function markUnread(int $id): void
    {
        AppNotification::findOrFail($id)->update(['read_at' => null]);
        $this->refreshNotifications();
    }

    public function archive(int $id): void
    {
        AppNotification::findOrFail($id)->update(['archived_at' => now()]);
        $this->refreshNotifications();
        $this->successMessage = 'Notification archived.';
    }

    public function delete(int $id): void
    {
        AppNotification::findOrFail($id)->delete();
        $this->refreshNotifications();
        $this->successMessage = 'Notification deleted.';
    }

    public function markVisibleRead(): void
    {
        $ids = collect($this->notifications)->pluck('id');
        AppNotification::whereIn('id', $ids)->whereNull('read_at')->update(['read_at' => now()]);
        $this->refreshNotifications();
        $this->successMessage = 'Visible notifications marked as read.';
    }

    protected function refreshNotifications(): void
    {
        $query = AppNotification::query();
        if ($this->filterType !== 'all') {
            $query->where('type', $this->filterType);
        }
        if ($this->filterPriority !== 'all') {
            $query->where('priority', $this->filterPriority);
        }
        match ($this->filterRead) {
            'read' => $query->whereNotNull('read_at')->whereNull('archived_at'),
            'unread' => $query->whereNull('read_at')->whereNull('archived_at'),
            'archived' => $query->whereNotNull('archived_at'),
            default => $query->whereNull('archived_at'),
        };

        $this->notifications = $query->latest()->take(100)->get()->map(fn (AppNotification $notification) => [
            'id' => $notification->id,
            'title' => $notification->title,
            'message' => $notification->message,
            'type' => $notification->type,
            'priority' => $notification->priority,
            'recipient' => $notification->recipient,
            'read_at' => $notification->read_at?->format('M j, H:i'),
            'created_at' => $notification->created_at->format('M j, H:i'),
        ])->all();
    }
};
?>

<div class="space-y-7">
    <section class="border-b border-slate-200 pb-7">
        <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Challenge 5</p>
        <h1 class="mt-2 text-3xl font-bold tracking-tight">Internal notification center</h1>
        <p class="mt-2 max-w-3xl text-sm leading-6 text-slate-600">Create internal notifications for one, multiple or all directory users. Recipients can manage their read state, archive or delete notifications without external email/SMS dependencies.</p>
    </section>

    @if ($successMessage)<div class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">{{ $successMessage }}</div>@endif

    <section class="grid gap-6 xl:grid-cols-[minmax(0,1fr)_20rem]">
        <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <h2 class="font-bold text-slate-900">Create notification</h2>
            <form wire:submit="createNotification" class="mt-5 grid gap-4 md:grid-cols-2"><div class="md:col-span-2"><label class="text-sm font-semibold text-slate-800">Title</label><input wire:model="title" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm" placeholder="e.g. Weekend maintenance window" />@error('title')<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div><div class="md:col-span-2"><label class="text-sm font-semibold text-slate-800">Message</label><textarea wire:model="message" rows="4" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm" placeholder="Write a clear, actionable message…"></textarea>@error('message')<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div><div><label class="text-sm font-semibold text-slate-800">Type</label><select wire:model="type" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm"><option value="information">Information</option><option value="success">Success</option><option value="warning">Warning</option><option value="error">Error</option></select></div><div><label class="text-sm font-semibold text-slate-800">Priority</label><select wire:model="priority" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm"><option value="low">Low</option><option value="normal">Normal</option><option value="high">High</option><option value="critical">Critical</option></select></div><div><label class="text-sm font-semibold text-slate-800">Audience</label><select wire:model.live="recipientMode" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm"><option value="one">One recipient</option><option value="multiple">Multiple recipients</option><option value="all">All directory users</option></select></div><div><label class="text-sm font-semibold text-slate-800">Recipient{{ $recipientMode === 'multiple' ? 's' : '' }}</label>@if($recipientMode === 'all')<div class="mt-1.5 rounded-lg border border-slate-200 bg-slate-50 px-3 py-2.5 text-sm text-slate-600">All {{ count($recipientDirectory) }} seeded directory users</div>@else<input wire:model="recipientInput" list="recipients" class="mt-1.5 w-full rounded-lg border-slate-300 text-sm" placeholder="{{ $recipientMode === 'multiple' ? 'Comma-separated email addresses' : 'Select or enter an email' }}" /><datalist id="recipients">@foreach($recipientDirectory as $recipient)<option value="{{ $recipient['email'] }}">{{ $recipient['name'] }}</option>@endforeach</datalist>@endif @error('recipientInput')<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div><div class="md:col-span-2"><button class="rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white hover:bg-blue-700">Create notification</button></div></form>
        </div>

        <aside class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"><h2 class="font-bold text-slate-900">Filter inbox</h2><div class="mt-4 space-y-3"><select wire:model.live="filterType" class="w-full rounded-lg border-slate-300 text-sm"><option value="all">All types</option><option value="information">Information</option><option value="success">Success</option><option value="warning">Warning</option><option value="error">Error</option></select><select wire:model.live="filterPriority" class="w-full rounded-lg border-slate-300 text-sm"><option value="all">All priorities</option><option value="low">Low</option><option value="normal">Normal</option><option value="high">High</option><option value="critical">Critical</option></select><select wire:model.live="filterRead" class="w-full rounded-lg border-slate-300 text-sm"><option value="active">Active (read + unread)</option><option value="unread">Unread only</option><option value="read">Read only</option><option value="archived">Archived</option></select><button wire:click="markVisibleRead" class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm font-semibold text-slate-700 hover:bg-slate-50">Mark visible as read</button></div></aside>
    </section>

    <section class="rounded-2xl border border-slate-200 bg-white shadow-sm"><div class="flex items-center justify-between border-b border-slate-200 p-5"><div><h2 class="font-bold text-slate-900">Notifications</h2><p class="mt-1 text-sm text-slate-500">{{ count($notifications) }} item(s) match the active filters.</p></div><button wire:click="$refresh" class="text-sm font-semibold text-blue-700">Refresh</button></div><div class="divide-y divide-slate-100">@forelse($notifications as $notification)<article class="flex gap-4 p-5 {{ $notification['read_at'] ? 'bg-white' : 'bg-blue-50/40' }}"><div class="mt-1 grid h-9 w-9 shrink-0 place-items-center rounded-full {{ ['information' => 'bg-blue-100 text-blue-700', 'success' => 'bg-emerald-100 text-emerald-700', 'warning' => 'bg-amber-100 text-amber-700', 'error' => 'bg-rose-100 text-rose-700'][$notification['type']] }}">{{ ['information' => 'i', 'success' => '✓', 'warning' => '!', 'error' => '×'][$notification['type']] }}</div><div class="min-w-0 flex-1"><div class="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between"><div><div class="flex flex-wrap items-center gap-2"><h3 class="font-semibold text-slate-900">{{ $notification['title'] }}</h3><span class="rounded-full px-2 py-0.5 text-xs font-semibold {{ ['low' => 'bg-slate-100 text-slate-600', 'normal' => 'bg-blue-100 text-blue-700', 'high' => 'bg-amber-100 text-amber-700', 'critical' => 'bg-rose-100 text-rose-700'][$notification['priority']] }}">{{ $notification['priority'] }}</span>@if(! $notification['read_at'])<span class="text-xs font-bold text-blue-700">NEW</span>@endif</div><p class="mt-2 text-sm leading-6 text-slate-600">{{ $notification['message'] }}</p><p class="mt-2 text-xs text-slate-500">To: {{ $notification['recipient'] }} · Created {{ $notification['created_at'] }}@if($notification['read_at']) · Read {{ $notification['read_at'] }}@endif</p></div><div class="flex shrink-0 gap-3 text-xs font-semibold">@if($notification['read_at'])<button wire:click="markUnread({{ $notification['id'] }})" class="text-slate-600">Unread</button>@else<button wire:click="markRead({{ $notification['id'] }})" class="text-blue-700">Read</button>@endif@if($filterRead !== 'archived')<button wire:click="archive({{ $notification['id'] }})" class="text-amber-700">Archive</button>@endif<button wire:click="delete({{ $notification['id'] }})" wire:confirm="Permanently delete this notification?" class="text-rose-600">Delete</button></div></div></div></article>@empty<div class="p-10 text-center text-sm text-slate-500">No notifications match the active filters.</div>@endforelse</div></section>
</div>
BLADE
