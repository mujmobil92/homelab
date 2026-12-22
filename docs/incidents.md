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

## 13. A 6.9 GB log file nobody noticed
- **Found by:** full audit (`audit-server.sh`) – one home directory used 9.2 GB.
- **Diagnosis:** `du -ah ~/.pm2 | sort -h` → a single `<old-app-name>-error.log` of 6.9 GB.
- **Root cause:** the crash loop from #2 wrote to a log under the app's *old* pm2 name. `pm2 flush` only clears logs of current apps, and nothing rotated logs.
- **Fix:** checked the current log paths (`pm2 describe`), truncated and deleted the orphaned file.
- **Prevention:** `pm2-logrotate` on every pm2 account (10 MB × 5 files).

## 14. The website could run a script as root
- **Found by:** reviewing `/etc/sudoers.d` during the audit.
- **Situation:** the web user could start game servers via two root-owned wrapper scripts – fine – but a third rule also allowed a helper script **as root** that ran `pm2` with `PATH` pointing to a folder owned by the game user.
- **Risk:** whoever controls the game account (e.g. through a game mod) could place a fake `pm2` there and get root.
- **Fix:** removed the rule (the web only needs the wrapper, which already drops to the game user). Checked with `visudo -cf` before installing, `sudo -l -U <user>` after, then tested start/stop from the web.
- **Lesson:** a sudo rule is only as safe as everything the allowed script executes.

## 15. Game server started at every boot
- **Symptom:** Project Zomboid (several GB of RAM) was running after each reboot although players start it from the web.
- **Root cause:** `pm2 resurrect` starts **every** process in the saved list, including ones that were stopped when saved.
- **Fix:** moved the app definition to a config file ([example](../configs/pm2/pz-server.config.example.js)), removed it from the saved list (`pm2 delete` + `pm2 save --force`). The start wrapper runs `pm2 start <config>`, so the web works exactly as before. The empty pm2 daemon still starts at boot, so the game runs in its own systemd cgroup and not inside the web app's.
- **Prevention:** never `pm2 save` on the game account while the game is running.

## 16. Terraria server quit right after start
- **Symptom:** started from the web, the log ended with `Server started … exit … Saving before exit`.
- **Root cause:** the dedicated server reads commands from stdin; started without a terminal it received end-of-file and treated it as `exit`. (The UPnP warning in the same log was a red herring – ports are forwarded manually.)
- **Fix:** the server runs inside a detached `tmux` session; the web can still send console commands through the tmux socket.

## 17. App listening on all interfaces
- **Found by:** `ss -tlnp` – one app on `*:4001`, the others on `127.0.0.1`.
- **Impact:** none in practice (ufw blocked it), but a single disabled firewall would have exposed the app directly, without TLS.
- **Fix:** `listen(port, process.env.HOST || "127.0.0.1")` – one line in the app; Caddy is the only public entry again.

## 18. Second desktop cleanup – the dry run saved the network
- **Goal:** remove ~360 remaining desktop packages (GTK, WebKit, PipeWire, GNOME apps, input methods, codecs).
- **Approach:** a script that simulates `apt-get -s purge --autoremove` for each candidate and refuses ones that would take away manually installed or critical packages.
- **What it caught:** removing everything at once would have removed `ffmpeg` (needed by app2) and `ubuntu-server`; three candidates were kept for that.
- **What it missed:** `network-manager` was still on the final list – NetworkManager depends on `libbluetooth3`. Found by reading the list before confirming; a loop testing each candidate for that one package named the culprit.
- **Result:** ~300 packages and ~600 MB removed in total, network, Wake-on-LAN and all services verified afterwards.
- **Lesson:** automate the checks, but still read the list – a server without NetworkManager is only reachable with a monitor.

## 19. The HDD started failing
- **Found by:** a long SMART self-test after an unexplained 1.5-day outage (12–14 Dec), then the second audit.
- **Data:** `Extended offline – Completed: read failure` at 10 % of the test; `Reallocated_Sector_Ct 1`, `Current_Pending_Sector 2`, `Offline_Uncorrectable 1`, 52 975 power-on hours (~6 years). Overall health still says `PASSED`.
- **Meaning:** not critical yet, but the typical start of a dying disk. PostgreSQL also needed over a minute to start after the outage.
- **Done:** the health check now has a DISK section that turns into an error as soon as the bad-sector counts grow past this baseline.
- **Next:** new disk / move the system to the NVMe; backups to a second disk.

