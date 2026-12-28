#!/usr/bin/env bash
# Crea o aggiorna la struttura di lavoro di un progetto a partire dai modelli del plugin agent-armor.
#
# Uso:
#   scaffold.sh <livello> <stack> [destinazione] [--fase fondazione|implementazione]
#       livello: leggero|standard|esteso  stack: python|node|altro
#       fase: di norma "fondazione" per standard ed esteso, "implementazione" per leggero;
#             usa --fase implementazione per un progetto già avviato.
#   scaffold.sh --aggiorna-regole [destinazione]    rigenera solo le regole gestite dal plugin
#   scaffold.sh --fondazione [destinazione]         crea i documenti della fase di fondazione
#
# Non sovrascrive mai i file del progetto, tranne quelli gestiti dal plugin (.claude/rules/*.md generati).
# Se un file esiste ed è diverso dal modello, scrive accanto <file>.nuovo da unire a mano.
# .gitignore e .gitattributes ricevono solo le righe mancanti. Ogni azione è riportata su stdout:
#   CREATO | AGGIORNATO | UNITO | INVARIATO | DA UNIRE
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
TPL="$PLUGIN_ROOT/templates"

errore() { echo "scaffold: $*" >&2; exit 1; }

# Confronto di due file: cmp se c'è (Git Bash lo include), altrimenti confronto dei contenuti.
uguali() {
  if command -v cmp >/dev/null 2>&1; then cmp -s "$1" "$2"; else [ "$(cat "$1")" = "$(cat "$2")" ]; fi
}

# File generati dal plugin: si rigenerano sempre (non contengono personalizzazioni del progetto).
GESTITI=".claude/rules/workflow.md .claude/rules/python.md .claude/rules/typescript.md"
e_gestito() { case " $GESTITI " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

# Opzione --fase (in qualsiasi posizione); gli altri argomenti restano posizionali.
FASE=""
pos=()
while [ $# -gt 0 ]; do
  case "$1" in
    --fase) FASE="${2:-}"; shift 2 || errore "--fase richiede un valore" ;;
    --fase=*) FASE="${1#--fase=}"; shift ;;
    *) pos+=("$1"); shift ;;
  esac
done
set -- ${pos[@]+"${pos[@]}"}
case "$FASE" in ""|fondazione|implementazione) ;; *) errore "fase non valida: '$FASE' (fondazione|implementazione)" ;; esac

modo="struttura"
case "${1:-}" in --aggiorna-regole) modo="regole" ;; --fondazione) modo="fondazione" ;; esac
if [ "$modo" != "struttura" ]; then
  DEST="${2:-$PWD}"
  [ -d "$DEST" ] || errore "cartella inesistente: $DEST"
  LIVELLO="$(conf_get livello "$DEST/.claude/progetto.conf")"
  STACK="$(conf_get stack "$DEST/.claude/progetto.conf")"
  [ -n "$LIVELLO" ] || errore "manca .claude/progetto.conf: usa prima /agent-armor:avvia"
else
  LIVELLO="${1:-}"; STACK="${2:-}"; DEST="${3:-$PWD}"
  [ -d "$DEST" ] || errore "cartella inesistente: $DEST"
fi
solo_regole=0; [ "$modo" = "regole" ] && solo_regole=1

case "$LIVELLO" in leggero|standard|esteso) ;; *) errore "livello non valido: '$LIVELLO' (leggero|standard|esteso)" ;; esac
case "$STACK" in python|node|altro) ;; *) errore "stack non valido: '$STACK' (python|node|altro)" ;; esac
DEST="$(cd "$DEST" && pwd)"

# ---------- Valori da sostituire nei modelli ----------
VERSIONE_PLUGIN="$(plugin_version)"
DATA="$(date +%Y-%m-%d)"
REPO_PLUGIN="$(sed -n 's/^[[:space:]]*"repository"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$PLUGIN_ROOT/.claude-plugin/plugin.json" \
  | head -n 1 | sed -E 's#^https?://github\.com/##; s#\.git$##; s#/$##')"
case "$STACK" in
  python)
    CMD_SYNC="uv sync"; CMD_TEST="uv run pytest"; CMD_LINT="uv run ruff check ."
    STRUMENTI="git uv" ;;
  node)
    CMD_SYNC="npm install"; CMD_TEST="npm test"; CMD_LINT="npm run lint --if-present"
    STRUMENTI="git node npm" ;;
  altro)
    CMD_SYNC="echo \"  [[comando che prepara l'ambiente]]: da configurare\""
    CMD_TEST="[[comando dei test]]"; CMD_LINT="[[comando di lint]]"
    STRUMENTI="git" ;;
