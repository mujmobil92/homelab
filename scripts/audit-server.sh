#!/usr/bin/env bash
# =====================================================================
#  audit-server - read-only inventory of everything on the server
#  Usage: sudo audit-server   ->  ~/audit-YYYY-MM-DD.txt (home of the sudo user)
#  Prints SSH key fingerprints and app names only - never .env contents.
# =====================================================================
cd /
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo: sudo audit-server"; exit 1; }

U="${SUDO_USER:-root}"
H=$(getent passwd "$U" | cut -d: -f6)
OUT="$H/audit-$(date +%F).txt"

sec() { printf '\n\n==================== %s ====================\n' "$1"; }
run() { printf '\n$ %s\n' "$*"; bash -c "$*" 2>&1 || true; }

{
echo "SERVER AUDIT  $(date '+%F %T')  host: $(hostname)"

sec "1. SYSTEM"
run "hostnamectl | grep -E 'Operating|Kernel'"
run "uptime"
run "free -h"
run "df -h -x tmpfs -x devtmpfs -x squashfs -x overlay"

sec "2. USERS (UID >= 1000) AND GROUPS"
run "awk -F: '\$3>=1000 && \$3<65534 {print \$1, \"uid=\"\$3, \"home=\"\$6, \"shell=\"\$7}' /etc/passwd"
run "getent group sudo sftponly"
run "ls -la /etc/sudoers.d"
run "last -n 25 2>/dev/null | head -n 30"

sec "3. SSH KEYS (fingerprint + comment, not the key)"
for d in /root $(awk -F: '$3>=1000 && $3<65534 {print $6}' /etc/passwd); do
  f="$d/.ssh/authorized_keys"
  [ -f "$f" ] || continue
  echo
  echo "--- $f"
  ssh-keygen -lf "$f" 2>&1 | nl -w2 -s') '
done
run "sshd -T 2>/dev/null | grep -iE '^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|allowusers|allowgroups|denyusers) '"
run "ls -la /etc/ssh/sshd_config.d"
run "grep -rn -iE '^\s*(Match|ForceCommand|ChrootDirectory)' /etc/ssh/sshd_config /etc/ssh/sshd_config.d/ 2>/dev/null"

sec "4. NETWORK, PORTS, FIREWALL"
run "ss -tulpn"
run "ufw status numbered"
run "fail2ban-client status"

sec "5. WEB: CADDY AND FOLDERS"
run "systemctl is-active caddy"
run "grep -vE '^\s*#|^\s*$' /etc/caddy/Caddyfile"
run "ls -la /etc/caddy"
run "ls -la /var/www"
run "du -sh /var/www/* 2>/dev/null"
run "find /var/www /home /srv -maxdepth 4 -name '.env*' -printf '%p  (%u, %s B)\n' 2>/dev/null"
run "ls -d /etc/nginx /etc/apache2 /etc/lighttpd 2>&1"

sec "6. PM2 (apps from saved dumps, no environment)"
for d in /root $(awk -F: '$3>=1000 && $3<65534 {print $6}' /etc/passwd); do
  f="$d/.pm2/dump.pm2"
  [ -f "$f" ] || continue
  echo
  echo "--- $f  (saved: $(date -r "$f" '+%F %T'))"
  grep -o '"name":"[^"]*"' "$f" | sort -u
done
run "ps -eo user:15,pid,etime,rss,cmd --sort=user | grep -E 'PM2|node|java|Terraria|ollama' | grep -v grep"
run "systemctl list-unit-files 'pm2-*' --no-pager"

sec "7. SYSTEMD SERVICES AND TIMERS"
run "systemctl list-unit-files --type=service --state=enabled --no-pager"
run "systemctl list-units --type=service --state=running --no-pager"
run "systemctl list-timers --all --no-pager"
run "systemctl --failed --no-pager"
run "ls -la /etc/systemd/system | grep -vE '\.wants$|^total'"

sec "8. CRON"
run "ls -la /etc/cron.d /etc/cron.daily /etc/cron.hourly /etc/cron.weekly"
for u in root $(awk -F: '$3>=1000 && $3<65534 {print $1}' /etc/passwd); do
  c=$(crontab -l -u "$u" 2>/dev/null | grep -vE '^\s*#|^\s*$')
  [ -n "$c" ] && printf '\n--- crontab %s\n%s\n' "$u" "$c"
done

sec "9. POSTGRESQL"
run "systemctl is-active postgresql"
run "sudo -u postgres psql -XAt -F ' | ' -c \"select datname, pg_get_userbyid(datdba) as owner, pg_size_pretty(pg_database_size(datname)) from pg_database where not datistemplate order by 1\""
run "sudo -u postgres psql -XAt -F ' | ' -c \"select rolname, case when rolcanlogin then 'login' else 'nologin' end, case when rolsuper then 'SUPERUSER' else '' end from pg_roles where rolname !~ '^pg_' order by 1\""

sec "10. SFTP"
run "ls -la /srv/sftp"
run "grep -vE '^\s*#|^\s*$' /etc/fstab"
run "findmnt -rn -o TARGET,SOURCE | grep /srv/sftp"

sec "11. GAMES AND OLLAMA"
run "ls -la /var/games"
run "du -sh /var/games/* 2>/dev/null"
run "systemctl is-active ollama; ollama list"

sec "12. SCRIPTS AND SOFTWARE OUTSIDE PACKAGES"
run "ls -la /usr/local/sbin /usr/local/bin /opt"
run "ls -la /etc/profile.d"
run "snap list 2>&1"
run "command -v docker podman 2>&1"
run "apt-mark showmanual | tr '\n' ' '"

sec "13. LARGEST FOLDERS"
run "du -xh --max-depth=2 / 2>/dev/null | sort -h | tail -n 25"
run "du -sh /home/* /root 2>/dev/null"

echo
echo "END OF AUDIT"
} > "$OUT" 2>&1

chown "$U": "$OUT"
chmod 600 "$OUT"
echo "Done: $OUT  ($(wc -l < "$OUT") lines)"
