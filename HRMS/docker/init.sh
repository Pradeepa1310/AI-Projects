#!/bin/bash
set -e
set -o pipefail

cd /home/frappe

# Use the working Python package mirror
export UV_DEFAULT_INDEX="https://pypi.tuna.tsinghua.edu.cn/simple"
export PIP_INDEX_URL="https://pypi.tuna.tsinghua.edu.cn/simple"

# Add Node.js to PATH
export PATH="${NVM_DIR}/versions/node/v${NODE_VERSION_DEVELOP}/bin/:${PATH}"

# Start an existing complete bench
if [ -f "frappe-bench/Procfile" ] && [ -d "frappe-bench/apps/frappe" ]; then
    echo "Existing Frappe bench found. Starting..."
    cd frappe-bench
    sed -i 's|^web:.*|web: bench --site hrms.localhost serve --host 0.0.0.0 --port 8000|' Procfile
    exec bench start
fi

# Preserve an incomplete bench before creating a fresh one
if [ -d "frappe-bench" ]; then
    BACKUP="frappe-bench.failed-backup-$(date +%Y%m%d-%H%M%S)"
    echo "Incomplete bench found. Preserving it as $BACKUP"
    mv frappe-bench "$BACKUP"
fi

echo "Creating a new Frappe bench..."

bench init --skip-redis-config-generation frappe-bench

cd frappe-bench

echo "Configuring database and Redis..."

bench set-mariadb-host mariadb
bench set-redis-cache-host redis://redis:6379
bench set-redis-queue-host redis://redis:6379
bench set-redis-socketio-host redis://redis:6379

sed -i '/redis/d' ./Procfile
sed -i '/watch/d' ./Procfile

echo "Downloading ERPNext and HRMS..."

bench get-app erpnext
bench get-app hrms

echo "Creating HRMS site..."

bench new-site hrms.localhost \
    --mariadb-root-password "$MARIADB_ROOT_PASSWORD" \
    --admin-password "$ADMIN_PASSWORD" \
    --no-mariadb-socket

echo "Installing HRMS..."

bench --site hrms.localhost install-app hrms
bench --site hrms.localhost set-config developer_mode 1
bench --site hrms.localhost enable-scheduler
bench --site hrms.localhost clear-cache
bench use hrms.localhost

echo "HRMS initialization completed successfully."

bench start
