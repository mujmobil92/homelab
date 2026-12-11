# 🏠 My homelab

🇨🇿 [Česká verze](README.cs.md)

Hi! This is my home server – an old office PC under my desk that runs my websites and a game server for my friends, 24/7, on a normal home internet connection.

I built it to really *learn* Linux, networking and security instead of just reading about them. Everything here is something I set up, broke, fixed and wrote down along the way.

> Heads-up: passwords, keys, my public IP and real domain names are scrubbed from this repo. How I do that is in [docs/publishing.md](docs/publishing.md).

---

## 🎯 What I wanted

- Host my own web apps and a game server at home, reachable from anywhere over HTTPS.
- Keep things separated – if one app gets hacked, it shouldn't be able to touch the others, the system, or the rest of my home network.
- Make it easy to live with: documented, scripted, backed up and checked.

## 🖥️ The hardware

Nothing fancy – a second-hand office PC is more than enough:

| | |
|---|---|
| Machine | HP ProDesk 400 G7 Microtower |
| CPU | Intel Core i3-10100 (4 cores / 8 threads) |
| RAM | 16 GB (2 × 8 GB, dual channel) |
| Disks | 500 GB HDD for Ubuntu, 256 GB NVMe with Windows (dual boot, Ubuntu by default) |
| OS | Ubuntu Server 26.04 LTS – no desktop, I manage it all over SSH |
| Internet | regular home DSL with a static public IPv4 |

## 🧩 What runs on it

| What | How | Who can reach it |
|---|---|---|
| **Caddy** | the "front door" for all websites – gets HTTPS certificates by itself and sends each domain to the right app | everyone (80/443) |
| **Web app 1** | community site for my gaming group – Node.js, PostgreSQL, Discord bot (currently on a test domain) | everyone, via Caddy |
| **Web app 2** | music & radio site – Node.js with 5 PostgreSQL databases | everyone, via Caddy |
| **Web app 3** | my personal website – Node.js | everyone, via Caddy |
| **Project Zomboid** | dedicated game server for friends – started on demand from web app 2, never at boot | players (UDP 16261–16262) |
| **Terraria** | second game server, also on demand from the web | players (TCP 7777) |
| **Ollama** | small local AI model (CPU only) that narrates a text RPG in web app 2 | only the server itself |
| **PostgreSQL 18** | every app has its own database user | only the server itself |
| **pm2** | keeps the apps running and starts them after a reboot | – |
| **SFTP** | so I (or a friend) can upload files – locked to one folder | via SSH |
| **SSH + VPN + Wake-on-LAN** | so I can manage it, or even switch it on, when I'm away | keys only |

More about each service: [docs/services/](docs/services/)

## 🌐 How it's wired

```mermaid
flowchart LR
  INET((Internet)) --> R[Home DSL router<br/>port forwarding + VPN]
  R -- "TCP 80/443" --> C
  R -- "TCP 2222 → 22" --> SSH
  R -- "UDP 16261-16262" --> PZ
  R -- "TCP 7777" --> TR
  subgraph S[Ubuntu server – ufw + fail2ban]
    C[Caddy] --> A1[app1 :3000]
    C --> A2[app2 :3001]
    C --> A3[app3 :3002]
    A1 & A2 & A3 --> DB[(PostgreSQL<br/>localhost)]
    SSH[sshd]
    PZ[Project Zomboid]
    TR[Terraria]
    OL[Ollama AI<br/>localhost] -.- A2
  end
  R --- LAN[Home network]
  S -. "server can't reach my home devices" .-x LAN
```

The router only lets in what the server actually needs:

| Port | What for |
|---|---|
| TCP 80, 443 | websites |
| TCP 2222 → 22 | SSH / SFTP (not on the default port, cuts down the bot noise) |
| UDP 16261–16262 | Project Zomboid |
| TCP 7777 | Terraria |
| UDP (VPN) | VPN into my home network, handled by the router |

The full story: [docs/network.md](docs/network.md)

## 🔒 How I keep it safe

I tried to stack several layers, so that if one fails, the next one still holds:

