# Tahák pojmů (k pohovoru)

Jedna věta = co to je. Druhá = proč to mám já.

| Pojem | Co to je | Proč u mě |
|---|---|---|
| **Reverzní proxy (Caddy)** | Server, který přijímá všechny webové požadavky a podle domény je posílá na správnou aplikaci. | Jeden veřejný vstup na 80/443 pro všechny weby, automatické HTTPS certifikáty. |
| **TLS / HTTPS certifikát** | Šifruje spojení prohlížeč–server a dokazuje, že doména patří mně. | Let's Encrypt zdarma, Caddy ho obnovuje sám. |
| **NAT a port forwarding** | Router má jednu veřejnou IP a podle čísla portu posílá provoz na konkrétní zařízení v síti. | 80/443/2022/herní porty → server. |
| **DNS A záznam** | Překládá doménu na IPv4 adresu. | Každý web má A záznam na mou veřejnou IP. |
| **Negativní cache DNS** | Odpověď „neexistuje“ si resolvery pamatují (až hodinu). | Proto nová subdoména chvíli nefungovala. |
| **SSH klíč** | Pár soukromý/veřejný klíč místo hesla, nedá se uhodnout. | Z internetu se admin přihlásí jen klíčem. |
| **SFTP** | Přenos souborů šifrovaně přes SSH (náhrada FTP). | Nahrávání webů přes WinSCP. |
| **chroot** | Uživatel je „zamčený“ v jedné složce a nevidí zbytek systému. | SFTP účty vidí jen svůj web. |
| **bind mount** | Jedna složka se „zrcadlí“ na jiné místo v systému. | Složka webu se objeví uvnitř chrootu SFTP. |
| **ufw (firewall)** | Pravidla, který provoz smí na server a ze serveru. | Dovnitř jen potřebné porty, ven se server nedostane do domácí sítě. |
| **Egress filtering** | Omezení **odchozího** provozu. | Napadený server nezaútočí na moje PC. |
| **fail2ban** | Čte logy a IP s neúspěšným přihlášením zablokuje ve firewallu. | Ban po 1 pokusu, opakovaně 30 dní. |
| **systemd služba / timer** | Systém, který spouští a hlídá služby; timer je náhrada cronu. | pm2 po startu, noční zálohy. |
| **pm2** | Správce Node.js aplikací: spouští je na pozadí, restartuje při pádu. | Každý web pod vlastním uživatelem. |
| **Princip minimálních oprávnění** | Každý dostane jen práva, která nutně potřebuje. | Web nemá sudo, databáze vidí jen svoji. |
| **ACL / setgid** | Jemnější práva k souborům; setgid zajistí, že nové soubory patří skupině složky. | Web i SFTP účet můžou upravovat stejné soubory. |
| **VPN** | Šifrovaný tunel, přes který jsem „jako doma“. | Správa routeru a probuzení serveru zvenku. |
| **Wake-on-LAN** | Speciální síťový paket zapne vypnutý počítač. | Server zapínám přes router. |
| **Zálohy s rotací** | Pravidelné kopie, staré se automaticky mažou. | 7 dní zpětně, každá DB zvlášť. |
| **sudoers** | Pravidla, kdo smí co spustit s cizími právy (třeba jako root). | Admin smí bez hesla spustit jen SFTP server (WinSCP s právy roota), nic jiného. |
| **Rotace logů** | Logy se po dosažení velikosti rozdělí a staré se mažou. | Jeden zapomenutý log měl 6,9 GB, teď to hlídá `pm2-logrotate`. |
| **Suchý běh (dry run)** | Příkaz jen ukáže, co by udělal, ale nic nezmění (`apt -s`). | Odhalil, že by úklid odinstaloval i síť. |
| **Bind adresa** | Na které síťové adrese aplikace poslouchá (`127.0.0.1` = jen uvnitř serveru). | Aplikace poslouchají jen lokálně, ven vede jen Caddy. |
| **Sandbox v systemd** | Služba běží v „kleci“: vidí jen vybrané složky, systém jen ke čtení. | Ollama běží pod účtem webu, ale jeho soubory ani `.env` nevidí. |
| **Audit trail přes sudo** | Systém zapisuje každý příkaz spuštěný přes sudo do žurnálu. | Podle něj jsem zpětně zjistil, co se na serveru měnilo. |
