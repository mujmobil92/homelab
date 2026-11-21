# Incidents and troubleshooting log

Format: symptom → diagnosis → root cause → fix → prevention.

## 1. Web apps missing after a reboot
- **Symptom:** after a firmware update and reboot one site returned `502 Bad Gateway` (Caddy up, app down).
- **Diagnosis:** `systemctl is-active pm2-<user>` → active; `pm2 ls` → empty list.
- **Root cause:** the app had been started manually but `pm2 save` was never run, so `pm2 resurrect` at boot had nothing to restore.
- **Fix:** start from `ecosystem.config.js`, `pm2 save`.
- **Prevention:** health check lists pm2 processes per user and tests every app port.

## 2. Crash loop with 7 000+ restarts
- **Symptom:** app port not responding, high restart counter in `pm2 ls`.
- **Diagnosis:** `pm2 logs` → `PRODUCTION CONFIGURATION INCOMPLETE (.env)`: SMTP and captcha keys missing.
- **Root cause:** `NODE_ENV=production` set before the required settings existed; pm2 restarted the app forever.
- **Fix:** stopped the app, switched to development for testing, set `SITE_URL` for the test domain.
- **Prevention:** `max_restarts` in pm2 config; health check reports stopped/errored apps.

## 3. SFTP user sees an empty folder
- **Symptom:** WinSCP shows `/web` empty.
- **Diagnosis:** `findmnt`, `/etc/fstab` → bind mount source was `/var/www/<old-name>`, which existed but was empty.
- **Root cause:** the app folder had been renamed; at boot systemd created the missing old path and bind-mounted the empty directory.
- **Fix:** `umount -l`, corrected fstab, `mount`, removed the empty folder, updated symlinks and `.bashrc`.
- **Prevention:** after any path change: `grep -r <old-path> /etc /home/<user>`.

## 4. New subdomain not resolving (NXDOMAIN)
- **Symptom:** site works on mobile data, not at home; `DNS_PROBE_FINISHED_NXDOMAIN`.
- **Diagnosis:** `Resolve-DnsName name -Server <authoritative NS>` → record missing; the SOA serial had not changed → registrar had not published yet. Later the authoritative server answered but home resolvers still returned NXDOMAIN.
- **Root cause:** registrar publishing delay + negative caching at the ISP resolver (up to 1 h).
- **Fix:** waited for publication; flushed local cache; switched clients to public resolvers.
- **Prevention:** create DNS records first, verify on the authoritative NS, only then query from home.

## 5. Let's Encrypt certificate failed
- **Symptom:** Caddy log: `no solvers available for remaining challenges`.
- **Root cause:** first attempt ran before the DNS record was visible to Let's Encrypt.
- **Fix:** reload Caddy once DNS was correct; certificate obtained on retry. Also verified no `AAAA` record existed (only IPv4 is forwarded).

## 6. fail2ban stopped after a config change
- **Symptom:** `Failed to access socket path … Is fail2ban running?`
- **Root cause:** the same `[sshd]` and `[recidive]` sections appended twice to one file.
- **Fix:** rewrote the file, `fail2ban-client -t`, restart; 520 bans restored from its database.
- **Prevention:** test configuration before every restart.

## 7. Slow SSH brute force not banned
- **Observation:** 423 failed attempts from 248 IPs in ~20 hours, zero bans.
- **Root cause:** attackers rotate IPs and stay under the default 5 tries / 10 minutes.
- **Fix:** 1 try per day → 7-day ban, recidive jail, silent DROP.

## 8. Leaked bot token
- **Cause:** a config excerpt was shared with an insufficient filter.
- **Fix:** token rotated in the developer portal, app restarted.
- **Prevention:** `collect-configs.sh` + `check-secrets.sh`, `.gitignore` for `.env`.

## 9. Slow network link
- **Symptom:** health check reported 100 Mb/s, later 10 Mb/s.
- **Root cause:** damaged Ethernet cable (speed fluctuating between checks).
- **Fix:** cable replacement (Cat6) – planned; the health check will confirm 1000 Mb/s.

## 10. Removing the desktop safely
- **Risk:** removing GNOME could remove NetworkManager and cut remote access; purging leftovers offered to delete GRUB from `/boot/grub`.
- **Approach:** `apt-mark manual` for network/SSH packages, dry runs with `apt -s` and a grep for critical packages, answered **No** to the GRUB prompt, verified `grub-efi` and ran `update-grub` before rebooting.
- **Side issue:** 32-bit (i386) copies of Bluetooth/mDNS packages kept coming back as dependencies of leftover printer/scanner packages; resolved with `apt-cache rdepends --installed` and removing the dependants.
- **Result:** 300+ packages and 400+ MB removed, RAM in use dropped from 1.5 GB to 0.8 GB.

## 11. VPN profile export returned 404
- **Cause:** the router had not finished generating 2048-bit keys.
- **Fix:** toggled the OpenVPN server and waited; export then worked.

## 12. Wake-on-LAN over VPN
- **Observation:** magic packet script works in the LAN but not over VPN.
- **Cause:** router does not forward broadcasts from VPN clients into the LAN.
- **Fix:** use the router's built-in WoL tool through the VPN; WoL setting persisted with `nmcli`.
