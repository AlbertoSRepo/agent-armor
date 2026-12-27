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
    | awk '{
        # Sequenze di escape del JSON: senza gli a capo veri un comando su più righe sembrerebbe uno solo.
        n = length($0); r = ""
        for (i = 1; i <= n; i++) {
          c = substr($0, i, 1)
          if (c != "\\") { r = r c; continue }
          c = substr($0, ++i, 1)
          if (c == "n") r = r "\n"
          else if (c == "t") r = r "\t"
          else if (c == "r") r = r "\r"
          else if (c == "u") {
            h = tolower(substr($0, i + 1, 4)); i += 4
            v = 0; for (k = 1; k <= 4; k++) v = v * 16 + index("0123456789abcdef", substr(h, k, 1)) - 1
            r = r (v > 0 && v < 128 ? sprintf("%c", v) : "?")
          } else r = r c
        }
        print r
      }'
}

# Versione di Superpowers con cui il plugin è stato provato (major.minor). Il vincolo di versione
# in plugin.json non si può usare: Superpowers pubblica tag "vX.Y.Z", mentre Claude Code risolve
# i vincoli sui tag "superpowers--vX.Y.Z" e l'installazione fallirebbe. Il controllo lo fa l'hook di avvio.
SUPERPOWERS_PROVATO="7.0"

# Piattaforma senza processi figli: windows (Git Bash, MSYS, Cygwin), wsl, linux, macos.
# PROGETTO_PIATTAFORMA la forza (per le prove).
piattaforma() {
  if [ -n "${PROGETTO_PIATTAFORMA:-}" ]; then printf '%s\n' "$PROGETTO_PIATTAFORMA"; return; fi
  case "${OSTYPE:-}" in
    msys*|cygwin*|win32*) echo windows ;;
    darwin*) echo macos ;;
    linux*) if [ -n "${WSL_DISTRO_NAME:-}${WSL_INTEROP:-}" ]; then echo wsl; else echo linux; fi ;;
    *) echo altro ;;
  esac
}

# Versione di Superpowers installata dal marketplace ufficiale (vuota se non si trova).
# Legge la cache dei plugin: <radice>/cache/claude-plugins-official/superpowers/<versione>/,
# saltando le versioni vecchie marcate .orphaned_at.
superpowers_versione() {
  local radice="${CLAUDE_CODE_PLUGIN_CACHE_DIR:-$HOME/.claude/plugins}/cache/claude-plugins-official/superpowers"
  local d v trovate=""
  [ -d "$radice" ] || return 0
  for d in "$radice"/*/; do
    [ -f "$d.claude-plugin/plugin.json" ] || continue
    [ -e "$d.orphaned_at" ] && continue
    v="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$d.claude-plugin/plugin.json" | head -n 1)"
    [ -n "$v" ] && trovate="$trovate$v"$'\n'
  done
  [ -n "$trovate" ] && printf '%s' "$trovate" | sort -V | tail -n 1
}

# Superpowers installata ma diversa da quella provata? Stampa la versione se sì.
superpowers_diversa() {
  local v; v="$(superpowers_versione)"
  [ -n "$v" ] || return 1
  case "$v" in "$SUPERPOWERS_PROVATO"|"$SUPERPOWERS_PROVATO".*) return 1 ;; esac
  printf '%s\n' "$v"
}
