# Homelab

[English version](README.md)

Tohle je můj domácí server. Je to starý kancelářský počítač od HP, který stojí pod stolem a běží na něm pár webů, dva herní servery pro kamarády a malý lokální AI model. Je zapnutý pořád a připojený přes obyčejné domácí DSL.

Postavil jsem ho, abych se Linux, sítě a zabezpečení naučil na něčem skutečném, a ne jen z návodů. Skoro všechno tady jsem aspoň jednou udělal špatně, než to začalo fungovat. Ty chyby mám sepsané v [docs/incidents.md](docs/incidents.md) a naučily mě víc než cokoli jiného v tomhle repu.

Hesla, klíče, skutečné domény ani moji veřejnou IP tu nenajdeš. Jak konfigurace před commitem čistím, je popsané v [docs/publishing.md](docs/publishing.md).

## Hardware

| | |
|---|---|
| PC | HP ProDesk 400 G7 Microtower |
| CPU | Intel Core i3-10100, 4 jádra / 8 vláken |
| RAM | 16 GB (2 × 8 GB) |
| Disky | 500 GB HDD s Ubuntu, 256 GB NVMe s Windows (dual boot) |
| Systém | Ubuntu Server 26.04 LTS, bez grafiky, správa přes SSH |
| Internet | domácí DSL se statickou veřejnou IPv4 |

Žádné dělo to není, ale na tohle stačí. Nejpomalejší je HDD, to poznáš, když Zomboid načítá svět.

## Co na něm běží

- **Caddy** stojí před všemi weby. Sám si vyřídí HTTPS certifikáty a každou doménu pošle na správnou aplikaci.
- **Tři weby v Node.js:** stránky naší herní party s Discord botem, web pro kamarády s rádiem, minihrami a textovým RPG a můj osobní web. Každý běží pod vlastním uživatelem a má vlastní databázi v PostgreSQL a vlastní pm2.
- **Project Zomboid a Terraria.** Neběží pořád. Kamarádi si je zapnou na webu a když tam 10 minut nikdo není, samy se vypnou.
- **Ollama** s malým modelem (gemma3 4B), který vypráví to textové RPG. Jede jen na procesoru a zvenku se k němu nikdo nedostane.
- **SFTP**, aby kamarádi mohli nahrávat soubory na svůj web. Každý účet vidí jen svoji jednu složku.
- **SSH, VPN a Wake-on-LAN**, abych server mohl spravovat, nebo ho i zapnout, když nejsem doma.

Podrobnosti ke každé službě jsou v [docs/services/](docs/services/).

## Jak je to zapojené

```mermaid
flowchart LR
  INET((Internet)) --> R[Domácí DSL router<br/>přesměrování portů + VPN]
  R -- "TCP 80/443" --> C
  R -- "TCP 2222 → 22" --> SSH
  R -- "UDP 16261-16262" --> PZ
  R -- "TCP 7777" --> TR
  subgraph S[Ubuntu server – ufw + fail2ban]
    C[Caddy] --> A1[app1 :3000]
    C --> A2[app2 :3001]
    C --> A3[app3 :3002]
    A1 & A2 & A3 --> DB[(PostgreSQL<br/>localhost)]
    SSH[sshd]
    PZ[Project Zomboid]
    TR[Terraria]
    OL[Ollama AI<br/>localhost] -.- A2
  end
  R --- LAN[Domácí síť]
  S -. "server se k mým zařízením nedostane" .-x LAN
```

Router pouští dovnitř jen 80 a 443 pro weby, 2222 pro SSH (přesunuté z 22, aby bylo méně robotů) a porty pro obě hry. Aplikace, databáze i Ollama poslouchají jen na `127.0.0.1`, takže zvenku se dá dostat jedině přes Caddy. Víc v [docs/network.md](docs/network.md).

## Zabezpečení

Nechtěl jsem, aby mezi internetem a mými daty stálo jen jedno nastavení, takže je tam víc vrstev:

