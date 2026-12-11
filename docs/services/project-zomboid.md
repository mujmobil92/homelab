# Project Zomboid dedicated server

| Item | Value |
|---|---|
| User | `pzserver` (no sudo, no SSH) |
| Install | `/var/games/<pz-server>/server` (updated with `steamcmd`) |
| Data / saves | `/var/games/<pz-server>/Zomboid` (`-cachedir`) |
| Start | from app2's admin page → `sudo pz-start.sh` → as `pzserver`: `pm2 start <config>` |
| pm2 config | [pz-server.config.example.js](../../configs/pm2/pz-server.config.example.js) – `autorestart: false` |
| Stop | from the web (RCON), automatically after 10 minutes without players |
| Boot | **not started** – the saved pm2 list of `pzserver` is empty on purpose |
| Ports | UDP 16261–16262 (forwarded on router, allowed in ufw) |
| Not exposed | TCP 27015 (RCON) – blocked by ufw |
| Backup | saves, player DB, server config and mods in the nightly `games.tar.gz` |

**Operations**
```bash
sudo -u pzserver -H bash -c 'export PATH=$HOME/.npm-global/bin:$PATH; pm2 ls'
sudo -u pzserver -H bash -c 'export PATH=$HOME/.npm-global/bin:$PATH; pm2 logs pz-server --lines 50 --nostream'
```

**Notes**
- First start after boot takes ~4 minutes on the HDD (world loading, high I/O wait).
- If the game ever starts at boot again, someone ran `pm2 save` while it was running → `pm2 delete pz-server && pm2 save --force`.
