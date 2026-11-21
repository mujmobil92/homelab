# PostgreSQL 18

- Listens on `127.0.0.1:5432` only.
- One role per app (same name as the Linux user), role owns only its databases, `REVOKE CONNECT … FROM PUBLIC`.
- Linux user `app1` can run `psql <db>` without a password (peer auth); apps use a password in `DATABASE_URL`.
- `postgres` superuser has no password: `sudo -u postgres psql`.

**New database for an app**
```bash
sudo -u postgres psql -c 'CREATE DATABASE "app2_new" OWNER "app2";' \
                      -c 'REVOKE CONNECT ON DATABASE "app2_new" FROM PUBLIC;'
```

**Rotate an app's DB password (never displayed)**
```bash
U=app3; ENV=/var/www/app3/.env; PASS=$(openssl rand -hex 24)
sudo -u postgres psql -v ON_ERROR_STOP=1 -c "ALTER ROLE \"$U\" PASSWORD '$PASS';"
sudo sed -i -E "s#postgresql://[^:/@]+:[^@]*@#postgresql://$U:${PASS}@#g" "$ENV"
unset PASS; sudo -iu $U pm2 restart all --update-env
```

**Backup / restore** – nightly `pg_dump -Fc` per database (see [backups.md](backups.md)).
```bash
sudo -u postgres pg_restore -d app2_db --clean /var/backups/server/<date>/db-app2_db.dump
```
