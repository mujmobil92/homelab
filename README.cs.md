# 🏠 Můj homelab

🇬🇧 [English version](README.md)

Ahoj! Tohle je můj domácí server: starý kancelářský počítač pod stolem, na kterém nonstop běží moje weby a herní server pro kamarády. Připojený je přes úplně normální domácí internet.

Postavil jsem ho, abych se Linux, sítě a zabezpečení opravdu naučil, ne o nich jen četl. Všechno, co tu najdeš, jsem sám nastavil, několikrát rozbil, opravil a zapsal.

> Hesla, klíče, moje veřejná IP a skutečné domény tu nenajdeš, z repa jsou vyčištěné. Jak to dělám, je v [docs/publishing.md](docs/publishing.md).

---

## 🎯 Co jsem chtěl

- Mít doma vlastní weby a herní server, dostupné odkudkoli přes HTTPS.
- Mít všechno od sebe oddělené. Když někdo hackne jednu aplikaci, nesmí se dostat k ostatním, k systému ani k dalším zařízením doma.
- Aby se o to dalo snadno starat: zdokumentované, skriptované, zálohované a zkontrolované.

## 🖥️ Hardware

Nic extra, starší kancelářské PC úplně stačí:

| | |
|---|---|
| Počítač | HP ProDesk 400 G7 Microtower |
| CPU | Intel Core i3-10100 (4 jádra / 8 vláken) |
| RAM | 16 GB (2 × 8 GB, dual channel) |
| Disky | 500 GB HDD pro Ubuntu, 256 GB NVMe s Windows (dual boot, výchozí Ubuntu) |
| Systém | Ubuntu Server 26.04 LTS, bez grafiky, všechno spravuju přes SSH |
| Internet | běžné domácí DSL se statickou veřejnou IPv4 |

## 🧩 Co na něm běží

| Co | Jak | Kdo se tam dostane |
|---|---|---|
| **Caddy** | „vstupní dveře“ pro všechny weby: sám si zařídí HTTPS certifikáty a každou doménu pošle na správnou aplikaci | kdokoli (80/443) |
| **Web 1** | komunitní web pro naši herní partu: Node.js, PostgreSQL, Discord bot (zatím na testovací doméně) | kdokoli, přes Caddy |
| **Web 2** | hudební a rádio web: Node.js s 5 databázemi PostgreSQL | kdokoli, přes Caddy |
| **Web 3** | můj osobní web: Node.js | kdokoli, přes Caddy |
| **Project Zomboid** | herní server pro kamarády, zapíná se na požádání z webu 2, nikdy sám po startu | hráči (UDP 16261–16262) |
| **Terraria** | druhý herní server, taky na požádání z webu | hráči (TCP 7777) |
| **Ollama** | malý lokální AI model (jen na procesoru), který vypráví textové RPG na webu 2 | jen server sám |
| **PostgreSQL 18** | každá aplikace má vlastního databázového uživatele | jen server sám |
| **pm2** | drží aplikace v chodu a po restartu je znovu spustí | – |
| **SFTP** | abych já (nebo kamarád) mohl nahrávat soubory, zamčené do jedné složky | přes SSH |
| **SSH + VPN + Wake-on-LAN** | abych server spravoval, nebo ho i zapnul, když nejsem doma | jen s klíčem |

Víc o každé službě: [docs/services/](docs/services/) · Schéma sítě: [docs/network.md](docs/network.md)

## 🔒 Jak ho chráním

Snažil jsem se poskládat víc vrstev, aby při selhání jedné držela další:

- **Každá aplikace běží pod vlastním uživatelem**, bez administrátorských práv a s vlastním účtem do databáze. `sudo` má jen můj admin účet, `root` je zamčený.
- **SSH z internetu jen s klíčem.** Žádná hesla, žádný root, jen povolení uživatelé.
- **fail2ban** zablokuje každého, kdo se jen jednou netrefí do přihlášení, a to na týden. Když to zkusí znovu, dostane měsíc na všech portech. Za první týdny zachytil přes 500 robotů. 🤖
- **Firewall (ufw)** pouští jen potřebné porty. A jedna věc, na kterou jsem trochu hrdý: **server se nesmí připojit do mojí domácí sítě**, takže ani hacknutá aplikace by se nedostala k mému PC.
- **Účty na nahrávání jsou zamčené** (chroot), vidí jen svoji jednu složku a nic víc.
- **Hesla a klíče** jsou jen v `.env` souborech, které může číst jen daná aplikace. Hesla do databází jsou dlouhé náhodné řetězce, které ani nevidím.
- **HTTPS všude**, certifikáty se obnovují samy, databáze poslouchá jen lokálně.
- **Vyhodil jsem všechno, co nepotřebuju:** grafické prostředí, tiskárny, Bluetooth, staré webové servery, tunely.

