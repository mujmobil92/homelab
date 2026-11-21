#!/usr/bin/env bash
# =====================================================================
#  collect-configs - copy server configs into the repo and sanitize them
#  Usage (from the repo root, on the server):
#     sudo bash scripts/collect-configs.sh
#  Needs scripts/sanitize.map (copy from sanitize.map.example, never commit it).
#  ALWAYS review the result (git diff) before committing.
# =====================================================================
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }
REPO=$(cd "$(dirname "$0")/.." && pwd)
MAP="$REPO/scripts/sanitize.map"
OWNER=${SUDO_USER:-root}
[ -f "$MAP" ] || { echo "Missing $MAP (copy sanitize.map.example and fill it in)"; exit 1; }

copy() {  # copy <source> <target-in-repo>
  [ -e "$1" ] || { echo "skip (not found): $1"; return; }
  mkdir -p "$(dirname "$REPO/$2")"
  cp "$1" "$REPO/$2"
  echo "copied: $1 -> $2"
}

copy /etc/caddy/Caddyfile                         configs/caddy/Caddyfile
copy /etc/ssh/sshd_config.d/10-hardening.conf     configs/ssh/10-hardening.conf
copy /etc/fail2ban/jail.d/sshd-strict.local       configs/fail2ban/sshd-strict.local
copy /etc/systemd/system/backup-server.service    configs/systemd/backup-server.service
copy /etc/systemd/system/backup-server.timer      configs/systemd/backup-server.timer
ufw status numbered > "$REPO/configs/ufw/ufw-rules.txt"
grep -E '^/var/www/.* /srv/sftp/' /etc/fstab > "$REPO/configs/fstab/sftp-bind.fstab" || true

FILES=$(find "$REPO/configs" -type f)

# 1) generic secrets, whatever the file
for f in $FILES; do
  sed -i -E \
    -e 's#(postgres(ql)?://[^:/@]+:)[^@]+@#\1REDACTED@#g' \
    -e 's#\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}#REDACTED_BCRYPT_HASH#g' \
    -e 's#((PASS(WORD)?|SECRET|TOKEN|API_?KEY)[A-Z_]*[[:space:]]*[=:][[:space:]]*).+#\1REDACTED#Ig' \
    -e 's#ssh-(ed25519|rsa) [A-Za-z0-9+/=]{20,}#ssh-\1 REDACTED_KEY#g' \
    "$f"
done

# 2) your own values from sanitize.map
while IFS= read -r line; do
  case "$line" in ''|\#*) continue;; esac
  real=$(printf '%s' "$line" | sed -E 's/[[:space:]]*(->|\t)[[:space:]]*.*$//')
  fake=$(printf '%s' "$line" | sed -E 's/^.*(->|\t)[[:space:]]*//')
  [ -n "$real" ] && [ -n "$fake" ] || continue
  esc=$(printf '%s' "$real" | sed 's/[.[\*^$/]/\\&/g')
  for f in $FILES; do sed -i "s/$esc/$fake/g" "$f"; done
done < "$MAP"

chown -R "$OWNER": "$REPO/configs"
echo
echo "Done. Now run: bash scripts/check-secrets.sh  and review: git diff"
