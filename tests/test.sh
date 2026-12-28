#!/usr/bin/env bash
# Prove automatiche del plugin agent-armor: scaffold, hook, controllo dei segreti, verifica.
# Uso: bash tests/test.sh   (crea progetti di prova in una cartella temporanea e la rimuove)
set -uo pipefail

PLUGIN="$(cd "$(dirname "$0")/.." && pwd)"
export CLAUDE_PLUGIN_ROOT="$PLUGIN"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# claude finto: setup.sh installa il plugin, ma le prove non devono toccare la configurazione vera.
mkdir -p "$TMP/bin"
cat > "$TMP/bin/claude" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$(dirname "$0")/chiamate"
[ ! -e "$(dirname "$0")/guasto" ]
EOF
chmod +x "$TMP/bin/claude"
export PATH="$TMP/bin:$PATH"
passati=0; falliti=0

ok()   { passati=$((passati + 1)); echo "  ok   $*"; }
ko()   { falliti=$((falliti + 1)); echo "  KO   $*"; }
check() { local desc="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$desc"; else ko "$desc"; fi; }
check_no() { local desc="$1"; shift; if "$@" >/dev/null 2>&1; then ko "$desc"; else ok "$desc"; fi; }

json_valido() {
  if command -v jq >/dev/null 2>&1; then jq empty "$1"
  elif command -v python3 >/dev/null 2>&1; then python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' "$1"
  elif command -v node >/dev/null 2>&1; then node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$1"
  else echo "  (nessun validatore JSON: jq, python3 o node)"; return 0; fi
}

json_str() {  # stringa JSON senza jq: escape di \, ", a capo e tab
  local s="$1"
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//$'\n'/\\n}"; s="${s//$'\t'/\\t}"
  printf '"%s"' "$s"
}

nuovo_repo() {  # nuovo_repo <nome> -> stampa il percorso di un repo git vuoto
  local d="$TMP/$1"
  mkdir -p "$d" && git -C "$d" init -q -b main && git -C "$d" config user.email t@t && git -C "$d" config user.name t
  printf '%s\n' "$d"
}

echo "== Manifest e JSON del plugin"
for f in .claude-plugin/plugin.json .claude-plugin/marketplace.json hooks/hooks.json; do
  check "$f valido" json_valido "$PLUGIN/$f"
done
for a in "$PLUGIN"/agents/*.md "$PLUGIN"/skills/*/SKILL.md; do
  check "frontmatter in ${a#$PLUGIN/}" bash -c "head -n 1 '$a' | grep -qx -- '---'"
done
check "sintassi degli script" bash -c "for s in '$PLUGIN'/scripts/*.sh '$PLUGIN'/templates/comune/scripts/*.sh '$PLUGIN'/templates/comune/scripts/hooks/pre-commit; do bash -n \"\$s\" || exit 1; done"

