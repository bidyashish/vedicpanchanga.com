#!/bin/bash

# VPS setup script for vedicpanchanga.com
# Provisions Python/FastAPI backend + Vite/React frontend behind Nginx.
# Tested on Ubuntu 22.04 / 24.04. Run:  sudo bash infra/setup-vps.sh

set -euo pipefail

echo "========================================="
echo "  Panchanga VPS Setup"
echo "========================================="
echo

# ── preflight ────────────────────────────────────────────────────────────────
if [ "$(id -u)" -ne 0 ]; then
    echo "Please run as root (use sudo bash infra/setup-vps.sh)" >&2
    exit 1
fi

APP_DIR="${APP_DIR:-/apps/panchanga}"
RUN_USER="${SUDO_USER:-ubuntu}"
RUN_GROUP="$(id -gn "$RUN_USER" 2>/dev/null || echo ubuntu)"

if [ ! -d "$APP_DIR/backend" ] || [ ! -d "$APP_DIR/frontend" ]; then
    echo "Expected $APP_DIR/{backend,frontend} - did you clone to the right path?" >&2
    echo "  sudo mkdir -p /apps && cd /apps" >&2
    echo "  sudo git clone https://github.com/bidyashish/vedicpanchanga.com panchanga" >&2
    exit 1
fi

if [ ! -d "$APP_DIR/backend/ephe" ]; then
    echo "WARNING: $APP_DIR/backend/ephe/ is missing - Swiss Ephemeris needs it." >&2
fi

if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    OS="${ID:-unknown}"
else
    echo "Cannot detect OS (missing /etc/os-release)" >&2
    exit 1
fi
echo "OS: $OS · service user: $RUN_USER:$RUN_GROUP · APP_DIR: $APP_DIR"
echo

# ── system packages ──────────────────────────────────────────────────────────
if [ "$OS" = "ubuntu" ] || [ "$OS" = "debian" ]; then
    echo "Installing system packages..."
    apt-get update
    apt-get install -y nginx python3 python3-pip python3-venv curl ufw git
    if ! command -v node >/dev/null 2>&1; then
        echo "Installing Node.js 20.x from NodeSource..."
        curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
        apt-get install -y nodejs
    fi
elif [ "$OS" = "freebsd" ]; then
    pkg install -y nginx python39 py39-pip curl node20 npm git
else
    echo "Unsupported OS: $OS" >&2
    exit 1
fi
echo "node:  $(node --version 2>/dev/null || echo 'missing')"
echo "npm:   $(npm --version 2>/dev/null || echo 'missing')"
echo

# ── backend ──────────────────────────────────────────────────────────────────
echo "1. Setting up Python backend..."
cd "$APP_DIR/backend"
if [ ! -d venv ]; then
    python3 -m venv venv
fi
# shellcheck disable=SC1091
source venv/bin/activate
pip install --upgrade pip >/dev/null
pip install -r requirements.txt
deactivate
chown -R "$RUN_USER:$RUN_GROUP" "$APP_DIR/backend/venv"

# Production CORS allowlist - only the public domain, no localhost. Frontend is
# served same-origin via Nginx so cross-origin XHR is impossible from the app
# itself; this lockdown blocks third-party sites from calling the API directly.
cat > "$APP_DIR/backend/.env" <<'EOF'
CORS_ORIGINS=https://vedicpanchanga.com,https://www.vedicpanchanga.com
EOF
chown "$RUN_USER:$RUN_GROUP" "$APP_DIR/backend/.env"
chmod 640 "$APP_DIR/backend/.env"

# Server-side secrets live in .env.local (gitignored, loaded on top of .env).
# This file is created once and never rewritten by later deploys. A fresh
# SESSION_SECRET turns the accounts feature on (sign-in, saved charts); add
# GOOGLE_CLIENT_ID / STRIPE_* / RESEND_API_KEY / CLOUDFLARE_* by hand - see backend/.env.example.
ENV_LOCAL="$APP_DIR/backend/.env.local"
if [ ! -f "$ENV_LOCAL" ]; then
    SESSION_SECRET="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')"
    cat > "$ENV_LOCAL" <<EOF