esac
# Fase: si scrive in progetto.conf solo se manca (non si sovrascrive mai quella del progetto).
if [ -z "$FASE" ]; then
  if [ "$modo" = "struttura" ] && [ "$LIVELLO" != "leggero" ]; then FASE="fondazione"; else FASE="implementazione"; fi
fi

# Sandbox nativa di Claude Code (livelli standard ed esteso): confine a livello di sistema operativo
# su Linux, macOS e WSL2. Su Windows nativo non esiste e Claude Code esegue i comandi senza sandbox:
# per questo failIfUnavailable non si mette qui (impedirebbe l'avvio su Windows) ma, se si vuole,
# nelle impostazioni utente dentro WSL2 (vedi docs/wsl2.md).
case "$STACK" in
  python) SB_SCRITTURA='"~/.cache/uv", "~/.local/share/uv"'
          SB_DOMINI='"pypi.org", "files.pythonhosted.org", "github.com", "*.githubusercontent.com"'
          CMD_CARTELLE_SANDBOX='mkdir -p "$HOME/.cache/uv" "$HOME/.local/share/uv"' ;;
  node)   SB_SCRITTURA='"~/.npm"'
          SB_DOMINI='"registry.npmjs.org", "github.com", "*.githubusercontent.com"'
          CMD_CARTELLE_SANDBOX='mkdir -p "$HOME/.npm"' ;;
  altro)  SB_SCRITTURA=''
          SB_DOMINI='"github.com"'
          CMD_CARTELLE_SANDBOX=':' ;;
esac

EXTRA_SETTINGS=""
if [ "$LIVELLO" != "leggero" ]; then
  EXTRA_SETTINGS+=$',\n  "sandbox": {\n    "enabled": true,\n    "allowUnsandboxedCommands": false,\n    "filesystem": {\n      "allowWrite": ['"$SB_SCRITTURA"$']\n    },\n    "network": {\n      "allowedDomains": ['"$SB_DOMINI"$']\n    }\n  }'
fi
# Worktree dal branch corrente, non da quello remoto: altrimenti perdono il piano appena committato.
if [ "$LIVELLO" != "leggero" ]; then
  EXTRA_SETTINGS+=$',\n  "worktree": {\n    "baseRef": "head"\n  }'
fi

# Sostituisce i {{SEGNAPOSTO}} tecnici; i [[segnaposto]] restano per Claude e per l'utente.
rendi() {  # rendi <file-modello>  -> stampa il contenuto con le sostituzioni
  local c
  [ -s "$1" ] || return 0
  c="$(cat "$1")"
  local v
  for v in LIVELLO STACK FASE VERSIONE_PLUGIN DATA CMD_SYNC CMD_TEST CMD_LINT CMD_CARTELLE_SANDBOX STRUMENTI REPO_PLUGIN EXTRA_SETTINGS; do
    c="${c//"{{$v}}"/"${!v}"}"
  done
  printf '%s\n' "$c"
}

# Percorso nel progetto: "dot-x" -> ".x" per ogni parte, ".tmpl" finale rimosso.
percorso_dest() {
  local rel="$1" out="" parte
  local IFS='/'
  for parte in $rel; do
    case "$parte" in dot-*) parte=".${parte#dot-}" ;; esac
    out="${out:+$out/}$parte"
  done
  printf '%s\n' "${out%.tmpl}"
}

