<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class CustomerImportRow extends Model
{
    protected $fillable = ['customer_import_id', 'row_number', 'raw_data', 'normalized_data', 'errors', 'is_valid', 'imported_at'];

    protected function casts(): array
    {
        return [
            'raw_data' => 'array',
            'normalized_data' => 'array',
            'errors' => 'array',
            'is_valid' => 'boolean',
            'imported_at' => 'datetime',
        ];
    }

    public function customerImport(): BelongsTo
    {
        return $this->belongsTo(CustomerImport::class);
    }
}
