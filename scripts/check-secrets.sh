#!/usr/bin/env bash
# =====================================================================
#  check-secrets - last check before git commit
#  Usage (repo root): bash scripts/check-secrets.sh
#  Fails if anything that looks like a secret or a real value from
#  sanitize.map is found in files that git would commit.
# =====================================================================
cd "$(dirname "$0")/.."
FOUND=0
FILES=$(git ls-files --cached --others --exclude-standard 2>/dev/null || find . -type f -not -path './.git/*')

PATTERNS=(
  'postgres(ql)?://[A-Za-z0-9_.-]+:[A-Za-z0-9_%+.~-]{4,}@'   # DB URL with a literal password
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'            # private keys
  '\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}'         # bcrypt hashes
  'ssh-(ed25519|rsa) AAAA'                        # public keys (not secret, but personal)
  '(PASS(WORD)?|SECRET|TOKEN|API_?KEY)[A-Z_]*[[:space:]]*=[[:space:]]*["'"'"']?[^R$[:space:]"'"'"']'
  '[MN][A-Za-z0-9]{23,}\.[A-Za-z0-9_-]{6}\.[A-Za-z0-9_-]{27,}'  # Discord bot token
  'ghp_[A-Za-z0-9]{36}'                           # GitHub token
)
for p in "${PATTERNS[@]}"; do
  if echo "$FILES" | grep -v '^scripts/check-secrets.sh$' | xargs -r grep -nIE -- "$p" 2>/dev/null | grep -v REDACTED; then FOUND=1; fi
done

if [ -f scripts/sanitize.map ]; then
  while IFS= read -r line; do
    case "$line" in ''|\#*) continue;; esac
    real=$(printf '%s' "$line" | sed -E 's/[[:space:]]*(->|\t)[[:space:]]*.*$//')
    [ -n "$real" ] || continue
    if echo "$FILES" | grep -vE '^scripts/sanitize\.map$' | xargs -r grep -nIF -- "$real" 2>/dev/null; then FOUND=1; fi
  done < scripts/sanitize.map
fi

if [ "$FOUND" -eq 1 ]; then
  echo; echo "!!! Possible secrets found above. Fix them before committing."; exit 1
fi
echo "OK - nothing suspicious found."
