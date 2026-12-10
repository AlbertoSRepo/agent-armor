#!/usr/bin/env bash
# Hook pre-commit: blocca il commit se in staging ci sono segreti, file .env o file pesanti.
# Attivo tramite core.hooksPath (scripts/hooks/pre-commit), impostato da scripts/setup.sh.
# Eseguibile anche a mano: bash scripts/check-secrets.sh
#
# Generato dal plugin agent-armor. Adatta al progetto solo la sezione "FILE PESANTI".
set -euo pipefail

# Dimensione massima di un file in staging, in KB (sovrascrivibile: CHECK_SECRETS_MAX_KB=20000 git commit ...)
MAX_KB="${CHECK_SECRETS_MAX_KB:-5120}"
fail=0

# Nomi dei file in staging separati da NUL: gestisce spazi e caratteri speciali.
# R incluso: un "git mv config.txt .env" deve essere bloccato come un file nuovo.
while IFS= read -r -d '' f; do
  base="${f##*/}"

  # File .env: ammessi solo i modelli, a qualsiasi profondità
  case "$base" in
    .env.example|.env.sample|.env.template) ;;
    .env|.env.*)
      echo "BLOCCATO: file .env in staging: $f" >&2; fail=1; continue ;;
  esac

  [ "$base" = ".gitkeep" ] && continue

  # FILE PESANTI: adatta cartelle ed estensioni al progetto
  case "$f" in
    data/*|*.pt|*.pth|*.ckpt|*.onnx|*.safetensors|*.h5|*.pkl|*.npy|*.npz|*.parquet|\
    *.mp4|*.mkv|*.mov|*.avi|*.wav|*.zip|*.7z|*.tar|*.tar.gz|*.tgz)
      echo "BLOCCATO: file pesante o di dati in staging: $f" >&2; fail=1; continue ;;
  esac

  # Limite di dimensione sul contenuto in staging (copre le estensioni non previste sopra)
  size="$(git cat-file -s ":$f" 2>/dev/null || echo 0)"
  if [ "$size" -gt $((MAX_KB * 1024)) ]; then
    echo "BLOCCATO: $f pesa $((size / 1024)) KB, oltre il limite di ${MAX_KB} KB" >&2; fail=1
  fi
done < <(git diff --cached --name-only -z --diff-filter=ACMR)

# Segreti nel contenuto: gitleaks se installato, e in ogni caso le espressioni regolari qui sotto.
# Le due cose si completano: gitleaks conosce molti più formati, ma scarta i valori a bassa entropia
# (per esempio un token di prova fatto di lettere ripetute), che le regex invece fermano.
if command -v gitleaks >/dev/null 2>&1; then
  if ! gitleaks git --pre-commit --staged --redact --no-banner --verbose >&2; then
    echo "BLOCCATO: gitleaks ha trovato possibili segreti nelle modifiche in staging" >&2
    fail=1
  fi
fi
{
  # Hugging Face, GitHub, chiavi private, AWS, Anthropic/OpenAI, Google, Slack
  patterns='hf_[A-Za-z0-9]{30,}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{40,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|(AKIA|ASIA)[0-9A-Z]{16}|aws_secret_access_key[[:space:]]*[=:][[:space:]]*[A-Za-z0-9/+=]{40}|sk-[A-Za-z0-9_-]{32,}|AIza[0-9A-Za-z_-]{35}|xox[abprs]-[A-Za-z0-9-]{10,}'
  aggiunte="$(git diff --cached -U0 --no-color --diff-filter=ACMR | grep -E '^\+' | grep -vE '^\+\+\+ ' || true)"
  if printf '%s\n' "$aggiunte" | grep -Eq "$patterns"; then
    echo "BLOCCATO: possibile token o segreto nelle modifiche in staging:" >&2
    printf '%s\n' "$aggiunte" | grep -En "$patterns" \
      | sed -E 's/(hf_|gh[pousr]_|github_pat_|AKIA|ASIA|sk-|AIza|xox[abprs]-)[A-Za-z0-9_/+=-]+/\1***/g' >&2
    fail=1
  fi
}

if [ "$fail" -ne 0 ]; then
  echo "Commit annullato dal controllo segreti (scripts/check-secrets.sh). Non usare --no-verify: correggi lo staging." >&2
  exit 1
fi
