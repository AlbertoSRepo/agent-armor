#!/usr/bin/env bash
# Hook PreToolUse (Bash) del plugin "progetto".
# Blocca, solo nei progetti configurati con il plugin, i comandi che aggirano le protezioni:
#   - git commit con l'opzione no-verify o -n (salterebbe il controllo dei segreti);
#   - modifiche a core.hooksPath (disattiverebbero il pre-commit);
#   - letture di file .env da shell che i permessi Read non coprono (source, grep, awk, ...);
#   - merge, rebase o cherry-pick da branch spike/ (gli spike sono usa e getta).
# Uscita 2 = comando bloccato, il messaggio su stderr arriva a Claude.
# È una difesa in più, non l'unica: i permessi in .claude/settings.json e l'hook Git restano la base.
set -uo pipefail

# Percorso veloce, senza processi figli (su Windows ogni processo costa): si esce subito se il
# progetto non è configurato o se il comando non contiene nessuna delle parole sorvegliate.
[ -f "${CLAUDE_PROJECT_DIR:-$PWD}/.claude/progetto.conf" ] || exit 0
IFS= read -r -d '' input || true
case "$input" in
  *commit*|*[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]*|*.env*|*spike/*) ;;
  *) exit 0 ;;
esac

_qui="${BASH_SOURCE[0]%/*}"; [ "$_qui" = "${BASH_SOURCE[0]}" ] && _qui=.
. "$_qui/lib.sh"
cmd="$(json_campo "$input" '.tool_input.command' 'command')"
[ -n "$cmd" ] || exit 0

blocca() {
  echo "Bloccato dal plugin progetto: $1" >&2
  exit 2
}

# Spezza il comando composto in segmenti (;, &&, ||, |, a capo) e li analizza uno alla volta.
segmenti="$(printf '%s\n' "$cmd" | sed -E 's/(\|\||&&|;|\|)/\n/g')"

while IFS= read -r seg; do
  # Toglie spazi iniziali e assegnazioni di variabili in testa (es. FOO=1 git commit ...).
  seg="$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//; s/^([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)+//')"
  [ -n "$seg" ] || continue
  # Versione senza testo tra virgolette: un "-n" dentro un messaggio di commit non è un'opzione.
  nudo="$(printf '%s' "$seg" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")"

  # 1) git commit che salta gli hook (opzione no-verify o -n), anche con opzioni globali (git -C dir commit ...)
  if printf '%s' "$nudo" | grep -Eq '^git([[:space:]]+[^[:space:]]+)*[[:space:]]+commit([[:space:]]|$)'; then
    opzioni="$(printf '%s' "$nudo" | sed -E 's/^.*[[:space:]]commit([[:space:]]|$)//')"
    # Block the hook bypass: never allow the no-verify option or a short-option cluster containing -n.
    if printf '%s' "$opzioni" | grep -Eq '(^|[[:space:]])(--no-verify|-[A-Za-z]*n[A-Za-z]*)([[:space:]]|=|$)'; then
      blocca "non saltare l'hook pre-commit (opzione no-verify o -n). Se l'hook segnala un problema, correggi la causa: togli il segreto o il file pesante dallo staging."
    fi
  fi

  # 2) core.hooksPath: ammessi solo la lettura e il valore scripts/hooks (lo imposta scripts/setup.sh)
  if printf '%s' "$nudo" | grep -Eqi '^git([[:space:]].*)?core\.hookspath'; then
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
  if printf '%s' "$nudo" | grep -Eq '^git([[:space:]]+[^[:space:]]+)*[[:space:]]+(merge|rebase|cherry-pick|pull)([[:space:]].*)?[[:space:]]([^[:space:]]*/)?spike/'; then
    blocca "gli spike sono usa e getta e non si uniscono: riporta ciò che hanno insegnato nel documento della decisione (docs/fondazione/) e reimplementa nel piano con il flusso Superpowers."
  fi

  # 4) Lettura di .env da shell. I modelli .env.example/.sample/.template sono ammessi.
  if printf '%s' "$seg" | grep -Eq '^(source|\.|cat|bat|less|more|head|tail|grep|egrep|rg|awk|sed|cut|sort|uniq|strings|xxd|od|hexdump|base64|type|Get-Content|gc)([[:space:]]|$)'; then
    senza_modelli="$(printf '%s' "$seg" | sed -E 's/\.env\.(example|sample|template)//g')"
    if printf '%s' "$senza_modelli" | grep -Eq "(^|[[:space:]/=\"'])\.env(\.[A-Za-z0-9_-]+)?([[:space:]\"']|$)"; then
      blocca "i file .env contengono segreti e non vanno letti. Per sapere quali chiavi esistono leggi .env.example."
    fi
  fi
done <<< "$segmenti"

exit 0
