# Homelab

[Česká verze](README.cs.md)

This is my home server. It's an old HP office PC under my desk running a few websites, two game servers for my friends and a small local AI model. It's on all the time, connected to an ordinary home DSL line.

I built it to learn Linux, networking and security on something real instead of only reading about them. Pretty much everything here I got wrong at least once before it worked, and I wrote those mistakes down in [docs/incidents.md](docs/incidents.md). That file taught me more than anything else in this repo.

There are no passwords, keys, real domain names or my public IP in here. How I clean the configs before committing them is in [docs/publishing.md](docs/publishing.md).

## Hardware

| | |
|---|---|
| PC | HP ProDesk 400 G7 Microtower |
| CPU | Intel Core i3-10100, 4 cores / 8 threads |
| RAM | 16 GB (2 × 8 GB) |
| Disks | 500 GB HDD with Ubuntu, 256 GB NVMe with Windows (dual boot) |
| OS | Ubuntu Server 26.04 LTS, no desktop, managed over SSH |
| Internet | home DSL with a static public IPv4 |

It's not fast, but it doesn't need to be. The slowest part is the HDD, you notice it when the Zomboid server loads its world.

## What runs on it

- **Caddy** sits in front of all the websites. It gets the HTTPS certificates by itself and sends each domain to the right app.
- **Three Node.js web apps:** a site for our gaming group with a Discord bot, a site for friends with a radio, mini-games and a text RPG, and my personal website. Each one runs under its own Linux user with its own PostgreSQL database and its own pm2.
- **Project Zomboid and Terraria.** They don't run all the time. Friends start them from the website and they shut down on their own after 10 minutes with nobody online.
- **Ollama** with a small model (gemma3 4B) that narrates the text RPG. It runs on the CPU only and nothing outside the server can talk to it.
- **SFTP** so friends can upload files for their site. Each upload account is locked into one folder.
- **SSH, VPN and Wake-on-LAN** so I can manage the server, or switch it on, when I'm not at home.

Details for each service are in [docs/services/](docs/services/).

## How it's connected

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

The router forwards only 80 and 443 for the websites, 2222 for SSH (moved off 22 to cut down the bot noise) and the two game ports. The apps, the database and Ollama listen only on `127.0.0.1`, so the only way in from outside is through Caddy. More in [docs/network.md](docs/network.md).

## Security

I didn't want a single setting to be the only thing between the internet and my data, so there are several layers:

- Every app has its own Linux user without sudo and its own database account. Only my admin account has sudo, and root is locked.
- SSH from the internet only accepts keys. No passwords, no root, and only users on an allow list.
- fail2ban bans an IP after one failed login, for a week. If it comes back, it gets a month on all ports. It has banned over 500 addresses so far.
- The firewall lets in only the ports above. It also stops the server from connecting to anything else in my home network, so even a hacked app couldn't get to my PC. That's the rule I'm happiest with.
- The website can start the game servers, but only through two small scripts that switch straight to the game's own user.
- Secrets live only in `.env` files that the app itself can read. Database passwords are random strings I've never actually seen.
- Now and then I do a full audit: who has keys, which ports are open, what's running and why. The last one found a forgotten SSH key, a 6.9 GB log file and a sudo rule that was more dangerous than it looked.

More in [docs/security.md](docs/security.md).

## My scripts

| Script | What it does |
|---|---|
| [check-server.sh](scripts/check-server.sh) | quick health check, prints OK / warning / error for about 60 things |
| [audit-server.sh](scripts/audit-server.sh) | full read-only inventory of the server for the audit |
| [backup-server.sh](scripts/backup-server.sh) | nightly backup of databases, websites, game worlds and configs, keeps 7 days |
| [new-acc.sh](scripts/new-acc.sh) | sets up a new website: users, folders, permissions, SFTP, database, Node.js, autostart |
| [delete-acc.sh](scripts/delete-acc.sh) | removes all of that again |
| [update-server.sh](scripts/update-server.sh) | backup, update, clean up, health check |
| [collect-configs.sh](scripts/collect-configs.sh), [check-secrets.sh](scripts/check-secrets.sh) | copy configs into this repo without secrets and check again before a commit |

## Things I broke

A few of the ones I learned the most from:

| What happened | Why | What I do now |
|---|---|---|
| After a reboot a website was just gone | I started the app but never ran `pm2 save` | save after every change, the health check watches it |
| An app restarted over 7 000 times | production mode with half the settings missing | fixed the config, limited restarts |
| An upload account suddenly saw an empty folder | I renamed the app folder and forgot the mount in `/etc/fstab` | after any rename I grep for the old path |
| A new subdomain didn't work for an hour | DNS cached "doesn't exist" from before I created it | check the registrar's name server first |
| fail2ban stopped | I pasted the same config section twice | `fail2ban-client -t` before every restart |
| I leaked a bot token | copied a piece of config without checking it | rotated the token, wrote the cleaning scripts |
| 400+ login attempts a day and nobody banned | slow bots rotating IPs | much stricter fail2ban |
| One log file grew to 6.9 GB | it belonged to an old app name, so nothing cleaned it | deleted it, log rotation on every account |
| The website could run a script as root | a sudo rule allowed a script that ran a program the game user could replace | narrowed the rule, found it during the audit |
| Removing leftover desktop packages would have taken the network with it | NetworkManager depends on a Bluetooth library that was on the list | always a dry run first, and I read the list |

All of them in detail: [docs/incidents.md](docs/incidents.md)

## What's next

An off-site copy of the backups, monitoring that messages me when something goes down, and a new network cable, because the current one only does 100 Mb/s. The full list is in the [roadmap](docs/roadmap.md).
