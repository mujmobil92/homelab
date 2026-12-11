#!/usr/bin/env bash
cd /
# =====================================================================
#  backup-server - nightly backup of databases, web apps, game worlds and config
#  Run by systemd timer (configs/systemd/backup-server.timer) at 03:30.
#  Keeps the last 7 days. Output: /var/backups/server/<date>/ (root only)
# =====================================================================
set -euo pipefail
DEST=/var/backups/server
KEEP_DAYS=7
DIR="$DEST/$(date +%F_%H%M)"
umask 077
mkdir -p "$DIR"

# 1) every application database separately (custom format, restore with pg_restore)
for db in $(sudo -u postgres psql -tAc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname<>'postgres'"); do
  sudo -u postgres pg_dump -Fc "$db" > "$DIR/db-$db.dump"
done
# 2) roles and permissions
sudo -u postgres pg_dumpall --globals-only > "$DIR/db-globals.sql"

# 3) web apps without node_modules (reinstallable with npm install)
tar -C /var/www --exclude='node_modules' -czf "$DIR/www.tar.gz" .

# 4) game worlds and server settings - not the games themselves (~20 MB)
tar -czf "$DIR/games.tar.gz" --ignore-failed-read \
  /var/games/pz-server/Zomboid/Saves \
  /var/games/pz-server/Zomboid/Server \
  /var/games/pz-server/Zomboid/db \
  /var/games/pz-server/Zomboid/mods \
  /var/games/pz-server/pz-server.config.js \
  /var/games/terraria/worlds \
  /var/games/terraria/server/serverconfig.txt \
  || echo "WARNING: game backup incomplete"

# 5) server configuration
tar -czf "$DIR/config.tar.gz" --ignore-failed-read \
  /etc/caddy /etc/ssh/sshd_config.d /etc/fstab /etc/fail2ban/jail.d \
  /etc/sudoers.d /etc/ufw /etc/systemd/system/ollama.service.d \
  /usr/local/sbin /usr/local/bin/no-sftp /usr/local/bin/pz-run.sh \
  /usr/local/bin/pz-start.sh /usr/local/bin/terraria-start.sh \
  /etc/systemd/system/pm2-*.service /etc/systemd/system/backup-server.* \
  2>/dev/null || true

# 6) rotation
find "$DEST" -mindepth 1 -maxdepth 1 -type d -mtime +"$KEEP_DAYS" -exec rm -rf {} +
echo "Backup done: $DIR ($(du -sh "$DIR" | cut -f1))"
