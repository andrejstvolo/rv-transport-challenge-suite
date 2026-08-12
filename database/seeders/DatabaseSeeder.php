<?php

namespace Database\Seeders;

use App\Models\AppNotification;
use App\Models\Customer;
use App\Models\DirectoryUser;
use App\Models\DynamicForm;
use App\Models\FormField;
use App\Models\FormSubmission;
use App\Models\SavedFilter;
use App\Models\User;
use App\Models\WorkflowItem;
use App\Models\WorkflowTransition;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        User::factory()->create([
            'name' => 'Demo Administrator',
            'email' => 'admin@example.test',
        ]);

        Customer::insert([
            ['first_name' => 'Lukas', 'last_name' => 'Petraitis', 'email' => 'lukas.petraitis@example.test', 'phone_number' => '+37060001111', 'birth_date' => '1988-05-14', 'country' => 'Lithuania', 'created_at' => now(), 'updated_at' => now()],
            ['first_name' => 'Inga', 'last_name' => 'Berg', 'email' => 'inga.berg@example.test', 'phone_number' => '+4790002222', 'birth_date' => '1992-09-08', 'country' => 'Norway', 'created_at' => now(), 'updated_at' => now()],
        ]);

        $directoryUsers = collect([
            ['name' => 'Austeja Jonaitė', 'email' => 'austeja.jonaite@example.test', 'status' => 'active', 'country' => 'Lithuania'],
            ['name' => 'Mantas Kazlauskas', 'email' => 'mantas.kazlauskas@example.test', 'status' => 'active', 'country' => 'Lithuania'],
            ['name' => 'Ingrid Olsen', 'email' => 'ingrid.olsen@example.test', 'status' => 'active', 'country' => 'Norway'],
            ['name' => 'Oskar Hansen', 'email' => 'oskar.hansen@example.test', 'status' => 'inactive', 'country' => 'Norway'],
            ['name' => 'Marta Nowak', 'email' => 'marta.nowak@example.test', 'status' => 'active', 'country' => 'Poland'],
            ['name' => 'Jakub Kowalski', 'email' => 'jakub.kowalski@example.test', 'status' => 'pending', 'country' => 'Poland'],
            ['name' => 'Klara Schmidt', 'email' => 'klara.schmidt@example.test', 'status' => 'active', 'country' => 'Germany'],
            ['name' => 'Erik Larsson', 'email' => 'erik.larsson@example.test', 'status' => 'inactive', 'country' => 'Sweden'],
        ]);
        $directoryUsers->each(fn (array $user) => DirectoryUser::create($user));

        $form = DynamicForm::create([
            'name' => 'Driver feedback',
            'description' => 'Collect operational feedback from drivers after a completed route.',
            'is_active' => true,
        ]);
        $fields = [
            ['type' => 'text', 'label' => 'Driver name', 'description' => 'Full name of the driver', 'is_required' => true, 'sort_order' => 1],
            ['type' => 'select', 'label' => 'Route quality', 'description' => 'Overall route assessment', 'is_required' => true, 'options' => ['Excellent', 'Good', 'Needs attention'], 'sort_order' => 2],
            ['type' => 'number', 'label' => 'Delay minutes', 'description' => 'Enter 0 if on time', 'is_required' => true, 'default_value' => ['value' => '0'], 'sort_order' => 3],
            ['type' => 'textarea', 'label' => 'Notes', 'description' => 'Optional operational notes', 'is_required' => false, 'sort_order' => 4],
            ['type' => 'checkbox', 'label' => 'Vehicle issue reported', 'description' => 'Tick if maintenance follow-up is required', 'is_required' => false, 'sort_order' => 5],
        ];
        foreach ($fields as $field) {
            FormField::create(array_merge($field, ['dynamic_form_id' => $form->id]));
        }
        $fieldIds = $form->fields()->pluck('id', 'label');
        FormSubmission::create([
            'dynamic_form_id' => $form->id,
            'response_data' => [
                (string) $fieldIds['Driver name'] => 'Mantas Kazlauskas',
                (string) $fieldIds['Route quality'] => 'Good',
                (string) $fieldIds['Delay minutes'] => '12',
                (string) $fieldIds['Notes'] => 'Short traffic delay near Kaunas.',
                (string) $fieldIds['Vehicle issue reported'] => false,
            ],
            'submitted_by' => 'Mantas Kazlauskas',
            'submitted_at' => now()->subHours(3),
        ]);

        $draft = WorkflowItem::create(['title' => 'New customer credit request', 'description' => 'Request to approve a €4,500 credit line for a new commercial customer.', 'status' => 'draft']);
        WorkflowTransition::create(['workflow_item_id' => $draft->id, 'previous_status' => 'created', 'new_status' => 'draft', 'actor' => 'Demo Administrator', 'comment' => 'Item created.', 'transitioned_at' => now()->subDays(1)]);

        $review = WorkflowItem::create(['title' => 'Carrier agreement renewal', 'description' => 'Renew the regional carrier service agreement for Q4.', 'status' => 'pending_review']);
        WorkflowTransition::create(['workflow_item_id' => $review->id, 'previous_status' => 'created', 'new_status' => 'draft', 'actor' => 'Demo Administrator', 'comment' => 'Item created.', 'transitioned_at' => now()->subDays(2)]);
        WorkflowTransition::create(['workflow_item_id' => $review->id, 'previous_status' => 'draft', 'new_status' => 'pending_review', 'actor' => 'Demo Administrator', 'comment' => 'Commercial terms ready for review.', 'transitioned_at' => now()->subDay()]);

        $approved = WorkflowItem::create(['title' => 'New route pricing matrix', 'description' => 'Approve the proposed rates for the Nordics route segment.', 'status' => 'approved']);
        WorkflowTransition::create(['workflow_item_id' => $approved->id, 'previous_status' => 'created', 'new_status' => 'draft', 'actor' => 'Demo Administrator', 'comment' => 'Item created.', 'transitioned_at' => now()->subDays(5)]);
        WorkflowTransition::create(['workflow_item_id' => $approved->id, 'previous_status' => 'draft', 'new_status' => 'pending_review', 'actor' => 'Demo Administrator', 'comment' => 'Pricing proposal submitted.', 'transitioned_at' => now()->subDays(4)]);
        WorkflowTransition::create(['workflow_item_id' => $approved->id, 'previous_status' => 'pending_review', 'new_status' => 'approved', 'actor' => 'Demo Administrator', 'comment' => 'Pricing falls within margin guardrails.', 'transitioned_at' => now()->subDays(3)]);

        $rejected = WorkflowItem::create(['title' => 'Weekend delivery exception', 'description' => 'Proposed exception for a non-standard weekend delivery.', 'status' => 'rejected']);
        WorkflowTransition::create(['workflow_item_id' => $rejected->id, 'previous_status' => 'created', 'new_status' => 'draft', 'actor' => 'Demo Administrator', 'comment' => 'Item created.', 'transitioned_at' => now()->subDays(2)]);
        WorkflowTransition::create(['workflow_item_id' => $rejected->id, 'previous_status' => 'draft', 'new_status' => 'pending_review', 'actor' => 'Demo Administrator', 'comment' => null, 'transitioned_at' => now()->subDay()]);
        WorkflowTransition::create(['workflow_item_id' => $rejected->id, 'previous_status' => 'pending_review', 'new_status' => 'rejected', 'actor' => 'Demo Administrator', 'comment' => 'Customer confirmation is missing.', 'transitioned_at' => now()->subHours(8)]);

        SavedFilter::create([
            'name' => 'Active Lithuanian users',
            'definition' => ['logic' => 'and', 'rules' => [
                ['field' => 'status', 'operator' => 'equals', 'value' => 'active'],
                ['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania'],
            ]],
            'created_by' => 'Demo Administrator',
        ]);
        SavedFilter::create([
            'name' => 'Nordic contacts or pending users',
            'definition' => ['logic' => 'or', 'rules' => [
                ['field' => 'country', 'operator' => 'equals', 'value' => 'Norway'],
                ['logic' => 'and', 'rules' => [
                    ['field' => 'status', 'operator' => 'equals', 'value' => 'pending'],
                    ['field' => 'email', 'operator' => 'contains', 'value' => 'example.test'],
                ]],
            ]],
            'created_by' => 'Demo Administrator',
        ]);

        AppNotification::create(['title' => 'New carrier agreement awaiting review', 'message' => 'The Q4 regional carrier agreement is ready for a commercial decision.', 'type' => 'warning', 'priority' => 'high', 'recipient' => 'austeja.jonaite@example.test']);
        AppNotification::create(['title' => 'Import completed successfully', 'message' => 'The latest customer import was processed. Please review skipped rows in the import history.', 'type' => 'success', 'priority' => 'normal', 'recipient' => 'mantas.kazlauskas@example.test', 'read_at' => Carbon::now()->subHour()]);
        AppNotification::create(['title' => 'Scheduled maintenance', 'message' => 'The internal reporting service has a planned maintenance window on Sunday at 02:00 UTC.', 'type' => 'information', 'priority' => 'low', 'recipient' => 'ingrid.olsen@example.test']);
        AppNotification::create(['title' => 'Missing customer confirmation', 'message' => 'A weekend delivery exception cannot move forward until the customer confirmation is attached.', 'type' => 'error', 'priority' => 'critical', 'recipient' => 'marta.nowak@example.test']);
    }
}
