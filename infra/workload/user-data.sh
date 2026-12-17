#!/bin/bash
set -Eeuo pipefail

BASE="/var/www/servicedesk"

# Install and start the web server first.
dnf install -y nginx awscli unzip

mkdir -p "$BASE/releases/bootstrap"

# Replace an empty current directory from an earlier bootstrap with a symlink.
if [[ -d "$BASE/current" && ! -L "$BASE/current" ]]; then
    if find "$BASE/current" -mindepth 1 -maxdepth 1 -print -quit | grep -q .; then
        echo "ERROR: $BASE/current is a non-empty directory; preserve/migrate its contents before replacing it." >&2
        exit 1
    fi
    rmdir "$BASE/current"
fi

if [[ ! -e "$BASE/current" && ! -L "$BASE/current" ]]; then
    ln -s "$BASE/releases/bootstrap" "$BASE/current"
fi

cat > /etc/nginx/conf.d/servicedesk.conf <<'NGINX'
log_format servicedesk_json escape=json '{"time":"$time_iso8601","request_method":"$request_method","uri":"$uri","status":$status,"request_time":$request_time,"body_bytes_sent":$body_bytes_sent,"request_id":"$request_id"}';

server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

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
systemctl enable --now nginx
systemctl is-active nginx

# Configure SSM after Nginx is running.
if ! rpm -q amazon-ssm-agent >/dev/null 2>&1; then
    dnf install -y https://s3.ap-south-1.amazonaws.com/amazon-ssm-ap-south-1/latest/linux_amd64/amazon-ssm-agent.rpm
fi

systemctl enable --now amazon-ssm-agent
systemctl is-active amazon-ssm-agent

echo "ServiceDesk EC2 initialization completed."
