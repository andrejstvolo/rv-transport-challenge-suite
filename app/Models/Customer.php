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