# Server-side secrets. Not in git; setup-vps.sh never overwrites this file.
# Delete the SESSION_SECRET line to switch accounts off entirely.
SESSION_SECRET=$SESSION_SECRET
PUBLIC_URL=https://vedicpanchanga.com
# GOOGLE_CLIENT_ID=
# STRIPE_SECRET_KEY=
# STRIPE_WEBHOOK_SECRET=
# STRIPE_PRICE_MONTHLY=
# STRIPE_PRICE_YEARLY=
# RESEND_API_KEY= MAIL_FROM=Vedic Panchanga <no-reply@vedicpanchanga.com>
# CLOUDFLARE_ACCOUNT_ID= CLOUDFLARE_API_TOKEN= D1_DATABASE_ID=
EOF
    echo "  Created $ENV_LOCAL with a new SESSION_SECRET"
fi
chown "$RUN_USER:$RUN_GROUP" "$ENV_LOCAL"
chmod 600 "$ENV_LOCAL"

# SQLite database for accounts / saved charts (DATABASE_PATH default).
install -d -o "$RUN_USER" -g "$RUN_GROUP" -m 0750 "$APP_DIR/backend/data"

cat > /etc/systemd/system/panchanga-backend.service <<EOF
[Unit]
Description=Panchanga Backend API (FastAPI on :8001)
After=network.target

[Service]
Type=simple
User=$RUN_USER
Group=$RUN_GROUP
WorkingDirectory=$APP_DIR/backend
Environment=PATH=$APP_DIR/backend/venv/bin:/usr/bin:/bin
# Two workers so one CPU-bound request (PDF render, muhurta scan) cannot
# starve quick panchang/chart requests behind the GIL of a single process.
# Calculation endpoints are stateless and per-process caches are independent;
# the accounts store is SQLite in WAL mode with a 10 s busy timeout, which is
# safe for a handful of workers on one box. Raise alongside vCPU count.
ExecStart=$APP_DIR/backend/venv/bin/uvicorn server:app --host 127.0.0.1 --port 8001 --workers 2
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Off-box replica of the accounts database: every 15 minutes push the local
# SQLite file to Cloudflare D1 (CLOUDFLARE_ACCOUNT_ID / CLOUDFLARE_API_TOKEN /
# D1_DATABASE_ID in .env.local; a no-op until they are set). The API only ever
# reads the local file. See `python -m accounts.backup --help`.
cat > /etc/systemd/system/panchanga-backup.service <<EOF
[Unit]
Description=Panchanga accounts DB mirror (local SQLite -> Cloudflare D1)
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
User=$RUN_USER
Group=$RUN_GROUP
WorkingDirectory=$APP_DIR/backend
ExecStart=$APP_DIR/backend/venv/bin/python -m accounts.backup sync
EOF

cat > /etc/systemd/system/panchanga-backup.timer <<EOF
[Unit]
Description=Panchanga accounts DB mirror to D1 every 15 minutes

[Timer]
OnCalendar=*:0/15
RandomizedDelaySec=60
Persistent=true

[Install]
WantedBy=timers.target
EOF

# ── frontend ─────────────────────────────────────────────────────────────────
echo
echo "2. Building Vite + React frontend..."
cd "$APP_DIR/frontend"

# Write production env so Vite bakes it in. Empty VITE_BACKEND_URL means the
# browser calls /api on the same origin (proxied by Nginx below).
cat > .env.production <<'EOF'
VITE_BACKEND_URL=""
EOF

# Run install/build as the service user so ~/.npm and node_modules aren't root-owned
sudo -u "$RUN_USER" -H bash -c "cd '$APP_DIR/frontend' && npm install && npm run build"

# ── nginx ────────────────────────────────────────────────────────────────────
echo
echo "3. Configuring Nginx..."

