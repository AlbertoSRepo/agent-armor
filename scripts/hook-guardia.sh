#!/usr/bin/env bash
# Hook PreToolUse (Bash, PowerShell, Read) del plugin agent-armor.
# Blocca, solo nei progetti configurati con il plugin, le azioni che aggirano le protezioni:
#   - git commit con l'opzione no-verify o -n (salterebbe il controllo dei segreti);
#   - modifiche a core.hooksPath (disattiverebbero il pre-commit);
#   - letture di file .env da shell (Bash o PowerShell) o con lo strumento Read;
#   - merge, rebase o cherry-pick da branch spike/ (gli spike sono usa e getta).
# Uscita 2 = azione bloccata, il messaggio su stderr arriva a Claude.
# In hooks/hooks.json il campo "if" fa partire questo script solo per i comandi git o che
# nominano .env, e "onFailure": "block" blocca l'azione se lo script fallisce o va in timeout.
# È una difesa in più, non l'unica: permessi, sandbox (WSL2, Linux, macOS) e hook Git restano la base.
set -uo pipefail

# Percorso veloce, senza processi figli (su Windows ogni processo costa): si esce subito se il
# progetto non è configurato o se l'input non contiene nessuna delle parole sorvegliate.
[ -f "${CLAUDE_PROJECT_DIR:-$PWD}/.claude/progetto.conf" ] || exit 0
IFS= read -r -d '' input || true
case "$input" in
  *commit*|*[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]*|*.env*|*spike/*) ;;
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

# Spezza il comando composto in segmenti (;, &&, ||, |, a capo) e li analizza uno alla volta.
# Vale per Bash e per PowerShell, che usa gli stessi separatori.
segmenti="$(printf '%s\n' "$cmd" | sed -E 's/(\|\||&&|;|\|)/\n/g')"

# Comandi che leggono un file: Bash e i cmdlet/alias di PowerShell (senza distinguere maiuscole).
LETTORI='source|\.|cat|bat|less|more|head|tail|grep|egrep|fgrep|rg|awk|sed|cut|sort|uniq|strings|xxd|od|hexdump|base64|type|Get-Content|gc|Select-String|sls|Format-Hex|fhx|Import-Csv|ipcsv'
# Programma git, anche come git.exe o con un percorso (/usr/bin/git, C:\...\git.exe).
GIT='([^[:space:]]*[/\\])?git(\.exe)?'

while IFS= read -r seg; do
  # Toglie spazi iniziali, l'operatore & di PowerShell e assegnazioni di variabili in testa (FOO=1 git ...).
  seg="$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//; s/^&[[:space:]]+//; s/^([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)+//')"
  [ -n "$seg" ] || continue
  # Versione senza testo tra virgolette: un "-n" dentro un messaggio di commit non è un'opzione.
  nudo="$(printf '%s' "$seg" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")"

  # 1) git commit che salta gli hook (opzione no-verify o -n), anche con opzioni globali (git -C dir commit ...)
  if printf '%s' "$nudo" | grep -Eq "^${GIT}([[:space:]]+[^[:space:]]+)*[[:space:]]+commit([[:space:]]|$)"; then
    opzioni="$(printf '%s' "$nudo" | sed -E 's/^.*[[:space:]]commit([[:space:]]|$)//')"
    if printf '%s' "$opzioni" | grep -Eq '(^|[[:space:]])(--no-verify|-[A-Za-z]*n[A-Za-z]*)([[:space:]]|=|$)'; then
      blocca "non saltare l'hook pre-commit (opzione no-verify o -n). Se l'hook segnala un problema, correggi la causa: togli il segreto o il file pesante dallo staging."
    fi
  fi

  # 2) core.hooksPath: ammessi solo la lettura e il valore scripts/hooks (lo imposta scripts/setup.sh)
  if printf '%s' "$nudo" | grep -Eqi "^${GIT}([[:space:]].*)?core\.hookspath"; then
    if printf '%s' "$nudo" | grep -Eqi 'core\.hookspath='; then
      blocca "git -c core.hooksPath=... salta il controllo dei segreti."
    elif printf '%s' "$nudo" | grep -Eq '(^|[[:space:]])--get(-all|-regexp)?([[:space:]]|$)'; then
      :
    elif printf '%s' "$nudo" | grep -Eq '(^|[[:space:]])--unset(-all)?([[:space:]]|$)'; then
      blocca "core.hooksPath non va rimosso: disattiverebbe il controllo dei segreti."
    elif printf '%s' "$nudo" | grep -Eqi 'core\.hookspath[[:space:]]*$' \
      || printf '%s' "$nudo" | grep -Eqi 'core\.hookspath[[:space:]]+scripts/hooks/?[[:space:]]*$'; then
      :
    else
      blocca "core.hooksPath non va modificato: disattiverebbe il controllo dei segreti. Per ripristinarlo esegui: bash scripts/setup.sh"
    fi
  fi

  # 3) Codice degli spike: non entra mai nei branch di lavoro, si reimplementa nel piano.
  if printf '%s' "$nudo" | grep -Eq "^${GIT}([[:space:]]+[^[:space:]]+)*[[:space:]]+(merge|rebase|cherry-pick|pull)([[:space:]].*)?[[:space:]]([^[:space:]]*/)?spike/"; then
    blocca "gli spike sono usa e getta e non si uniscono: riporta ciò che hanno insegnato nel documento della decisione (docs/fondazione/) e reimplementa nel piano con il flusso Superpowers."
  fi

  # 4) Lettura di .env da shell. I modelli .env.example/.sample/.template sono ammessi.
  case "$seg" in *.env*) ;; *) continue ;; esac
  senza_modelli="$(printf '%s' "$seg" | sed -E 's/\.env\.(example|sample|template)//g')"
  ha_env=0
  printf '%s' "$senza_modelli" | grep -Eq "(^|[[:space:]/\\\\=\"'(:])\.env(\.[A-Za-z0-9_-]+)?([[:space:]\"'),;]|$)" && ha_env=1
  [ "$ha_env" = 1 ] || continue
  if printf '%s' "$seg" | grep -Eqi "^(${LETTORI})([[:space:]]|$)"; then
    blocca "$MSG_ENV"
  fi
  # PowerShell: letture con .NET ([IO.File]::ReadAllText('.env'), [System.IO.File]::ReadAllLines(...)).
  if printf '%s' "$seg" | grep -Eqi '\[(System\.)?IO\.File\]::(Read|Open)'; then
    blocca "$MSG_ENV"
  fi
  # Reindirizzamento in ingresso (comando < .env).
  if printf '%s' "$senza_modelli" | grep -Eq "<[[:space:]]*([^[:space:]]*[/\\\\])?\.env(\.[A-Za-z0-9_-]+)?([[:space:]]|$)"; then
    blocca "$MSG_ENV"
  fi
done <<< "$segmenti"

exit 0
