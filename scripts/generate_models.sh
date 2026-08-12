#!/usr/bin/env bash
set -euo pipefail

ROOT="/home/ubuntu/rv-transport-challenge-suite"
mkdir -p "$ROOT/app/Models"

cat > "$ROOT/app/Models/Customer.php" <<'PHP'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Customer extends Model
{
    protected $fillable = ['first_name', 'last_name', 'email', 'phone_number', 'birth_date', 'country'];

    protected function casts(): array
    {
        return ['birth_date' => 'date'];
    }
}
PHP

cat > "$ROOT/app/Models/CustomerImport.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/CustomerImportRow.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/DynamicForm.php" <<'PHP'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DynamicForm extends Model
{
    protected $fillable = ['name', 'description', 'is_active'];

    protected function casts(): array
    {
        return ['is_active' => 'boolean'];
    }

    public function fields(): HasMany
    {
        return $this->hasMany(FormField::class)->orderBy('sort_order');
    }

    public function submissions(): HasMany
    {
        return $this->hasMany(FormSubmission::class)->latest('submitted_at');
    }
}
PHP

cat > "$ROOT/app/Models/FormField.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/FormSubmission.php" <<'PHP'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class FormSubmission extends Model
{
    protected $fillable = ['dynamic_form_id', 'response_data', 'submitted_by', 'submitted_at'];

    protected function casts(): array
    {
        return ['response_data' => 'array', 'submitted_at' => 'datetime'];
    }

    public function form(): BelongsTo
    {
        return $this->belongsTo(DynamicForm::class, 'dynamic_form_id');
    }
}
PHP

cat > "$ROOT/app/Models/WorkflowItem.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/WorkflowTransition.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/DirectoryUser.php" <<'PHP'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class DirectoryUser extends Model
{
    protected $fillable = ['name', 'email', 'status', 'country'];
}
PHP

cat > "$ROOT/app/Models/SavedFilter.php" <<'PHP'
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
PHP

cat > "$ROOT/app/Models/AppNotification.php" <<'PHP'
<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AppNotification extends Model
{
    protected $fillable = ['title', 'message', 'type', 'priority', 'recipient', 'read_at', 'archived_at'];

    protected function casts(): array
    {
        return ['read_at' => 'datetime', 'archived_at' => 'datetime'];
    }
}
PHP
