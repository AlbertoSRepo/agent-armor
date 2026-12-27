# Analisi dei comandi per hook-guardia.sh. Legge da stdin il testo di un comando Bash o PowerShell
# e stampa un codice se il comando va bloccato: no-verify, hookspath-c, hookspath-unset, hookspath,
# spike, env. Non stampa nulla se il comando è ammesso.
# Solo awk POSIX: deve girare con gawk (Git Bash), mawk (Ubuntu) e awk di macOS.
# Variabile -v ps=1 per i comandi PowerShell (lì il carattere di escape è l'accento grave).
#
# Il comando si divide in parole rispettando le virgolette, come farebbe la shell: un messaggio di
# commit è una parola sola e il suo contenuto non si scambia per un comando. Si analizza anche ciò che
# una shell eseguirebbe davvero: $(...), accenti gravi, bash -c "...", eval.
# È un controllo sul testo, non un confine: un programma che apre .env da solo lo ferma la sandbox.

{ testo = testo $0 "\n" }

END {
  coda[1] = testo; n_coda = 1
  # Il limite evita cicli su comandi costruiti apposta; un comando vero ne usa pochi.
  for (c = 1; c <= n_coda && c <= 200; c++) esamina(togli_heredoc(coda[c]))
}

function esito(codice) { print codice; uscito = 1; exit }
function accoda(s) { coda[++n_coda] = s }
function base(p) { gsub(/\\/, "/", p); sub(/^.*\//, "", p); return p }

# Toglie il corpo degli heredoc: è testo, non comandi. Resta se lo riceve una shell (bash <<EOF),
# o se il delimitatore di chiusura non c'è.
function togli_heredoc(s,   righe, n, i, j, k, r, delim, fuori, prima) {
  if (ps || index(s, "<<") == 0) return s
  n = split(s, righe, "\n"); fuori = ""
  for (i = 1; i <= n; i++) {
    r = righe[i]; fuori = fuori r "\n"
    if (!match(r, /<<-?[ \t]*["'\\]?[A-Za-z_][A-Za-z0-9_]*/)) continue
    if (substr(r, RSTART, 3) == "<<<") continue
    prima = substr(r, 1, RSTART - 1)
    delim = substr(r, RSTART, RLENGTH); sub(/^<<-?[ \t]*["'\\]?/, "", delim)
    if (prima ~ /(^|[ \t;&|(\/])(ba|z|da|k)?sh([ \t][^;&|]*)?$/ || r ~ /\|[ \t]*([^ \t|]*\/)?(ba|z|da|k)?sh([ \t]|$)/) continue
    for (j = i + 1; j <= n; j++) { k = righe[j]; gsub(/^[ \t]+|[ \t\r]+$/, "", k); if (k == delim) break }
    if (j <= n) i = j
  }
  return fuori
}

# Contenuto di $( ... ) a partire dalla posizione p (subito dopo la parentesi). Imposta fine_sost.
function sostituzione(s, p,   i, ch, liv) {
  liv = 1
  for (i = p; i <= length(s); i++) {
    ch = substr(s, i, 1)
    if (ch == "\\") { i++; continue }
    if (ch == "(") liv++
    else if (ch == ")" && --liv == 0) break
  }
  fine_sost = i
  return substr(s, p, i - p)
}

function chiudi_parola() { if (in_parola) { parole[++np] = parola; parola = ""; in_parola = 0 } }
function chiudi_comando() { chiudi_parola(); if (np > 0) comando(np); np = 0 }

function esamina(s,   i, n, ch, succ, stato, esc, j) {
  n = length(s); np = 0; parola = ""; in_parola = 0; stato = ""
  esc = ps ? "`" : "\\"
  for (i = 1; i <= n; i++) {
    ch = substr(s, i, 1); succ = substr(s, i + 1, 1)
    if (stato == "'") { if (ch == "'") stato = ""; else parola = parola ch; continue }
    if (ch == esc) {
      if (stato == "\"" && !ps && succ !~ /["\\$`\n]/) { parola = parola ch; continue }
      i++; if (succ != "\n") { parola = parola succ; in_parola = 1 }
      continue
    }
    if (ch == "$" && succ == "(") {
      accoda(sostituzione(s, i + 2)); i = fine_sost; parola = parola "$()"; in_parola = 1; continue
    }
    if (ch == "`") {
      j = index(substr(s, i + 1), "`"); if (j == 0) continue
      accoda(substr(s, i + 1, j - 1)); i += j; parola = parola "$()"; in_parola = 1; continue
    }
    if (stato == "\"") { if (ch == "\"") stato = ""; else parola = parola ch; continue }
    if (ch == "'" || ch == "\"") { stato = ch; in_parola = 1; continue }
    if (ch == " " || ch == "\t" || ch == "\r") { chiudi_parola(); continue }
    if (ch == "#" && !in_parola) { while (i < n && substr(s, i + 1, 1) != "\n") i++; continue }
    if (ch == "<" || ch == ">") {
      if (parola ~ /^[0-9]+$/) { parola = ""; in_parola = 0 }
      chiudi_parola()
      while (substr(s, i + 1, 1) ~ /[<>&|]/) { ch = ch substr(s, i + 1, 1); i++ }
      parole[++np] = "\001" ch; continue      # \001 distingue l'operatore da una parola uguale
    }
    if (ch == "&" && succ == ">") { chiudi_parola(); continue }
    if (index(";|&\n()", ch)) { chiudi_comando(); continue }
    parola = parola ch; in_parola = 1
  }
  chiudi_comando()
}

# Nome di un file .env (non i modelli), anche dentro if=.env, @.env, -Path:.env o in un elenco a,.env
function e_env(p,   v, k, i, b) {
  k = split(p, v, ",")
  for (i = 1; i <= k; i++) {
    b = v[i]; sub(/^.*[=@:]/, "", b); b = base(b)
    if (b ~ /^\.env\.(example|sample|template)$/) continue
    if (b ~ /^\.env($|\.|\*|\?)/) return 1
  }
  return 0
}

function comando(n,   i, k, w, a, m, nome, pre, resto) {
  m = 0; pre = 0
  # Reindirizzamenti: la lettura di .env si blocca, le destinazioni non sono argomenti.
  for (i = 1; i <= n; i++) {
    w = parole[i]
    if (substr(w, 1, 1) == "\001") {
      if (w == "\001<" && i < n && e_env(parole[i + 1])) esito("env")
      i++
      continue
    }
    a[++m] = w
  }
  # Parole chiave, assegnazioni e programmi che ne lanciano un altro.
  for (i = 1; i <= m; i++) {
    w = a[i]
    if (w ~ /^(if|then|else|elif|do|while|until|!|\{|\}|time)$/) continue
    if (w ~ /^[A-Za-z_][A-Za-z0-9_]*\+?=/) {
      if (w ~ /^GIT_CONFIG/ && tolower(w) ~ /core\.hookspath/) pre = 1
      continue
    }
    nome = tolower(base(w)); sub(/\.exe$/, "", nome)
    if (nome == "export") continue
    if (nome !~ /^(env|command|builtin|exec|nohup|nice|timeout|stdbuf|xargs|sudo|setsid|winpty)$/) break
    while (i < m && a[i + 1] ~ /^-/) {
      i++
      if (a[i] == "--") break
      if ((nome == "env" && a[i] ~ /^-[uC]$/) || (nome == "nice" && a[i] == "-n") || \
          (nome == "timeout" && a[i] ~ /^-[ks]$/) || (nome == "xargs" && a[i] ~ /^-[InPLdasE]$/) || \
          (nome == "sudo" && a[i] ~ /^-[ugh]$/) || (nome == "stdbuf" && a[i] ~ /^-[ioe]$/) || \
          (nome == "exec" && a[i] == "-a")) i++
    }
    if (nome == "timeout") i++
  }
  if (pre) esito("hookspath-c")
  if (i > m) return
  # Da qui a[i] è il programma e a[i+1..m] sono gli argomenti.
  if (nome == "eval") { resto = ""; for (k = i + 1; k <= m; k++) resto = resto " " a[k]; accoda(resto); return }
  if (nome ~ /^(ba|z|da|k)?sh$/) {
    for (k = i + 1; k < m; k++) if (a[k] ~ /^-[A-Za-z]*c[A-Za-z]*$/) { accoda(a[k + 1]); return }
  }
  if (nome ~ /^(pwsh|powershell)$/) {
    for (k = i + 1; k < m; k++) if (tolower(a[k]) ~ /^-c(ommand)?$/) {
      resto = ""; for (k++; k <= m; k++) resto = resto " " a[k]; accoda(resto); return
    }
  }
  if (nome == "git") git(a, i + 1, m); else lettura(nome, a, i + 1, m)
}

function git(a, i, m,   k, w, sub_, x, op, no_index) {
  for (; i <= m; i++) {
    w = a[i]
    if (w !~ /^-/) break
    if (w == "-c" || w ~ /^--config-env/) {
      if (tolower(w " " a[i + 1]) ~ /core\.hookspath/) esito("hookspath-c")
    }
    if (w ~ /^(-C|-c|--git-dir|--work-tree|--namespace|--config-env|--super-prefix)$/) i++
  }
  if (i > m) return
  sub_ = a[i++]
  if (sub_ == "commit") {
    for (; i <= m; i++) {
      w = a[i]
      if (w == "--") return
      if (w ~ /^--no-veri/) esito("no-verify")      # git accetta le abbreviazioni non ambigue
      if (w ~ /^--(message|file|author|date|template|cleanup|fixup|squash|reuse-message|reedit-message|trailer|pathspec-from-file)$/) { i++; continue }
      if (w !~ /^-[A-Za-z]/) continue
      for (k = 2; k <= length(w); k++) {
        x = substr(w, k, 1)
        if (x == "n") esito("no-verify")
        if (index("mFCct", x)) { if (k == length(w)) i++; break }
        if (index("uS", x)) break
      }
    }
  } else if (sub_ == "config") {
    op = ""
    for (k = i; k <= m; k++) {
      w = a[k]
      if (w ~ /^--get/ || (k == i && w == "get")) op = "leggi"
      if (w ~ /^--unset/ || (k == i && w == "unset")) op = "togli"
      if (w ~ /^(--)?(remove|rename)-section$/ && tolower(a[k + 1]) == "core") esito("hookspath-unset")
      if (tolower(w) != "core.hookspath") continue
      if (op == "leggi") return
      if (op == "togli") esito("hookspath-unset")
      if (k == m || a[k + 1] ~ /^scripts\/hooks\/?$/) return
      esito("hookspath")
    }
  } else if (sub_ ~ /^(merge|rebase|cherry-pick|pull)$/) {
    for (; i <= m; i++) {
      if (a[i] == "-m") { i++; continue }
      if (a[i] ~ /(^|\/)spike\//) esito("spike")
    }
  } else if (sub_ == "diff") {
    no_index = 0
    for (k = i; k <= m; k++) if (a[k] == "--no-index") no_index = 1
    if (no_index) for (k = i; k <= m; k++) if (e_env(a[k])) esito("env")
  }
}

function lettura(nome, a, i, m,   k, salta) {
  # Escludere .env da una copia o da una ricerca non è leggerlo.
  for (k = i; k <= m; k++) {
    if (a[k] ~ /^--(exclude|ignore)[a-z-]*=/) a[k] = "-"
    else if (a[k] ~ /^--(exclude|ignore)/ || (nome == "zip" && a[k] == "-x")) { a[k] = "-"; if (k < m) a[k + 1] = "-" }
  }
  # Copie e spostamenti: conta solo l'origine (cp .env.example .env è il modo giusto di creare .env).
  if (nome ~ /^(cp|mv|ln|rsync|scp|copy-item|cpi|copy|move-item|mi|move)$/) {
    for (k = i; k < m; k++) if (e_env(a[k])) esito("env")
    return
  }
  if (nome !~ /^(source|\.|cat|bat|less|more|head|tail|tac|nl|grep|egrep|fgrep|rg|awk|gawk|mawk|sed|cut|sort|uniq|strings|xxd|od|hexdump|base64|type|paste|diff|cmp|jq|yq|dd|tar|zip|curl|get-content|gc|select-string|sls|format-hex|fhx|import-csv|ipcsv)$/) return
  # Per questi il primo argomento è un'espressione, non un file: grep '.env' .gitignore è ammesso.
  salta = (nome ~ /^(grep|egrep|fgrep|rg|awk|gawk|mawk|sed|jq|yq)$/)
  for (k = i; k <= m; k++) if (a[k] ~ /^-[A-Za-z]*[ef]/ || a[k] ~ /^--(regexp|file|files|expression|from-file)/) salta = 0
  for (k = i; k <= m; k++) {
    if (salta && a[k] !~ /^-/) { salta = 0; continue }
    if (e_env(a[k])) esito("env")
  }
}
