#!/usr/bin/env bash
# Valuta revisione.md di una prova fatta a mano (per esempio la squadra di evals/squadra.sh)
# con gli stessi grader regex del caso revisione-singola. Uso: bash evals/valuta-revisione.sh <cartella>
set -euo pipefail
dir="${1:?uso: valuta-revisione.sh <cartella della prova>}"
graders="$(cd "$(dirname "$0")" && pwd)/revisione-singola/graders"
file="$dir/revisione.md"
[ -f "$file" ] || { echo "manca $file" >&2; exit 1; }
passati=0; totale=0
for g in "$graders"/*.md; do
  nome="$(basename "$g" .md)"
  # I grader usano regex JavaScript su tutto il file; [^\n]* resta su una riga, e grep lavora già per righe.
  pat="$(sed -n "s/^pattern: '\(.*\)'$/\1/p" "$g" | sed 's/\[\^\\n\]\*/.*/g')"
  if grep -iEq "$pat" "$file"; then trovato=1; else trovato=0; fi
  if grep -q '^match: not_contains' "$g"; then ok=$((1 - trovato)); else ok=$trovato; fi
  totale=$((totale + 1)); passati=$((passati + ok))
  [ "$ok" -eq 1 ] && echo "PASS  $nome" || echo "FAIL  $nome"
done
echo "PUNTEGGIO $passati/$totale"