echo "== Scaffold: tutti i livelli e gli stack"
for livello in leggero standard esteso; do
  for stack in python node altro; do
    d="$(nuovo_repo "s-$livello-$stack")"
    out="$(bash "$PLUGIN/scripts/scaffold.sh" "$livello" "$stack" "$d" 2>&1)"
    check "$livello/$stack: settings.json valido" json_valido "$d/.claude/settings.json"
    check_no "$livello/$stack: nessun {{SEGNAPOSTO}} tecnico rimasto" grep -rqE --exclude-dir=.git '\{\{[A-Z_]+\}\}' "$d"
    check "$livello/$stack: workflow del livello giusto" grep -q "livello $livello" "$d/.claude/rules/workflow.md"
    check "$livello/$stack: progetto.conf" grep -qx "livello=$livello" "$d/.claude/progetto.conf"
    if [ "$livello" = leggero ]; then fase_attesa=implementazione; else fase_attesa=fondazione; fi
    check "$livello/$stack: fase predefinita $fase_attesa" grep -qx "fase=$fase_attesa" "$d/.claude/progetto.conf"
    check "$livello/$stack: .gitignore con .env" grep -qx '.env' "$d/.gitignore"
    check "$livello/$stack: .env.example creato" test -f "$d/.env.example"
    check "$livello/$stack: pre-commit creato" test -f "$d/scripts/hooks/pre-commit"
    check_no "$livello/$stack: nessuna cartella dot-" bash -c "find '$d' -name 'dot-*' | grep -q ."
    check_no "$livello/$stack: nessun .tmpl" bash -c "find '$d' -name '*.tmpl' | grep -q ."
    check "$livello/$stack: strumento PowerShell spento" grep -q '"CLAUDE_CODE_USE_POWERSHELL_TOOL": "0"' "$d/.claude/settings.json"
    check "$livello/$stack: push con conferma" grep -q '"Bash(git push \*)"' "$d/.claude/settings.json"
    check "$livello/$stack: settings.local.json protetto" grep -q '"Edit(/.claude/settings.local.json)"' "$d/.claude/settings.json"
    if [ "$livello" = leggero ]; then
      check_no "leggero/$stack: niente sandbox" grep -q '"sandbox"' "$d/.claude/settings.json"
    else
      check "$livello/$stack: sandbox attiva senza uscita" bash -c "grep -q '\"allowUnsandboxedCommands\": false' '$d/.claude/settings.json' && grep -q '\"allowedDomains\"' '$d/.claude/settings.json'"
      check_no "$livello/$stack: niente failIfUnavailable (bloccherebbe Windows)" grep -q failIfUnavailable "$d/.claude/settings.json"
    fi
    if [ "$livello" = leggero ]; then
      check_no "leggero/$stack: niente worktree" grep -q '"baseRef"' "$d/.claude/settings.json"
    else
      check "$livello/$stack: baseRef head" grep -q '"baseRef": "head"' "$d/.claude/settings.json"
      check "$livello/$stack: permessi locali nei worktree" grep -qx '.claude/settings.local.json' "$d/.worktreeinclude"
    fi
    case "$livello" in
      leggero) check_no "leggero/$stack: niente status.md" test -f "$d/status.md" ;;
      standard) check "standard/$stack: decisions.md" test -f "$d/docs/decisions.md"
                check "standard/$stack: @status.md in CLAUDE.md" grep -q '^@status.md' "$d/CLAUDE.md" ;;
      esteso) check "esteso/$stack: CI" test -f "$d/.github/workflows/ci.yml"
              check "esteso/$stack: ADR" test -f "$d/docs/adr/0001-struttura-e-strumenti.md"
              check "esteso/$stack: .worktreeinclude" grep -qx '.env' "$d/.worktreeinclude" ;;
    esac
    case "$stack" in
      python) check "$livello/python: regole python" test -f "$d/.claude/rules/python.md"
              [ "$livello" != leggero ] && check "$livello/python: cache di uv scrivibile dalla sandbox" grep -q '"~/.cache/uv"' "$d/.claude/settings.json"
              check "$livello/python: setup crea le cartelle della sandbox" grep -q 'mkdir -p "$HOME/.cache/uv"' "$d/scripts/setup.sh"
              check "$livello/python: allow uv run pytest" grep -q 'uv run pytest' "$d/.claude/settings.json" ;;
      node)   check "$livello/node: regole typescript" test -f "$d/.claude/rules/typescript.md" ;;
    esac
    out2="$(bash "$PLUGIN/scripts/scaffold.sh" "$livello" "$stack" "$d" 2>&1)"
    check_no "$livello/$stack: seconda esecuzione idempotente" bash -c "printf '%s' \"\$1\" | grep -Eq '^(CREATO|DA UNIRE|UNITO)'" _ "$out2"
  done
done

echo "== Controllo dei segreti (pre-commit reale)"
d="$(nuovo_repo segreti)"
bash "$PLUGIN/scripts/scaffold.sh" standard python "$d" >/dev/null
git -C "$d" config core.hooksPath scripts/hooks
commit() { git -C "$d" commit -q -m "$1" >/dev/null 2>&1; }
git -C "$d" add -A && check "commit pulito accettato" commit "setup"
printf 'X=1\n' > "$d/.env"; git -C "$d" add -f .env
check_no ".env bloccato" commit "env"; git -C "$d" reset -q
mkdir -p "$d/sub"; printf 'K=\n' > "$d/sub/.env.example"; git -C "$d" add sub/.env.example
check ".env.example in sottocartella ammesso" commit "esempio"
printf 'a\n' > "$d/innocuo.txt"; git -C "$d" add innocuo.txt && commit "innocuo"
git -C "$d" mv innocuo.txt .env 2>/dev/null
check_no "rinomina verso .env bloccata" commit "rinomina"; git -C "$d" reset -q --hard
tok="ghp_$(printf 'a%.0s' $(seq 1 36))"
printf 'token = "%s"\n' "$tok" > "$d/nome con spazi.py"; git -C "$d" add "nome con spazi.py"
check_no "token in file con spazi bloccato" commit "token"; git -C "$d" reset -q; rm -f "$d/nome con spazi.py"
head -c 3000 /dev/zero > "$d/grande.bin"; git -C "$d" add grande.bin
check_no "file oltre il limite bloccato" env CHECK_SECRETS_MAX_KB=2 git -C "$d" commit -q -m grande
git -C "$d" reset -q; rm -f "$d/grande.bin"
printf 'x\n' > "$d/modello.pt"; git -C "$d" add modello.pt
check_no "pesi del modello bloccati" commit "pesi"; git -C "$d" reset -q; rm -f "$d/modello.pt"
printf 'x\n' > "$d/data/campione.csv"; git -C "$d" add -f data/campione.csv
check_no "file in data/ bloccato" commit "dati"; git -C "$d" reset -q
stripe="sk_live_$(printf 'a1B2c3D4e5F6g7H8i9J0k%.0s' 1)"
printf 'STRIPE = "%s"\n' "$stripe" > "$d/pagamenti.py"; git -C "$d" add pagamenti.py
if command -v gitleaks >/dev/null 2>&1; then
  # Una chiave Stripe non è tra le regex di riserva: se il commit viene bloccato, è stato gitleaks.
  check_no "gitleaks $(gitleaks version 2>/dev/null): chiave Stripe bloccata" commit "stripe"
