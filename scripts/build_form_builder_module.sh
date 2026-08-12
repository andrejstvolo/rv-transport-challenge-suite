#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"

cat > "$ROOT/resources/views/components/⚡form-builder.blade.php" <<'BLADE'
<?php

use App\Models\DynamicForm;
use App\Models\FormField;
use App\Models\FormSubmission;
use Illuminate\Support\Str;
use Livewire\Component;

new class extends Component
{
    public array $forms = [];
    public ?int $selectedFormId = null;
    public string $newFormName = '';
    public string $newFormDescription = '';
    public string $fieldLabel = '';
    public string $fieldType = 'text';
    public string $fieldDescription = '';
    public bool $fieldRequired = false;
    public string $fieldDefault = '';
    public string $fieldOptions = '';
    public array $selectedFields = [];
    public array $submissions = [];
    public array $response = [];
    public ?int $editingSubmissionId = null;
    public ?string $successMessage = null;

    public function mount(): void
    {
        $this->loadForms();
        if ($this->forms !== []) {
            $this->selectForm((int) $this->forms[0]['id']);
        }
    }

    public function createForm(): void
    {
        $this->validate([
            'newFormName' => ['required', 'string', 'max:120'],
            'newFormDescription' => ['nullable', 'string', 'max:1000'],
        ]);

        $form = DynamicForm::create(['name' => $this->newFormName, 'description' => $this->newFormDescription, 'is_active' => true]);
        $this->reset('newFormName', 'newFormDescription');
        $this->loadForms();
        $this->selectForm($form->id);
        $this->successMessage = 'Form created. Add its first field below.';
    }

    public function selectForm(int $id): void
    {
        $this->selectedFormId = $id;
        $this->editingSubmissionId = null;
        $this->response = [];
        $this->loadSelectedForm();
    }

    public function addField(): void
    {
        if (! $this->selectedFormId) {
            $this->addError('fieldLabel', 'Create or select a form before adding fields.');
            return;
        }

        $this->validate([
            'fieldLabel' => ['required', 'string', 'max:120'],
            'fieldType' => ['required', 'in:text,textarea,number,date,checkbox,select'],
            'fieldDescription' => ['nullable', 'string', 'max:500'],
            'fieldDefault' => ['nullable', 'string', 'max:500'],
            'fieldOptions' => [$this->fieldType === 'select' ? 'required' : 'nullable', 'string', 'max:1000'],
        ]);

        $options = $this->fieldType === 'select'
            ? array_values(array_filter(array_map('trim', preg_split('/[\r\n,]+/', $this->fieldOptions))))
            : null;

        if ($this->fieldType === 'select' && count($options) < 2) {
            $this->addError('fieldOptions', 'Select fields need at least two options.');
            return;
        }

        FormField::create([
            'dynamic_form_id' => $this->selectedFormId,
            'type' => $this->fieldType,
            'label' => $this->fieldLabel,
            'description' => $this->fieldDescription ?: null,
            'is_required' => $this->fieldRequired,
            'default_value' => $this->fieldDefault !== '' ? ['value' => $this->fieldDefault] : null,
            'options' => $options,
            'sort_order' => (int) FormField::where('dynamic_form_id', $this->selectedFormId)->max('sort_order') + 1,
        ]);

        $this->reset('fieldLabel', 'fieldDescription', 'fieldRequired', 'fieldDefault', 'fieldOptions');
        $this->fieldType = 'text';
        $this->loadSelectedForm();
        $this->successMessage = 'Field added to the form.';
    }

    public function deleteField(int $id): void
    {
        FormField::where('dynamic_form_id', $this->selectedFormId)->whereKey($id)->delete();
        $this->loadSelectedForm();
        $this->successMessage = 'Field removed.';
    }

    public function duplicateForm(): void
    {
        $form = DynamicForm::with('fields')->find($this->selectedFormId);
        if (! $form) {
            return;
        }

        $copy = $form->replicate(['name']);
        $copy->name = $form->name.' (copy)';
        $copy->save();
        foreach ($form->fields as $field) {
            $fieldCopy = $field->replicate(['dynamic_form_id']);
            $fieldCopy->dynamic_form_id = $copy->id;
            $fieldCopy->save();
        }

        $this->loadForms();
        $this->selectForm($copy->id);
        $this->successMessage = 'Form duplicated with all configured fields.';
    }

    public function deleteForm(): void
    {
        $form = DynamicForm::find($this->selectedFormId);
        if (! $form) {
            return;
        }

        $form->delete();
        $this->selectedFormId = null;
        $this->selectedFields = [];
        $this->submissions = [];
        $this->response = [];
        $this->loadForms();
        if ($this->forms !== []) {
            $this->selectForm((int) $this->forms[0]['id']);
        }
        $this->successMessage = 'Form and its related fields/submissions were deleted.';
    }

    public function submitResponse(): void
    {
        $form = DynamicForm::with('fields')->find($this->selectedFormId);
        if (! $form) {
            return;
        }

        $rules = [];
        foreach ($form->fields as $field) {
            $rules['response.'.$field->id] = array_filter([
                $field->is_required ? 'required' : 'nullable',
                match ($field->type) {
                    'number' => 'numeric',
                    'date' => 'date',
                    'checkbox' => 'boolean',
                    default => 'string',
                },
            ]);
        }
        $this->validate($rules, [], $this->fieldLabels($form));

        $payload = collect($form->fields)->mapWithKeys(fn (FormField $field) => [
            (string) $field->id => $this->response[$field->id] ?? ($field->default_value['value'] ?? null),
        ])->all();

        if ($this->editingSubmissionId) {
            FormSubmission::where('dynamic_form_id', $form->id)->whereKey($this->editingSubmissionId)->update(['response_data' => $payload, 'submitted_at' => now()]);
            $this->successMessage = 'Response updated.';
        } else {
            FormSubmission::create(['dynamic_form_id' => $form->id, 'response_data' => $payload, 'submitted_at' => now()]);
            $this->successMessage = 'Response submitted.';
        }

        $this->editingSubmissionId = null;
        $this->response = [];
        $this->loadSelectedForm();
    }

    public function editSubmission(int $id): void
    {
        $submission = FormSubmission::where('dynamic_form_id', $this->selectedFormId)->findOrFail($id);
        $this->editingSubmissionId = $submission->id;
        $this->response = $submission->response_data;
        $this->successMessage = 'Editing selected response.';
    }

    public function deleteSubmission(int $id): void
    {
        FormSubmission::where('dynamic_form_id', $this->selectedFormId)->whereKey($id)->delete();
        $this->loadSelectedForm();
        $this->successMessage = 'Submission deleted.';
    }

    protected function loadForms(): void
    {
        $this->forms = DynamicForm::withCount(['fields', 'submissions'])->latest()->get()->map(fn (DynamicForm $form) => [
            'id' => $form->id,
            'name' => $form->name,
            'description' => $form->description,
            'fields_count' => $form->fields_count,
            'submissions_count' => $form->submissions_count,
        ])->all();
    }

    protected function loadSelectedForm(): void
    {
        $this->selectedFields = [];
        $this->submissions = [];
        if (! $this->selectedFormId) {
            return;
        }

        $form = DynamicForm::with(['fields', 'submissions'])->find($this->selectedFormId);
        if (! $form) {
            return;
        }

        $this->selectedFields = $form->fields->map(fn (FormField $field) => [
            'id' => $field->id,
            'type' => $field->type,
            'label' => $field->label,
            'description' => $field->description,
            'is_required' => $field->is_required,
            'default' => $field->default_value['value'] ?? null,
            'options' => $field->options ?? [],
        ])->all();
        $this->submissions = $form->submissions->map(fn (FormSubmission $submission) => [
            'id' => $submission->id,
            'data' => $submission->response_data,
            'submitted_by' => $submission->submitted_by,
            'submitted_at' => $submission->submitted_at->format('M j, Y H:i'),
        ])->all();
    }

    protected function fieldLabels(DynamicForm $form): array
    {
        return $form->fields->mapWithKeys(fn (FormField $field) => ['response.'.$field->id => Str::lower($field->label)])->all();
    }
};
?>

