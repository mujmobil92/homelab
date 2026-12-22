#!/usr/bin/env bash
cd /
# =====================================================================
#  check-server - read-only health check of the home server
#  Usage: sudo check-server
#  Prints OK / POZOR (warning) / CHYBA (error) per check and a summary.
#  It never changes anything on the system.
# =====================================================================
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo: sudo check-server"; exit 1; }
export LC_ALL=C

# ---------- SETTINGS (edit for your server) ----------
DOMAINS="www.example.com example.com"   # public domains served by Caddy
APP_PORTS="4001 4002 4003 4004"              # local Node.js app ports
LAN_IF="eno1"                           # wired network interface
# -----------------------------------------------------

G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; B=$'\e[1m'; N=$'\e[0m'
OKS=0; WARNS=0; FAILS=0
ok()   { echo "  ${G}[ OK ]${N} $*"; OKS=$((OKS+1)); }
warn() { echo "  ${Y}[POZOR]${N} $*"; WARNS=$((WARNS+1)); }
fail() { echo "  ${R}[CHYBA]${N} $*"; FAILS=$((FAILS+1)); }
sec()  { echo; echo "${B}== $* ==${N}"; }
installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -qx "install ok installed"; }

sec "SYSTEM"
echo "  Kernel $(uname -r), $(uptime -p)"
[ "$(systemctl get-default)" = "multi-user.target" ] && ok "Headless (no GUI at boot)" || fail "Default target is $(systemctl get-default)"
FAILED=$(systemctl --failed --no-legend --plain | wc -l)
[ "$FAILED" -eq 0 ] && ok "No failed services" || fail "Failed services: $(systemctl --failed --no-legend --plain | awk '{print $1}' | xargs)"
[ -f /var/run/reboot-required ] && warn "Reboot required" || ok "No reboot required"
[ "$(systemctl is-enabled sleep.target 2>/dev/null)" = "masked" ] && ok "Suspend disabled" || warn "Suspend is not masked"
UPD=$(apt-get -s upgrade 2>/dev/null | grep -c '^Inst')
[ "$UPD" -eq 0 ] && ok "All packages up to date" || warn "$UPD updates pending"

sec "RESOURCES"
MEM_AVAIL=$(free -m | awk '/^Mem:/ {print $7}')
echo "  RAM available ${MEM_AVAIL} MB of $(free -m | awk '/^Mem:/ {print $2}') MB"
[ "$MEM_AVAIL" -gt 1024 ] && ok "Enough free RAM" || warn "Low free RAM"
DISK_USE=$(df --output=pcent / | tail -1 | tr -dc '0-9')
echo "  Disk / used ${DISK_USE} %"
[ "$DISK_USE" -lt 85 ] && ok "Enough disk space" || warn "Disk almost full"

sec "CLEANUP"
for p in ubuntu-desktop gdm3 gnome-shell libreoffice-core thunderbird ngrok nginx cups bluez avahi-daemon; do
  installed "$p" && warn "Still installed: $p"
done
RC=$(dpkg -l | awk '/^rc/ {print $2}' | wc -l)
[ "$RC" -eq 0 ] && ok "No leftover package configs" || warn "$RC leftover package configs"
AUTORM=$(apt-get -s autoremove 2>/dev/null | grep -c '^Remv')
[ "$AUTORM" -eq 0 ] && ok "No unused dependencies" || warn "$AUTORM unused packages (apt autoremove --purge)"

sec "DISK HEALTH"
if command -v smartctl >/dev/null; then
  for dev in /dev/sda /dev/nvme0n1; do
    [ -e "$dev" ] || continue
    smartctl -H "$dev" 2>/dev/null | grep -qE "PASSED|OK" && ok "$dev SMART health OK" || fail "$dev SMART reports a problem"
  done
  A=$(smartctl -A /dev/sda 2>/dev/null)
  RS=$(echo "$A" | awk '$2=="Reallocated_Sector_Ct"{print $10}')
  PS=$(echo "$A" | awk '$2=="Current_Pending_Sector"{print $10}')
  OU=$(echo "$A" | awk '$2=="Offline_Uncorrectable"{print $10}')
  echo "  /dev/sda bad sectors: reallocated ${RS:-?}, pending ${PS:-?}, uncorrectable ${OU:-?}  (baseline 1 / 2 / 1)"
  if [ "${RS:-0}" -gt 1 ] || [ "${PS:-0}" -gt 2 ] || [ "${OU:-0}" -gt 1 ]; then
    fail "/dev/sda: more bad sectors than baseline - copy backups off this disk, plan replacement"
  elif [ "${RS:-0}" -gt 0 ] || [ "${PS:-0}" -gt 0 ] || [ "${OU:-0}" -gt 0 ]; then
    warn "/dev/sda has bad sectors (unchanged)"
  else
    ok "/dev/sda has no bad sectors"
  fi
else
  warn "smartctl not installed"
fi

