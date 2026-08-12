<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\Customer;
use App\Models\DirectoryUser;
use App\Models\DynamicForm;
use App\Models\FormField;
use App\Models\FormSubmission;
use App\Models\SavedFilter;
use App\Models\WorkflowItem;
use App\Models\WorkflowTransition;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Database\QueryException;
use Tests\TestCase;

class ChallengeSuiteTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
    }

    public function test_all_challenge_routes_render_successfully(): void
    {
        foreach (['/', '/imports', '/forms', '/workflow', '/filters', '/notifications'] as $route) {
            $this->get($route)->assertOk();
        }
    }

    public function test_seeders_make_each_challenge_immediately_reviewable(): void
    {
        $this->assertGreaterThan(0, Customer::count());
        $this->assertGreaterThan(0, DynamicForm::count());
        $this->assertGreaterThan(0, WorkflowItem::count());
        $this->assertGreaterThan(0, DirectoryUser::count());
        $this->assertGreaterThan(0, SavedFilter::count());
        $this->assertGreaterThan(0, AppNotification::count());
    }

    public function test_customer_email_is_enforced_as_unique(): void
    {
        Customer::create([
            'first_name' => 'First',
            'last_name' => 'Customer',
            'email' => 'unique@example.test',
            'birth_date' => '1990-01-01',
            'country' => 'Lithuania',
        ]);

        $this->expectException(QueryException::class);
        Customer::create([
            'first_name' => 'Second',
            'last_name' => 'Customer',
            'email' => 'unique@example.test',
            'birth_date' => '1992-01-01',
            'country' => 'Lithuania',
        ]);
    }

    public function test_dynamic_form_relationships_store_field_configuration_and_response_data(): void
    {
        $form = DynamicForm::create(['name' => 'Safety check', 'is_active' => true]);
        $field = FormField::create([
            'dynamic_form_id' => $form->id,
            'type' => 'select',
            'label' => 'Vehicle condition',
            'is_required' => true,
            'options' => ['Ready', 'Needs maintenance'],
            'sort_order' => 1,
        ]);
        $submission = FormSubmission::create([
            'dynamic_form_id' => $form->id,
            'response_data' => [(string) $field->id => 'Ready'],
            'submitted_by' => 'Test Driver',
            'submitted_at' => now(),
        ]);

        $this->assertSame(['Ready', 'Needs maintenance'], $form->fields()->first()->options);
        $this->assertSame('Ready', $submission->response_data[(string) $field->id]);
    }

    public function test_workflow_history_records_immutable_transition_values(): void
    {
        $item = WorkflowItem::create(['title' => 'Test approval', 'status' => 'draft']);
        $transition = WorkflowTransition::create([
            'workflow_item_id' => $item->id,
            'previous_status' => 'draft',
            'new_status' => 'pending_review',
            'actor' => 'Test Reviewer',
            'comment' => 'Ready for review.',
            'transitioned_at' => now(),
        ]);

        $this->assertSame('draft', $transition->previous_status);
        $this->assertSame('pending_review', $item->transitions()->first()->new_status);
        $this->assertSame('Ready for review.', $item->transitions()->first()->comment);
    }

    public function test_saved_filter_definition_and_notification_state_are_cast_to_useful_data_types(): void
    {
        $filter = SavedFilter::create([
            'name' => 'Active users',
            'definition' => ['logic' => 'and', 'rules' => [['field' => 'status', 'operator' => 'equals', 'value' => 'active']]],
        ]);
        $notification = AppNotification::create([
            'title' => 'Check',
            'message' => 'A notification for testing state casts.',
            'type' => 'information',
            'priority' => 'normal',
            'recipient' => 'test@example.test',
            'read_at' => now(),
        ]);

        $this->assertIsArray($filter->definition);
        $this->assertNotNull($notification->read_at);
    }
}
