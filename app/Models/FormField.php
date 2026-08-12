<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class FormField extends Model
{
    protected $fillable = ['dynamic_form_id', 'type', 'label', 'description', 'is_required', 'default_value', 'options', 'sort_order'];

    protected function casts(): array
    {
        return ['is_required' => 'boolean', 'default_value' => 'array', 'options' => 'array'];
    }

    public function form(): BelongsTo
    {
        return $this->belongsTo(DynamicForm::class, 'dynamic_form_id');
    }
}