sec "NETWORK"
SPEED=$(ethtool "$LAN_IF" 2>/dev/null | awk '/Speed:/ {print $2}')
[ "$SPEED" = "1000Mb/s" ] && ok "Link speed $SPEED" || warn "Link speed on $LAN_IF is $SPEED (check cable)"
WOL=$(ethtool "$LAN_IF" 2>/dev/null | awk '/^[[:space:]]*Wake-on:/ {print $2}')
[ "$WOL" = "g" ] && ok "Wake-on-LAN enabled" || warn "Wake-on-LAN is '$WOL'"
ping -c1 -W3 1.1.1.1 >/dev/null 2>&1 && ok "Internet reachable" || fail "No internet"
PUBIP=$(curl -4 -s --max-time 5 https://ifconfig.me)

sec "FIREWALL"
UFW=$(ufw status)
echo "$UFW" | grep -q "Status: active" && ok "ufw active" || fail "ufw not active"
echo "$UFW" | grep -qE "^OpenSSH[[:space:]]" && ok "SSH allowed" || fail "SSH not allowed"
for p in 80 443; do
  echo "$UFW" | grep -qE "^$p/tcp[[:space:]]" && ok "Port $p allowed" || fail "Port $p not allowed"
done
echo "  Listening on non-loopback addresses:"
ss -tulpnH | while read -r proto st rq sq addr peer rest; do
  case "$addr" in 127.*|\[::1\]*|*%lo:*) continue;; esac
  echo "     $proto $addr $(echo "$rest" | grep -oP 'users:\(\("\K[^"]+')"
done

sec "SSH"
systemctl is-active --quiet ssh && ok "sshd running" || fail "sshd not running"
SSHT=$(sshd -T 2>/dev/null)
echo "$SSHT" | grep -q '^permitrootlogin no' && ok "Root login disabled" || fail "Root login allowed"
echo "$SSHT" | grep -q '^passwordauthentication no' && ok "Passwords off by default (exceptions in Match blocks)" || fail "Password auth allowed globally"
systemctl is-active --quiet fail2ban && ok "fail2ban running ($(fail2ban-client status sshd 2>/dev/null | awk '/Currently banned/ {print $NF}') banned)" || fail "fail2ban not running"

sec "ACCOUNTS"
SUDOERS=$(getent group sudo | cut -d: -f4)
[ "$SUDOERS" = "opsuser" ] \&\& ok "Only opsuser has sudo" || warn "sudo members: $SUDOERS"
[ "$(passwd -S root | awk '{print $2}')" = "L" ] && ok "Root account locked" || warn "Root has a password"
WEBUSERS=$(getent group webusers | cut -d: -f4 | tr ',' ' ')
for u in $WEBUSERS; do
  id "${u}-sftp" >/dev/null 2>&1 || continue
  mountpoint -q "/srv/sftp/${u}-sftp/web" && ok "$u-sftp: chroot mounted" || fail "$u-sftp: chroot NOT mounted"
done

sec "APPS (pm2)"
for u in $WEBUSERS; do
  if systemctl is-enabled --quiet "pm2-$u" 2>/dev/null; then
    systemctl is-active --quiet "pm2-$u" && ok "pm2-$u running, starts at boot" || fail "pm2-$u not running"
  else
    warn "pm2-$u has no autostart"
  fi
  JSON=$(sudo -u "$u" -H bash -c 'export PATH=/opt/nodejs/current/bin:$PATH; pm2 jlist 2>/dev/null')
  while read -r name st; do
    [ -z "$name" ] && continue
    case "$st" in
      online)  ok "  $u / $name online";;
      stopped) warn "  $u / $name stopped";;
      *)       fail "  $u / $name is $st";;
    esac
  done < <(printf '%s' "$JSON" | python3 -c 'import sys,json; [print(p["name"], p["pm2_env"]["status"]) for p in json.loads(sys.stdin.read() or "[]")]' 2>/dev/null)
done
for port in $APP_PORTS; do
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "http://localhost:$port")
  case "$CODE" in 2*|3*|401) ok "localhost:$port responds ($CODE)";; *) fail "localhost:$port no response ($CODE)";; esac
done

sec "DOMAINS & HTTPS"
systemctl is-active --quiet caddy && ok "Caddy running" || fail "Caddy not running"
for d in $DOMAINS; do
  IP=$(getent ahostsv4 "$d" | awk 'NR==1 {print $1}')
  [ -n "$PUBIP" ] && [ "$IP" = "$PUBIP" ] && ok "$d resolves to this server" || warn "$d -> ${IP:-nothing}"
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 8 --resolve "$d:443:127.0.0.1" "https://$d")
  case "$CODE" in 2*|3*|401) ok "https://$d responds ($CODE)";; *) fail "https://$d no response ($CODE)";; esac
  END=$(echo | openssl s_client -servername "$d" -connect 127.0.0.1:443 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  if [ -n "$END" ]; then
    DAYS=$(( ( $(date -d "$END" +%s) - $(date +%s) ) / 86400 ))
    [ "$DAYS" -gt 14 ] && ok "Certificate $d valid for $DAYS days" || warn "Certificate $d expires in $DAYS days"
  else
    fail "No certificate for $d"
  fi
done

sec "POSTGRESQL"
systemctl is-active --quiet postgresql && ok "PostgreSQL running" || fail "PostgreSQL not running"
ss -tlnH | awk '{print $4}' | grep -E ':5432$' | grep -vqE '^(127\.0\.0\.1|\[::1\]):5432$' && fail "PostgreSQL listens outside localhost" || ok "PostgreSQL on localhost only"
[ "$(sudo -u postgres psql -tAc "SELECT rolpassword IS NULL FROM pg_authid WHERE rolname='postgres'")" = "t" ] && ok "postgres superuser has no password" || warn "postgres superuser has a password"

echo
echo "${B}SUMMARY:${N} ${G}$OKS OK${N}, ${Y}$WARNS warnings${N}, ${R}$FAILS errors${N}"
