<?php

use Illuminate\Support\Facades\Route;

Route::view('/', 'suite', ['module' => 'dashboard'])->name('dashboard');
Route::view('/imports', 'suite', ['module' => 'imports'])->name('imports.index');
Route::view('/forms', 'suite', ['module' => 'forms'])->name('forms.index');
Route::view('/workflow', 'suite', ['module' => 'workflow'])->name('workflow.index');
Route::view('/filters', 'suite', ['module' => 'filters'])->name('filters.index');
Route::view('/notifications', 'suite', ['module' => 'notifications'])->name('notifications.index');
