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
use Illuminate\Http\UploadedFile;
use Livewire\Livewire;
use Tests\TestCase;

class InteractiveWorkflowsTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
    }

    public function test_customer_import_preview_validates_rows_and_imports_only_valid_customers(): void
    {
        $csv = implode("\n", [
            'first_name,last_name,email,phone_number,birth_date,country',
            'Tomas,Importas,tomas.importas@example.test,+37060000111,1990-02-10,Lithuania',
            'Future,Date,future.date@example.test,,2035-02-10,Lithuania',
            'Missing,Country,missing.country@example.test,,1991-02-10,',
        ]);

        Livewire::test('customer-import-manager')
            ->set('csv', UploadedFile::fake()->createWithContent('customers.csv', $csv))
            ->call('preview')
            ->assertSet('activeImportId', 1)
            ->assertSet('previewRows.0.is_valid', true)
            ->assertSet('previewRows.1.is_valid', false)
            ->call('importValidRows');

        $this->assertDatabaseHas('customers', ['email' => 'tomas.importas@example.test']);
        $this->assertDatabaseMissing('customers', ['email' => 'future.date@example.test']);
        $this->assertDatabaseHas('customer_imports', ['id' => 1, 'status' => 'completed', 'imported_rows' => 1, 'failed_rows' => 2]);
    }

    public function test_form_builder_creates_form_field_and_editable_submission(): void
    {
        $builder = Livewire::test('form-builder')
            ->set('newFormName', 'Vehicle inspection')
            ->set('newFormDescription', 'Pre-route safety check')
            ->call('createForm');

        $form = DynamicForm::where('name', 'Vehicle inspection')->firstOrFail();

        $builder
            ->set('fieldLabel', 'Vehicle registration')
            ->set('fieldType', 'text')
            ->set('fieldRequired', true)
            ->call('addField');

        $field = FormField::where('dynamic_form_id', $form->id)->where('label', 'Vehicle registration')->firstOrFail();

        $builder
            ->set('response.'.$field->id, 'ABC 123')
            ->call('submitResponse');

        $submission = FormSubmission::where('dynamic_form_id', $form->id)->latest('id')->firstOrFail();
        $this->assertSame('ABC 123', $submission->response_data[(string) $field->id]);

        $builder
            ->call('editSubmission', $submission->id)
            ->set('response.'.$field->id, 'XYZ 987')
            ->call('submitResponse');

        $this->assertSame('XYZ 987', $submission->fresh()->response_data[(string) $field->id]);
    }

    public function test_workflow_enforces_transitions_and_records_history(): void
    {
        $item = WorkflowItem::create(['title' => 'Manual workflow test', 'status' => 'draft']);

        Livewire::test('workflow-board')
            ->set('comments.'.$item->id, 'Ready for reviewer.')
            ->call('transitionItem', $item->id, 'pending_review');

        $this->assertDatabaseHas('workflow_items', ['id' => $item->id, 'status' => 'pending_review']);
        $this->assertDatabaseHas('workflow_transitions', [
            'workflow_item_id' => $item->id,
            'previous_status' => 'draft',
            'new_status' => 'pending_review',
            'comment' => 'Ready for reviewer.',
        ]);

        Livewire::test('workflow-board')
            ->call('transitionItem', $item->id, 'archived')
            ->assertHasErrors('transition');

        $this->assertDatabaseMissing('workflow_transitions', ['workflow_item_id' => $item->id, 'new_status' => 'archived']);
    }

    public function test_saved_filter_is_built_saved_loaded_and_executed(): void
    {
        DirectoryUser::create(['name' => 'Filter Test', 'email' => 'filter.test@example.test', 'status' => 'active', 'country' => 'Lithuania']);

        $component = Livewire::test('filter-manager')
            ->set('filterName', 'Active Lithuania only')
            ->set('rootLogic', 'and')
            ->set('rules', [
                ['field' => 'status', 'operator' => 'equals', 'value' => 'active'],
                ['field' => 'country', 'operator' => 'equals', 'value' => 'Lithuania'],
            ])
            ->set('nestedEnabled', false)
            ->call('saveFilter');

        $filter = SavedFilter::where('name', 'Active Lithuania only')->firstOrFail();
        $component->call('loadFilter', $filter->id);

        $this->assertSame('Active Lithuania only', $filter->name);
        $this->assertDatabaseHas('saved_filters', ['id' => $filter->id]);
        $component->assertSet('results.0.status', 'active');
    }

    public function test_notification_center_creates_marks_archives_and_deletes_notification(): void
    {
        $recipient = DirectoryUser::firstOrFail();

        Livewire::test('notification-center')
            ->set('title', 'Interactive notification test')
            ->set('message', 'This notification was created through the Livewire workflow test.')
            ->set('type', 'warning')
            ->set('priority', 'high')
            ->set('recipientMode', 'one')
            ->set('recipientInput', $recipient->email)
            ->call('createNotification');

        $notification = AppNotification::where('title', 'Interactive notification test')->firstOrFail();
        $this->assertDatabaseHas('app_notifications', ['id' => $notification->id, 'recipient' => $recipient->email, 'read_at' => null]);

        Livewire::test('notification-center')
            ->call('markRead', $notification->id);
        $this->assertNotNull($notification->fresh()->read_at);

        Livewire::test('notification-center')
            ->call('archive', $notification->id);
        $this->assertNotNull($notification->fresh()->archived_at);

        Livewire::test('notification-center')
            ->call('delete', $notification->id);
        $this->assertDatabaseMissing('app_notifications', ['id' => $notification->id]);
    }
}
