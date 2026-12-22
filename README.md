# My homelab

[Česky](README.cs.md)

Hi, this is my home server. It's an old office PC from HP that sits under my desk and runs a few websites for me and my friends. It's on all the time and it's connected to a normal home internet line.

I'm not an IT pro. I work in a technical job, but Linux and networking were pretty new to me when I started. I wanted to learn them by actually running something instead of just watching videos. A lot of this I got wrong the first time (sometimes the second time too), so I wrote down what happened in [docs/incidents.md](docs/incidents.md). Honestly that's the part I learned the most from.

Passwords, keys, my real IP addresses, ports, domains and account names are changed or removed in this repo. How I clean things up before uploading is in [docs/publishing.md](docs/publishing.md).

## The computer

| | |
|---|---|
| PC | HP ProDesk 400 G7 (small office tower) |
| CPU | Intel Core i3-10100 |
| RAM | 16 GB |
| Disks | 256 GB NVMe SSD for the system and databases, old 500 GB HDD for website files and backups |
| System | Ubuntu Server 26.04, no desktop, I control it over SSH from my PC |

It's not fast, but it's enough. At first everything was on the old HDD and the NVMe had Windows on it (dual boot), which I never used. In December the HDD started showing bad sectors, so I deleted Windows and moved Ubuntu to the NVMe. Now the system, programs and databases run from the fast disk, and the HDD only keeps the website files (photos, music, uploads) and the backups. Everything boots a lot faster.

## What runs on it

- **Four small websites** (Node.js + PostgreSQL database). One for our gaming group, one for friends with a radio, chat, mini games and a text RPG, my personal page and a small school site.
- **Caddy**, which sits in front of the websites and takes care of HTTPS (the little lock in the browser) by itself.
- **Ollama**, a small AI model that runs only on this PC and tells the story in the text RPG. It's slow-ish on this CPU, but it works and it's free.
- **coturn**, a helper for voice and video calls in the chat. It lets two people connect even when both are behind home routers.
- **SFTP**, so friends can upload files to their own website. Each of them can only see their own folder.
- **SSH and VPN**, so I can fix things when I'm not at home.

I used to have game servers on it too (Project Zomboid and Terraria), but we stopped playing, so I removed them.

## How it's connected

```mermaid
flowchart LR
  INET((Internet)) --> R[Home router]
  R -- "web 80/443" --> C[Caddy]
  R -- "SSH" --> SSH[SSH]
  R -- "calls" --> T[coturn]
  subgraph S[My server]
    C --> A1[web 1]
    C --> A2[web 2]
    C --> A3[web 3]
    C --> A4[web 4]
    A1 & A2 & A3 & A4 --> DB[(database)]
    A2 -.-> OL[Ollama AI]
    T
    SSH
  end
  R --- LAN[Home network]
  S -. "blocked" .-x LAN
```

The router only lets in web traffic, SSH (on a different port than the default one, so fewer bots try it) and the ports for calls. Everything else stays inside the server.

## How I try to keep it safe

I read that you shouldn't rely on one thing only, so I stacked a few:

- Every website runs as its **own user** with no admin rights. If one gets hacked, it shouldn't be able to touch the others.
- To log in over SSH I need **my key and my password**. The website accounts can't log in at all.
- **fail2ban** blocks anyone who types a wrong login even once. It has blocked over 500 bots so far, which surprised me a lot.
- The **firewall** only opens what's needed. The server also isn't allowed to connect to other devices in my home, so even a hacked website couldn't get to my PC.
- Passwords for the apps are long random ones that I never even saw.
- The AI runs locked in a "sandbox", so it can't read the websites' files.
- Every night there's a **backup**, and every morning a script checks the whole server and tells me if something is wrong.

More details in [docs/security.md](docs/security.md).

## My little scripts

I wrote these (with a lot of googling and help) so I don't have to remember everything:

| Script | What it does |
|---|---|
| [check-server.sh](scripts/check-server.sh) | checks about 70 things and says OK / warning / error |
| [audit-server.sh](scripts/audit-server.sh) | writes down everything on the server, so I can see what changed |
| [backup-server.sh](scripts/backup-server.sh) | nightly backup of databases, websites and settings |
| [update-node.sh](scripts/update-node.sh) | updates Node.js once a week and goes back if a website breaks |
| [new-acc.sh](scripts/new-acc.sh) | sets up a new website (user, folder, database, upload account) |
| [delete-acc.sh](scripts/delete-acc.sh) | deletes it all again |

## Things I broke

Some of my favourite mistakes:

- After a reboot a website just **disappeared**. I forgot to save it in pm2 (`pm2 save`).
- An app **restarted 7 000 times** because I switched it to production mode with half the settings missing.
- A new subdomain didn't work for an hour. DNS remembered "this doesn't exist" from before I created it.
- I **leaked a bot token** by copying a piece of a config file. I changed it right away and that's why I have the cleaning scripts now.
- One log file quietly grew to **6.9 GB**.
- Cleaning up old desktop stuff would have **removed the network** too. Good thing I tried it as a test first.
- After making SSH stricter, **WinSCP couldn't log in**, but the terminal could. WinSCP just didn't have my key set.
- The HDD started to fail. I only found out because I ran a disk test after the server went down for a day. So I moved the whole system to the NVMe while the sites kept running, and only switched over with a short break at the end.
- My first idea for the final copy would have **deleted files from the running system**, because some system folders were still mounted inside the copy. I caught it just in time and unmounted them first.

All of them with more detail: [docs/incidents.md](docs/incidents.md)

## What's next

1. Replace the old HDD (it still holds the website files and backups)
2. Keep a copy of the backups somewhere else than this PC
3. Some monitoring that sends me a message when something goes down
4. A new network cable (the current one only does 100 Mb/s)

The full list is in the [roadmap](docs/roadmap.md).
