#!/usr/bin/env bash
# Hook PreToolUse (Bash, PowerShell, Read) del plugin agent-armor.
# Blocca, solo nei progetti configurati con il plugin, le azioni che aggirano le protezioni:
#   - git commit con l'opzione no-verify o -n (salterebbe il controllo dei segreti);
#   - modifiche a core.hooksPath (disattiverebbero il pre-commit);
#   - letture di file .env da shell (Bash o PowerShell) o con lo strumento Read;
#   - merge, rebase o cherry-pick da branch spike/ (gli spike sono usa e getta).
# Uscita 2 = azione bloccata, il messaggio su stderr arriva a Claude.
# Riconosce anche i comandi avvolti (env, command, timeout, bash -c, subshell); vedi guardia.awk.
# In hooks/hooks.json il campo "if" fa partire questo script solo per i comandi git o che
# nominano .env, e "onFailure": "block" blocca l'azione se lo script fallisce o va in timeout.
# È una difesa in più, non l'unica: permessi, sandbox (WSL2, Linux, macOS) e hook Git restano la base.
set -uo pipefail

# Percorso veloce, senza processi figli (su Windows ogni processo costa): si esce subito se il
# progetto non è configurato o se l'input non contiene nessuna delle parole sorvegliate.
[ -f "${CLAUDE_PROJECT_DIR:-$PWD}/.claude/progetto.conf" ] || exit 0
IFS= read -r -d '' input || true
case "$input" in
  *commit*|*[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]*|*.env*|*spike/*|*-section*) ;;
  *) exit 0 ;;
esac

_qui="${BASH_SOURCE[0]%/*}"; [ "$_qui" = "${BASH_SOURCE[0]}" ] && _qui=.
. "$_qui/lib.sh"

blocca() {
  echo "Bloccato da agent-armor: $1" >&2
  exit 2
}
MSG_ENV="i file .env contengono segreti e non vanno letti. Per sapere quali chiavi esistono leggi .env.example."

# Nome di file .env (non i modelli .env.example/.sample/.template), con barre normali o rovesciate.
e_env() {
  local nome="${1//\\//}"
  nome="${nome##*/}"
  case "$nome" in
    .env.example|.env.sample|.env.template) return 1 ;;
    .env|.env.*) return 0 ;;
  esac
  return 1
}

strumento="$(json_campo "$input" '.tool_name' 'tool_name')"

# Strumento Read: basta il nome del file.
if [ "$strumento" = "Read" ]; then
  file="$(json_campo "$input" '.tool_input.file_path' 'file_path')"
  e_env "$file" && blocca "$MSG_ENV"
  exit 0
fi

cmd="$(json_campo "$input" '.tool_input.command' 'command')"
[ -n "$cmd" ] || exit 0

# PowerShell: letture con .NET ([IO.File]::ReadAllText('.env'), [System.IO.File]::ReadAllLines(...)).
if [ "$strumento" = "PowerShell" ] \
  && printf '%s' "$cmd" | grep -Eqi '\[(System\.)?IO\.File\]::(Read|Open)' \
  && printf '%s' "$cmd" | sed -E 's/\.env\.(example|sample|template)//g' | grep -Eq "(^|[[:space:]/\\\\=\"'(:])\.env([^A-Za-z0-9_]|$)"; then
  blocca "$MSG_ENV"
fi

# L'analisi del comando è in guardia.awk: un solo processo, parole e virgolette lette come fa la shell.
ps=0; [ "$strumento" = "PowerShell" ] && ps=1
esito="$(printf '%s\n' "$cmd" | awk -v ps="$ps" -f "$_qui/guardia.awk")" || {
  echo "agent-armor: analisi del comando non riuscita (awk)" >&2
  exit 1   # onFailure block: nel dubbio il comando non parte
}
case "$esito" in
  "") exit 0 ;;
  no-verify) blocca "non saltare l'hook pre-commit (opzione no-verify o -n). Se l'hook segnala un problema, correggi la causa: togli il segreto o il file pesante dallo staging." ;;
  hookspath-c) blocca "cambiare core.hooksPath per un solo comando (git -c, GIT_CONFIG_*) salta il controllo dei segreti." ;;
  hookspath-unset) blocca "core.hooksPath non va rimosso: disattiverebbe il controllo dei segreti." ;;
  hookspath) blocca "core.hooksPath non va modificato: disattiverebbe il controllo dei segreti. Per ripristinarlo l'utente esegue: bash scripts/setup.sh" ;;
  spike) blocca "gli spike sono usa e getta e non si uniscono: riporta ciò che hanno insegnato nel documento della decisione (docs/fondazione/) e reimplementa nel piano con il flusso Superpowers." ;;
  *) blocca "$MSG_ENV" ;;
esac
