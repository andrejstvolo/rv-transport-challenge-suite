#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"
mkdir -p "$ROOT/public/samples"

cat > "$ROOT/public/samples/customers.csv" <<'CSV'
first_name,last_name,email,phone_number,birth_date,country
Austeja,Jonaitė,austeja.jonaite@example.test,+37060000001,1991-04-12,Lithuania
Mantas,Kazlauskas,mantas.kazlauskas@example.test,+37060000002,1988-11-03,Lithuania
Invalid,Future,future@example.test,,2035-01-01,Lithuania
Duplicate,Email,austeja.jonaite@example.test,,1990-08-22,Lithuania
No,Country,nocountry@example.test,,1994-01-08,
CSV

cat > "$ROOT/resources/views/components/⚡customer-import-manager.blade.php" <<'BLADE'
<?php

use App\Models\Customer;
use App\Models\CustomerImport;
use App\Models\CustomerImportRow;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Livewire\Component;
use Livewire\WithFileUploads;

new class extends Component
{
    use WithFileUploads;

    public $csv;
    public ?int $activeImportId = null;
    public array $previewRows = [];
    public array $recentImports = [];
    public ?string $successMessage = null;

    public function mount(): void
    {
        $this->refreshImports();
    }

    public function preview(): void
    {
        $this->resetErrorBag();
        $this->successMessage = null;
        $this->validate(['csv' => ['required', 'file', 'mimes:csv,txt', 'max:2048']]);

        $handle = fopen($this->csv->getRealPath(), 'r');
        $headers = fgetcsv($handle) ?: [];
        $headers = array_map(fn ($header) => strtolower(str_replace(' ', '_', trim((string) $header))), $headers);
        $requiredHeaders = ['first_name', 'last_name', 'email', 'phone_number', 'birth_date', 'country'];

        if (array_diff($requiredHeaders, $headers)) {
            fclose($handle);
            $this->addError('csv', 'The CSV must use these headers: '.implode(', ', $requiredHeaders).'.');
            return;
        }

        $import = CustomerImport::create(['source_filename' => $this->csv->getClientOriginalName()]);
        $this->activeImportId = $import->id;
        $seenEmails = [];
        $rowNumber = 1;
        $totalRows = 0;
        $failedRows = 0;

        while (($values = fgetcsv($handle)) !== false) {
            $rowNumber++;
            if (! array_filter($values, fn ($value) => trim((string) $value) !== '')) {
                continue;
            }

            $totalRows++;
            $values = array_pad($values, count($headers), null);
            $row = array_combine($headers, array_slice($values, 0, count($headers)));
            $data = [
                'first_name' => trim((string) ($row['first_name'] ?? '')),
                'last_name' => trim((string) ($row['last_name'] ?? '')),
                'email' => strtolower(trim((string) ($row['email'] ?? ''))),
                'phone_number' => trim((string) ($row['phone_number'] ?? '')) ?: null,
                'birth_date' => trim((string) ($row['birth_date'] ?? '')),
                'country' => trim((string) ($row['country'] ?? '')),
            ];
            $errors = $this->validateRow($data, $seenEmails);
            $isValid = $errors === [];
            $failedRows += $isValid ? 0 : 1;

            CustomerImportRow::create([
                'customer_import_id' => $import->id,
                'row_number' => $rowNumber,
                'raw_data' => $row,
                'normalized_data' => $data,
                'errors' => $errors ?: null,
                'is_valid' => $isValid,
            ]);
        }

        fclose($handle);
        $import->update(['total_rows' => $totalRows, 'failed_rows' => $failedRows]);
        $this->csv = null;
        $this->loadPreview();
        $this->refreshImports();
        $this->successMessage = "Preview created: {$totalRows} row(s), ".($totalRows - $failedRows).' valid and '.$failedRows.' requiring attention.';
    }

    public function importValidRows(): void
    {
        $this->successMessage = null;
        $import = CustomerImport::find($this->activeImportId);
        if (! $import || $import->status === 'completed') {
            return;
        }

        DB::transaction(function () use ($import) {
            $import->rows()
                ->where('is_valid', true)
                ->whereNull('imported_at')
                ->orderBy('row_number')
                ->each(function (CustomerImportRow $row) {
                    $data = $row->normalized_data;
                    Customer::firstOrCreate(['email' => $data['email']], $data);
                    $row->update(['imported_at' => now()]);
                });

            $import->update([
                'status' => 'completed',
                'imported_rows' => $import->rows()->whereNotNull('imported_at')->count(),
                'failed_rows' => $import->rows()->where('is_valid', false)->count(),
                'completed_at' => now(),
            ]);
        });

        $this->loadPreview();
        $this->refreshImports();
        $this->successMessage = 'Import completed. Only validated rows were saved.';
    }

    public function selectImport(int $id): void
    {
        $this->activeImportId = $id;
        $this->successMessage = null;
        $this->loadPreview();
    }

    protected function validateRow(array $data, array &$seenEmails): array
    {
        $errors = [];
        foreach (['first_name' => 'First name', 'last_name' => 'Last name', 'email' => 'Email', 'birth_date' => 'Birth date', 'country' => 'Country'] as $key => $label) {
            if (blank($data[$key])) {
                $errors[$key][] = "{$label} is required.";
            }
        }

        if (filled($data['email'])) {
            if (! filter_var($data['email'], FILTER_VALIDATE_EMAIL)) {
                $errors['email'][] = 'Email must be valid.';
            }
            if (Customer::where('email', $data['email'])->exists()) {
                $errors['email'][] = 'Email already exists in the database.';
            }
            if (isset($seenEmails[$data['email']])) {
                $errors['email'][] = 'Email is duplicated within this CSV file.';
            }
            $seenEmails[$data['email']] = true;
        }

        if (filled($data['birth_date'])) {
            try {
                if (Carbon::parse($data['birth_date'])->isFuture()) {
                    $errors['birth_date'][] = 'Birth date cannot be in the future.';
                }
            } catch (Throwable) {
                $errors['birth_date'][] = 'Birth date must be a valid date.';
            }
        }

        return $errors;
    }

    protected function loadPreview(): void
    {
        $this->previewRows = [];
        if (! $this->activeImportId) {
            return;
        }

        $this->previewRows = CustomerImportRow::where('customer_import_id', $this->activeImportId)
            ->orderBy('row_number')
            ->get()
            ->map(fn (CustomerImportRow $row) => [
                'id' => $row->id,
                'row_number' => $row->row_number,
                'data' => $row->normalized_data,
                'errors' => $row->errors ?? [],
                'is_valid' => $row->is_valid,
                'imported_at' => $row->imported_at?->toDateTimeString(),
            ])->all();
    }

    protected function refreshImports(): void
    {
        $this->recentImports = CustomerImport::latest()->take(8)->get()->map(fn (CustomerImport $import) => [
            'id' => $import->id,
            'filename' => $import->source_filename,
            'status' => $import->status,
            'total_rows' => $import->total_rows,
            'imported_rows' => $import->imported_rows,
            'failed_rows' => $import->failed_rows,
            'created_at' => $import->created_at->format('M j, H:i'),
        ])->all();
    }
};
?>

