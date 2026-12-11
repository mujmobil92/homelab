# Backups

| What | How | Where |
|---|---|---|
| each PostgreSQL DB | `pg_dump -Fc` | `/var/backups/server/<date>/db-<name>.dump` |
| roles / grants | `pg_dumpall --globals-only` | `db-globals.sql` |
| web apps (without `node_modules`) | `tar` | `www.tar.gz` |
| game worlds and server settings (Project Zomboid saves/db/config/mods, Terraria worlds + config) – not the games themselves | `tar` | `games.tar.gz` (~20 MB) |
| server config (Caddy, SSH, fstab, fail2ban, sudoers, ufw, Ollama override, scripts, pm2 and backup units) | `tar` | `config.tar.gz` |

- Script: [backup-server.sh](../../scripts/backup-server.sh)
- Schedule: systemd timer daily at 03:30, `Persistent=true` (runs after boot if missed) – [units](../../configs/systemd/)
- Retention: 7 days; directory readable by root only.
- Manual run: `sudo backup-server`; status: `systemctl list-timers backup-server.timer`

**Limits (to do):** backups are on the same disk as the data; no off-site copy yet; restore not regularly tested.

Size: ~2.3 GB per night (mostly web app 2 with its media), ~20 GB for the 8 kept copies.
