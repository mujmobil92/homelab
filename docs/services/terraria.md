# Terraria dedicated server

| Item | Value |
|---|---|
| User | `terraria` (no sudo, no SSH) |
| Folder | `/var/games/terraria` (`server/`, `worlds/`) |
| Start | from app2's admin page → `sudo terraria-start.sh` → as `terraria`: `start-server.sh` |
| Console | detached `tmux` session; socket shared with the web user's group so the web can send commands |
| Stop | from the web, automatically after 10 minutes without players |
| Port | TCP 7777 (forwarded on router, allowed in ufw) |
| Backup | worlds (`*.wld` + `.bak`) and `serverconfig.txt` in the nightly `games.tar.gz` |

**Why tmux:** the dedicated server reads commands from stdin. Started by a service without a terminal, it gets end-of-file, treats it as `exit` and saves and quits immediately ([incident #16](../incidents.md)). Inside tmux it has a real terminal.

```bash
# start script (simplified)
tmux -S /run/terraria/tmux.sock new-session -d -s terraria -c "$SRV" \
  "./TerrariaServer.bin.x86_64 -config $SRV/serverconfig.txt"
tmux -S /run/terraria/tmux.sock pipe-pane -t terraria -o "cat >> $SRV/console.log"
```

The UPnP warning in the log ("automatic port forwarding failed") is harmless – UPnP is disabled on the router on purpose and ports are forwarded manually.