else
  ok "gitleaks non installato: prova con gitleaks saltata (regex di riserva provate sopra)"
fi
git -C "$d" reset -q; rm -f "$d/pagamenti.py"

echo "== Hook guardia (Bash, PowerShell, Read)"
guardia() {  # guardia <cartella> <comando> [strumento] -> codice di uscita dell'hook
  local json campo=command
  [ "${3:-Bash}" = Read ] && campo=file_path
  json="{\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"${3:-Bash}\",\"tool_input\":{\"$campo\":$(json_str "$2")}}"
  printf '%s' "$json" | CLAUDE_PROJECT_DIR="$1" bash "$PLUGIN/scripts/hook-guardia.sh" >/dev/null 2>&1
}
atteso() { local desc="$1" att="$2" cmd="$3" rc; guardia "$d" "$cmd" "${4:-Bash}"; rc=$?; [ "$rc" = "$att" ] && ok "$desc" || ko "$desc (uscita $rc, attesa $att)"; }
modi="senza-jq"; command -v jq >/dev/null 2>&1 && modi="jq senza-jq"
for modo in $modi; do
  [ "$modo" = senza-jq ] && export PROGETTO_NO_JQ=1
  atteso "[$modo] commit normale" 0 'git commit -m "feat: aggiunta"'
  atteso "[$modo] commit -am" 0 'git commit -am "fix: corretto"'
  atteso "[$modo] -n dentro il messaggio" 0 'git commit -m "gestisce il flag -n"'
  atteso "[$modo] --no-verify" 2 'git commit -m "x" --no-verify'
  atteso "[$modo] -nm combinato" 2 'git commit -nm "x"'
  atteso "[$modo] git -C . commit --no-verify" 2 'git -C . commit --no-verify -m x'
  atteso "[$modo] commit dopo &&" 2 'git add . && git commit --no-verify -m x'
  atteso "[$modo] messaggio heredoc" 0 $'git commit -m "$(cat <<\'EOF\'\nfeat: nuova cosa\n\ncorpo del messaggio\nEOF\n)"'
  atteso "[$modo] hooksPath cambiato" 2 'git config core.hooksPath /dev/null'
  atteso "[$modo] hooksPath rimosso" 2 'git config --unset core.hooksPath'
  atteso "[$modo] hooksPath con -c" 2 'git -c core.hooksPath=/tmp commit -m x'
  atteso "[$modo] hooksPath letto" 0 'git config --get core.hooksPath'
  atteso "[$modo] hooksPath corretto" 0 'git config core.hooksPath scripts/hooks'
  atteso "[$modo] source .env" 2 'source .env'
  atteso "[$modo] grep su .env" 2 'grep API_KEY .env'
  atteso "[$modo] .env.local in sottocartella" 2 'cat config/.env.local'
  atteso "[$modo] .env dopo pipe" 2 'echo ciao && cat .env | head'
  atteso "[$modo] .env.example ammesso" 0 'cat .env.example'
  atteso "[$modo] ls .env non è una lettura" 0 'ls -la .env'
  atteso "[$modo] .envrc non è .env" 0 'cat .envrc'
  atteso "[$modo] merge di uno spike" 2 'git merge spike/modello'
  atteso "[$modo] cherry-pick da uno spike remoto" 2 'git cherry-pick origin/spike/x~1'
  atteso "[$modo] rebase su uno spike" 2 'git rebase spike/x'
  atteso "[$modo] creare uno spike" 0 'git switch -c spike/modello'
  atteso "[$modo] eliminare uno spike" 0 'git branch -D spike/modello'
  atteso "[$modo] merge normale" 0 'git merge --no-ff scheletro-funzionante'
  atteso "[$modo] git.exe --no-verify" 2 'git.exe commit --no-verify -m x'
  atteso "[$modo] git con percorso" 2 '/usr/bin/git commit -n -m x'
  atteso "[$modo] .env in ingresso" 2 'python leggi.py < .env'
  atteso "[$modo] cp da .env.example ammesso" 0 'cp .env.example .env'
  # Comandi avvolti in altri programmi o in una subshell
  atteso "[$modo] env git commit -n" 2 'env A=1 git commit -n -m x'
  atteso "[$modo] command git commit -n" 2 'command git commit -n -m x'
  atteso "[$modo] timeout git commit -n" 2 'timeout -k 5 30 git commit -n -m x'
  atteso "[$modo] subshell" 2 '(git commit -n -m x)'
  atteso "[$modo] dentro un if" 2 'if true; then git commit -n -m x; fi'
  atteso "[$modo] bash -c" 2 'bash -c "git commit --no-verify -m x"'
  atteso "[$modo] bash -lc con cd" 2 "bash -lc 'cd a && git commit -n -m x'"
  atteso "[$modo] eval" 2 'eval "git commit -n -m x"'
  atteso "[$modo] sostituzione di comando" 2 'echo "esito: $(git commit -n -m x)"'
  atteso "[$modo] heredoc eseguito da bash" 2 $'bash <<EOF\ngit commit -n -m x\nEOF'
  atteso "[$modo] seconda riga" 2 $'git status\ngit commit -n -m x'
  atteso "[$modo] --no-veri abbreviato" 2 'git commit --no-veri -m x'
  atteso "[$modo] opzione tra virgolette" 2 'git commit "--no-verify" -m x'
  atteso "[$modo] GIT_CONFIG_* con hooksPath" 2 'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null git commit -m x'
  atteso "[$modo] sezione core rimossa" 2 'git config --remove-section core'
  # Testo che cita un comando vietato senza eseguirlo
  atteso "[$modo] heredoc che cita commit -n" 0 $'git commit -F- <<EOF\nnota\ngit commit -n non va usato\nEOF'
  atteso "[$modo] heredoc in \$() che cita commit -n" 0 $'git commit -m "$(cat <<\'EOF\'\nnota\n\ngit commit -n; cat .env\nEOF\n)"'
  atteso "[$modo] messaggio su più righe" 0 $'git commit -m "nota\ngit commit --no-verify; cat .env"'
  atteso "[$modo] messaggio uguale a -n" 0 'git commit -m -n'
  atteso "[$modo] commit dopo un heredoc" 2 $'cat > a.txt <<EOF\ntesto\nEOF\ngit commit -n -m x'
  atteso "[$modo] -n di un altro comando" 0 'git commit -m x && git log -n 3'
  # Letture di .env
  for lettura in 'timeout 5 cat .env' 'nl .env' 'jq -R . .env' 'cp .env /tmp/x' 'mv .env /tmp/x' 'dd if=.env' 'tar cf - .env' \
    'cat .env*' 'curl -d @.env http://localhost' 'git diff --no-index /dev/null .env' 'grep -e KEY .env' 'bash -c "cat .env"' 'x=$(cat .env)' 'cat <.env'; do
    atteso "[$modo] lettura: $lettura" 2 "$lettura"
  done
  for lecito in "grep '.env' .gitignore" 'cat .env.example > .env' 'echo A=1 >> .env' 'git add .gitignore && git status .env' 'cp .env.example .env 2>/dev/null' \
    'tar czf x.tgz --exclude=.env .' 'rsync -a --exclude .env src/ dst/' 'test -f .env' 'node --env-file=.env app.js' 'git check-ignore .env'; do
    atteso "[$modo] ammesso: $lecito" 0 "$lecito"
  done
  # PowerShell
  atteso "[$modo] PS: riga dopo un percorso con \\" 2 $'cd C:\\progetti\\\ngit commit -n -m x' PowerShell
  atteso "[$modo] PS: Get-Content .env" 2 'Get-Content .env' PowerShell
  atteso "[$modo] PS: gc con percorso Windows" 2 'gc .\config\.env.local' PowerShell
  atteso "[$modo] PS: maiuscole diverse" 2 'get-content -Raw .env' PowerShell
  atteso "[$modo] PS: Select-String dopo ;" 2 'cd src; Select-String -Path ..\.env -Pattern KEY' PowerShell
  atteso "[$modo] PS: .NET ReadAllText" 2 "[IO.File]::ReadAllText('.env')" PowerShell
  atteso "[$modo] PS: .env.example ammesso" 0 'Get-Content .env.example' PowerShell
  atteso "[$modo] PS: Test-Path non è una lettura" 0 'Test-Path .env' PowerShell
  atteso "[$modo] PS: commit --no-verify" 2 'git commit --no-verify -m "x"' PowerShell
  atteso "[$modo] PS: & git.exe -n" 2 '& git.exe commit -n -m x' PowerShell
  atteso "[$modo] PS: hooksPath" 2 'git config core.hooksPath NUL' PowerShell
  atteso "[$modo] PS: commit normale" 0 'git commit -m "feat: x"; git status' PowerShell
  # Strumento Read
  atteso "[$modo] Read .env" 2 "$d/.env" Read
  atteso "[$modo] Read .env.production" 2 "$d/conf/.env.production" Read
  atteso "[$modo] Read percorso Windows" 2 'C:\\progetti\\x\\.env' Read
  atteso "[$modo] Read .env.example ammesso" 0 "$d/.env.example" Read
  atteso "[$modo] Read .envrc ammesso" 0 "$d/.envrc" Read
