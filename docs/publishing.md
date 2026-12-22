# Jak repozitář očistit a nahrát na GitHub (pro mě)

Postup dělám **na serveru jako `opsuser`**. Server se na GitHub připojí sám a konfigurace mám hned po ruce.

## 0. Zlatá pravidla

- Do repa nikdy nejde: `.env`, hesla, tokeny, otisky hesel (`$2a$…`), soukromé klíče, `.ovpn`, zálohy, veřejná IP, skutečné domény.
- Před **každým** commitem: `bash scripts/check-secrets.sh` a `git diff --staged`.
- Když něco unikne: **nejdřív heslo nebo token vyměnit**, teprve potom řešit repo. Smazání souboru v dalším commitu nestačí, v historii zůstane.

## 1. Repozitář na GitHubu (v prohlížeči)

1. github.com → **+** → **New repository**
2. Name: `homelab`, **Private** (veřejné ho udělám až po kontrole), **nezaškrtávat** „Add a README“
3. **Create repository**

## 2. Příprava na serveru

```bash
sudo apt install -y git unzip
cd ~ && unzip homelab.zip      # zip nahraný přes WinSCP do /home/opsuser
cd ~/homelab
```

Jméno a **soukromý** e-mail pro commity. Adresu najdeš na GitHubu: Settings → Emails → zaškrtni *Keep my email address private* a zkopíruj adresu `…@users.noreply.github.com`.
```bash
git config --global user.name "mujmobil92"
git config --global user.email "CISLO+mujmobil92@users.noreply.github.com"
git config --global init.defaultBranch main
```

## 3. Klíč pro GitHub (deploy key, jen pro tohle repo)

```bash
ssh-keygen -t ed25519 -f ~/.ssh/github_homelab -C "homelab deploy key" -N ""
cat ~/.ssh/github_homelab.pub
```
Vypsaný řádek: GitHub → repo `homelab` → **Settings → Deploy keys → Add deploy key** → vložit, zaškrtnout **Allow write access** → Add.

```bash
cat >> ~/.ssh/config <<'EOF'

Host github-homelab
    HostName github.com
    User git
    IdentityFile ~/.ssh/github_homelab
    IdentitiesOnly yes
EOF
chmod 600 ~/.ssh/config
ssh -T github-homelab        # odpověz "yes"; čekám: "Hi mujmobil92/homelab! You've successfully authenticated..."
```

## 4. Očištění konfigurace

```bash
cp scripts/sanitize.map.example scripts/sanitize.map
nano scripts/sanitize.map
```
Do `sanitize.map` napiš **skutečné hodnoty → náhradu**: veřejnou IP, MAC adresu, všechny domény (nejdelší jako první) a jména, která nechceš ukázat. Soubor je v `.gitignore`, na GitHub se nikdy nedostane.

```bash
git init
sudo bash scripts/collect-configs.sh   # zkopíruje konfiguraci ze serveru a vymaže citlivé údaje
bash scripts/check-secrets.sh          # musí skončit: OK - nothing suspicious found.
```
Pak si soubory v `configs/` projdi očima (`less configs/caddy/Caddyfile`). Skript je pomocník, kontrola je na mně.

## 5. První commit a push

```bash
git add .
git status                              # zkontroluj seznam: žádné .env, sanitize.map, *.bak
git commit -m "Initial homelab documentation, configs and scripts"
git remote add origin github-homelab:mujmobil92/homelab.git
git push -u origin main
```
Obnov stránku repa na GitHubu. Soubory tam jsou a README se zobrazí i se schématem.

## 6. Další změny (pořád dokola)

```bash
cd ~/homelab
sudo bash scripts/collect-configs.sh    # jen když se měnila konfigurace serveru
bash scripts/check-secrets.sh
git add .
git status
git commit -m "Popis změny anglicky, např. Add uptime monitoring docs"
git push
```

## 7. Zveřejnění

Až je vše zkontrolované: repo → Settings → General → *Danger Zone* → **Change visibility → Public**. Pak repo připnout na profil (Profil → Customize your pins).