## 20. Changes made in another session, reviewed afterwards
- **Situation:** for a few days the server was changed with the help of a different AI assistant (SSH hardening, game servers removed, new app, central Node.js, ClamAV, Caddy logging).
- **How I reviewed it:** a read-only script that compares with the previous audit and reads the system's own records – every `sudo` command from the journal, `apt` history, user/group changes, files under `/etc` and `/usr/local` newer than the last audit (with secrets masked).
- **Found:** most changes were good; leftovers and gaps fixed in #21–#23.
- **Lesson:** the journal of `sudo` commands is an audit trail you get for free – it answered "what exactly happened on the 15th" in minutes.

## 21. WinSCP could not log in, the terminal could
- **Symptom:** `Authentication failed` in WinSCP; the log showed `Connection closed by authenticating user opsuser … [preauth]` without any `Failed password`.
- **Cause:** the new SSH config required `AuthenticationMethods publickey,password`. OpenSSH in PowerShell used the key from `~/.ssh` automatically; WinSCP had no key configured, never got past the first step and so never sent the password.
- **Fix:** gave WinSCP the desktop's key (converted to `.ppk`). Lesson: `sshd -T -C user=…,addr=…` shows the effective config for one user and source address.

## 22. One app pinned to an old Node.js
- **Found by:** reading the units during the review. Units for three apps used `/opt/nodejs/current`; the fourth, generated by `pm2 startup`, contained the full versioned path – the weekly update would have skipped it, and the update's health check did not test that site either.
- **Fix:** rewrote the unit from a working one, added the site to the update's checks and to `check-server`, removed the old Node copies.

## 23. Removing the i386 architecture
- **Situation:** 23 32-bit libraries were left from the game server (SteamCMD). `apt` refused: `libc6:i386` is marked *essential*.
- **Why it was safe:** essential applies to the package name, but these were the second, unused architecture; the 64-bit `libc6` stayed. Purged with `--allow-remove-essential` (apt makes you type a confirmation sentence), then `dpkg --remove-architecture i386`, `apt-get check`, no failed units.

## 24. Moving the system to the NVMe without a long outage
- **Why:** the HDD with the system had bad sectors (#19); the NVMe held an unused Windows install.
- **Before deleting Windows:** it no longer booted (boot entry lost), so I mounted its partition read-only (`mount -t ntfs3 -o ro`), checked user folders and the recycle bin, and exported Chrome bookmarks from the `Bookmarks` JSON file to an HTML file any browser can import.
- **Layout:** system, programs, PostgreSQL and the AI model on the NVMe; website files (`/var/www`) and backups stay on the HDD, bind-mounted to the same paths, so no app config changed. `nofail` on the HDD mounts, and a systemd drop-in for all `pm2-*` units (`pm2-.service.d/hdd.conf`, `RequiresMountsFor=/var/www`) so websites wait for the HDD.
- **Steps:** new GPT (EFI + ext4), `rsync -aAXHx` while everything ran, then a short outage: stop services, final `rsync --delete`, `grub-install` + `update-grub` in a chroot, new UEFI entry.
- **Near miss:** for the chroot I had bind-mounted `/dev`, `/proc`, `/sys`, `/run` into the target. Running the final `rsync --delete` with those still mounted could have deleted files of the *running* system. Unmounted first and added excludes for them.
- **Gotchas:** the final sync overwrote the freshly generated `grub.cfg`, so the bootloader step had to run again after it. Ubuntu's signed GRUB expects `--bootloader-id=ubuntu`; I used `--no-nvram` and created the UEFI entry myself with `efibootmgr`.
- **Remote-safe switch:** instead of changing the boot order, `efibootmgr -n` (BootNext) boots the NVMe once. If it had hung, a plain power cycle would have brought back the old system. It booted fine, then the order was made permanent and the old system removed from the HDD (only `var/www` and `var/backups` kept).
- **Afterwards:** the GRUB menu still showed on every boot – `/etc/default/grub` did not exist at all, so GRUB used its 5-second default. Recreated it with `GRUB_TIMEOUT=0`, `GRUB_TIMEOUT_STYLE=hidden`, `GRUB_RECORDFAIL_TIMEOUT=0`.

## 25. coturn failed after a reboot
- **Symptom:** `coturn.service failed`; log: `Listener address to use: 127.0.0.1 … Cannot configure any meaningful IP listener address`.
- **Cause:** it started before the network card had its address, saw only loopback and exited; systemd gave up after 5 quick restarts.
- **Fix:** drop-in with `After=network-online.target`, `Restart=on-failure`, `RestartSec=10` ([config](../configs/systemd/coturn.service.d/wait-network.conf)).
- **Related:** after the same reboot the RPG site's status page said `yt-dlp`/`ffmpeg` "not found" – its check gives each tool 4 s and caches failures for 5 min; with everything starting at once from the HDD they were just slow. Not a server problem.