done
unset PROGETTO_NO_JQ
fuori="$(nuovo_repo fuori)"
guardia "$fuori" 'git commit --no-verify -m x'; rc=$?
[ "$rc" = 0 ] && ok "fuori da un progetto configurato l'hook tace" || ko "hook attivo fuori progetto"

echo "== Registrazione degli hook (hooks.json)"
hj="$PLUGIN/hooks/hooks.json"
if command -v jq >/dev/null 2>&1; then
  check "guardia su Bash e PowerShell" bash -c "jq -e '.hooks.PreToolUse[] | select(.matcher==\"Bash|PowerShell\")' '$hj'"
  check "guardia anche su Read" bash -c "jq -e '.hooks.PreToolUse[] | select(.matcher==\"Read\")' '$hj'"
  check "ogni gestore della guardia ha onFailure block" bash -c "jq -e '[.hooks.PreToolUse[].hooks[] | .onFailure==\"block\"] | all' '$hj'"
  check "ogni gestore della guardia ha il campo if" bash -c "jq -e '[.hooks.PreToolUse[].hooks[] | has(\"if\")] | all' '$hj'"
  for regola in 'Bash(*git *)' 'Bash(*.env*)' 'PowerShell(*git *)' 'PowerShell(*.env*)' 'Read(.env*)'; do
    check "filtro if: $regola" bash -c "jq -e --arg r \"\$1\" '[.hooks.PreToolUse[].hooks[].if] | index(\$r)' '$hj'" _ "$regola"
  done
  check "nessun if sull'hook di avvio (non verrebbe eseguito)" bash -c "jq -e '[.hooks.SessionStart[].hooks[] | has(\"if\")] | any | not' '$hj'"
