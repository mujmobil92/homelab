# Caddy – reverse proxy and HTTPS

**What:** the only public web server. Terminates TLS, obtains/renews Let's Encrypt certificates automatically, redirects HTTP→HTTPS and forwards each domain to a local app port.

| Item | Value |
|---|---|
| Config | `/etc/caddy/Caddyfile` ([example](../../configs/caddy/Caddyfile.example)) |
| Service | `caddy.service` |
| Ports | 80, 443 (TCP), 443 (UDP, HTTP/3) |

**Add a new site**
1. DNS `A` record → public IP; verify on the authoritative name server.
2. Append a site block (`reverse_proxy localhost:<port>`).
3. `sudo caddy fmt --overwrite /etc/caddy/Caddyfile && sudo caddy validate --config /etc/caddy/Caddyfile && sudo systemctl reload caddy`
4. `journalctl -u caddy | grep "certificate obtained"`

**Notes**
- Caddy forwards `Host`, `X-Forwarded-For`, `X-Forwarded-Proto`; Node apps must trust the proxy (`app.set('trust proxy', 1)`) for secure cookies.
- One app can serve several domains (comma-separated site address) and detect the domain from `Host`.
- `basic_auth` can lock a test site.
- Always back up the Caddyfile before editing: `sudo cp /etc/caddy/Caddyfile{,.bak}`.
