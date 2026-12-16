#!/bin/bash
set -euo pipefail

dnf update -y
dnf install -y nginx awscli

mkdir -p /var/www/servicedesk/releases /var/www/servicedesk/current
systemctl enable nginx
systemctl start nginx

cat > /etc/nginx/conf.d/servicedesk.conf <<'NGINX'
log_format servicedesk_json escape=json '{"time":"$time_iso8601","request_method":"$request_method","uri":"$uri","status":$status,"request_time":$request_time,"body_bytes_sent":$body_bytes_sent,"request_id":"$request_id"}';
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    root /var/www/servicedesk/current;
    index index.html;

    location / {
        try_files $uri $uri/ /index.html;
    }

    access_log /var/log/nginx/servicedesk-access.log servicedesk_json;
    error_log /var/log/nginx/servicedesk-error.log warn;
}
NGINX

nginx -t
systemctl reload nginx