# TLS via Cloudflare Origin Cert (free, 15-year, no rate limits, no auto-renew).
# Generate in Cloudflare → SSL/TLS → Origin Server → Create Certificate, then:
#   sudo mkdir -p /etc/ssl/cloudflare
#   sudo nano /etc/ssl/cloudflare/origin.pem    (paste certificate)
#   sudo nano /etc/ssl/cloudflare/origin.key    (paste private key)
#   sudo chmod 600 /etc/ssl/cloudflare/origin.key
#   sudo bash infra/setup-vps.sh                (re-run; this script is idempotent)
# Cloudflare → SSL/TLS → Overview → Full (strict).
CF_CERT="/etc/ssl/cloudflare/origin.pem"
CF_KEY="/etc/ssl/cloudflare/origin.key"

if [ -f "$CF_CERT" ] && [ -f "$CF_KEY" ]; then
    TLS_ENABLED=1
    echo "  Cloudflare Origin Cert found - Nginx will serve HTTPS on :443"
else
    TLS_ENABLED=0
    cat <<'WARN'

  ⚠️  No Cloudflare Origin Cert found at /etc/ssl/cloudflare/origin.{pem,key}
      Nginx will be configured for HTTP-only on port 80. To enable HTTPS:
        1. Cloudflare → SSL/TLS → Origin Server → Create Certificate (15 years)
        2. Paste the cert + key into /etc/ssl/cloudflare/origin.{pem,key}
        3. Re-run this script (sudo bash infra/setup-vps.sh)
      Until then, set Cloudflare SSL/TLS mode to "Flexible" so the site loads.

WARN
fi