# Installa un contenuto già reso nel percorso relativo dato, secondo le regole sopra.
installa() {  # installa <rel> <file-con-contenuto>
  local rel="$1" src="$2" dst="$DEST/$1"
  mkdir -p "$(dirname "$dst")"
  if [ ! -e "$dst" ]; then
    cp "$src" "$dst"; echo "CREATO      $rel"; return
  fi
  if uguali "$src" "$dst"; then
    echo "INVARIATO   $rel"; return
  fi
  if e_gestito "$rel"; then
    cp "$src" "$dst"; echo "AGGIORNATO  $rel"; return
  fi
  case "$rel" in
    */.gitkeep|.gitkeep) return ;;
    docs/fondazione/*) echo "ESISTENTE   $rel"; return ;;
    .gitignore|.gitattributes|.worktreeinclude)
      local riga aggiunte=0
      while IFS= read -r riga || [ -n "$riga" ]; do
        [ -z "$riga" ] && continue
        case "$riga" in \#*) continue ;; esac
        if ! grep -qxF -- "$riga" "$dst"; then
          [ "$aggiunte" -eq 0 ] && printf '\n# Aggiunte dal plugin agent-armor\n' >> "$dst"
          printf '%s\n' "$riga" >> "$dst"; aggiunte=$((aggiunte + 1))
        fi
      done < "$src"
      if [ "$aggiunte" -gt 0 ]; then echo "UNITO       $rel (+$aggiunte righe)"; else echo "INVARIATO   $rel"; fi
      return ;;
    .claude/progetto.conf)
      local k tmp; tmp="$(mktemp)"; cp "$dst" "$tmp"
      for k in livello stack versione_plugin; do
        local val; val="$(conf_get "$k" "$src")"
        if grep -q "^$k=" "$tmp"; then
          sed "s|^$k=.*|$k=$val|" "$tmp" > "$tmp.x" && mv "$tmp.x" "$tmp"
        else
          printf '%s=%s\n' "$k" "$val" >> "$tmp"
        fi
      done
      if ! grep -q '^fase=' "$tmp"; then
        printf '# fase del progetto: fondazione (si decide, solo spike) | implementazione\nfase=%s\n' "$(conf_get fase "$src")" >> "$tmp"
      fi
      cp "$tmp" "$dst"; rm -f "$tmp"; echo "AGGIORNATO  $rel"; return ;;
  esac
  cp "$src" "$dst.nuovo"; echo "DA UNIRE    $rel  ->  $rel.nuovo"
}

LAVORO="$(mktemp -d)"
trap 'rm -rf "$LAVORO"' EXIT

copia_cartella() {  # copia_cartella <cartella-modello> [solo-gestiti]
  local base="$1" solo="${2:-0}" f rel dstrel
  [ -d "$base" ] || return 0
  while IFS= read -r f; do
    rel="${f#"$base"/}"
    dstrel="$(percorso_dest "$rel")"
    if [ "$solo" = 1 ] && ! e_gestito "$dstrel"; then continue; fi
    rendi "$f" > "$LAVORO/file"
    installa "$dstrel" "$LAVORO/file"
  done < <(find "$base" -type f | LC_ALL=C sort)
}

if [ "$solo_regole" = 1 ]; then
  echo "==> Aggiornamento delle regole (livello $LIVELLO, stack $STACK, plugin v$VERSIONE_PLUGIN)"
  copia_cartella "$TPL/$LIVELLO" 1
  copia_cartella "$TPL/stack/$STACK" 1
  rendi "$TPL/comune/dot-claude/progetto.conf" > "$LAVORO/conf"
  installa ".claude/progetto.conf" "$LAVORO/conf"
  exit 0
fi

if [ "$modo" = "fondazione" ]; then
  echo "==> Documenti della fondazione (livello $LIVELLO)"
  copia_cartella "$TPL/fondazione"
  exit 0
fi

echo "==> Struttura livello $LIVELLO, stack $STACK, fase $FASE, plugin v$VERSIONE_PLUGIN in $DEST"

copia_cartella "$TPL/comune"
case "$LIVELLO" in standard|esteso) copia_cartella "$TPL/piani" ;; esac
copia_cartella "$TPL/$LIVELLO"
copia_cartella "$TPL/stack/$STACK"

# .gitignore = base + frammento dello stack
{ rendi "$TPL/gitignore/base"; rendi "$TPL/gitignore/$STACK"; } > "$LAVORO/gitignore"
installa ".gitignore" "$LAVORO/gitignore"

# .claude/settings.json = modello + permessi dello stack (+ sandbox e worktree per i livelli standard ed esteso)
rendi "$TPL/settings/settings.json" > "$LAVORO/settings.base"
awk -v frammento="$TPL/settings/allow-$STACK" '
  /"\{\{STACK_ALLOW\}\}",/ { while ((getline riga < frammento) > 0) print riga; next }
  { print }
' "$LAVORO/settings.base" > "$LAVORO/settings"
installa ".claude/settings.json" "$LAVORO/settings"

# CI per il livello esteso
if [ "$LIVELLO" = "esteso" ]; then
  rendi "$TPL/ci/$STACK.yml" > "$LAVORO/ci"
  installa ".github/workflows/ci.yml" "$LAVORO/ci"
fi

chmod +x "$DEST/scripts/"*.sh "$DEST/scripts/hooks/"* 2>/dev/null || true

if printf '%s' "$REPO_PLUGIN" | grep -q 'TUO-UTENTE'; then
  echo "AVVISO      il campo repository del plugin non è configurato: in .claude/settings.json correggi \"repo\" con <utente>/<repository> del plugin"
fi

echo "==> Segnaposto [[...]] da compilare:"
( cd "$DEST" && grep -rl --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=.venv --exclude='*.nuovo' -E -e '\[\[[A-Za-z]' \
    CLAUDE.md status.md docs .claude .env.example scripts .github .gitignore 2>/dev/null || true ) | sed 's/^/  /'