<div class="space-y-7">
    <section class="border-b border-slate-200 pb-7">
        <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Challenge 2</p>
        <h1 class="mt-2 text-3xl font-bold tracking-tight">Dynamic form builder</h1>
        <p class="mt-2 max-w-3xl text-sm leading-6 text-slate-600">Administrators can create configurable forms without code, while users can submit and revise responses through the generated form.</p>
    </section>

    @if ($successMessage)
        <div class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">{{ $successMessage }}</div>
    @endif

    <section class="grid gap-6 xl:grid-cols-[19rem_minmax(0,1fr)]">
        <aside class="space-y-5">
            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
                <h2 class="font-bold text-slate-900">Create a form</h2>
                <form wire:submit="createForm" class="mt-4 space-y-3">
                    <input wire:model="newFormName" placeholder="e.g. Fleet inspection" class="w-full rounded-lg border-slate-300 text-sm focus:border-blue-500 focus:ring-blue-500" />
                    @error('newFormName') <p class="text-xs text-rose-600">{{ $message }}</p> @enderror
                    <textarea wire:model="newFormDescription" rows="3" placeholder="Short purpose or instructions" class="w-full rounded-lg border-slate-300 text-sm focus:border-blue-500 focus:ring-blue-500"></textarea>
                    <button class="w-full rounded-lg bg-slate-950 px-4 py-2.5 text-sm font-semibold text-white hover:bg-slate-800">Create form</button>
                </form>
            </div>
            <div class="rounded-2xl border border-slate-200 bg-white p-3 shadow-sm">
                <p class="px-2 py-2 text-xs font-semibold uppercase tracking-wide text-slate-500">Your forms</p>
                <div class="space-y-1">
                    @forelse($forms as $form)
                        <button wire:click="selectForm({{ $form['id'] }})" class="w-full rounded-lg px-3 py-3 text-left transition {{ $selectedFormId === $form['id'] ? 'bg-blue-50 text-blue-900' : 'hover:bg-slate-50' }}"><span class="block text-sm font-semibold">{{ $form['name'] }}</span><span class="mt-1 block text-xs text-slate-500">{{ $form['fields_count'] }} fields · {{ $form['submissions_count'] }} submissions</span></button>
                    @empty
                        <p class="px-3 py-4 text-sm text-slate-500">Create a form to start configuring fields.</p>
                    @endforelse
                </div>
            </div>
        </aside>

        <div class="space-y-6">
            @if($selectedFormId)
                @php($selectedForm = collect($forms)->firstWhere('id', $selectedFormId))
                <section class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
                    <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between"><div><h2 class="text-xl font-bold text-slate-950">{{ $selectedForm['name'] }}</h2><p class="mt-1 text-sm text-slate-600">{{ $selectedForm['description'] ?: 'No description added.' }}</p></div><div class="flex gap-2"><button wire:click="duplicateForm" class="rounded-lg border border-slate-300 px-3 py-2 text-sm font-semibold text-slate-700 hover:bg-slate-50">Duplicate</button><button wire:click="deleteForm" wire:confirm="Delete this form and all fields/submissions?" class="rounded-lg border border-rose-200 px-3 py-2 text-sm font-semibold text-rose-700 hover:bg-rose-50">Delete</button></div></div>

                    <div class="mt-6 grid gap-6 lg:grid-cols-[minmax(0,1fr)_19rem]">
                        <div>
                            <h3 class="font-bold text-slate-900">Configured fields</h3>
                            <div class="mt-3 space-y-3">
                                @forelse($selectedFields as $field)
                                    <div class="flex items-start justify-between gap-4 rounded-xl border border-slate-200 p-4"><div><div class="flex items-center gap-2"><p class="font-semibold text-slate-900">{{ $field['label'] }}</p><span class="rounded bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-600">{{ $field['type'] }}</span>@if($field['is_required'])<span class="text-xs font-semibold text-rose-600">Required</span>@endif</div>@if($field['description'])<p class="mt-1 text-sm text-slate-600">{{ $field['description'] }}</p>@endif @if($field['type'] === 'select')<p class="mt-2 text-xs text-slate-500">Options: {{ implode(', ', $field['options']) }}</p>@endif</div><button wire:click="deleteField({{ $field['id'] }})" wire:confirm="Remove this field?" class="text-sm font-semibold text-rose-600 hover:text-rose-700">Remove</button></div>
                                @empty
                                    <div class="rounded-xl border border-dashed border-slate-300 p-5 text-sm text-slate-500">No fields yet. Use the field editor to add one.</div>
                                @endforelse
                            </div>
                        </div>
                        <form wire:submit="addField" class="rounded-xl bg-slate-50 p-4"><h3 class="font-bold text-slate-900">Add field</h3><div class="mt-3 space-y-3"><input wire:model="fieldLabel" placeholder="Field label" class="w-full rounded-lg border-slate-300 text-sm" />@error('fieldLabel')<p class="text-xs text-rose-600">{{ $message }}</p>@enderror<select wire:model.live="fieldType" class="w-full rounded-lg border-slate-300 text-sm"><option value="text">Text</option><option value="textarea">Textarea</option><option value="number">Number</option><option value="date">Date</option><option value="checkbox">Checkbox</option><option value="select">Select</option></select><textarea wire:model="fieldDescription" rows="2" placeholder="Description (optional)" class="w-full rounded-lg border-slate-300 text-sm"></textarea><input wire:model="fieldDefault" placeholder="Default value (optional)" class="w-full rounded-lg border-slate-300 text-sm" />@if($fieldType === 'select')<textarea wire:model="fieldOptions" rows="3" placeholder="Options, one per line or comma-separated" class="w-full rounded-lg border-slate-300 text-sm"></textarea>@error('fieldOptions')<p class="text-xs text-rose-600">{{ $message }}</p>@enderror@endif<label class="flex items-center gap-2 text-sm text-slate-700"><input type="checkbox" wire:model="fieldRequired" class="rounded border-slate-300 text-blue-600"> Required</label><button class="w-full rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white hover:bg-blue-700">Add field</button></div></form>
                    </div>
                </section>

                <section class="grid gap-6 xl:grid-cols-[minmax(0,1fr)_22rem]">
                    <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm"><div class="flex items-center justify-between"><h2 class="font-bold text-slate-900">{{ $editingSubmissionId ? 'Edit response' : 'Live form preview' }}</h2>@if($editingSubmissionId)<button wire:click="$set('editingSubmissionId', null); $set('response', [])" class="text-sm font-semibold text-slate-600">Cancel edit</button>@endif</div><form wire:submit="submitResponse" class="mt-5 space-y-5">@forelse($selectedFields as $field)<div><label class="text-sm font-semibold text-slate-800">{{ $field['label'] }} @if($field['is_required'])<span class="text-rose-600">*</span>@endif</label>@if($field['description'])<p class="mt-1 text-xs text-slate-500">{{ $field['description'] }}</p>@endif@if($field['type'] === 'textarea')<textarea wire:model="response.{{ $field['id'] }}" rows="3" class="mt-2 w-full rounded-lg border-slate-300 text-sm"></textarea>@elseif($field['type'] === 'select')<select wire:model="response.{{ $field['id'] }}" class="mt-2 w-full rounded-lg border-slate-300 text-sm"><option value="">Choose an option</option>@foreach($field['options'] as $option)<option value="{{ $option }}">{{ $option }}</option>@endforeach</select>@elseif($field['type'] === 'checkbox')<label class="mt-2 flex items-center gap-2 text-sm text-slate-700"><input type="checkbox" wire:model="response.{{ $field['id'] }}" class="rounded border-slate-300 text-blue-600"> Yes</label>@else<input type="{{ $field['type'] }}" wire:model="response.{{ $field['id'] }}" value="{{ $field['default'] }}" class="mt-2 w-full rounded-lg border-slate-300 text-sm" />@endif @error('response.'.$field['id'])<p class="mt-1 text-xs text-rose-600">{{ $message }}</p>@enderror</div>@empty<p class="rounded-xl bg-slate-50 p-4 text-sm text-slate-500">Add fields before collecting submissions.</p>@endforelse@if($selectedFields !== [])<button class="rounded-lg bg-slate-950 px-4 py-2.5 text-sm font-semibold text-white hover:bg-slate-800">{{ $editingSubmissionId ? 'Save response' : 'Submit response' }}</button>@endif</form></div>
                    <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm"><h2 class="font-bold text-slate-900">Submissions</h2><div class="mt-4 space-y-3">@forelse($submissions as $submission)<div class="rounded-xl border border-slate-200 p-4"><div class="flex items-start justify-between gap-3"><div><p class="text-sm font-semibold text-slate-800">{{ $submission['submitted_by'] }}</p><p class="mt-0.5 text-xs text-slate-500">{{ $submission['submitted_at'] }}</p></div><div class="flex gap-2"><button wire:click="editSubmission({{ $submission['id'] }})" class="text-xs font-semibold text-blue-700">Edit</button><button wire:click="deleteSubmission({{ $submission['id'] }})" wire:confirm="Delete this submission?" class="text-xs font-semibold text-rose-600">Delete</button></div></div><dl class="mt-3 space-y-1 text-xs">@foreach($selectedFields as $field)<div class="flex justify-between gap-3"><dt class="text-slate-500">{{ $field['label'] }}</dt><dd class="max-w-[12rem] truncate font-medium text-slate-700">{{ is_bool($submission['data'][$field['id']] ?? null) ? (($submission['data'][$field['id']] ?? false) ? 'Yes' : 'No') : ($submission['data'][$field['id']] ?? '—') }}</dd></div>@endforeach</dl></div>@empty<p class="text-sm text-slate-500">No responses yet.</p>@endforelse</div></div>
                </section>
            @else
                <div class="rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center text-sm text-slate-500">Create a form in the left panel to open the builder.</div>
            @endif
        </div>
    </section>
</div>
BLADE
