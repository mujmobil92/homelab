# Node.js apps and pm2

**Model:** one Linux user per app → own Node.js (nvm), own pm2 daemon, own systemd unit `pm2-<user>.service` that runs `pm2 resurrect` at boot.

| App | User | Folder | Port |
|---|---|---|---|
| app1 | `app1` | `/var/www/app1` | 3000 |
| app2 | `app2` | `/var/www/app2` | 3001 |
| app3 | `app3` | `/var/www/app3` | 3002 |

**Everyday commands** (from `admin`)
```bash
sudo -iu app2 pm2 ls
sudo -iu app2 pm2 logs --lines 50 --nostream
sudo -iu app2 pm2 restart all --update-env
sudo -iu app2 pm2 save          # ALWAYS after start/stop/delete, otherwise lost after reboot
```

**Deploy a new version**
```bash
sudo -iu app2
cd ~/web
npm install
npx prisma db push && npx prisma generate   # schema changes (Prisma, no migrations)
pm2 restart all --update-env && pm2 save
```

**Provisioning:** `sudo new-acc <user> [folder]` creates everything; `sudo delete-acc <user>` removes it.

**Logs:** `pm2-logrotate` is installed on every account (`max_size 10M`, `retain 5`). Before that, an old log file had silently grown to 6.9 GB.

**Bind address:** every app listens on `127.0.0.1` only; Caddy is the only public entry.

**pm2 config:** [ecosystem.config.example.js](../../configs/pm2/ecosystem.config.example.js) – `max_restarts` prevents endless crash loops.
