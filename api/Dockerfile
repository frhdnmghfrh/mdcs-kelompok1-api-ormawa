FROM php:8.2-apache

# Install dependensi sistem & ekstensi PHP yang dibutuhkan CI4 + PostgreSQL Neon + HTTPS outbound
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates \
        git \
        unzip \
        libpq-dev \
        libicu-dev \
        libonig-dev \
        libcurl4-openssl-dev \
    && update-ca-certificates \
    && docker-php-ext-install -j"$(nproc)" pgsql pdo_pgsql intl \
    && php -m | grep -qi '^pgsql$' \
    && php -m | grep -qi '^pdo_pgsql$' \
    && php -m | grep -qi '^intl$' \
    && php -m | grep -qi '^mbstring$' \
    && php -m | grep -qi '^curl$' \
    && php -m | grep -qi '^openssl$' \
    && rm -rf /var/lib/apt/lists/*

# Aktifkan Apache mod_rewrite & mod_headers
RUN a2enmod rewrite headers

# Arahkan DocumentRoot ke /var/www/html/public dengan AllowOverride All
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN printf '%s\n' \
    'ServerName localhost' \
    '<VirtualHost *:10000>' \
    '    DocumentRoot /var/www/html/public' \
    '    <Directory /var/www/html/public>' \
    '        Options -Indexes +FollowSymLinks' \
    '        AllowOverride All' \
    '        Require all granted' \
    '        DirectoryIndex index.php index.html' \
    '    </Directory>' \
    '    <Directory /var/www/html/public/docs>' \
    '        Options -Indexes +FollowSymLinks' \
    '        AllowOverride All' \
    '        Require all granted' \
    '        DirectoryIndex index.html' \
    '    </Directory>' \
    '    ErrorLog ${APACHE_LOG_DIR}/error.log' \
    '    CustomLog ${APACHE_LOG_DIR}/access.log combined' \
    '</VirtualHost>' \
    > /etc/apache2/sites-available/000-default.conf \
    && sed -ri 's/^Listen [0-9]+/Listen 10000/g' /etc/apache2/ports.conf

# Pasang Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Pasang dependensi PHP terlebih dahulu untuk memanfaatkan Docker layer cache
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-autoloader --no-interaction --prefer-dist

# Salin source code aplikasi
COPY . .

# Generate optimized autoloader SETELAH COPY . . agar semua class di app/ terbaca
RUN composer dump-autoload --optimize --no-dev

# Siapkan folder & izin writable SETELAH COPY . . untuk user Apache (www-data)
RUN mkdir -p /var/www/html/writable/cache /var/www/html/writable/logs /var/www/html/writable/session /var/www/html/writable/uploads /var/www/html/writable/debugbar \
    && chown -R www-data:www-data /var/www/html/writable \
    && chmod -R 775 /var/www/html/writable

# Salin entrypoint dinamis port Render & pastikan line-ending LF
COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN sed -i 's/\r$//' /usr/local/bin/docker-entrypoint.sh \
    && chmod +x /usr/local/bin/docker-entrypoint.sh

EXPOSE 10000

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["apache2-foreground"]