fi

echo "== Hook formattazione"
mkdir -p "$d/.venv/bin"
cat > "$d/.venv/bin/ruff" <<'EOF'
#!/usr/bin/env bash
echo "$@" >> "$(dirname "$0")/chiamate"
EOF
chmod +x "$d/.venv/bin/ruff"
printf 'x=1\n' > "$d/modulo.py"
printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$d/modulo.py" \
  | CLAUDE_PROJECT_DIR="$d" bash "$PLUGIN/scripts/hook-formatta.sh"
check "ruff format chiamato sul file modificato" grep -q "format --quiet $d/modulo.py" "$d/.venv/bin/chiamate"
printf '{"tool_name":"Write","tool_input":{"file_path":"%s","content":"x"}}' "$d/modulo.py" \
  | PROGETTO_NO_JQ=1 CLAUDE_PROJECT_DIR="$d" bash "$PLUGIN/scripts/hook-formatta.sh"
check "ruff chiamato anche senza jq" bash -c "[ \$(wc -l < '$d/.venv/bin/chiamate') -eq 2 ]"
printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$d/note.md" \
  | CLAUDE_PROJECT_DIR="$d" bash "$PLUGIN/scripts/hook-formatta.sh"
check "file non Python ignorato" bash -c "[ \$(wc -l < '$d/.venv/bin/chiamate') -eq 2 ]"
sed -i 's/^formatta_alla_modifica=si/formatta_alla_modifica=no/' "$d/.claude/progetto.conf"
printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"}}' "$d/modulo.py" \
  | CLAUDE_PROJECT_DIR="$d" bash "$PLUGIN/scripts/hook-formatta.sh"
check "formattazione disattivabile" bash -c "[ \$(wc -l < '$d/.venv/bin/chiamate') -eq 2 ]"
sed -i 's/^formatta_alla_modifica=no/formatta_alla_modifica=si/' "$d/.claude/progetto.conf"
rm -rf "$d/.venv" "$d/modulo.py"

echo "== Hook di avvio"
a="$(nuovo_repo avvio)"; bash "$PLUGIN/scripts/scaffold.sh" standard python "$a" >/dev/null
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avviso se l'hook dei segreti non è attivo" bash -c "printf '%s' \"\$1\" | grep -q 'NON è attivo'" _ "$out"
git -C "$a" config core.hooksPath scripts/hooks
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check_no "nessun avviso sull'hook quando è attivo" bash -c "printf '%s' \"\$1\" | grep -q 'NON è attivo'" _ "$out"
sed -i 's/^versione_plugin=.*/versione_plugin=0.9.0/' "$a/.claude/progetto.conf"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avviso se le regole sono vecchie" bash -c "printf '%s' \"\$1\" | grep -q 'v0.9.0'" _ "$out"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$fuori" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "silenzio fuori dai progetti configurati" test -z "$out"
out="$(echo '{}' | PROGETTO_PIATTAFORMA=windows CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: Windows nativo segnala l'assenza di sandbox" bash -c "printf '%s' \"\$1\" | grep -q 'Windows nativo'" _ "$out"
out="$(echo '{}' | PROGETTO_PIATTAFORMA=macos CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check_no "avvio: nessun avviso di piattaforma su macOS" bash -c "printf '%s' \"\$1\" | grep -Eq 'Windows nativo|bubblewrap'" _ "$out"
out="$(echo '{}' | PATH=/nonesiste:/usr/bin:/bin PROGETTO_PIATTAFORMA=wsl CLAUDE_PROJECT_DIR="$a" /bin/bash "$PLUGIN/scripts/hook-avvio.sh")"
if command -v bwrap >/dev/null 2>&1 && command -v socat >/dev/null 2>&1; then
  ok "avvio: bubblewrap e socat presenti (controllo dell'avviso saltato)"
