#!/usr/bin/env bash
# Ricostruisce da zero l'ambiente del progetto e attiva il controllo dei segreti.
# Uso (da Git Bash, dalla radice del progetto o di un worktree): bash scripts/setup.sh
# Dentro Claude Code con la sandbox attiva va lanciato dall'utente, con "!" davanti: la sandbox
# protegge .git/config e la cartella dei plugin, che questo script deve poter scrivere.
set -euo pipefail

cd "$(dirname "$0")/.."
da_rifare=0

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
  chmod +x scripts/hooks/* scripts/*.sh 2>/dev/null || true
  # Si scrive solo se serve: nei worktree e nelle esecuzioni successive il valore c'è già.
  if [ "$(git config --get core.hooksPath 2>/dev/null || true)" = "scripts/hooks" ] \
    || git config core.hooksPath scripts/hooks; then
    echo "  core.hooksPath = scripts/hooks"
  else
    echo "  NON ATTIVO: Git non può scrivere la sua configurazione (di solito è la sandbox di Claude Code)" >&2
    da_rifare=1
  fi
else
  echo "  nessun repository Git: esegui 'git init' e rilancia questo script" >&2
fi

echo "==> Cartelle dati"
mkdir -p data

# Claude Code (dalla 2.1.349) non installa da solo i plugin dichiarati in .claude/settings.json:
# senza questo passo il progetto parte senza guardia, avvisi e revisori.
echo "==> Plugin agent-armor per Claude Code"
MARKETPLACE_PLUGIN="{{REPO_PLUGIN}}"
if [ "$(git rev-parse --git-dir 2>/dev/null)" != "$(git rev-parse --git-common-dir 2>/dev/null)" ]; then
  echo "  worktree: vale l'installazione del progetto principale"
elif ! command -v claude >/dev/null 2>&1; then
  echo "  comando claude non trovato: passo saltato (dopo averlo installato, rilancia questo script)"
elif { claude plugin marketplace list 2>/dev/null | grep -q 'claude-plugins-official' \
      || claude plugin marketplace add anthropics/claude-plugins-official; } </dev/null >/dev/null 2>&1 \
  && claude plugin marketplace add "$MARKETPLACE_PLUGIN" </dev/null >/dev/null 2>&1 \
  && claude plugin install agent-armor@agent-armor --scope project </dev/null >/dev/null 2>&1; then
  echo "  installato in questa cartella, con Superpowers (in una sessione già aperta: /reload-plugins)"
else
  echo "  NON INSTALLATO. Dal terminale, in questa cartella:" >&2
  echo "    claude plugin marketplace add $MARKETPLACE_PLUGIN" >&2
  echo "    claude plugin install agent-armor@agent-armor --scope project" >&2
  da_rifare=1
fi

if [ "$da_rifare" = 1 ]; then
  echo "==> Incompleto: lancia questo script da un terminale, o in Claude Code con: ! bash scripts/setup.sh" >&2
  exit 1
fi
echo "==> Fatto"
