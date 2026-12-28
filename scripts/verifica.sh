#!/usr/bin/env bash
# Controlla che la struttura del progetto sia coerente con il suo livello e con la versione del plugin.
# Uso: verifica.sh [cartella-progetto]
# Stampa una riga per controllo: OK | AVVISO | ERRORE. Non modifica nulla.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

D="${1:-$PWD}"
D="$(cd "$D" && pwd)"
errori=0; avvisi=0
ok()     { echo "OK      $*"; }
avviso() { echo "AVVISO  $*"; avvisi=$((avvisi + 1)); }
errore() { echo "ERRORE  $*"; errori=$((errori + 1)); }
contiene() { [ -f "$1" ] && grep -qF -- "$2" "$1"; }

conf="$D/.claude/progetto.conf"
if [ ! -f "$conf" ]; then
  errore "manca .claude/progetto.conf: il progetto non è configurato (usa /agent-armor:avvia)"
  echo "RIEPILOGO errori=$errori avvisi=$avvisi"; exit 0
fi
livello="$(conf_get livello "$conf")"; stack="$(conf_get stack "$conf")"
v_conf="$(conf_get versione_plugin "$conf")"; v_plugin="$(plugin_version)"
ok "configurazione: livello $livello, stack $stack"

# Fase del progetto
fase="$(conf_get fase "$conf")"
fd="$D/docs/fondazione/fondazione.md"
if [ -z "$fase" ]; then
  avviso "manca la fase in .claude/progetto.conf (rigenera le regole: viene aggiunta come implementazione)"
elif [ "$fase" != "fondazione" ] && [ "$fase" != "implementazione" ]; then
  errore "fase non valida in .claude/progetto.conf: '$fase'"
elif [ "$livello" != "leggero" ]; then
  if [ "$fase" = "fondazione" ]; then
    if [ -f "$fd" ]; then ok "fase fondazione in corso (docs/fondazione/)"; else avviso "fase fondazione ma docs/fondazione/ non esiste: lancia /agent-armor:fondazione"; fi
    grep -q '^- \*\*Stato:\*\* approvata' "$fd" 2>/dev/null && avviso "la fondazione risulta approvata ma la fase è ancora 'fondazione': imposta fase=implementazione"
  else
    if [ -f "$fd" ]; then
      ok "fase implementazione, fondazione documentata"
      scatt="$(grep -Ec '\|[[:space:]]*scattato[[:space:]]*\|[[:space:]]*$' "$D/docs/fondazione/rischi.md" 2>/dev/null || true)"
      [ "${scatt:-0}" -gt 0 ] && avviso "rischi scattati nel registro: $scatt (valuta /agent-armor:fondazione rivedi)"
    else
      avviso "fase implementazione senza fondazione documentata (facoltativo: /agent-armor:fondazione retroattiva)"
    fi
  fi
fi

# Regole generate
wf="$D/.claude/rules/workflow.md"
if [ ! -f "$wf" ]; then
  errore "manca .claude/rules/workflow.md (rigenera con scaffold --aggiorna-regole)"
elif ! grep -q "livello $livello" "$wf"; then
  errore "workflow.md non corrisponde al livello $livello (rigenera le regole)"
elif [ "$v_conf" != "$v_plugin" ]; then
  avviso "regole generate dal plugin v$v_conf, installato v$v_plugin (rigenera le regole)"
else
  ok "regole di processo aggiornate (v$v_plugin)"
fi
case "$stack" in
  python) [ -f "$D/.claude/rules/python.md" ] && ok "regole Python presenti" || avviso "manca .claude/rules/python.md" ;;
  node)   [ -f "$D/.claude/rules/typescript.md" ] && ok "regole TypeScript presenti" || avviso "manca .claude/rules/typescript.md" ;;
esac

# Controllo dei segreti
hp="$(git -C "$D" config --get core.hooksPath 2>/dev/null || true)"
if [ "${hp%/}" = "scripts/hooks" ] && [ -f "$D/scripts/hooks/pre-commit" ]; then
  ok "hook pre-commit attivo (core.hooksPath = scripts/hooks)"
else
  errore "hook pre-commit NON attivo (core.hooksPath='$hp'): esegui bash scripts/setup.sh"
fi
cs="$D/scripts/check-secrets.sh"
if [ ! -f "$cs" ]; then
  errore "manca scripts/check-secrets.sh"
elif ! grep -q -- '--diff-filter=ACMR' "$cs" || ! grep -q -- '--name-only -z' "$cs"; then
  errore "scripts/check-secrets.sh è la versione vecchia (non vede i file rinominati né i nomi con spazi): sostituiscilo con il modello del plugin, mantenendo i pattern dei file pesanti"
else
  ok "script dei segreti aggiornato"
fi
if [ -f "$D/.git/hooks/pre-commit" ] && [ "${hp%/}" = "scripts/hooks" ]; then
  avviso ".git/hooks/pre-commit è una copia del vecchio setup: con core.hooksPath non viene eseguita, si può eliminare"
