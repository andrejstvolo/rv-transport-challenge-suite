<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class DirectoryUser extends Model
{
    protected $fillable = ['name', 'email', 'status', 'country'];
}