else
  check "avvio: WSL senza bubblewrap/socat avvisa" bash -c "printf '%s' \"\$1\" | grep -q 'bubblewrap'" _ "$out"
fi
cache="$TMP/plugins"; mkdir -p "$cache/cache/claude-plugins-official/superpowers/7.0.2/.claude-plugin"
printf '{ "name": "superpowers", "version": "7.0.2" }\n' > "$cache/cache/claude-plugins-official/superpowers/7.0.2/.claude-plugin/plugin.json"
out="$(echo '{}' | CLAUDE_CODE_PLUGIN_CACHE_DIR="$cache" PROGETTO_PIATTAFORMA=macos CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check_no "avvio: Superpowers 7.0.x provato, nessun avviso" bash -c "printf '%s' \"\$1\" | grep -q 'Superpowers installato'" _ "$out"
mkdir -p "$cache/cache/claude-plugins-official/superpowers/7.1.0/.claude-plugin"
printf '{ "name": "superpowers", "version": "7.1.0" }\n' > "$cache/cache/claude-plugins-official/superpowers/7.1.0/.claude-plugin/plugin.json"
out="$(echo '{}' | CLAUDE_CODE_PLUGIN_CACHE_DIR="$cache" PROGETTO_PIATTAFORMA=macos CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: Superpowers 7.1.0 diverso dal provato" bash -c "printf '%s' \"\$1\" | grep -q 'Superpowers installato v7.1.0'" _ "$out"
touch "$cache/cache/claude-plugins-official/superpowers/7.1.0/.orphaned_at"
out="$(echo '{}' | CLAUDE_CODE_PLUGIN_CACHE_DIR="$cache" PROGETTO_PIATTAFORMA=macos CLAUDE_PROJECT_DIR="$a" bash "$PLUGIN/scripts/hook-avvio.sh")"
check_no "avvio: versioni orfane ignorate" bash -c "printf '%s' \"\$1\" | grep -q 'Superpowers installato'" _ "$out"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$a")"
check "verifica: contesto fisso stimato" bash -c "printf '%s' \"\$1\" | grep -q 'contesto fisso stimato'" _ "$rep"
check "verifica: sandbox configurata" bash -c "printf '%s' \"\$1\" | grep -q 'OK      sandbox configurata'" _ "$rep"

echo "== Aggiornamento delle regole"
echo "modifica a mano" >> "$a/.claude/rules/workflow.md"
bash "$PLUGIN/scripts/scaffold.sh" --aggiorna-regole "$a" >/dev/null
check_no "workflow.md rigenerato" grep -q "modifica a mano" "$a/.claude/rules/workflow.md"
check "versione aggiornata in progetto.conf" grep -qx "versione_plugin=$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$PLUGIN/.claude-plugin/plugin.json")" "$a/.claude/progetto.conf"

echo "== Fase di fondazione"
f="$(nuovo_repo fondazione)"; bash "$PLUGIN/scripts/scaffold.sh" esteso python "$f" >/dev/null
git -C "$f" config core.hooksPath scripts/hooks
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$f" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: fase fondazione annunciata" bash -c "printf '%s' \"\$1\" | grep -q 'Fase: FONDAZIONE'" _ "$out"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$f")"
check "verifica: fondazione senza documenti segnalata" bash -c "printf '%s' \"\$1\" | grep -q 'docs/fondazione/ non esiste'" _ "$rep"
out="$(bash "$PLUGIN/scripts/scaffold.sh" --fondazione "$f")"
for doc in fondazione.md rischi.md decisioni/modello-decisione.md; do
  check "documento creato: $doc" test -f "$f/docs/fondazione/$doc"
done
check "fondazione: livello e data compilati" bash -c "grep -q 'Livello:\*\* esteso' '$f/docs/fondazione/fondazione.md' && ! grep -qE '\{\{[A-Z_]+\}\}' '$f/docs/fondazione/fondazione.md'"
check "fondazione: diagrammi Mermaid presenti" bash -c "[ \$(grep -c '\`\`\`mermaid' '$f/docs/fondazione/fondazione.md') -eq 4 ]"
echo "lavoro dell'utente" >> "$f/docs/fondazione/fondazione.md"
out="$(bash "$PLUGIN/scripts/scaffold.sh" --fondazione "$f")"
check "fondazione: documenti esistenti mai toccati" grep -q "lavoro dell'utente" "$f/docs/fondazione/fondazione.md"
check_no "fondazione: nessun .nuovo per i documenti" bash -c "find '$f/docs/fondazione' -name '*.nuovo' | grep -q ."
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$f")"
check "verifica: fondazione in corso" bash -c "printf '%s' \"\$1\" | grep -q 'fase fondazione in corso'" _ "$rep"
sed -i 's/^- \*\*Stato:\*\* in corso/- **Stato:** approvata il 2026-12-08/' "$f/docs/fondazione/fondazione.md"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$f")"
check "verifica: approvata ma fase non aggiornata" bash -c "printf '%s' \"\$1\" | grep -q 'imposta fase=implementazione'" _ "$rep"
sed -i 's/^fase=.*/fase=implementazione/' "$f/.claude/progetto.conf"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$f" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: fase implementazione con rischi aperti" bash -c "printf '%s' \"\$1\" | grep -q 'rischi aperti: 1'" _ "$out"
check_no "avvio: nessun avviso senza rischi scattati" bash -c "printf '%s' \"\$1\" | grep -q 'rischi scattati'" _ "$out"
printf '| R2 | latenza | D1 | alta | alto | > 80 ms | piano 1 | modello leggero | scattato |\n' >> "$f/docs/fondazione/rischi.md"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$f" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: avviso sul rischio scattato" bash -c "printf '%s' \"\$1\" | grep -q 'rischi scattati in docs/fondazione/rischi.md: 1'" _ "$out"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$f")"
check "verifica: rischio scattato segnalato" bash -c "printf '%s' \"\$1\" | grep -q 'rischi scattati nel registro: 1'" _ "$rep"
bash "$PLUGIN/scripts/scaffold.sh" esteso python "$f" >/dev/null
check "ri-scaffold: la fase del progetto non cambia" grep -qx 'fase=implementazione' "$f/.claude/progetto.conf"

