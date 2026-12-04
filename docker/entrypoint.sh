#!/bin/sh
# @ai-start: container entrypoint script to prepare Laravel storage and production caches
set -e

# Ensure Laravel writable directories exist and are owned by Apache's www-data user
mkdir -p /var/www/html/storage/framework/cache \
         /var/www/html/storage/framework/sessions \
         /var/www/html/storage/framework/views \
         /var/www/html/storage/logs \
         /var/www/html/bootstrap/cache

chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache

# Cache configuration, routes, and Blade views when running in production
if [ "${APP_ENV}" = "production" ]; then
    php artisan config:cache
    php artisan route:cache
    php artisan view:cache
fi

# Start the main container process (apache2-foreground)
exec "$@"
# @ai-end
