<?php

namespace App\Providers;

use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // Livewire updates, Vite assets, and generated links consistently use the
        // configured public URL when the application is hosted behind a proxy.
        if ($rootUrl = config('app.url')) {
            URL::forceRootUrl($rootUrl);

            if (parse_url($rootUrl, PHP_URL_SCHEME) === 'https') {
                URL::forceScheme('https');
            }
        }
    }
}
