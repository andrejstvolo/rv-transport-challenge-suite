<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class WorkflowTransition extends Model
{
    protected $fillable = ['workflow_item_id', 'previous_status', 'new_status', 'actor', 'comment', 'transitioned_at'];

    protected function casts(): array
    {
        return ['transitioned_at' => 'datetime'];
    }

    public function item(): BelongsTo
    {
        return $this->belongsTo(WorkflowItem::class, 'workflow_item_id');
    }
}
