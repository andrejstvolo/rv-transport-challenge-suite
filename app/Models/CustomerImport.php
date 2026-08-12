<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class CustomerImport extends Model
{
    protected $fillable = ['source_filename', 'status', 'total_rows', 'imported_rows', 'failed_rows', 'completed_at'];

    protected function casts(): array
    {
        return ['completed_at' => 'datetime'];
    }

    public function rows(): HasMany
    {
        return $this->hasMany(CustomerImportRow::class);
    }
}
