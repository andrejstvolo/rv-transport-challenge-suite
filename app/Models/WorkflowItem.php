<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class WorkflowItem extends Model
{
    public const STATUSES = ['draft', 'pending_review', 'approved', 'rejected', 'archived'];

    protected $fillable = ['title', 'description', 'status', 'created_by'];

    public function transitions(): HasMany
    {
        return $this->hasMany(WorkflowTransition::class)->latest('transitioned_at');
    }
}
