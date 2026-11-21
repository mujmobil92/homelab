# VPN and Wake-on-LAN

**OpenVPN (on the router)**
- Runs on the ASUS router, not on the server → works even when the server is off.
- Mode "local network only": only LAN traffic goes through the tunnel.
- 2048-bit keys, non-default port, separate VPN user (not the router admin).
- Client: OpenVPN Connect with the exported `.ovpn` profile (never committed).

**Wake-on-LAN**
- BIOS: Wake on LAN enabled.
- Linux: `ethtool eno1` shows `Wake-on: g`; persisted with
  `nmcli connection modify netplan-eno1 802-3-ethernet.wake-on-lan magic`.
- From LAN: magic packet script or router *Network Tools → Wake on LAN*.
- From outside: connect VPN → router WoL tool (broadcast from VPN clients is not forwarded).
- Shut down remotely: `ssh server 'sudo poweroff'`.
