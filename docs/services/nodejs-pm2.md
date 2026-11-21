# Node.js apps and pm2

**Model:** one Linux user per app → own Node.js (nvm), own pm2 daemon, own systemd unit `pm2-<user>.service` that runs `pm2 resurrect` at boot.

| App | User | Folder | Port |
|---|---|---|---|
| app1 | `app1` | `/var/www/app1` | 3000 |
| app2 | `app2` | `/var/www/app2` | 3001 |
| app3 | `app3` | `/var/www/app3` | 3002 |
| internal | (own user) | `/var/www/...` | 3100, LAN only |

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

**pm2 config:** [ecosystem.config.example.js](../../configs/pm2/ecosystem.config.example.js) – `max_restarts` prevents endless crash loops.
