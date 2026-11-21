# Security

Defense in depth: each layer assumes the one before it may fail.

## 1. Accounts and privileges

| Account | Purpose | sudo | Login |
|---|---|---|---|
| `admin` | administration | yes | SSH key (internet), password only from LAN |
| `ubuntu` | legacy install account | no | LAN only, no SFTP |
| `app1..3` | run one web app each (pm2) | no | SSH key; terminal only, SFTP blocked |
| `app1..3-sftp` | upload files to one app | no | SFTP only, chroot, password allowed |
| `pzserver` | game server | no | – |
| `root` | – | – | locked, SSH login disabled |

- App files: `/var/www/<app>` owned by the app user, mode `750`, setgid + default ACL so the SFTP user (same group) can edit files and new files stay group-writable.
- `.env` files: mode `600/660`, readable only by the app user.

## 2. SSH ([configs/ssh](../configs/ssh))

- `PermitRootLogin no`, `PasswordAuthentication no` globally.
- `AllowUsers` allow-list.
- Password exceptions only via `Match Address 192.168.1.0/24` and `Match Group sftponly`.
- SFTP users: `ChrootDirectory`, `ForceCommand internal-sftp`, no TTY, no forwarding.
- Shell users: `ForceCommand no-sftp` wrapper rejects SFTP/SCP.
- Public port 2222 (cuts noise; not a security control by itself).

## 3. fail2ban ([configs/fail2ban](../configs/fail2ban))

- `sshd` jail: 1 failure in 1 day → 7-day ban (nftables, DROP).
- `recidive` jail: banned twice in 7 days → 30 days, all ports.
- LAN excluded (`ignoreip`) so I cannot lock myself out at home.
- Observed: ~420 attempts from ~250 IPs in one day before tightening; 500+ banned hosts afterwards.
- Always test config: `sudo fail2ban-client -t`.

## 4. Firewall – ufw ([configs/ufw](../configs/ufw))

- Default: deny incoming, allow outgoing.
- Inbound allowed: SSH, 80, 443, game UDP ports, 3100 from LAN only.
- Outbound to the home LAN denied (except DNS/DHCP to the router) → limits lateral movement.

## 5. Web layer

- Only Caddy is public; apps listen on local ports that ufw blocks from outside.
- TLS certificates from Let's Encrypt, renewed automatically.
- Apps in development can be protected with Caddy `basic_auth`.

## 6. Data

- PostgreSQL listens on `127.0.0.1` only; each app has its own role that owns only its databases; `CONNECT` revoked from `PUBLIC`.
- The `postgres` superuser has no password (local peer auth via `sudo -u postgres` only).
- Random 48-character passwords: `openssl rand -hex 24`, written directly to `.env` without being displayed.
- Nightly backups, root-only (`umask 077`). Off-site copy: on the roadmap.

## 7. System

- Unattended security upgrades enabled; manual routine in `update-server.sh`.
- Removed: desktop, CUPS, Bluetooth, Avahi (mDNS), ModemManager, unused nginx and ngrok.
- Health check script verifies all of the above.

## 8. Secret handling (lesson from an incident)

A bot token was once pasted from a config file into a chat. It was rotated immediately. Since then configs are exported only through `collect-configs.sh` (automatic redaction) and checked with `check-secrets.sh` before any commit.
