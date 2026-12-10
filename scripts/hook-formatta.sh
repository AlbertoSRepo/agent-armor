#!/usr/bin/env bash
# Hook PostToolUse (Edit|Write|MultiEdit) del plugin agent-armor.
# Formatta il file appena modificato con il formatter del progetto, se è installato.
# Solo formattazione: niente lint con correzione automatica, che toglierebbe per esempio
# un import aggiunto un attimo prima di usarlo. Il lint resta nel ciclo di test e nella CI.
# Non blocca mai: esce sempre con 0 e tace se il formatter manca o il file ha errori di sintassi.
set -uo pipefail

# Percorso veloce, senza processi figli: progetto non configurato o file non formattabile.
dir="${CLAUDE_PROJECT_DIR:-$PWD}"
[ -f "$dir/.claude/progetto.conf" ] || exit 0
IFS= read -r -d '' input || true
case "$input" in
  *.py\"*|*.pyi\"*|*.js\"*|*.jsx\"*|*.mjs\"*|*.cjs\"*|*.ts\"*|*.tsx\"*|*.mts\"*|*.cts\"*|\
  *.css\"*|*.scss\"*|*.html\"*|*.vue\"*|*.svelte\"*) ;;
  *) exit 0 ;;
esac

_qui="${BASH_SOURCE[0]%/*}"; [ "$_qui" = "${BASH_SOURCE[0]}" ] && _qui=.
. "$_qui/lib.sh"
[ "$(conf_get formatta_alla_modifica "$dir/.claude/progetto.conf")" = "no" ] && exit 0

file="$(json_campo "$input" '.tool_input.file_path' 'file_path')"
[ -n "$file" ] || exit 0
file="${file//\\//}"            # percorsi Windows con backslash -> slash
[ -f "$file" ] || exit 0

case "$file" in
  */.venv/*|*/node_modules/*|*/.git/*) exit 0 ;;
esac

trova() {  # primo eseguibile esistente tra i candidati
  local c
  for c in "$@"; do
    if [ -x "$c" ]; then printf '%s\n' "$c"; return 0; fi
  done
  return 1
}

case "$file" in
  *.py|*.pyi)
    ruff="$(trova "$dir/.venv/bin/ruff" "$dir/.venv/Scripts/ruff.exe" || command -v ruff || true)"
    [ -n "$ruff" ] && "$ruff" format --quiet "$file" >/dev/null
    ;;
  *.js|*.jsx|*.mjs|*.cjs|*.ts|*.tsx|*.mts|*.cts|*.css|*.scss|*.html|*.vue|*.svelte)
    prettier="$(trova "$dir/node_modules/.bin/prettier" "$dir/node_modules/.bin/prettier.cmd" || true)"
    if [ -n "$prettier" ]; then
      "$prettier" --write --log-level=silent "$file" >/dev/null
    else
      biome="$(trova "$dir/node_modules/.bin/biome" "$dir/node_modules/.bin/biome.cmd" || true)"
      [ -n "$biome" ] && "$biome" format --write "$file" >/dev/null
    fi
    ;;
esac

exit 0
