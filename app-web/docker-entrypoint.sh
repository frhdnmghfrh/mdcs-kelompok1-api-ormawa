#!/usr/bin/env bash
set -euo pipefail

PORT="${PORT:-10000}"

# Sesuaikan port Apache sesuai environment variable $PORT dari Render
sed -ri "s/^Listen [0-9]+/Listen ${PORT}/g" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:[0-9]+>/<VirtualHost *:${PORT}>/g" /etc/apache2/sites-available/000-default.conf

# Pastikan folder writable siap dan dimiliki www-data (session, cache, logs)
mkdir -p /var/www/html/writable/cache \
         /var/www/html/writable/logs \
         /var/www/html/writable/session \
         /var/www/html/writable/uploads \
         /var/www/html/writable/debugbar
chown -R www-data:www-data /var/www/html/writable
chmod -R 775 /var/www/html/writable

exec "$@"
