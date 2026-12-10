#!/usr/bin/env bash
# Funzioni comuni agli script del plugin agent-armor.
# Solo bash, sed e grep: devono funzionare anche in Git Bash su Windows, dove jq e python
# possono mancare. Se jq c'è, viene usato.

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# Cartella del progetto: quella passata da Claude Code agli hook, altrimenti la corrente.
progetto_dir() {
  printf '%s\n' "${CLAUDE_PROJECT_DIR:-$PWD}"
}

# Valore di una chiave in .claude/progetto.conf (formato chiave=valore, niente esecuzione).
conf_get() {
  local chiave="$1" file="${2:-$(progetto_dir)/.claude/progetto.conf}"
  [ -f "$file" ] || return 0
  sed -n "s/^${chiave}=//p" "$file" | tail -n 1 | tr -d '\r'
}

# Versione del plugin letta dal manifest.
plugin_version() {
  sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
    "$PLUGIN_ROOT/.claude-plugin/plugin.json" | head -n 1
}

# Estrae un campo stringa dal JSON passato in $1 (primo match del nome dato).
# Con jq usa il percorso completo ($2, es. .tool_input.command), altrimenti un match testuale.
json_campo() {
  local json="$1" percorso="$2" nome="$3"
  if [ -z "${PROGETTO_NO_JQ:-}" ] && command -v jq >/dev/null 2>&1; then
    printf '%s' "$json" | jq -r "$percorso // empty" 2>/dev/null && return 0
  fi
  printf '%s' "$json" \
    | grep -oE "\"$nome\"[[:space:]]*:[[:space:]]*\"([^\"\\\\]|\\\\.)*\"" \
    | head -n 1 \
    | sed -E "s/^\"$nome\"[[:space:]]*:[[:space:]]*\"//; s/\"$//" \
    | sed -e 's/\\"/"/g' -e 's/\\\\/\\/g'
}
