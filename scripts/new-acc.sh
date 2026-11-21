#!/usr/bin/env bash
cd /
# EN: Creates a new isolated web app account: Linux user + chrooted SFTP user,
#     /var/www/<dir> with group ACLs, PostgreSQL role+DB with random password,
#     Node.js (nvm) + pm2 with systemd autostart, SSH allow-list entries.
# =====================================================================
#  new-acc - zalozi novy web / sluzbu jednotnym postupem
#
#  Pouziti:  sudo new-acc <ucet> [slozka]
#     <ucet>    jmeno uctu (mala pismena, cisla, pomlcka), napr. minecraft
#     [slozka]  nazev slozky ve /var/www (vychozi = jmeno uctu)
#
#  Vytvori:
#    - ucet <ucet>        terminal, doma heslem, zvenku jen klicem, bez SFTP
#    - ucet <ucet>-sftp   jen SFTP, heslem odkudkoli, zamceny ve /web
#    - slozku /var/www/<slozka> s pravy pro skupinu webu
#    - databazi PostgreSQL <ucet> + DB ucet <ucet> s nahodnym heslem
#    - Node.js 24 (nvm) + pm2 s automatickym startem po restartu
# =====================================================================
set -euo pipefail

SSHD_CONF="/etc/ssh/sshd_config.d/10-hardening.conf"

[ "$(id -u)" -eq 0 ] || { echo "Spust pres sudo: sudo new-acc <ucet> [slozka]"; exit 1; }

U="${1:-}"
DIR_NAME="${2:-$U}"
[[ "$U" =~ ^[a-z][a-z0-9-]{1,20}$ ]] || { echo "Neplatne jmeno uctu (mala pismena, cisla, pomlcka, 2-21 znaku)."; exit 1; }
[[ "$DIR_NAME" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Neplatny nazev slozky."; exit 1; }

SFTP="${U}-sftp"
WEB="/var/www/$DIR_NAME"
JAIL="/srv/sftp/$SFTP"
DB="${U//-/_}"
ADMIN_USER="${SUDO_USER:-admin}"

# ---------- kontroly predem ----------
if id "$U" &>/dev/null || id "$SFTP" &>/dev/null; then
  echo "Ucet $U nebo $SFTP uz existuje."; exit 1
fi
grep -q '^AllowUsers ' "$SSHD_CONF" || { echo "V $SSHD_CONF chybi radek AllowUsers."; exit 1; }
grep -q '^Match User ' "$SSHD_CONF" || { echo "V $SSHD_CONF chybi radek 'Match User ...'."; exit 1; }
if sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='$U'" | grep -q 1; then
  echo "Databazovy ucet $U uz existuje."; exit 1
fi
if sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -q 1; then
  echo "Databaze $DB uz existuje."; exit 1
fi

echo
echo "Zakladam:  ucet $U + $SFTP,  slozka $WEB,  databaze $DB"
echo

# ---------- 1. ucty ----------
echo "== 1/6 Ucty"
useradd -m -s /bin/bash -G webusers "$U"
echo "Heslo pro terminalovy ucet $U:"
until passwd "$U"; do echo "Hesla se neshoduji, zkus to znovu."; done
useradd -M -d /web -s /usr/sbin/nologin -G sftponly,"$U" "$SFTP"
echo "Heslo pro SFTP ucet $SFTP:"
until passwd "$SFTP"; do echo "Hesla se neshoduji, zkus to znovu."; done
usermod -aG "$U" "$ADMIN_USER"

# ---------- 2. slozka a prava ----------
echo "== 2/6 Slozka $WEB"
mkdir -p "$WEB"
chown -R "$U:$U" "$WEB"
chmod 750 "$WEB"
chmod -R g+rwX "$WEB"
find "$WEB" -type d -exec chmod g+s {} +
setfacl -R -d -m g::rwX "$WEB"
ln -s "$WEB" "/home/$U/web"
chown -h "$U:$U" "/home/$U/web"
echo "cd $WEB" >> "/home/$U/.bashrc"

# ---------- 3. SFTP vezeni ----------
echo "== 3/6 SFTP slozka"
mkdir -p "$JAIL/web"
chown root:root /srv/sftp "$JAIL"
chmod 755 /srv/sftp "$JAIL"
grep -q " $JAIL/web " /etc/fstab || echo "$WEB $JAIL/web none bind 0 0" >> /etc/fstab
systemctl daemon-reload
mountpoint -q "$JAIL/web" || mount "$JAIL/web"

# ---------- 4. SSH ----------
echo "== 4/6 SSH"
cp -a "$SSHD_CONF" "$SSHD_CONF.bak"
sed -i -E "s/^(AllowUsers .*)$/\1 $U $SFTP/" "$SSHD_CONF"
sed -i -E "0,/^Match User /s/^(Match User .*)$/\1,$U/" "$SSHD_CONF"
if sshd -t; then
  systemctl reload ssh
else
  cp -a "$SSHD_CONF.bak" "$SSHD_CONF"
  echo "CHYBA v nastaveni SSH, vraceno zpet. Ucty a slozka zustaly vytvorene."; exit 1
fi

# ---------- 5. PostgreSQL ----------
echo "== 5/6 Databaze"
PASS="$(openssl rand -hex 24)"
sudo -u postgres psql -q -v ON_ERROR_STOP=1 <<SQL
CREATE ROLE "$U" LOGIN CREATEDB PASSWORD '$PASS';
CREATE DATABASE "$DB" OWNER "$U";
REVOKE CONNECT ON DATABASE "$DB" FROM PUBLIC;
SQL
DB_URL="postgresql://$U:$PASS@localhost:5432/$DB"
if [ ! -e "$WEB/.env" ]; then
  ENV_FILE="$WEB/.env"
else
  ENV_FILE="$WEB/.env.database"
fi
printf 'DATABASE_URL="%s"\n' "$DB_URL" >> "$ENV_FILE"
chown "$U:$U" "$ENV_FILE"
chmod 660 "$ENV_FILE"
unset PASS

# ---------- 6. Node.js + pm2 ----------
echo "== 6/6 Node.js 24 + pm2 (chvili to trva)"
sudo -u "$U" -H bash -c 'curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/master/install.sh | bash' >/dev/null 2>&1
sudo -u "$U" -H bash -c 'source ~/.nvm/nvm.sh && nvm install 24 && npm install -g pm2 && pm2 save --force' >/dev/null 2>&1
NODE_BIN="$(sudo -u "$U" -H bash -c 'source ~/.nvm/nvm.sh && dirname "$(nvm which 24)"')"
env PATH="$PATH:$NODE_BIN" "$NODE_BIN/../lib/node_modules/pm2/bin/pm2" startup systemd -u "$U" --hp "/home/$U" >/dev/null

# ---------- souhrn ----------
cat <<INFO

=====================================================================
  HOTOVO: $U
=====================================================================
  Slozka webu        $WEB
  Databaze           $DB  (URL zapsana do $ENV_FILE)
  Node.js            $("$NODE_BIN/node" -v)
  Autostart pm2      $(systemctl is-enabled "pm2-$U")

  Terminal (doma)    ssh $U@<server-lan-ip>
  Spravovat z admina sudo -iu $U
  SFTP (WinSCP)      uzivatel $SFTP, port 22 doma / 2222 zvenku

  Spusteni aplikace (jako $U, ve slozce webu):
      pm2 start <soubor.js> --name $U
      pm2 save
=====================================================================
  Novou skupinu $U uvidi $ADMIN_USER az po novem prihlaseni.
INFO
