# Můj homelab

[English](README.md)

Ahoj, tohle je můj domácí server. Je to starý kancelářský počítač od HP, který stojí pod stolem a běží na něm pár webů pro mě a kamarády. Je zapnutý pořád a připojený přes normální domácí internet.

Nejsem žádný ajťák. Dělám technickou práci, ale Linux a sítě pro mě byly docela nové. Chtěl jsem se je naučit tak, že něco opravdu rozjedu, a ne jen koukat na videa. Spoustu věcí jsem napoprvé (a občas i napodruhé) udělal špatně, tak jsem si zapisoval, co se stalo, do [docs/incidents.md](docs/incidents.md). Upřímně, z toho jsem se naučil nejvíc.

Hesla, klíče, moje skutečné IP adresy, porty, domény a názvy účtů jsou v repu změněné nebo smazané. Jak to před nahráním čistím, je v [docs/publishing.md](docs/publishing.md).

## Počítač

| | |
|---|---|
| PC | HP ProDesk 400 G7 (malá kancelářská skříň) |
| CPU | Intel Core i3-10100 |
| RAM | 16 GB |
| Disky | 256 GB NVMe SSD pro systém a databáze, starý 500 GB HDD pro soubory webů a zálohy |
| Systém | Ubuntu Server 26.04, bez grafiky, ovládám ho přes SSH ze svého PC |

Rychlý není, ale stačí. Zpočátku bylo všechno na starém HDD a na NVMe byly Windows (dual boot), které jsem stejně nepoužíval. V prosinci se na HDD objevily vadné sektory, tak jsem Windows smazal a Ubuntu přesunul na NVMe. Teď systém, programy a databáze jedou z rychlého disku a na HDD zůstaly jen soubory webů (fotky, hudba, nahrané věci) a zálohy. Startuje to mnohem rychleji.

## Co na něm běží

- **Čtyři malé weby** (Node.js a databáze PostgreSQL): jeden pro naši herní partu, jeden pro kamarády s rádiem, chatem, minihrami a textovým RPG, můj osobní web a malý školní web.
- **Caddy**, který stojí před weby a sám se stará o HTTPS (ten zámeček v prohlížeči).
- **Ollama**, malý AI model, který běží jen na tomhle PC a vypráví příběh v textovém RPG. Na tomhle procesoru je trochu pomalejší, ale funguje a je zadarmo.
- **coturn**, pomocník pro hlasové a video hovory v chatu. Díky němu se dva lidi spojí, i když jsou oba za domácím routerem.
- **SFTP**, aby kamarádi mohli nahrávat soubory na svůj web. Každý vidí jen svoji složku.
- **SSH a VPN**, abych mohl věci opravit, i když nejsem doma.

Dřív tam běžely i herní servery (Project Zomboid a Terraria), ale přestali jsme hrát, tak jsem je smazal.

## Jak je to zapojené

```mermaid
flowchart LR
  INET((Internet)) --> R[Domácí router]
  R -- "web 80/443" --> C[Caddy]
  R -- "SSH" --> SSH[SSH]
  R -- "hovory" --> T[coturn]
  subgraph S[Můj server]
    C --> A1[web 1]
    C --> A2[web 2]
    C --> A3[web 3]
    C --> A4[web 4]
    A1 & A2 & A3 & A4 --> DB[(databáze)]
    A2 -.-> OL[Ollama AI]
    T
    SSH
  end
  R --- LAN[Domácí síť]
  S -. "zakázáno" .-x LAN
```

Router pouští dovnitř jen weby, SSH (na jiném portu než výchozím, aby to zkoušelo méně robotů) a porty pro hovory. Všechno ostatní zůstává uvnitř serveru.

## Jak se ho snažím chránit

Četl jsem, že se nemá spoléhat jen na jednu věc, tak jich mám víc:

- Každý web běží pod **vlastním uživatelem** bez admin práv. Když někdo jeden hackne, neměl by se dostat k ostatním.
- Na přihlášení přes SSH potřebuju **svůj klíč a k tomu heslo**. Účty webů se nepřihlásí vůbec.
- **fail2ban** zablokuje každého, kdo se jen jednou splete v přihlášení. Zatím zablokoval přes 500 robotů, což mě dost překvapilo.
- **Firewall** pouští jen to, co je potřeba. Server se navíc nesmí připojit k jiným zařízením u mě doma, takže ani hacknutý web by se nedostal k mému PC.
- Hesla pro aplikace jsou dlouhé náhodné řetězce, které jsem nikdy ani neviděl.
- AI běží zavřená v „kleci“, takže nevidí soubory webů.
- Každou noc se dělá **záloha** a každé ráno skript zkontroluje celý server a řekne mi, jestli je něco špatně.

Víc v [docs/security.md](docs/security.md).

## Moje skriptíky

Napsal jsem si je (s pomocí googlu a nejen jeho), ať si nemusím všechno pamatovat:

| Skript | Co dělá |
|---|---|
| [check-server.sh](scripts/check-server.sh) | zkontroluje asi 70 věcí a řekne OK / pozor / chyba |
| [audit-server.sh](scripts/audit-server.sh) | sepíše všechno na serveru, ať vidím, co se změnilo |
| [backup-server.sh](scripts/backup-server.sh) | každou noc zazálohuje databáze, weby a nastavení |
| [update-node.sh](scripts/update-node.sh) | jednou týdně aktualizuje Node.js, a když se web rozbije, vrátí to zpátky |
| [new-acc.sh](scripts/new-acc.sh) | založí nový web (uživatele, složku, databázi, účet na nahrávání) |
| [delete-acc.sh](scripts/delete-acc.sh) | a zase to celé smaže |

## Co jsem rozbil

Pár mých oblíbených chyb:

- Po restartu web prostě **zmizel**. Zapomněl jsem ho uložit v pm2 (`pm2 save`).
- Aplikace se **restartovala 7 000×**, protože jsem ji přepnul do produkčního režimu a půlka nastavení chyběla.
- Nová subdoména hodinu nefungovala. DNS si pamatovalo „tohle neexistuje“ z doby, než jsem ji vytvořil.
- **Unikl mi token bota**, protože jsem zkopíroval kus konfigurace. Hned jsem ho vyměnil a proto mám teď skripty na čištění.
- Jeden log potichu narostl na **6,9 GB**.
- Úklid starého desktopu by **odinstaloval i síť**. Ještě že jsem to zkusil nejdřív nanečisto.
- Po zpřísnění SSH se **WinSCP nepřihlásil**, ale terminál ano. WinSCP jen neměl nastavený můj klíč.
- HDD začal odcházet. Zjistil jsem to jen díky testu disku po tom, co server jeden den nejel. Celý systém jsem pak přesunul na NVMe, zatímco weby běžely, a přepnul jsem s krátkou pauzou až na konci.
- Můj první nápad na poslední kopii by **mazal soubory v běžícím systému**, protože v kopii byly ještě připojené systémové složky. Všiml jsem si toho na poslední chvíli a nejdřív jsem je odpojil.

Všechno podrobněji: [docs/incidents.md](docs/incidents.md)

## Co dál

1. Vyměnit starý HDD (pořád jsou na něm soubory webů a zálohy)
2. Mít kopii záloh i jinde než na tomhle PC
3. Nějaký monitoring, který mi napíše, když něco spadne
4. Nový síťový kabel (ten současný jede jen na 100 Mb/s)

Celý seznam je v [roadmapě](docs/roadmap.md).