- **Every app runs as its own user**, without admin rights and with its own database account. Only my admin account can use `sudo`, and `root` is locked.
- **SSH from the internet works only with a key.** No passwords, no root login, only listed users allowed.
- **fail2ban** bans anyone who fails to log in even once – for a week. Do it again and it's a month on every port. It caught 500+ bots in the first few weeks. 🤖
- **Firewall (ufw)** only opens the ports above. And one thing I'm a bit proud of: **the server isn't allowed to connect to the rest of my home network**, so even a hacked app couldn't go after my PC.
- **Upload accounts are jailed** (chroot) – they see only their one app folder, nothing else.
- **Secrets** live only in `.env` files that just the app can read. Database passwords are long random strings I never even see.
- **HTTPS everywhere**, certificates renew themselves, the database listens only locally.
- I **removed everything I didn't need** – desktop, printing, Bluetooth, old web servers, tunnels.

Details: [docs/security.md](docs/security.md)

## 🛠️ My little helper scripts

| Script | What it does for me |
|---|---|
| [check-server.sh](scripts/check-server.sh) | one command that checks basically everything and tells me OK / warning / error |
| [audit-server.sh](scripts/audit-server.sh) | read-only inventory of *everything* – users, keys, ports, services, pm2, databases, cron – for a periodic review |
| [backup-server.sh](scripts/backup-server.sh) | backs up all databases, websites, game worlds and configs every night, keeps 7 days |
| [new-acc.sh](scripts/new-acc.sh) | sets up a new website in one go – users, folders, permissions, SFTP, database, Node.js, autostart |
| [delete-acc.sh](scripts/delete-acc.sh) | removes all of that again |
| [update-server.sh](scripts/update-server.sh) | backup → update → clean up → health check |
| [collect-configs.sh](scripts/collect-configs.sh) & [check-secrets.sh](scripts/check-secrets.sh) | copy configs into this repo with secrets removed, then double-check before I commit |

## 💥 Things that went wrong (and what I learned)

Honestly, this is the part I learned the most from. Some highlights:

| What happened | Why | What I do now |
|---|---|---|
| After a reboot one website was just gone | I started the app but never ran `pm2 save` | save after every change, and the health check watches it |
| An app restarted **7 000+ times** | it was set to production mode with settings missing, so it kept crashing | fixed the config, limited restarts in pm2 |
| Upload account suddenly saw an empty folder | I renamed the app folder, but the mount in `/etc/fstab` still pointed to the old path | fixed the mount; after any rename I search for the old path |
| A brand-new subdomain didn't work for an hour | DNS remembered "this doesn't exist" from before I created it | check the registrar's name server first, then test |
| fail2ban stopped running | I accidentally duplicated a section in its config | always run `fail2ban-client -t` before restarting |
| I leaked a bot token | I copied a piece of a config file without checking it | changed the token right away, and wrote the scripts that clean configs |
| The network was 10× slower than it should be | a damaged cable | the health check now shows link speed |
| 400+ login attempts a day, nobody banned | bots were slow and kept switching IPs | much stricter fail2ban |
| A single log file grew to **6.9 GB** | the crash loop above wrote to a log of an old app name that nothing ever cleaned | deleted it, `pm2-logrotate` on every account |
| My website could run a script **as root** | a sudo rule allowed a helper script that ran a program the game user could replace | rule narrowed to one safe wrapper; found it during a full audit |
| Removing desktop leftovers would have taken the **network** with it | NetworkManager depends on a Bluetooth library on my removal list | dry runs first, every time – the dry run caught it |

All the details: [docs/incidents.md](docs/incidents.md)

## 📚 What I learned

- **Linux:** systemd services and timers, users and groups, permissions and ACLs, mounts, package management.
- **Networking:** NAT and port forwarding, DNS (and its caching surprises), TLS certificates, VPN, Wake-on-LAN, IPv4 vs. IPv6.
- **Security:** hardening SSH, firewall rules in *both* directions, fail2ban, least privilege, handling secrets.
- **Running things for real:** backups, health checks, troubleshooting from logs, and writing it all down.

## 🗂️ What's in this repo

```
docs/        how everything works, incidents, glossary
configs/     cleaned-up config files from the server
scripts/     my admin scripts
diagrams/    network diagram (Mermaid, opens in draw.io too)
```

## 🚀 What's next

Monitoring with alerts, off-site backups and a few more ideas – see the [roadmap](docs/roadmap.md).

Thanks for stopping by! 👋
