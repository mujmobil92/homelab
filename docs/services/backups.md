# Backups

| What | How | Where |
|---|---|---|
| each PostgreSQL DB | `pg_dump -Fc` | `/var/backups/server/<date>/db-<name>.dump` |
| roles / grants | `pg_dumpall --globals-only` | `db-globals.sql` |
| web apps (without `node_modules`) | `tar` | `www.tar.gz` |
| server config (Caddy, SSH, fstab, fail2ban, scripts, pm2 units) | `tar` | `config.tar.gz` |

- Script: [backup-server.sh](../../scripts/backup-server.sh)
- Schedule: systemd timer daily at 03:30, `Persistent=true` (runs after boot if missed) – [units](../../configs/systemd/)
- Retention: 7 days; directory readable by root only.
- Manual run: `sudo backup-server`; status: `systemctl list-timers backup-server.timer`

**Limits (to do):** backups are on the same disk as the data; no off-site copy yet; game world not included; restore not regularly tested.