fi
if command -v gitleaks >/dev/null 2>&1; then ok "gitleaks installato"; else avviso "gitleaks non installato: il pre-commit usa solo le regex di riserva"; fi

# setup.sh: dalla 2.1.0 installa anche il plugin (Claude Code 2.1.349 non lo fa più da solo)
if [ -f "$D/scripts/setup.sh" ] && ! contiene "$D/scripts/setup.sh" 'claude plugin install'; then
  avviso "scripts/setup.sh non installa il plugin: su un altro PC il progetto partirebbe senza agent-armor. Aggiornalo dal modello del plugin, tenendo i passi del progetto"
fi

# .gitignore
gi="$D/.gitignore"
mancanti=""
for r in ".env" "!.env.example" ".claude/settings.local.json" ".claude/worktrees/" ".worktrees/" "CLAUDE.local.md" ".superpowers/"; do
  grep -qxF -- "$r" "$gi" 2>/dev/null || mancanti="$mancanti $r"
done
if [ -z "$mancanti" ]; then ok ".gitignore completo"; else errore ".gitignore senza:$mancanti"; fi
if git -C "$D" ls-files --error-unmatch .env >/dev/null 2>&1; then
  errore ".env è tracciato da Git: rimuovilo con git rm --cached .env e ruota i segreti"
fi

# Permessi di Claude Code
st="$D/.claude/settings.json"
if [ ! -f "$st" ]; then
  errore "manca .claude/settings.json (permessi)"
else
  contiene "$st" '"Read(.env)"' && contiene "$st" '"Read(!.env.example)"' && ok "lettura di .env negata" \
    || errore "settings.json non nega la lettura di .env"
  contiene "$st" 'no-verify' && contiene "$st" 'push --force' && ok "--no-verify e force push negati" \
    || errore "settings.json non nega --no-verify e force push"
  contiene "$st" 'superpowers@claude-plugins-official' && ok "Superpowers dichiarato nel progetto" \
    || avviso "Superpowers non dichiarato in enabledPlugins"
  contiene "$st" 'TUO-UTENTE' && avviso "settings.json: il repository del plugin è ancora TUO-UTENTE"
  if contiene "$st" 'progetto@workflow-personale'; then
    avviso "settings.json usa ancora il vecchio nome del plugin (progetto@workflow-personale): in enabledPlugins e extraKnownMarketplaces sostituiscilo con agent-armor@agent-armor e il marketplace agent-armor (AlbertoSRepo/agent-armor)"
  fi
  contiene "$st" 'agent-armor@agent-armor' && ok "agent-armor dichiarato nel progetto"
  grep -Eq '"CLAUDE_CODE_USE_POWERSHELL_TOOL"[[:space:]]*:[[:space:]]*"0"' "$st" && ok "strumento PowerShell spento (si lavora in Git Bash)" \
    || avviso "settings.json non spegne lo strumento PowerShell: su Windows i divieti Bash non lo coprono (aggiungi env.CLAUDE_CODE_USE_POWERSHELL_TOOL = \"0\")"
  contiene "$st" '"Bash(git push *)"' && ok "push con conferma (ask)" \
    || avviso "git push non è in ask: in auto mode Claude può fare push senza chiedere"
  if [ "$livello" != "leggero" ]; then
    if grep -Eq '"enabled"[[:space:]]*:[[:space:]]*true' "$st" && contiene "$st" '"sandbox"'; then
      ok "sandbox configurata"
      contiene "$st" '"allowUnsandboxedCommands": false' || avviso "sandbox: allowUnsandboxedCommands non è false (un comando bloccato può ripartire fuori dalla sandbox)"
    else
      avviso "sandbox non configurata in settings.json (livello $livello): rigenera con lo scaffold e unisci settings.json.nuovo"
    fi
  fi
  if [ "$livello" = "esteso" ]; then
    grep -Eq '"baseRef"[[:space:]]*:[[:space:]]*"head"' "$st" && ok "worktree.baseRef = head" \
      || errore "livello esteso senza worktree.baseRef = head (i worktree partirebbero da main)"
  elif [ "$livello" = "standard" ]; then
    grep -Eq '"baseRef"[[:space:]]*:[[:space:]]*"head"' "$st" && ok "worktree.baseRef = head" \
      || avviso "settings.json senza worktree.baseRef = head: un worktree partirebbe dal branch remoto, senza i commit locali (aggiungi \"worktree\": { \"baseRef\": \"head\" })"
  fi
  if command -v jq >/dev/null 2>&1; then
    jq empty "$st" 2>/dev/null && ok "settings.json è JSON valido" || errore "settings.json non è JSON valido"
  fi
fi