Podrobnosti: [docs/security.md](docs/security.md)

## 🛠️ Moje pomocné skripty

| Skript | Co za mě udělá |
|---|---|
| [check-server.sh](scripts/check-server.sh) | jedním příkazem zkontroluje skoro všechno a řekne OK / pozor / chyba |
| [audit-server.sh](scripts/audit-server.sh) | jen čte a sepíše *úplně všechno*: účty, klíče, porty, služby, pm2, databáze, cron, na pravidelnou revizi |
| [backup-server.sh](scripts/backup-server.sh) | každou noc zazálohuje databáze, weby, herní světy i konfiguraci, drží 7 dní |
| [new-acc.sh](scripts/new-acc.sh) | založí nový web naráz: uživatele, složky, práva, SFTP, databázi, Node.js, autostart |
| [delete-acc.sh](scripts/delete-acc.sh) | a zase to celé smaže |
| [update-server.sh](scripts/update-server.sh) | záloha → aktualizace → úklid → kontrola |
| [collect-configs.sh](scripts/collect-configs.sh) a [check-secrets.sh](scripts/check-secrets.sh) | zkopírují konfiguraci sem do repa bez citlivých údajů a před commitem to ještě jednou ověří |

## 💥 Co se pokazilo (a co jsem se z toho naučil)

Upřímně, z tohohle jsem se naučil nejvíc. Pár příkladů:

| Co se stalo | Proč | Co dělám teď |
|---|---|---|
| Po restartu jeden web prostě zmizel | aplikaci jsem spustil, ale neuložil (`pm2 save`) | ukládám po každé změně a hlídá to kontrolní skript |
| Aplikace se restartovala **7 000×** | běžela v produkčním režimu bez potřebného nastavení, takže pořád padala | opravená konfigurace, omezený počet restartů |
| Účet na nahrávání najednou viděl prázdnou složku | přejmenoval jsem složku webu, ale `/etc/fstab` pořád ukazoval na starou cestu | opravené připojení, po každém přejmenování hledám starou cestu |
| Nová subdoména hodinu nefungovala | DNS si pamatovalo „tohle neexistuje“ z doby, než jsem ji vytvořil | nejdřív ověřit u DNS serveru registrátora, až pak zkoušet |
| Přestal běžet fail2ban | omylem jsem v konfiguraci zdvojil sekci | před restartem vždy `fail2ban-client -t` |
| Unikl mi token bota | zkopíroval jsem kus konfigurace bez kontroly | token hned vyměněn, a vznikly skripty na čištění konfigurace |
| Síť byla 10× pomalejší, než měla | poškozený kabel | kontrolní skript teď ukazuje rychlost linky |
| 400+ pokusů o přihlášení denně a nikdo zablokovaný | roboti byli pomalí a střídali IP adresy | mnohem přísnější fail2ban |
| Jeden log narostl na **6,9 GB** | ten nekonečný restart zapisoval do logu starého názvu aplikace a nikdo ho nemazal | smazán, `pm2-logrotate` na všech účtech |
| Můj web mohl spustit skript **jako root** | pravidlo v sudo povolovalo skript, který spouštěl program, jejž mohl herní uživatel podstrčit | pravidlo zúžené na jeden bezpečný skript; našel jsem to při auditu |
| Úklid zbytků desktopu by vzal i **síť** | NetworkManager závisí na knihovně pro Bluetooth, která byla v seznamu | vždycky nejdřív nanečisto, simulace to zachytila |

Všechny detaily: [docs/incidents.md](docs/incidents.md)

## 📚 Co jsem se naučil

- **Linux:** systemd služby a časovače, uživatelé a skupiny, práva a ACL, připojování složek, správa balíčků.
- **Sítě:** NAT a přesměrování portů, DNS (a jeho překvapení s cache), TLS certifikáty, VPN, Wake-on-LAN, IPv4 vs. IPv6.
- **Zabezpečení:** zabezpečení SSH, pravidla firewallu *oběma* směry, fail2ban, minimální oprávnění, práce s hesly a tokeny.
- **Provoz naostro:** zálohy, kontroly stavu, hledání chyb v logách a zapisování všeho, co dělám.

## 🗂️ Co je v repu

```
docs/        jak všechno funguje, incidenty, slovníček pojmů
configs/     vyčištěné konfigurační soubory ze serveru
scripts/     moje správcovské skripty
diagrams/    schéma sítě (Mermaid, jde otevřít i v draw.io)
```

## 🚀 Co dál

Monitoring s upozorněními, zálohy mimo server a pár dalších nápadů: [roadmap](docs/roadmap.md).

Díky, že ses zastavil! 👋
