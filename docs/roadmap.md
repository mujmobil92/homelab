# Roadmap

- [x] Move the system and databases to the NVMe (Windows removed) – [incident #24](incidents.md)
- [ ] **Replace the HDD** – it still holds website files and backups and has bad sectors
- [ ] Off-disk backup copy (second disk, then encrypted off-site)
- [ ] Replace damaged Ethernet cable (1 Gb/s)
- [x] Full audit and cleanup (December 2026) – [incidents](incidents.md) #13–#18
- [x] Review of changes from another session, second cleanup – #19–#23
- [x] Log rotation for all pm2 accounts
- [x] Central Node.js with weekly update and rollback
- [x] Daily health check and weekly audit as systemd timers
- [x] Disk health (SMART, bad sectors) in the health check
- [x] Game servers retired completely (users, files, ports, i386 libraries)
- [ ] Regular restore test (monthly)
- [ ] External uptime monitoring with alerts
- [ ] Metrics dashboard (CPU, RAM, disk, services)
- [ ] Ansible playbook to rebuild the server from scratch