g="$(nuovo_repo avviato)"; bash "$PLUGIN/scripts/scaffold.sh" standard node "$g" --fase implementazione >/dev/null
check "--fase implementazione per un progetto avviato" grep -qx 'fase=implementazione' "$g/.claude/progetto.conf"
check_no "fase non valida rifiutata" bash "$PLUGIN/scripts/scaffold.sh" standard node "$g" --fase boh
sed -i '/fase/d' "$g/.claude/progetto.conf"
bash "$PLUGIN/scripts/scaffold.sh" --aggiorna-regole "$g" >/dev/null
check "progetto v1.0: la fase viene aggiunta come implementazione" grep -qx 'fase=implementazione' "$g/.claude/progetto.conf"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$g")"
check "verifica: suggerisce la fondazione retroattiva" bash -c "printf '%s' \"\$1\" | grep -q 'fondazione retroattiva'" _ "$rep"
check "regole standard con la sezione Fasi" grep -q '^## Fasi del progetto' "$g/.claude/rules/workflow.md"

echo "== Promozione"
p="$(nuovo_repo promozione)"; bash "$PLUGIN/scripts/scaffold.sh" leggero python "$p" >/dev/null
out="$(bash "$PLUGIN/scripts/scaffold.sh" standard python "$p")"
check "regole passate a standard" grep -q "livello standard" "$p/.claude/rules/workflow.md"
check "livello aggiornato in progetto.conf" grep -qx "livello=standard" "$p/.claude/progetto.conf"
check "CLAUDE.md da unire" test -f "$p/CLAUDE.md.nuovo"
check "status.md creato" test -f "$p/status.md"
out="$(bash "$PLUGIN/scripts/scaffold.sh" esteso python "$p")"
check "settings.json da unire con baseRef" grep -q baseRef "$p/.claude/settings.json.nuovo"

echo "== Migrazione dal vecchio template"
m="$(nuovo_repo migrazione)"; mkdir -p "$m/scripts"
printf '# Vecchio\n## Regole di lavoro\n- A inizio sessione leggi CLAUDE.md e status.md.\n' > "$m/CLAUDE.md"
printf '#!/usr/bin/env bash\nstaged=$(git diff --cached --name-only --diff-filter=ACM)\n' > "$m/scripts/check-secrets.sh"
printf 'node_modules/\n.env\n' > "$m/.gitignore"
out="$(bash "$PLUGIN/scripts/scaffold.sh" standard python "$m")"
check "vecchio CLAUDE.md non sovrascritto" grep -q '^# Vecchio' "$m/CLAUDE.md"
check "vecchio check-secrets proposto da unire" test -f "$m/scripts/check-secrets.sh.nuovo"
check ".gitignore unito senza duplicati" bash -c "[ \$(grep -cx '.env' '$m/.gitignore') -eq 1 ] && grep -qx '.claude/worktrees/' '$m/.gitignore'"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$m")"
check "verifica segnala lo script vecchio" bash -c "printf '%s' \"\$1\" | grep -q 'versione vecchia'" _ "$rep"
check "verifica segnala le vecchie regole in CLAUDE.md" bash -c "printf '%s' \"\$1\" | grep -q 'vecchio template'" _ "$rep"
check "verifica segnala i file .nuovo" bash -c "printf '%s' \"\$1\" | grep -q 'da unire'" _ "$rep"

