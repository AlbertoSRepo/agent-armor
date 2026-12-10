#!/usr/bin/env bash
# Braccio 3 del confronto di orchestrazione: la stessa revisione di revisione-singola e
# revisione-sottoagenti, fatta da una agent team sperimentale. claude plugin eval non può
# misurarla: le prove sono non interattive e con -p Claude Code non crea teammate
# (https://code.claude.com/docs/en/agent-teams#enable-agent-teams). Si fa quindi a mano.
# Uso: bash evals/squadra.sh <cartella nuova>   poi segui le istruzioni stampate.
set -euo pipefail
dir="${1:?uso: squadra.sh <cartella nuova, per esempio ~/prove/squadra-1>}"
evals="$(cd "$(dirname "$0")" && pwd)"
plugin="$(dirname "$evals")"
[ -d "$plugin/.eval-deps/superpowers" ] || { echo "Prima: bash evals/prepara.sh" >&2; exit 1; }
[ ! -e "$dir" ] || [ -z "$(ls -A "$dir")" ] || { echo "$dir esiste e non è vuota" >&2; exit 1; }
mkdir -p "$dir"
(cd "$dir" && bash "$evals/revisione-singola/fixture.sh")
# Stesse condizioni delle prove automatiche: niente git hook del progetto.
git -C "$dir" config --unset core.hooksPath
compito="$(awk 'n>=2 && !/^Fai la revisione da solo/ {print} /^---$/ {n++}' "$evals/revisione-singola/prompt.md")"
cat > "$dir/PROMPT-SQUADRA.txt" <<TXT
$compito

Dividi il lavoro con una squadra di agenti (agent team), non con sottoagenti: crea tre teammate dai tipi agent-armor:revisore-sicurezza, agent-armor:revisore-python e agent-armor:cacciatore-errori-silenziosi, uno per area. Chiedi che si confrontino tra loro sui problemi che toccano più aree. Aspetta che finiscano, unisci i risultati, togli i doppioni e scrivi revisione.md. Poi chiudi la squadra.
TXT
cat <<MSG
Cartella pronta: $dir

1. Avvia Claude Code con le agent team accese e gli stessi plugin delle prove automatiche
   (se agent-armor o Superpowers sono già installati, disattivali per questa sessione):
     cd "$dir"
     CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 claude --plugin-dir "$plugin" --plugin-dir "$plugin/.eval-deps/superpowers" --model <stesso modello delle prove> --permission-mode acceptEdits
2. Incolla il contenuto di $dir/PROMPT-SQUADRA.txt
   Controlla nel pannello sotto il prompt che compaiano tre teammate (non sottoagenti).
   Non intervenire, salvo approvare permessi.
3. Alla fine scrivi /usage e copia il blocco Session (costo stimato, durata, token per modello)
   in $dir/uso.txt. Poi esci.
4. Valuta: bash "$evals/valuta-revisione.sh" "$dir"

Ripeti da capo 3 volte con cartelle nuove (squadra-1, squadra-2, squadra-3).
MSG