# ── nginx logging ────────────────────────────────────────────────────────────
install -d -o root -g adm -m 0750 /var/log/nginx/vedicpanchanga
touch /var/log/nginx/vedicpanchanga/access.log /var/log/nginx/vedicpanchanga/error.log
chown www-data:adm /var/log/nginx/vedicpanchanga/*.log
chmod 0640 /var/log/nginx/vedicpanchanga/*.log

cat > /etc/nginx/conf.d/vedicpanchanga-logging.conf <<'EOF'
map "$http_authorization$http_x_api_key" $api_key_present {
    default 1;
    ""      0;
}

log_format security escape=json '{'
    '"time":"$time_iso8601",'
    '"msec":$msec,'
    '"request_id":"$request_id",'
    '"client_ip":"$remote_addr",'
    '"edge_ip":"$realip_remote_addr",'
    '"x_forwarded_for":"$http_x_forwarded_for",'
    '"cf_ray":"$http_cf_ray",'
    '"cf_country":"$http_cf_ipcountry",'
    '"scheme":"$scheme",'
    '"host":"$host",'
    '"server_name":"$server_name",'
    '"server_port":"$server_port",'
    '"method":"$request_method",'
    '"uri":"$request_uri",'
    '"protocol":"$server_protocol",'
    '"status":$status,'
    '"request_length":$request_length,'
    '"bytes_sent":$bytes_sent,'
    '"body_bytes_sent":$body_bytes_sent,'
    '"request_time":$request_time,'
    '"upstream_addr":"$upstream_addr",'
    '"upstream_status":"$upstream_status",'
    '"upstream_response_time":"$upstream_response_time",'
    '"api_key_present":$api_key_present,'
    '"referer":"$http_referer",'
    '"user_agent":"$http_user_agent",'
    '"tls_protocol":"$ssl_protocol",'
    '"tls_cipher":"$ssl_cipher",'
    '"connection":$connection,'
    '"connection_requests":$connection_requests'
'}';
EOF

cat > /etc/logrotate.d/vedicpanchanga-nginx <<'EOF'
/var/log/nginx/vedicpanchanga/*.log {
    daily
    missingok
    rotate 365
    dateext
    compress
    delaycompress
    notifempty
    create 0640 www-data adm
    sharedscripts
    postrotate
        invoke-rc.d nginx rotate >/dev/null 2>&1
    endscript
}
EOF

if [ "$TLS_ENABLED" = "1" ]; then
cat > /etc/nginx/sites-available/vedicpanchanga <<EOF
# Serve markdown to agents that request it (Accept: text/markdown).
map \$http_accept \$serve_markdown {
    default        0;
    ~text/markdown  1;
}

# Redirect plain HTTP to HTTPS (Cloudflare honours this on the edge too).
server {
    listen 80;
    listen [::]:80;
    server_name vedicpanchanga.com www.vedicpanchanga.com;
    access_log /var/log/nginx/vedicpanchanga/access.log security;
    error_log  /var/log/nginx/vedicpanchanga/error.log warn;
    return 301 https://\$host\$request_uri;
}

# Public site over TLS.
server {
    listen 443 ssl;
    listen [::]:443 ssl;
    http2 on;
    server_name vedicpanchanga.com www.vedicpanchanga.com;
    access_log /var/log/nginx/vedicpanchanga/access.log security;
    error_log  /var/log/nginx/vedicpanchanga/error.log warn;

    ssl_certificate     $CF_CERT;
    ssl_certificate_key $CF_KEY;
    ssl_protocols       TLSv1.2 TLSv1.3;
    ssl_ciphers         HIGH:!aNULL:!MD5:!3DES;
    ssl_ecdh_curve      X25519:prime256v1:secp384r1;
    ssl_prefer_server_ciphers on;
    ssl_session_cache   shared:SSL:10m;
    ssl_session_timeout 1d;

    # Cloudflare-aware client IP (adjust trusted CIDRs if you proxy elsewhere).
    set_real_ip_from 173.245.48.0/20;
    set_real_ip_from 103.21.244.0/22;
    set_real_ip_from 103.22.200.0/22;
    set_real_ip_from 103.31.4.0/22;
    set_real_ip_from 141.101.64.0/18;
    set_real_ip_from 108.162.192.0/18;
    set_real_ip_from 190.93.240.0/20;
    set_real_ip_from 188.114.96.0/20;
    set_real_ip_from 197.234.240.0/22;
    set_real_ip_from 198.41.128.0/17;
    set_real_ip_from 162.158.0.0/15;
    set_real_ip_from 104.16.0.0/13;
    set_real_ip_from 104.24.0.0/14;
    set_real_ip_from 172.64.0.0/13;
    set_real_ip_from 131.0.72.0/22;
    real_ip_header CF-Connecting-IP;

    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Link "</.well-known/api-catalog>; rel=\"api-catalog\", </sitemap.xml>; rel=\"describedby\"" always;

    gzip on;
    gzip_vary on;
    gzip_proxied any;
    gzip_comp_level 5;
    gzip_min_length 256;
    gzip_types text/plain text/css text/javascript application/javascript application/json image/svg+xml application/xml;

    root $APP_DIR/frontend/dist;
    index index.html;

    location = /.well-known/api-catalog {
        default_type application/json;
        expires 1d;
    }

    location /assets/ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files \$uri =404;
    }

    location ~* \.(png|jpg|jpeg|gif|ico|svg|webp)$ {
        expires 30d;
        add_header Cache-Control "public";
        try_files \$uri =404;
    }

    location = /robots.txt {
        expires 7d;
    }

    location = /sitemap.xml {
        expires 1d;
    }

    location = /index.html {
        add_header Cache-Control "no-store, must-revalidate";
    }

    location / {
        if (\$serve_markdown) {
            rewrite ^ /index.md last;
        }
        try_files \$uri \$uri.html \$uri/ /index.html;
    }

    location = /index.md {
        internal;
        default_type text/markdown;
        add_header Content-Type "text/markdown; charset=utf-8" always;
        add_header X-Markdown-Tokens "430" always;
    }

    # App health endpoint - proxied to the FastAPI backend's /api/health.
    location = /health {
        proxy_pass http://127.0.0.1:8001/api/health;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Request-ID \$request_id;
    }

    # Grafana monitoring UI under /grafana/ (binds 127.0.0.1:3002 with
    # root_url=.../grafana/ + serve_from_sub_path). Pass the prefix through
    # intact: no trailing slash on proxy_pass, no proxy_redirect.
    location /grafana/ {
        proxy_pass http://127.0.0.1:3002;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
    }

    location /api/ {
        # valid_referers none server_names *.vedicpanchanga.com vedicpanchanga.com;
        # if (\$invalid_referer) {
        #     return 403;
        # }

        proxy_pass http://127.0.0.1:8001/api/;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Request-ID \$request_id;
        proxy_set_header CF-IPCountry \$http_cf_ipcountry;
        proxy_set_header CF-IPCity \$http_cf_ipcity;
        proxy_set_header CF-IPRegion \$http_cf_ipregion;
        proxy_set_header CF-IPLatitude \$http_cf_iplatitude;
        proxy_set_header CF-IPLongitude \$http_cf_iplongitude;
    }
}

# Direct-IP probes get dropped (port 80 and 443).
server {
    listen 80  default_server;
    listen 443 ssl default_server;
    ssl_certificate     $CF_CERT;
    ssl_certificate_key $CF_KEY;
    server_name _;
    access_log /var/log/nginx/vedicpanchanga/access.log security;
    error_log  /var/log/nginx/vedicpanchanga/error.log warn;
    return 444;
}
EOF
else
cat > /etc/nginx/sites-available/vedicpanchanga <<EOF
map \$http_accept \$serve_markdown {
    default        0;
    ~text/markdown  1;
}

server {
    listen 80;
    server_name vedicpanchanga.com www.vedicpanchanga.com;
    access_log /var/log/nginx/vedicpanchanga/access.log security;
    error_log  /var/log/nginx/vedicpanchanga/error.log warn;

    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;
    add_header Link "</.well-known/api-catalog>; rel=\"api-catalog\", </sitemap.xml>; rel=\"describedby\"" always;

    gzip on;
    gzip_vary on;
    gzip_proxied any;
    gzip_comp_level 5;
    gzip_min_length 256;
    gzip_types text/plain text/css text/javascript application/javascript application/json image/svg+xml application/xml;

    root $APP_DIR/frontend/dist;
    index index.html;

    location = /.well-known/api-catalog {
        default_type application/json;
        expires 1d;
    }

    location /assets/ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files \$uri =404;
    }

    location ~* \.(png|jpg|jpeg|gif|ico|svg|webp)$ {
        expires 30d;
        add_header Cache-Control "public";
        try_files \$uri =404;
    }

    location = /robots.txt {
        expires 7d;
    }

    location = /sitemap.xml {
        expires 1d;
    }

    location = /index.html {
        add_header Cache-Control "no-store, must-revalidate";
    }

    location / {
        if (\$serve_markdown) {
            rewrite ^ /index.md last;
        }
        try_files \$uri \$uri.html \$uri/ /index.html;
    }

    location = /index.md {
        internal;
        default_type text/markdown;
        add_header Content-Type "text/markdown; charset=utf-8" always;
        add_header X-Markdown-Tokens "430" always;
    }

    # App health endpoint - proxied to the FastAPI backend's /api/health.
    location = /health {
        proxy_pass http://127.0.0.1:8001/api/health;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Request-ID \$request_id;
    }

    # Grafana monitoring UI, reverse-proxied under /grafana/. Grafana binds to
    # 127.0.0.1:3002 (see infra/grafana/install.sh) with root_url=.../grafana/ +
    # serve_from_sub_path, so the /grafana/ prefix must be passed through intact
    # (no trailing slash on proxy_pass, no proxy_redirect). The app's own health
    # JSON is at /api/health (also exposed at /health above).
    location /grafana/ {
        proxy_pass http://127.0.0.1:3002;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
    }

    location /api/ {
        # valid_referers none server_names *.vedicpanchanga.com vedicpanchanga.com;
        # if (\$invalid_referer) {
        #     return 403;
        # }

        proxy_pass http://127.0.0.1:8001/api/;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_set_header X-Request-ID \$request_id;
        proxy_set_header CF-IPCountry \$http_cf_ipcountry;
        proxy_set_header CF-IPCity \$http_cf_ipcity;
        proxy_set_header CF-IPRegion \$http_cf_ipregion;
        proxy_set_header CF-IPLatitude \$http_cf_iplatitude;
        proxy_set_header CF-IPLongitude \$http_cf_iplongitude;
    }
}

server {
    listen 80 default_server;
    server_name _;
    access_log /var/log/nginx/vedicpanchanga/access.log security;
    error_log  /var/log/nginx/vedicpanchanga/error.log warn;
    return 444;
}
EOF
fi

ln -sf /etc/nginx/sites-available/vedicpanchanga /etc/nginx/sites-enabled/
rm -f /etc/nginx/sites-enabled/default
nginx -t

# ── firewall ─────────────────────────────────────────────────────────────────
echo
echo "4. Firewall (UFW)..."
ufw allow 22/tcp  comment 'SSH'   >/dev/null
ufw allow 80/tcp  comment 'HTTP'  >/dev/null
ufw allow 443/tcp comment 'HTTPS' >/dev/null
# Monitoring (see infra/README.md). Exporters bind to 127.0.0.1 and Grafana is
# reached via the /grafana/ Nginx proxy above, so NONE of these ports are exposed
# publicly. Drop any legacy public allows left by earlier setups.
for mon_port in 3002 9090 9100 9115; do
    ufw delete allow "$mon_port"/tcp >/dev/null 2>&1 || true
done
# For direct access from a trusted admin IP instead, uncomment and set the IP:
#   ufw allow from <ADMIN_IP> to any port 3002 proto tcp comment 'Grafana (admin)'
#   ufw allow from <ADMIN_IP> to any port 9090 proto tcp comment 'Prometheus (admin)'
# Backend must never be directly reachable.
ufw deny 8000 comment 'Block direct backend (legacy)' >/dev/null
ufw deny 8001 comment 'Block direct backend'          >/dev/null
ufw --force enable

# ── services ─────────────────────────────────────────────────────────────────
echo
echo "5. Starting services..."
systemctl daemon-reload
systemctl enable panchanga-backend nginx
systemctl restart panchanga-backend nginx
systemctl enable --now panchanga-backup.timer

echo
echo "========================================="
echo "  ✅ Setup complete"
echo "========================================="
echo
systemctl status panchanga-backend --no-pager -l | head -10
echo
echo "Ports:  Frontend 80/443 (Nginx static files)  ·  Backend 127.0.0.1:8001"
echo
if [ "$TLS_ENABLED" = "1" ]; then
echo "Next steps:"
echo "  1. Cloudflare → SSL/TLS → Overview → set mode to 'Full (strict)'"
echo "  2. Install monitoring (optional):  sudo bash $APP_DIR/infra/grafana/install.sh"
echo "     Grafana is then served at https://vedicpanchanga.com/grafana/ (ports stay localhost-only)"
else
echo "Next steps:"
echo "  1. Cloudflare DNS: A record vedicpanchanga.com → this server IP (proxied)"
echo "  2. Cloudflare → SSL/TLS → Origin Server → Create Certificate (15 years)"
echo "  3. Paste cert + key into /etc/ssl/cloudflare/origin.{pem,key}"
echo "       sudo mkdir -p /etc/ssl/cloudflare"
echo "       sudo nano  /etc/ssl/cloudflare/origin.pem    # paste certificate"
echo "       sudo nano  /etc/ssl/cloudflare/origin.key    # paste private key"
echo "       sudo chmod 600 /etc/ssl/cloudflare/origin.key"
echo "  4. Re-run this script:  sudo bash $APP_DIR/infra/setup-vps.sh"
echo "  5. Cloudflare → SSL/TLS → Overview → set mode to 'Full (strict)'"
echo "  6. (Meanwhile) Cloudflare SSL/TLS mode 'Flexible' brings the site up immediately."
fi
echo
if systemctl is-active --quiet grafana-server 2>/dev/null; then
    echo "Grafana:  https://vedicpanchanga.com/grafana/  (proxied; binds 127.0.0.1:3002)"
    echo "  App Monitoring dashboard:  https://vedicpanchanga.com/grafana/d/apps-mon/application-monitoring"
    echo
fi
echo "Useful commands:"
echo "  sudo journalctl -u panchanga-backend -f      # backend logs"
echo "  sudo systemctl restart panchanga-backend     # restart backend"
echo "  sudo systemctl start panchanga-backup        # push the DB to D1 now"
echo "  sudo nano $APP_DIR/backend/.env.local         # Google / Stripe / Resend / D1 keys"
echo "  bash $APP_DIR/infra/auto-update-cron.sh       # rebuild & redeploy"
echo