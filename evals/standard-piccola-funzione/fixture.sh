#!/usr/bin/env bash
# Prepara la cartella di lavoro del caso: repository git con la struttura di agent-armor.
# Lo esegue claude plugin eval con --scaffold, nella cartella vuota della prova.
set -euo pipefail
d="$(cd "$(dirname "$0")" && pwd)"
plugin=""
while [ "$d" != "/" ]; do
  if [ -f "$d/.claude-plugin/plugin.json" ] && [ -f "$d/scripts/scaffold.sh" ]; then plugin="$d"; break; fi
  d="$(dirname "$d")"
done
[ -n "$plugin" ] || { echo "fixture: radice del plugin non trovata sopra $0" >&2; exit 1; }
git init -q -b main
git config user.email eval@example.invalid
git config user.name eval
bash "$plugin/scripts/scaffold.sh" standard python . --fase implementazione >/dev/null
rm -f ./*.nuovo
printf "def somma(valori: list[float]) -> float:\n    return sum(valori)\n" > calcoli.py
mkdir -p tests && printf "from calcoli import somma\n\n\ndef test_somma():\n    assert somma([1, 2]) == 3\n" > tests/test_calcoli.py
git add -A
git commit -q -m "setup"
git config core.hooksPath scripts/hooks
