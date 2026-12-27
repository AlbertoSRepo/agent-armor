#!/usr/bin/env bash
# Hook SessionStart del plugin agent-armor.
# Nei progetti configurati aggiunge al contesto una riga sul livello e, solo se serve,
# gli avvisi su protezioni non attive o regole da aggiornare. Fuori da questi progetti tace.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

dir="$(progetto_dir)"
conf="$dir/.claude/progetto.conf"
[ -f "$conf" ] || exit 0
read -r -d "" _ || true   # consuma l'input JSON dell'hook

livello="$(conf_get livello "$conf")"
stack="$(conf_get stack "$conf")"
echo "agent-armor: livello ${livello:-?}, stack ${stack:-?}. Regole di processo in .claude/rules/workflow.md."

avvisi=()

# Fase del progetto (livelli standard ed esteso)
if [ "$livello" != "leggero" ]; then
  fase="$(conf_get fase "$conf")"
  rischi="$dir/docs/fondazione/rischi.md"
  if [ "$fase" = "fondazione" ]; then
    echo "Fase: FONDAZIONE. Niente codice di produzione: si lavora sui documenti in docs/fondazione/ e sugli spike (branch spike/<nome>, mai uniti). Si prosegue con /agent-armor:fondazione."
  elif [ -f "$rischi" ]; then
    aperti="$(grep -Ec '\|[[:space:]]*aperto[[:space:]]*\|[[:space:]]*$' "$rischi" || true)"
    scattati="$(grep -Ec '\|[[:space:]]*scattato[[:space:]]*\|[[:space:]]*$' "$rischi" || true)"
    echo "Fase: implementazione. Decisioni in docs/fondazione/fondazione.md, rischi aperti: ${aperti:-0} (docs/fondazione/rischi.md). Rileggili all'inizio di ogni brainstorming."
    if [ "${scattati:-0}" -gt 0 ]; then
      avvisi+=("rischi scattati in docs/fondazione/rischi.md: ${scattati}. Prima di continuare proponi all'utente /agent-armor:fondazione rivedi <decisione>.")
    fi
  else
    echo "Fase: implementazione."
  fi
fi

# Worktree nel livello esteso: qui si lavora a un piano, l'integrazione è altrove.
if [ "$livello" = "esteso" ]; then
  git_dir="$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null || true)"
  case "$git_dir" in
    */worktrees/*) echo "Worktree su $(git -C "$dir" branch --show-current): non modificare status.md e non unire branch; stato e integrazione spettano alla sessione principale." ;;
  esac
fi

hooks_path="$(git -C "$dir" config --get core.hooksPath 2>/dev/null || true)"
if [ "${hooks_path%/}" != "scripts/hooks" ] || [ ! -f "$dir/scripts/hooks/pre-commit" ]; then
  avvisi+=("Il controllo dei segreti pre-commit NON è attivo (core.hooksPath='${hooks_path}'). Prima di qualsiasi commit proponi all'utente di eseguire: bash scripts/setup.sh")
fi

# Piattaforma e sandbox (la sandbox è nelle impostazioni dei livelli standard ed esteso)
piatt="$(piattaforma)"
settings="$dir/.claude/settings.json"
sandbox_attesa=0
[ -f "$settings" ] && grep -q '"sandbox"' "$settings" && sandbox_attesa=1
case "$piatt" in
  windows)
    if [ "$livello" != "leggero" ]; then
      avvisi+=("Windows nativo: la sandbox di Claude Code qui non esiste e i comandi girano senza confine (restano permessi e hook). Per i progetti standard ed esteso è consigliato lavorare in WSL2: vedi docs/wsl2.md nel repository di agent-armor.")
    fi ;;
  wsl|linux)
    case "$dir" in
      /mnt/[a-z]/*) [ "$piatt" = wsl ] && avvisi+=("il progetto è sul disco Windows ($dir): in WSL2 è lento e la sandbox lavora peggio. Spostalo nel filesystem di WSL, per esempio in ~/progetti (vedi docs/wsl2.md).") ;;
    esac
    if [ "$sandbox_attesa" = 1 ] && { ! command -v bwrap >/dev/null 2>&1 || ! command -v socat >/dev/null 2>&1; }; then
      avvisi+=("la sandbox è configurata ma mancano bubblewrap o socat, quindi i comandi girano senza sandbox. Proponi all'utente: sudo apt-get install bubblewrap socat (poi riavvia Claude Code).")
    fi ;;
esac

# Superpowers: versione installata diversa da quella con cui il plugin è stato provato
if v_sp="$(superpowers_diversa)"; then
  avvisi+=("Superpowers installato v${v_sp}, agent-armor è provato con la ${SUPERPOWERS_PROVATO}.x: se il flusso cambia comportamento, segnalalo all'utente (la suite in evals/ del plugin misura le differenze).")
fi

v_conf="$(conf_get versione_plugin "$conf")"
v_plugin="$(plugin_version)"
if [ -n "$v_plugin" ] && [ "$v_conf" != "$v_plugin" ]; then
  avvisi+=("Le regole del progetto vengono dal plugin v${v_conf:-?}, installato v${v_plugin}: suggerisci all'utente /agent-armor:verifica per aggiornarle.")
fi

if [ -f "$dir/CLAUDE.md" ] && grep -Eq '\[\[[A-Za-z]' "$dir/CLAUDE.md"; then
  avvisi+=("CLAUDE.md contiene segnaposto [[...]] non compilati: chiedi all'utente i dati mancanti quando serve.")
fi

for a in ${avvisi[@]+"${avvisi[@]}"}; do
  echo "ATTENZIONE: $a"
done
exit 0
