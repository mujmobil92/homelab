#!/usr/bin/env bash
cd /
# =====================================================================
#  backup-server - nightly backup of databases, web apps and config
#  Run by systemd timer (configs/systemd/backup-server.timer) at 03:30.
#  Keeps 7 days. Output: /var/backups/server/<date>/ (root only)
#  Every run verifies its archives and writes SHA256SUMS + BACKUP_COMPLETE.
# =====================================================================
set -euo pipefail
DEST="/var/backups/server"
KEEP_DAYS=7
DIR="$DEST/$(date +%F_%H%M)"
umask 077

exec 9>/run/lock/backup-server.lock
flock -n 9 || { echo "ERROR: another backup is running."; exit 1; }

mkdir -p "$DEST"
mkdir "$DIR"
trap 'echo "ERROR: backup not finished: $DIR" >&2' ERR
echo "Starting backup: $DIR"

echo "Databases..."
DATABASES=$(sudo -u postgres psql -X -tAc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname<>'postgres'")
while IFS= read -r db; do
    [ -n "$db" ] || continue
    echo "  $db"
    sudo -u postgres pg_dump -Fc --dbname="$db" > "$DIR/db-$db.dump"
done <<< "$DATABASES"

echo "Roles and grants..."
sudo -u postgres pg_dumpall --globals-only > "$DIR/db-globals.sql"

# Web apps without node_modules and without the apps' own backup folders
# (those are copies of data that is already backed up here - excluding them
#  saved ~18 GB over the 7-day retention).
echo "Web apps..."
tar -C /var/www \
    --exclude='node_modules' --exclude='./*/backups' \
    -czf "$DIR/www.tar.gz" .

echo "System configuration..."
CONFIG_PATHS=(
    etc/caddy etc/ssh etc/fstab etc/netplan
    etc/NetworkManager/system-connections etc/NetworkManager/conf.d etc/systemd/network
    etc/profile.d/server-login.sh etc/fail2ban etc/sudoers etc/sudoers.d
    etc/ufw etc/default/ufw etc/postgresql etc/sysctl.d etc/apt/apt.conf.d
    etc/systemd/system usr/local/sbin home/opsuser/.ssh/authorized_keys
)
for path in etc/sysctl.conf usr/local/bin/no-sftp; do
    [[ -e "/$path" ]] && CONFIG_PATHS+=("$path")
done
tar -C / -czf "$DIR/config.tar.gz" "${CONFIG_PATHS[@]}"

echo "Verifying archives..."
tar -tzf "$DIR/config.tar.gz" > /dev/null
tar -tzf "$DIR/www.tar.gz" > /dev/null
for dump in "$DIR"/db-*.dump; do pg_restore -l "$dump" > /dev/null; done

( cd "$DIR" && sha256sum -- *.dump *.sql *.tar.gz > SHA256SUMS )
date --iso-8601=seconds > "$DIR/BACKUP_COMPLETE"

echo "Removing old backups..."
find "$DEST" -mindepth 1 -maxdepth 1 -type d -name '????-??-??_????' -mtime +"$KEEP_DAYS" -exec rm -rf -- {} +

echo "BACKUP OK: $DIR ($(du -sh "$DIR" | cut -f1))"
