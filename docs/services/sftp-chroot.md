# SFTP with chroot

**Why:** people who only upload files should see only their app folder – nothing else on the server – and get no shell.

**How it works**
- Group `sftponly`; user `<app>-sftp` has shell `/usr/sbin/nologin` and is in the app's group.
- sshd: `ChrootDirectory /srv/sftp/%u`, `ForceCommand internal-sftp -d /web -u 0002`.
- OpenSSH requires the chroot directory to be owned by root and not writable, so the real app folder is **bind-mounted** one level below: `/var/www/app1 → /srv/sftp/app1-sftp/web` ([fstab](../../configs/fstab/sftp-bind.fstab)).
- Folder permissions: setgid on directories + default ACL `g::rwX` → files uploaded by the SFTP user stay writable for the app user.
- The app accounts themselves (`app1`…) are not in `AllowUsers` at all, so file transfer always goes through the jailed account. (Earlier they could log in and a `no-sftp` wrapper blocked file transfer; removing their SSH access entirely is simpler and safer.)

**Client:** WinSCP / FileZilla, protocol SFTP, port 2022 (internet) or 22 (LAN). Disable "preserve timestamp / set permissions" (only the file owner may change them).

**Check:** `findmnt | grep sftp`
