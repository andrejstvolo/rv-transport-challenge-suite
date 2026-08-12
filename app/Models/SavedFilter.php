<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SavedFilter extends Model
{
    protected $fillable = ['name', 'definition', 'created_by'];

    protected function casts(): array
    {
        return ['definition' => 'array'];
    }
}
