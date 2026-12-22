# Security

Defense in depth: each layer assumes the one before it may fail.

## 1. Accounts and privileges

| Account | Purpose | sudo | Login |
|---|---|---|---|
| `opsuser` | administration | yes | SSH key **and** password, from anywhere |
| `app1..4` | run one web app each (pm2); app2 also runs Ollama (sandboxed) | no | no SSH; reached with `sudo -iu <app>` |
| `app1..4-sftp` | upload files to one app | no | SFTP only, chroot, password allowed |
| `root` | – | – | locked, SSH login disabled |

The installer's `ubuntu` account was deleted in December 2026.

- App files: `/var/www/<app>` owned by the app user, mode `750`, setgid + default ACL so the SFTP user (same group) can edit files and new files stay group-writable.
- `.env` files: mode `600`, readable only by the app user – not even by its SFTP account or the admin (the admin reads them with sudo).

## 2. SSH ([configs/ssh](../configs/ssh))

- `PermitRootLogin no`, `PasswordAuthentication no` globally.
- `AllowUsers` allow-list: only `opsuser` and the `*-sftp` upload accounts. The app accounts cannot log in at all.
- Admin: `AuthenticationMethods publickey,password` – a stolen key alone or a guessed password alone is not enough.
- SFTP users: `ChrootDirectory`, `ForceCommand internal-sftp`, password allowed, `DisableForwarding`, no TTY, no tunnels.
- Public port 2022 (cuts noise; not a security control by itself).
- Root-level file access in WinSCP: the admin may run exactly one binary without a password, `sftp-server` ([example](../configs/sudoers/admin-sftp.example)).

## 3. fail2ban ([configs/fail2ban](../configs/fail2ban))

- `sshd` jail: 1 failure in 1 day → 7-day ban (nftables, DROP).
- `recidive` jail: banned twice in 7 days → 30 days, all ports.
- LAN excluded (`ignoreip`) so I cannot lock myself out at home.
- Observed: ~420 attempts from ~250 IPs in one day before tightening; 500+ banned hosts afterwards.
- Always test config: `sudo fail2ban-client -t`.

## 4. Firewall – ufw ([configs/ufw](../configs/ufw))

- Default: deny incoming, allow outgoing.
- Inbound allowed: SSH, 80, 443 and coturn (TURN 3478 + a small UDP relay range for calls in app2). Game ports were closed when the game servers were retired.
- Outbound to the home LAN denied (except DNS/DHCP to the router) → limits lateral movement.

## 5. Web layer

- Only Caddy is public; every app listens on `127.0.0.1`.
- Access logs per site are root-only and filtered: tokens and passwords in query strings, cookies and `Authorization` headers are removed before writing ([example](../configs/caddy/Caddyfile.example)).
- app4 scans uploaded files with ClamAV (`clamd` socket).
- TLS certificates from Let's Encrypt, renewed automatically.
- Apps in development can be protected with Caddy `basic_auth`.

## 6. Data

- PostgreSQL listens on `127.0.0.1` only; each app has its own role that owns only its databases; `CONNECT` revoked from `PUBLIC`.
- The `postgres` superuser has no password (local peer auth via `sudo -u postgres` only).
- Random 48-character passwords: `openssl rand -hex 24`, written directly to `.env` without being displayed.
- Nightly backups, root-only (`umask 077`). Off-site copy: on the roadmap.

## 7. System

- Unattended security upgrades enabled (they briefly restart PostgreSQL when its libraries are patched – expected).
- Node.js + pm2: one central install, updated weekly by `update-node` with health checks and automatic rollback.
- Removed: desktop and ~300 leftover desktop packages (GTK, WebKit, PipeWire, GNOME apps, wsdd), CUPS, Bluetooth, Avahi (mDNS), ModemManager, unused nginx and ngrok, VMware guest tools, cloud-init, snapd, landscape, udisks2, Tailscale repo, the apt copy of Node.js, Steam and the whole i386 architecture; multipath/iSCSI disabled, Wi-Fi off.
- Health check script verifies all of the above.

## 8. Ollama in a sandbox

Ollama only serves app2, so it runs as the app2 user instead of a separate account. To keep the isolation anyway, systemd locks it in ([drop-in](../configs/systemd/ollama.service.d/app2.conf)): read-only system, private `/tmp`, no new privileges, and a fake empty `/home` with only its model folder mounted in. `/var/www`, `/srv`, `/etc/caddy` and `/etc/postgresql` are inaccessible – it cannot read app2's code or `.env` even though it is the same user.

Verified from inside its mount namespace: `nsenter -t <pid> -m ls /var/www /home/app2` → `/var/www` empty and locked, `/home/app2` contains only `.ollama`.

## 9. Periodic review

- `sudo audit-server` writes a read-only inventory (users, SSH keys with fingerprints, sudoers, ports, ufw, pm2, services, timers, cron, databases, SFTP mounts, disk usage).
- Review checklist: every key belongs to a device I still use, every open port has an owner, every pm2 app and database belongs to a living service.
- December 2026: removed a retired laptop's SSH key, decommissioned the CMS test instance (user, SFTP jail, DB, ufw rule), closed an unused port, removed an orphaned pm2 app running under the admin account.
- Changes made in other sessions are reviewed from the system's own records: every `sudo` command is in the journal (`journalctl _COMM=sudo`), packages in `/var/log/apt/history.log`, users in the auth log, plus `find -newermt` on `/etc` and `/usr/local`. A second review on 22 Dec found and fixed: one app still pinned to an old Node path, monitoring missing the new app, leftover game files, and a failing disk ([incidents](incidents.md) #19–#23).

## 10. Secret handling (lesson from an incident)

A bot token was once pasted from a config file into a chat. It was rotated immediately. Since then configs are exported only through `collect-configs.sh` (automatic redaction) and checked with `check-secrets.sh` before any commit.