# Piattaforma, sandbox e Superpowers
piatt="$(piattaforma)"
case "$piatt" in
  windows) if [ "$livello" = "leggero" ]; then ok "Windows nativo (Git Bash): nessuna sandbox, al livello leggero è accettabile"
           else avviso "Windows nativo: la sandbox non esiste, i comandi girano senza confine. Consigliato WSL2 (docs/wsl2.md del plugin)"; fi ;;
  wsl|linux)
    case "$D" in /mnt/[a-z]/*) [ "$piatt" = wsl ] && avviso "progetto sul disco Windows ($D): spostalo nel filesystem di WSL (es. ~/progetti)" ;; esac
    if [ "$livello" != "leggero" ]; then
      if command -v bwrap >/dev/null 2>&1 && command -v socat >/dev/null 2>&1; then ok "bubblewrap e socat installati: la sandbox può partire"
      else avviso "mancano bubblewrap o socat: la sandbox non parte (sudo apt-get install bubblewrap socat)"; fi
    fi ;;
  macos) ok "macOS: sandbox disponibile" ;;
esac
if v_sp="$(superpowers_diversa)"; then
  avviso "Superpowers installato v$v_sp, agent-armor è provato con la $SUPERPOWERS_PROVATO.x"
else
  v_sp="$(superpowers_versione)"; [ -n "$v_sp" ] && ok "Superpowers v$v_sp (provato con la $SUPERPOWERS_PROVATO.x)"
fi

# Contesto fisso: ciò che entra in ogni sessione (CLAUDE.md, file importati, regole senza paths).
byte=0
for f in "$D/CLAUDE.md" "$D/status.md" "$D"/.claude/rules/*.md; do
  [ -f "$f" ] || continue
  case "$f" in "$D/status.md") grep -q '^@status.md' "$D/CLAUDE.md" 2>/dev/null || continue ;; esac
  head -n 1 "$f" | grep -qx -- '---' && sed -n '2,/^---$/p' "$f" | grep -q '^paths:' && continue
  byte=$((byte + $(wc -c < "$f" | tr -d ' ')))
done
token=$((byte / 4))
if [ "$token" -gt 4000 ]; then
  avviso "contesto fisso stimato ~$token token (CLAUDE.md, status.md, regole senza paths): sopra 4000, accorcia. Misura reale con /context"
else
  ok "contesto fisso stimato ~$token token (misura reale con /context)"
fi

# Documenti del livello
cm="$D/CLAUDE.md"
if [ ! -f "$cm" ]; then
  errore "manca CLAUDE.md"
else
  righe="$(wc -l < "$cm" | tr -d ' ')"
  if [ "$righe" -gt 200 ]; then avviso "CLAUDE.md ha $righe righe (consigliate meno di 200)"; else ok "CLAUDE.md: $righe righe"; fi
  grep -Eq '\[\[[A-Za-z]' "$cm" && avviso "CLAUDE.md contiene segnaposto [[...]] da compilare"
  if [ "$livello" != "leggero" ] && ! grep -q '^@status.md' "$cm"; then
    avviso "CLAUDE.md non importa status.md (aggiungi la riga @status.md)"
  fi
  if grep -qi 'a inizio sessione leggi' "$cm"; then
    avviso "CLAUDE.md contiene ancora le regole di processo del vecchio template: ora stanno in .claude/rules/workflow.md"
  fi
fi
case "$livello" in
  standard|esteso)
    [ -f "$D/status.md" ] && ok "status.md presente" || errore "manca status.md"
    contiene "$D/.worktreeinclude" ".env" && ok ".worktreeinclude copia .env" || avviso ".worktreeinclude assente o senza .env"
    [ -d "$D/docs/superpowers/specs" ] && [ -d "$D/docs/superpowers/plans" ] && ok "cartelle spec e piani presenti" \
      || avviso "mancano docs/superpowers/specs o plans" ;;
esac
case "$livello" in
  standard) [ -f "$D/docs/decisions.md" ] && ok "docs/decisions.md presente" || errore "manca docs/decisions.md" ;;
  esteso)
    [ -f "$D/docs/adr/0000-modello.md" ] && ok "modello ADR presente" || errore "manca docs/adr/0000-modello.md"
    [ -f "$D/.github/workflows/ci.yml" ] && ok "CI presente" || errore "manca .github/workflows/ci.yml" ;;
esac

# Agenti del progetto: descrizioni brevi, nessun revisore con worktree
if [ -d "$D/.claude/agents" ]; then
  for a in "$D"/.claude/agents/*.md; do
    [ -f "$a" ] || continue
    nome="$(basename "$a")"
    if grep -q '^isolation:[[:space:]]*worktree' "$a" && grep -Eq '^tools:.*' "$a" && ! grep -Eq '^tools:.*(Edit|Write)' "$a"; then
      avviso "agente $nome: isolation worktree su un agente senza Edit/Write (inutile su un revisore)"
    fi
    grep -Eq '\[\[[A-Za-z]' "$a" && avviso "agente $nome: segnaposto [[...]] da compilare"
  done
fi

# Proposte non unite
nuovi="$(cd "$D" && find . -name '*.nuovo' -not -path './.git/*' -not -path './node_modules/*' 2>/dev/null | sed 's#^\./##')"
if [ -n "$nuovi" ]; then
  avviso "file proposti dal plugin da unire e poi eliminare: $(echo $nuovi)"
fi

echo "RIEPILOGO errori=$errori avvisi=$avvisi"
exit 0
