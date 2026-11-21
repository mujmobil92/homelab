# Project Zomboid dedicated server

| Item | Value |
|---|---|
| User | `pzserver` (no sudo) |
| Install | `/var/games/<server>/server` |
| Data / saves | `/var/games/<server>/data` (`-cachedir`) |
| Start | `start-server.sh -nosteam -cachedir=… -servername <name>`, kept running by pm2 |
| Ports | UDP 16261–16262 (forwarded on router, allowed in ufw) |
| Not exposed | TCP 27015 (query/RCON) – blocked by ufw |

**Operations**
```bash
sudo -iu pzserver pm2 ls
sudo -iu pzserver pm2 logs --lines 50 --nostream
```

**Known gaps (to do)**
- World data is **not** in the nightly backup yet.
- Verify the pm2 process list is saved and `pm2-pzserver` starts at boot.
