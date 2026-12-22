# Backups

| What | How | Where |
|---|---|---|
| each PostgreSQL DB | `pg_dump -Fc` | `/var/backups/server/<date>/db-<name>.dump` |
| roles / grants | `pg_dumpall --globals-only` | `db-globals.sql` |
| web apps (without `node_modules` and without the apps' own `backups/` folders) | `tar` | `www.tar.gz` |
| server config (Caddy, SSH, network, fail2ban, sudoers, ufw, PostgreSQL config, systemd units, scripts, admin's authorized_keys) | `tar` | `config.tar.gz` |

- Script: [backup-server.sh](../../scripts/backup-server.sh)
- Schedule: systemd timer daily at 03:30, `Persistent=true` – [units](../../configs/systemd/)
- Every run checks its own archives (`tar -t`, `pg_restore -l`), writes `SHA256SUMS` and a `BACKUP_COMPLETE` marker, and uses a lock so two runs never overlap.
- Retention: 7 days; directory readable by root only.
- Manual run: `sudo backup-server`; status: `systemctl list-timers backup-server.timer`

**Lesson – backups of backups:** app2 keeps its own backups inside its folder (2.3 GB). The nightly tar packed them again every night: ~18 GB of the 45 GB backup folder were copies of copies. Now excluded.

**Where things live now:** databases and the system are on the NVMe, the nightly backups on the HDD – if one disk dies, the other still has the data (website files excepted: they and their backups are both on the HDD).

**Open risk:** the HDD has bad sectors ([incident #19](../incidents.md)) and holds the website files plus all backups. Next: replace it and keep an off-site copy.