<div class="space-y-7">
    <section class="flex flex-col gap-4 border-b border-slate-200 pb-7 sm:flex-row sm:items-end sm:justify-between">
        <div>
            <p class="text-sm font-semibold uppercase tracking-[0.18em] text-blue-600">Challenge 1</p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight">Customer data import & validation</h1>
            <p class="mt-2 max-w-3xl text-sm leading-6 text-slate-600">Upload a CSV file, inspect a row-level preview, correct invalid source data and import only validated customers.</p>
        </div>
        <a href="{{ asset('samples/customers.csv') }}" download class="inline-flex rounded-lg border border-slate-300 bg-white px-4 py-2.5 text-sm font-semibold text-slate-700 shadow-sm hover:bg-slate-50">Download sample CSV</a>
    </section>

    @if ($successMessage)
        <div class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800">{{ $successMessage }}</div>
    @endif

    <section class="grid gap-6 xl:grid-cols-[minmax(0,1fr)_22rem]">
        <div class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <form wire:submit="preview" class="space-y-5">
                <div class="flex items-start gap-3 rounded-xl bg-blue-50 p-4 text-sm leading-6 text-blue-900">
                    <span class="mt-0.5 text-lg">i</span>
                    <p>Required CSV headers: <code class="rounded bg-white px-1.5 py-0.5 text-xs">first_name, last_name, email, phone_number, birth_date, country</code>. Email is checked for format and uniqueness; future birth dates are rejected.</p>
                </div>
                <div>
                    <label for="csv" class="text-sm font-semibold text-slate-800">CSV file</label>
                    <input id="csv" type="file" wire:model="csv" accept=".csv,text/csv" class="mt-2 block w-full rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm file:mr-4 file:rounded-md file:border-0 file:bg-slate-100 file:px-3 file:py-1.5 file:text-sm file:font-semibold file:text-slate-700 hover:file:bg-slate-200" />
                    @error('csv') <p class="mt-2 text-sm text-rose-600">{{ $message }}</p> @enderror
                    <div wire:loading wire:target="csv" class="mt-2 text-sm text-blue-600">Uploading file…</div>
                </div>
                <button type="submit" wire:loading.attr="disabled" class="rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-blue-700 disabled:opacity-50">Validate & preview</button>
            </form>
        </div>

        <aside class="rounded-2xl border border-slate-200 bg-white p-6 shadow-sm">
            <h2 class="font-bold text-slate-900">Import history</h2>
            <div class="mt-4 space-y-2">
                @forelse($recentImports as $import)
                    <button wire:click="selectImport({{ $import['id'] }})" class="w-full rounded-lg border p-3 text-left transition {{ $activeImportId === $import['id'] ? 'border-blue-300 bg-blue-50' : 'border-slate-200 hover:border-slate-300 hover:bg-slate-50' }}">
                        <div class="flex items-center justify-between gap-2"><span class="truncate text-sm font-semibold text-slate-800">{{ $import['filename'] }}</span><span class="rounded-full px-2 py-0.5 text-xs font-semibold {{ $import['status'] === 'completed' ? 'bg-emerald-100 text-emerald-700' : 'bg-amber-100 text-amber-700' }}">{{ $import['status'] }}</span></div>
                        <p class="mt-1 text-xs text-slate-500">{{ $import['total_rows'] }} rows · {{ $import['imported_rows'] }} imported · {{ $import['failed_rows'] }} failed</p>
                    </button>
                @empty
                    <p class="text-sm text-slate-500">No import preview has been created yet.</p>
                @endforelse
            </div>
        </aside>
    </section>

    @if($activeImportId)
        @php($validCount = collect($previewRows)->where('is_valid', true)->count())
        @php($failedCount = count($previewRows) - $validCount)
        <section class="rounded-2xl border border-slate-200 bg-white shadow-sm">
            <div class="flex flex-col gap-4 border-b border-slate-200 p-5 sm:flex-row sm:items-center sm:justify-between">
                <div>
                    <h2 class="font-bold text-slate-900">Validation preview</h2>
                    <p class="mt-1 text-sm text-slate-500">{{ count($previewRows) }} parsed rows · <span class="font-semibold text-emerald-700">{{ $validCount }} valid</span> · <span class="font-semibold text-rose-700">{{ $failedCount }} invalid</span></p>
                </div>
                <button wire:click="importValidRows" wire:confirm="Import all currently valid rows? Invalid rows will be skipped." @disabled($validCount === 0 || collect($previewRows)->contains(fn($row) => $row['imported_at'])) class="rounded-lg bg-slate-950 px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-slate-800 disabled:cursor-not-allowed disabled:opacity-50">Import valid rows</button>
            </div>
            <div class="overflow-x-auto">
                <table class="w-full min-w-[850px] text-left text-sm">
                    <thead class="bg-slate-50 text-xs uppercase tracking-wide text-slate-500"><tr><th class="px-5 py-3">Row</th><th class="px-5 py-3">Customer</th><th class="px-5 py-3">Email</th><th class="px-5 py-3">Birth date</th><th class="px-5 py-3">Country</th><th class="px-5 py-3">Status</th></tr></thead>
                    <tbody class="divide-y divide-slate-100">
                        @foreach($previewRows as $row)
                            <tr class="{{ $row['is_valid'] ? 'bg-white' : 'bg-rose-50/40' }}"><td class="px-5 py-4 font-mono text-xs text-slate-500">{{ $row['row_number'] }}</td><td class="px-5 py-4 font-medium text-slate-900">{{ $row['data']['first_name'] }} {{ $row['data']['last_name'] }}</td><td class="px-5 py-4 text-slate-700">{{ $row['data']['email'] }}</td><td class="px-5 py-4 text-slate-700">{{ $row['data']['birth_date'] }}</td><td class="px-5 py-4 text-slate-700">{{ $row['data']['country'] }}</td><td class="px-5 py-4">@if($row['imported_at'])<span class="font-semibold text-emerald-700">Imported</span>@elseif($row['is_valid'])<span class="font-semibold text-emerald-700">Ready</span>@else<div class="space-y-1 text-xs text-rose-700">@foreach($row['errors'] as $fieldErrors) @foreach($fieldErrors as $error)<p>{{ $error }}</p>@endforeach @endforeach</div>@endif</td></tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        </section>
    @endif
</div>
BLADE
