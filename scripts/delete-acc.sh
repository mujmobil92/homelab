#!/usr/bin/env bash
cd /
# EN: Removes everything created by new-acc (pm2 unit, SFTP bind mount,
#     SSH entries, PostgreSQL DBs+role, users). Asks before deleting web files.
# =====================================================================
#  delete-acc - odstrani web / sluzbu zalozenou pres new-acc
#
#  Pouziti:  sudo delete-acc <ucet> [slozka]
#
#  Odstrani: ucty <ucet> a <ucet>-sftp, jejich pm2 a Node.js,
#            SFTP slozku, zaznamy v SSH, databaze a DB ucet <ucet>.
#  Slozku /var/www/<slozka> smaze jen kdyz to potvrdis.
# =====================================================================
set -euo pipefail

SSHD_CONF="/etc/ssh/sshd_config.d/10-hardening.conf"

[ "$(id -u)" -eq 0 ] || { echo "Spust pres sudo: sudo delete-acc <ucet> [slozka]"; exit 1; }

U="${1:-}"
DIR_NAME="${2:-$U}"
[[ "$U" =~ ^[a-z][a-z0-9-]{1,20}$ ]] || { echo "Neplatne jmeno uctu."; exit 1; }
[[ "$DIR_NAME" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Neplatny nazev slozky."; exit 1; }
case "$U" in opsuser|ubuntu|root|postgres) echo "Ucet $U nelze mazat timto skriptem."; exit 1;; esac

SFTP="${U}-sftp"
WEB="/var/www/$DIR_NAME"
JAIL="/srv/sftp/$SFTP"
ADMIN_USER="${SUDO_USER:-opsuser}"

id "$U" &>/dev/null || { echo "Ucet $U neexistuje."; exit 1; }

DBS="$(sudo -u postgres psql -tAc "SELECT datname FROM pg_database d JOIN pg_roles r ON r.oid=d.datdba WHERE r.rolname='$U'")"

echo
echo "Smazu:"
echo "  ucty            $U, $SFTP"
echo "  databaze        ${DBS:-zadne}"
echo "  DB ucet         $U"
echo "  SFTP slozku     $JAIL"
echo
read -r -p "Pro potvrzeni napis jmeno uctu ($U): " CONFIRM
[ "$CONFIRM" = "$U" ] || { echo "Zruseno."; exit 1; }

DEL_WEB="ne"
if [ -d "$WEB" ]; then
  read -r -p "Smazat i slozku webu $WEB se vsemi soubory? (ano/ne): " DEL_WEB
fi

# ---------- pm2 ----------
echo "== pm2"
systemctl disable --now "pm2-$U" 2>/dev/null || true
rm -f "/etc/systemd/system/pm2-$U.service"
systemctl daemon-reload
pkill -u "$U" 2>/dev/null || true
pkill -u "$SFTP" 2>/dev/null || true
sleep 1

# ---------- SFTP slozka ----------
echo "== SFTP slozka"
if mountpoint -q "$JAIL/web"; then umount "$JAIL/web"; fi
if mountpoint -q "$JAIL/web"; then echo "Nepodarilo se odpojit $JAIL/web, koncim."; exit 1; fi
sed -i "\# $JAIL/web #d" /etc/fstab
systemctl daemon-reload
[ -d "$JAIL/web" ] && rmdir "$JAIL/web"
[ -d "$JAIL" ] && rmdir "$JAIL"

# ---------- SSH ----------
echo "== SSH"
cp -a "$SSHD_CONF" "$SSHD_CONF.bak"
sed -i -E "/^AllowUsers /{s/ $SFTP( |$)/\1/; s/ $U( |$)/\1/}" "$SSHD_CONF"
sed -i -E "/^Match User /{s/,$U(,|$)/\1/; s/ $U,/ /}" "$SSHD_CONF"
if sshd -t; then
  systemctl reload ssh
else
  cp -a "$SSHD_CONF.bak" "$SSHD_CONF"
  echo "CHYBA v nastaveni SSH, vraceno zpet. Zkontroluj $SSHD_CONF rucne."
fi

# ---------- PostgreSQL ----------
echo "== Databaze"
for d in $DBS; do
  sudo -u postgres psql -q -c "DROP DATABASE \"$d\" WITH (FORCE);"
done
sudo -u postgres psql -q -c "DROP ROLE IF EXISTS \"$U\";"

# ---------- ucty ----------
echo "== Ucty"
userdel "$SFTP" 2>/dev/null || true
gpasswd -d "$ADMIN_USER" "$U" 2>/dev/null || true
userdel -r "$U" 2>/dev/null || true
getent group "$SFTP" >/dev/null && groupdel "$SFTP" || true
getent group "$U" >/dev/null && groupdel "$U" || true

# ---------- slozka webu ----------
if [ "$DEL_WEB" = "ano" ]; then
  rm -rf --one-file-system "$WEB"
  echo "Slozka $WEB smazana."
elif [ -d "$WEB" ]; then
  chown -R root:root "$WEB"
  chmod 700 "$WEB"
  echo "Slozka $WEB zustala (vlastnik root, pristup jen pres sudo)."
fi

echo
echo "HOTOVO: $U odstranen."
