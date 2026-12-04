# @ai-start: multi-stage Dockerfile for Laravel + Apache production container on AWS EC2
# Stage 1: Install production PHP dependencies with Composer
FROM composer:2 AS php_dependencies

WORKDIR /app

COPY composer.json composer.lock ./

RUN composer install \
    --no-dev \
    --no-scripts \
    --no-interaction \
    --prefer-dist \
    --optimize-autoloader


# Stage 2: Build Tailwind CSS v4 and Vite frontend assets with Node.js
FROM node:22-alpine AS frontend_assets

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY vite.config.js ./
COPY resources/ ./resources/
COPY public/ ./public/
# Include Laravel's pagination views so Tailwind CSS v4 scans their utility classes
COPY --from=php_dependencies /app/vendor/laravel/framework/src/Illuminate/Pagination/resources/views ./vendor/laravel/framework/src/Illuminate/Pagination/resources/views

RUN npm run build


# Stage 3: Production Apache + PHP runtime image
FROM php:8.4-apache

# Install system libraries and PHP extensions required by Laravel and MySQL
RUN apt-get update && apt-get install -y --no-install-recommends \
        libicu-dev \
        libonig-dev \
        libzip-dev \
        unzip \
    && docker-php-ext-install -j$(nproc) \
        intl \
        mbstring \
        opcache \
        pdo_mysql \
        zip \
    && a2enmod rewrite headers \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Configure Apache to serve Laravel from /var/www/html/public
COPY docker/apache/000-default.conf /etc/apache2/sites-available/000-default.conf

WORKDIR /var/www/html

# Copy application source, Composer vendor directory, and compiled Vite assets
COPY . .
COPY --from=php_dependencies /app/vendor ./vendor
COPY --from=frontend_assets /app/public/build ./public/build

# Discover installed Laravel packages and ensure storage directories are writable
RUN mkdir -p storage/framework/cache storage/framework/sessions storage/framework/views storage/logs bootstrap/cache \
    && php artisan package:discover --ansi \
    && chown -R www-data:www-data storage bootstrap/cache

# Copy container startup script
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["apache2-foreground"]
# @ai-end
