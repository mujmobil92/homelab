# Network

## Topology

```
                 Internet
                    │  static public IPv4 (203.0.113.10)
          ┌─────────┴─────────┐
          │ ASUS DSL-AC55U    │  NAT, port forwarding, OpenVPN server,
          │ 192.168.1.1       │  Wake-on-LAN tool, DHCP
          └─────────┬─────────┘
                    │ 192.168.1.0/24
      ┌─────────────┼──────────────────┐
      │             │                  │
 Ubuntu server   home PCs          phones, TV …
 192.168.1.7     (admin PC, laptop)
 ufw + fail2ban
```

The Mermaid version (rendered by GitHub) is in [README.md](../README.md) and [diagrams/network.mmd](../diagrams/network.mmd).

## Port forwarding (router → server)

| Public | Proto | Internal | Service |
|---|---|---|---|
| 80 | TCP | 192.168.1.7:80 | Caddy (HTTP → HTTPS redirect, ACME challenge) |
| 443 | TCP | 192.168.1.7:443 | Caddy (HTTPS) |
| 2222 | TCP | 192.168.1.7:22 | SSH / SFTP |
| 16261–16262 | UDP | 192.168.1.7 | Project Zomboid |
| VPN port | UDP | router itself | OpenVPN (LAN access only, not full tunnel) |

Router remote administration from WAN must stay disabled (verify after every firmware update).

## Inside the server

| Port | Bound to | Service | Reachable from |
|---|---|---|---|
| 22 | all | sshd | internet via 2222, LAN |
| 80/443 | all | Caddy | internet |
| 3000–3002 | all (blocked by ufw) | Node.js apps | localhost only (via Caddy) |
| 3100 | 192.168.1.7 | internal Node.js app | LAN only (ufw rule) |
| 5432 | 127.0.0.1 | PostgreSQL | localhost only |
| 16261 UDP | all | Project Zomboid | internet |
| 27015 TCP | all (blocked by ufw) | game query/RCON | not exposed |

## DNS

- Domains are registered at two Czech registrars; each app has an `A` record pointing to the public IPv4. No `AAAA` records for the server, because only IPv4 is forwarded.
- Bare domains redirect to `www.` in Caddy.
- Lesson: a lookup made *before* a record is published is cached as NXDOMAIN (negative caching, SOA minimum TTL). Check the authoritative server first:
  `Resolve-DnsName new.example.net -Server ns.registrar.net` or `dig @ns.registrar.net new.example.net`.

## Egress isolation

The server is allowed to talk to the router only for DNS (53) and DHCP (67). Everything else towards `192.168.1.0/24` is denied, so a compromised service on the server cannot scan or attack devices in the home network. Replies to connections *from* the LAN (my SSH sessions) still work because ufw is stateful.

## Remote access

- **SSH** with keys from the internet, port 2222.
- **OpenVPN** on the router: when connected, a laptop is effectively inside the home LAN (router admin, Wake-on-LAN, LAN-only services).
- **Wake-on-LAN:** enabled in BIOS and persisted in NetworkManager (`802-3-ethernet.wake-on-lan magic`). Magic packets sent from a VPN client are not forwarded by the router as broadcast, so waking is done with the router's built-in WoL tool over VPN.