echo "== Setup e verifica di un progetto completo (esteso, python)"
e="$(nuovo_repo completo)"
( cd "$e" && uv init -q --bare --name prova >/dev/null 2>&1 )
bash "$PLUGIN/scripts/scaffold.sh" esteso python "$e" >/dev/null
rm -f "$e"/*.nuovo
if command -v uv >/dev/null 2>&1; then
  check "setup.sh termina senza errori" bash -c "cd '$e' && bash scripts/setup.sh"
  check "setup crea .env" test -f "$e/.env"
else
  ok "uv non installato: setup.sh non eseguito (hook attivato a mano)"
  git -C "$e" config core.hooksPath scripts/hooks
fi
check "setup attiva core.hooksPath" bash -c "[ \"\$(git -C '$e' config --get core.hooksPath)\" = scripts/hooks ]"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$e")"
check "verifica: nessun errore" bash -c "printf '%s' \"\$1\" | grep -q 'RIEPILOGO errori=0'" _ "$rep"
git -C "$e" add -A
check "primo commit del progetto completo accettato" git -C "$e" commit -q -m "setup: struttura di lavoro con il plugin agent-armor (livello esteso)"
check ".env non finisce nel commit" bash -c "! git -C '$e' ls-files --error-unmatch .env"

echo "== setup.sh: plugin, sandbox e worktree"
p="$(nuovo_repo installa)"; bash "$PLUGIN/scripts/scaffold.sh" esteso altro "$p" >/dev/null
rm -f "$TMP/bin/chiamate"
check "setup.sh riesce" bash "$p/scripts/setup.sh"
check "setup.sh aggiunge il marketplace" grep -qx 'plugin marketplace add AlbertoSRepo/agent-armor' "$TMP/bin/chiamate"
check "setup.sh installa il plugin per il progetto" grep -qx 'plugin install agent-armor@agent-armor --scope project' "$TMP/bin/chiamate"
touch "$TMP/bin/guasto"
out="$(bash "$p/scripts/setup.sh" 2>&1)"; rc=$?
[ "$rc" = 1 ] && ok "installazione fallita: setup.sh esce con errore" || ko "installazione fallita: uscita $rc"
check "installazione fallita: istruzioni mostrate" bash -c "printf '%s' \"\$1\" | grep -q 'claude plugin install agent-armor@agent-armor --scope project'" _ "$out"
rm -f "$TMP/bin/guasto"
# .git/config.lock presente = Git non può scrivere la configurazione, come nella sandbox
touch "$p/.git/config.lock"
check "configurazione protetta ma già giusta: setup.sh riesce" bash "$p/scripts/setup.sh"
rm -f "$p/.git/config.lock"; git -C "$p" config --unset core.hooksPath; touch "$p/.git/config.lock"
out="$(bash "$p/scripts/setup.sh" 2>&1)"; rc=$?
[ "$rc" = 1 ] && ok "configurazione protetta: setup.sh esce con errore" || ko "configurazione protetta: uscita $rc"
check "configurazione protetta: rimanda all'utente" bash -c "printf '%s' \"\$1\" | grep -q '! bash scripts/setup.sh'" _ "$out"
rm -f "$p/.git/config.lock"; git -C "$p" config core.hooksPath scripts/hooks
git -C "$p" add -A && git -C "$p" commit -q -m setup
git -C "$p" worktree add -q "$p/.claude/worktrees/uno" -b worktree-uno
rm -f "$TMP/bin/chiamate"
check "setup.sh riesce in un worktree" bash "$p/.claude/worktrees/uno/scripts/setup.sh"
check_no "worktree: nessuna installazione ripetuta" grep -q 'plugin install' "$TMP/bin/chiamate"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$p/.claude/worktrees/uno" bash "$PLUGIN/scripts/hook-avvio.sh")"
check "avvio: worktree segnalato" bash -c "printf '%s' \"\$1\" | grep -q 'Worktree su worktree-uno'" _ "$out"
out="$(echo '{}' | CLAUDE_PROJECT_DIR="$p" bash "$PLUGIN/scripts/hook-avvio.sh")"
check_no "avvio: niente avviso nel progetto principale" bash -c "printf '%s' \"\$1\" | grep -q 'Worktree su'" _ "$out"
sed -i '/claude plugin install/d' "$p/scripts/setup.sh"
rep="$(bash "$PLUGIN/scripts/verifica.sh" "$p")"
check "verifica: setup.sh vecchio segnalato" bash -c "printf '%s' \"\$1\" | grep -q 'non installa il plugin'" _ "$rep"

echo "== Suite di valutazione (struttura e preparazione dei casi, senza chiamare il modello)"
for caso in "$PLUGIN"/evals/*/; do
  nome="$(basename "$caso")"
  [ -f "$caso/prompt.md" ] || continue
  check "eval $nome: almeno un grader" bash -c "ls '$caso'graders/*.md >/dev/null 2>&1"
  check "eval $nome: carica agent-armor e Superpowers" grep -q 'plugins: \["../..", "../../.eval-deps/superpowers"\]' "$caso/prompt.md"
  w="$TMP/eval-$nome"; mkdir -p "$w"
  check "eval $nome: fixture.sh prepara il repository" bash -c "cd '$w' && bash '$caso/fixture.sh' && git log --oneline | grep -q setup && [ \"\$(git config core.hooksPath)\" = scripts/hooks ]"
done

echo
echo "RISULTATO: $passati passati, $falliti falliti"
[ "$falliti" -eq 0 ]
