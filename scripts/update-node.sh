#!/usr/bin/env bash
# =====================================================================
#  update-node - weekly update of the central Node.js 24 LTS + npm + pm2
#  Run by systemd timer (configs/systemd/update-node.timer), Sunday 05:00.
#
#  All apps use one shared install: /opt/nodejs/current -> node-vX-...-<date>
#  1. download the newest Node 24, verify its SHA256 against nodejs.org
#  2. install pm2 into the new copy; exit if nothing changed
#  3. health-check all sites, switch the symlink, restart every pm2-* unit
#  4. if a service fails or a site stops answering -> switch back, restart
# =====================================================================
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
BASE="/opt/nodejs"
URL="https://nodejs.org/dist/latest-v24.x"

exec 9>/run/lock/update-node.lock
flock -n 9 || { echo "Update already running."; exit 1; }

OLD=$(readlink -f "$BASE/current")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

echo "== Current versions =="
"$OLD/bin/node" -v
env PATH="$OLD/bin:$PATH" "$OLD/bin/npm" -v

echo "== Downloading Node.js 24 LTS =="
curl -fsSLO "$URL/SHASUMS256.txt"
FILE=$(awk '$2 ~ /^node-v24\.[0-9]+\.[0-9]+-linux-x64\.tar\.xz$/ {print $2; exit}' SHASUMS256.txt)
[[ -n "$FILE" ]]
curl -fsSLO "$URL/$FILE"
grep -F "  $FILE" SHASUMS256.txt | sha256sum -c -

echo "== Preparing new install =="
tar -xJf "$FILE"
STAGE="$TMP/${FILE%.tar.xz}"
env PATH="$STAGE/bin:$PATH" "$STAGE/bin/npm" install -g --prefix "$STAGE" pm2@latest

ver() { "$1/bin/node" -p "require('$1/lib/node_modules/pm2/package.json').version"; }
if [[ "$("$OLD/bin/node" -v)" == "$("$STAGE/bin/node" -v)" &&
      "$(env PATH="$OLD/bin:$PATH" "$OLD/bin/npm" -v)" == "$(env PATH="$STAGE/bin:$PATH" "$STAGE/bin/npm" -v)" &&
      "$(ver "$OLD")" == "$(ver "$STAGE")" ]]; then
    echo "Everything is up to date. No restart needed."
    exit 0
fi

NEW="$BASE/${FILE%.tar.xz}-$(date +%Y%m%d-%H%M%S)"
mv "$STAGE" "$NEW"
chown -R root:root "$NEW"
chmod -R go-w "$NEW"

mapfile -t SERVICES < <(systemctl list-units 'pm2-*.service' --type=service --state=active --no-legend --plain | awk '{print $1}')

switch_node() { ln -s "$1" "$BASE/.current-new"; mv -Tf "$BASE/.current-new" "$BASE/current"; }

check_web() {   # host, expected HTTP code
    local host="$1" expected="$2" code
    for attempt in {1..15}; do
        code=$(curl -sS --max-time 5 --resolve "$host:443:127.0.0.1" -o /dev/null -w '%{http_code}' "https://$host/" 2>/dev/null) || code=000
        [[ "$code" == "$expected" ]] && { echo "$host: HTTP $code OK"; return 0; }
        sleep 2
    done
    echo "$host: ERROR HTTP $code"; return 1
}
check_webs() {
    check_web new.example.net 200 &&
    check_web www.app2.example.com 302 &&
    check_web www.example.com 200 &&
    check_web www.app4.example.com 302
}

echo "== Check before update =="; check_webs
echo "== Activating new version =="; switch_node "$NEW"

FAILED=0
for service in "${SERVICES[@]}"; do
    echo "Restarting $service"
    if ! systemctl restart "$service" || ! systemctl is-active --quiet "$service"; then FAILED=1; break; fi
done

if [[ "$FAILED" -eq 1 ]] || ! check_webs; then
    echo "ERROR: rolling back to the previous version"
    switch_node "$OLD"
    for service in "${SERVICES[@]}"; do systemctl restart "$service" || true; done
    check_webs || echo "WARNING: check after rollback failed."
    exit 1
fi

echo "== Update done =="
"$NEW/bin/node" -v
echo "Previous install: $OLD"
echo "Current install:  $NEW"