- Každý web má vlastního linuxového uživatele bez sudo a vlastní účet do databáze. Sudo má jen můj admin účet a root je zamčený.
- SSH z internetu bere jen klíče. Žádná hesla, žádný root a jen uživatelé ze seznamu.
- fail2ban zablokuje IP po jednom špatném přihlášení, a to na týden. Když to zkusí znovu, dostane měsíc na všech portech. Zatím zablokoval přes 500 adres.
- Firewall pouští dovnitř jen porty výše. Navíc serveru zakazuje připojit se k čemukoli jinému v mé domácí síti, takže ani hacknutý web by se nedostal k mému PC. Na tohle pravidlo jsem nejvíc pyšný.
- Web umí zapnout herní servery, ale jen přes dva malé skripty, které se hned přepnou na vlastního uživatele hry.
- Hesla a klíče jsou jen v `.env` souborech, které čte jen daná aplikace. Hesla do databází jsou náhodné řetězce, které jsem nikdy ani neviděl.
- Občas udělám celý audit: kdo má klíče, které porty jsou otevřené, co běží a proč. Poslední našel zapomenutý SSH klíč, 6,9GB log a pravidlo v sudo, které bylo nebezpečnější, než vypadalo.

Víc v [docs/security.md](docs/security.md).

## Moje skripty

| Skript | Co dělá |
|---|---|
| [check-server.sh](scripts/check-server.sh) | rychlá kontrola, u zhruba 60 věcí řekne OK / pozor / chyba |
| [audit-server.sh](scripts/audit-server.sh) | jen čte a sepíše celý server, podklad pro audit |
| [backup-server.sh](scripts/backup-server.sh) | každou noc zazálohuje databáze, weby, herní světy a konfiguraci, drží 7 dní |
| [new-acc.sh](scripts/new-acc.sh) | založí nový web: uživatele, složky, práva, SFTP, databázi, Node.js, autostart |
| [delete-acc.sh](scripts/delete-acc.sh) | a zase to celé smaže |
| [update-server.sh](scripts/update-server.sh) | záloha, aktualizace, úklid, kontrola |
| [collect-configs.sh](scripts/collect-configs.sh), [check-secrets.sh](scripts/check-secrets.sh) | zkopírují konfiguraci do repa bez citlivých údajů a před commitem to ještě zkontrolují |

## Co jsem rozbil

Pár případů, ze kterých jsem se naučil nejvíc:

| Co se stalo | Proč | Co dělám teď |
|---|---|---|
| Po restartu jeden web prostě zmizel | spustil jsem ho, ale neuložil (`pm2 save`) | ukládám po každé změně a hlídá to kontrolní skript |
| Aplikace se restartovala přes 7 000× | produkční režim, ve kterém chyběla polovina nastavení | opravená konfigurace, omezený počet restartů |
| Účet na nahrávání najednou viděl prázdnou složku | přejmenoval jsem složku webu a zapomněl na `/etc/fstab` | po každém přejmenování hledám starou cestu |
| Nová subdoména hodinu nefungovala | DNS si pamatovalo „neexistuje“ z doby, než jsem ji založil | nejdřív ověřím u DNS serveru registrátora |
| fail2ban přestal běžet | vložil jsem stejnou sekci konfigurace dvakrát | před každým restartem `fail2ban-client -t` |
| Unikl mi token bota | zkopíroval jsem kus konfigurace bez kontroly | token vyměněn, vznikly skripty na čištění |
| 400+ pokusů o přihlášení denně a nikdo zablokovaný | pomalí roboti, kteří střídali IP | mnohem přísnější fail2ban |
| Jeden log narostl na 6,9 GB | patřil starému názvu aplikace, takže ho nic nemazalo | smazán, rotace logů na všech účtech |
| Web mohl spustit skript jako root | pravidlo v sudo povolovalo skript, který spouštěl program, jejž mohl herní uživatel podstrčit | pravidlo zúžené, našel jsem to při auditu |
| Úklid zbytků desktopu by odinstaloval i síť | NetworkManager závisí na knihovně pro Bluetooth, která byla v seznamu | vždycky nejdřív nanečisto a seznam si přečtu |

Všechno podrobně: [docs/incidents.md](docs/incidents.md)

## Co dál

Kopie záloh mimo server, monitoring, který mi napíše, když něco spadne, a nový síťový kabel, protože ten současný jede jen na 100 Mb/s. Celý seznam je v [roadmapě](docs/roadmap.md).
