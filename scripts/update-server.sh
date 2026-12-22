#!/usr/bin/env bash
cd /
# =====================================================================
#  update-server - safe manual update routine
#  Usage: sudo update-server
#  1. backup  2. apt upgrade  3. cleanup  4. health check  5. reboot hint
#  (Security patches are also installed automatically by unattended-upgrades.)
# =====================================================================
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo: sudo update-server"; exit 1; }
LOG=/var/log/update-server.log
exec > >(tee -a "$LOG") 2>&1
echo "===== $(date '+%F %T') update-server ====="

echo "[1/5] Backup before update"
/usr/local/sbin/backup-server

echo "[2/5] Updating package lists and packages"
apt-get update
# keep local versions of changed config files instead of asking interactively
DEBIAN_FRONTEND=noninteractive apt-get -y \
  -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" upgrade

echo "[3/5] Removing unused packages"
apt-get -y autoremove --purge

echo "[4/5] Health check"
/usr/local/sbin/check-server | grep -E 'POZOR|CHYBA|SUMMARY|SOUHRN' || true

echo "[5/5] Reboot needed?"
if [ -f /var/run/reboot-required ]; then
  echo "YES - reboot when convenient: sudo reboot"
else
  echo "No reboot needed."
fi
