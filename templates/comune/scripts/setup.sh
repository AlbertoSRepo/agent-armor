#!/usr/bin/env bash
# Ricostruisce da zero l'ambiente del progetto e attiva il controllo dei segreti.
# Uso (da Git Bash, dalla radice del progetto o di un worktree): bash scripts/setup.sh
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Controllo strumenti"
for tool in {{STRUMENTI}}; do
  if command -v "$tool" >/dev/null 2>&1; then echo "  ok    $tool"; else echo "  MANCA $tool" >&2; fi
done
if command -v gitleaks >/dev/null 2>&1; then
  echo "  ok    gitleaks (scansione completa dei segreti nel pre-commit)"
else
  echo "  info  gitleaks non trovato: il pre-commit usa solo le espressioni regolari di riserva."
  echo "        Consigliato: https://github.com/gitleaks/gitleaks#installing"
fi

echo "==> File .env"
if [ ! -f .env ]; then
  cp .env.example .env
  echo "  creato .env da .env.example: compila i valori"
else
  echo "  .env già presente"
fi

echo "==> Cartelle scrivibili dalla sandbox (cache dei pacchetti)"
{{CMD_CARTELLE_SANDBOX}}

echo "==> Ambiente"
{{CMD_SYNC}}

echo "==> Hook Git pre-commit (controllo segreti)"
if git rev-parse --git-dir >/dev/null 2>&1; then
  git config core.hooksPath scripts/hooks
  chmod +x scripts/hooks/* scripts/*.sh 2>/dev/null || true
  echo "  core.hooksPath = scripts/hooks"
else
  echo "  nessun repository Git: esegui 'git init' e rilancia questo script" >&2
fi

echo "==> Cartelle dati"
mkdir -p data

echo "==> Fatto"
