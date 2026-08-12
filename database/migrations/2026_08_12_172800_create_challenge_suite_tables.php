<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('customers', function (Blueprint $table) {
            $table->id();
            $table->string('first_name');
            $table->string('last_name');
            $table->string('email')->unique();
            $table->string('phone_number')->nullable();
            $table->date('birth_date');
            $table->string('country');
            $table->timestamps();

            $table->index(['last_name', 'first_name']);
            $table->index('country');
        });

        Schema::create('customer_imports', function (Blueprint $table) {
            $table->id();
            $table->string('source_filename');
            $table->string('status')->default('previewed');
            $table->unsignedInteger('total_rows')->default(0);
            $table->unsignedInteger('imported_rows')->default(0);
            $table->unsignedInteger('failed_rows')->default(0);
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();

            $table->index(['status', 'created_at']);
        });

        Schema::create('customer_import_rows', function (Blueprint $table) {
            $table->id();
            $table->foreignId('customer_import_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('row_number');
            $table->json('raw_data');
            $table->json('normalized_data')->nullable();
            $table->json('errors')->nullable();
            $table->boolean('is_valid')->default(false);
            $table->timestamp('imported_at')->nullable();
            $table->timestamps();

            $table->unique(['customer_import_id', 'row_number']);
            $table->index(['customer_import_id', 'is_valid']);
        });

        Schema::create('dynamic_forms', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->text('description')->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('form_fields', function (Blueprint $table) {
            $table->id();
            $table->foreignId('dynamic_form_id')->constrained()->cascadeOnDelete();
            $table->string('type');
            $table->string('label');
            $table->text('description')->nullable();
            $table->boolean('is_required')->default(false);
            $table->json('default_value')->nullable();
            $table->json('options')->nullable();
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();

            $table->index(['dynamic_form_id', 'sort_order']);
        });

        Schema::create('form_submissions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('dynamic_form_id')->constrained()->cascadeOnDelete();
            $table->json('response_data');
            $table->string('submitted_by')->default('Demo User');
            $table->timestamp('submitted_at');
            $table->timestamps();

            $table->index(['dynamic_form_id', 'submitted_at']);
        });

        Schema::create('workflow_items', function (Blueprint $table) {
            $table->id();
            $table->string('title');
            $table->text('description')->nullable();
            $table->string('status')->default('draft');
            $table->string('created_by')->default('Demo Administrator');
            $table->timestamps();

            $table->index(['status', 'created_at']);
        });

        Schema::create('workflow_transitions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('workflow_item_id')->constrained()->cascadeOnDelete();
            $table->string('previous_status');
            $table->string('new_status');
            $table->string('actor')->default('Demo Administrator');
            $table->text('comment')->nullable();
            $table->timestamp('transitioned_at');
            $table->timestamps();

            $table->index(['workflow_item_id', 'transitioned_at']);
        });

        Schema::create('directory_users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('email')->unique();
            $table->string('status')->default('active');
            $table->string('country');
            $table->timestamps();

            $table->index(['status', 'country', 'created_at']);
        });

        Schema::create('saved_filters', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->json('definition');
            $table->string('created_by')->default('Demo Administrator');
            $table->timestamps();
        });

        Schema::create('app_notifications', function (Blueprint $table) {
            $table->id();
            $table->string('title');
            $table->text('message');
            $table->string('type');
            $table->string('priority')->default('normal');
            $table->string('recipient');
            $table->timestamp('read_at')->nullable();
            $table->timestamp('archived_at')->nullable();
            $table->timestamps();

            $table->index(['recipient', 'read_at', 'archived_at']);
            $table->index(['type', 'priority', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('app_notifications');
        Schema::dropIfExists('saved_filters');
        Schema::dropIfExists('directory_users');
        Schema::dropIfExists('workflow_transitions');
        Schema::dropIfExists('workflow_items');
        Schema::dropIfExists('form_submissions');
        Schema::dropIfExists('form_fields');
        Schema::dropIfExists('dynamic_forms');
        Schema::dropIfExists('customer_import_rows');
        Schema::dropIfExists('customer_imports');
        Schema::dropIfExists('customers');
    }
};
