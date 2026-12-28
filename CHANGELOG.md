# Changelog

## 2.1.0 (2026-12-27)

Correzioni dopo la verifica con Claude Code 2.1.358.

- **Installazione**: da Claude Code 2.1.349 i plugin dichiarati in `.claude/settings.json` non si installano più da soli, e un progetto clonato partiva senza agent-armor. Ora `scripts/setup.sh` installa il plugin per quel clone; README e guida WSL2 corretti.
- **`setup.sh` e sandbox**: non riscrive `core.hooksPath` se è già giusto. Se la sandbox blocca la scrittura lo dice, esce con errore e indica `! bash scripts/setup.sh`.
- **Guardia**: l'analisi passa in `scripts/guardia.awk`, che divide il comando in parole come fa la shell.
  - Blocca anche i comandi avvolti (`env`, `command`, `timeout`, `bash -c`, `eval`, subshell, `if`), `--no-veri` abbreviato, `GIT_CONFIG_*` e la rimozione della sezione `core`.
  - Blocca altre letture di `.env`: `nl`, `jq`, `cp`, `mv`, `dd`, `tar`, `curl`, `cat .env*`.
  - Non blocca più i messaggi di commit che citano un comando vietato, né `grep '.env' .gitignore` o `cat .env.example > .env`.
  - Senza `jq` riconosce i comandi su più righe, che prima vedeva come uno solo.
  - Filtro `if` allargato a `*git *`. I programmi che aprono `.env` da soli restano compito della sandbox.
- **Worktree**: `baseRef: head` anche nel livello standard; `.claude/settings.local.json` in `.worktreeinclude`; nel livello esteso, promemoria all'avvio di una sessione in un worktree e preferenza dichiarata.
- **Verifica**: segnala `setup.sh` che non installa il plugin e `baseRef` mancante nello standard.

- Prove: da 376 a 493 controlli.

Per i progetti esistenti: aggiorna il plugin, poi `/agent-armor:verifica`.

## 2.0.0 (2026-12-10)

Il plugin si chiama **agent-armor** (prima "progetto") e si pubblica come marketplace `agent-armor` su GitHub. Le migliorie vengono dal confronto del 10 dicembre 2026 con Superpowers, ECC, BMAD, Spec Kit e le funzioni native di Claude Code 2.1.341.

- **Nome**: comandi `/agent-armor:*`, agenti `agent-armor:*`, plugin `agent-armor@agent-armor`. `.claude/progetto.conf` mantiene il nome. `/agent-armor:verifica` segnala nei progetti il vecchio `progetto@workflow-personale`.
- **Sandbox nativa** nei livelli standard ed esteso: `sandbox.enabled`, `allowUnsandboxedCommands: false`, cache del gestore di pacchetti scrivibili (`setup.sh` le crea), domini del registro e di GitHub. `failIfUnavailable` resta fuori dal progetto per non bloccare Windows nativo. Nuova guida `docs/wsl2.md`.
- **Guardia rinforzata** (`scripts/hook-guardia.sh`, prima `hook-guardia-bash.sh`):
  - il matcher era solo `Bash`: ora `Bash|PowerShell`, più `Read` per le letture di `.env` con lo strumento di Claude;
  - campo `if` (`Bash(git *)`, `Bash(*.env*)` e i gemelli PowerShell, `Read(.env*)`): Git Bash parte solo quando serve;
  - `onFailure: block`: un hook che va in timeout o fallisce blocca l'azione invece di lasciarla passare;
  - riconosce `git.exe` e i percorsi, i cmdlet e gli alias di PowerShell (`Get-Content`, `gc`, `Select-String`, `[IO.File]::ReadAllText`), i percorsi con barre rovesciate e il reindirizzamento `< .env`.
- **Permessi**: `CLAUDE_CODE_USE_POWERSHELL_TOOL=0` in tutti i livelli (su Windows i divieti Bash non coprono PowerShell); `git push`, `gh pr create`, `gh pr merge` e `Edit(.claude/settings.local.json)` in `ask`.
- **Suite di valutazione** in `evals/` per `claude plugin eval`, con confronto contro Claude Code senza plugin: 5 casi, `prepara.sh` per la copia di Superpowers 7.0.2, registro `misure.md`.
- **Superpowers**: l'hook di avvio e `/agent-armor:verifica` avvisano se la versione installata non è la 7.0.x provata. Il vincolo di versione in `plugin.json` non si usa: Superpowers pubblica tag `vX.Y.Z` e Claude Code cerca `superpowers--vX.Y.Z`, quindi l'installazione fallirebbe.
- **Hook di avvio**: avvisa su Windows nativo (niente sandbox) ai livelli standard ed esteso, su progetti in `/mnt/c` sotto WSL2 e quando la sandbox è configurata ma mancano bubblewrap o socat.
- **Verifica**: controlla sandbox, PowerShell, `ask` sul push, piattaforma, versione di Superpowers e stima il contesto fisso (CLAUDE.md, status.md, regole senza `paths`).
- **Pre-commit dei segreti**: gitleaks e le regex di riserva girano sempre insieme. Provato con gitleaks 8.30.1: blocca una chiave Stripe che le regex non vedono, ma lascia passare un token GitHub a bassa entropia che le regex fermano.
- **CI del plugin**: `tests/test.sh` su Ubuntu e su Windows con Git Bash.
- Prove: da 255 a 376 controlli.

## 1.1.0 (2026-12-08)

Fase di fondazione: si decide prima di costruire, per non cambiare tecnologia a metà sviluppo.

- Nuova skill `/progetto:fondazione` con tre modalità:
  - `nuova`: obiettivi misurabili, mappa delle decisioni (costose o reversibili), ricerca parallela per opzione, confronto con i numeri, critica, spike, diagrammi Mermaid, registro dei rischi con segnali d'allarme, roadmap con lo scheletro funzionante come primo piano;
  - `retroattiva`: documenta a posteriori un progetto già avviato;
  - `rivedi`: riapre una decisione quando scatta un segnale.
- Nuovi agenti: `ricercatore` (una opzione, con fonti) e `avvocato-del-diavolo` (pre-mortem e controargomenti).
- `fase=fondazione|implementazione` in `.claude/progetto.conf`. È "fondazione" per i progetti nuovi standard ed esteso; per un progetto già avviato si passa `--fase implementazione` allo scaffold. La rigenerazione delle regole la aggiunge come "implementazione" ai progetti della v1.0.
- Hook di avvio: mostra la fase, i rischi aperti e avvisa se un rischio è scattato.
- Hook di guardia: blocca merge, rebase e cherry-pick dai branch `spike/`.
- Regole standard ed esteso: sezione "Fasi del progetto"; ogni brainstorming riparte dalle decisioni e dai rischi, ogni revisione finale controlla i segnali.
- `/progetto:verifica` controlla fase, documenti della fondazione e rischi scattati.

## 1.0.0 (2026-12-07)

Prima versione, al posto di `claude-workflow-template.md`.

- Tre livelli (leggero, standard, esteso) con regole di processo generate in `.claude/rules/workflow.md`, allineate a Superpowers 7 (dimensionamento del lavoro, esecuzione Native o SDD).
- Skill `avvia`, `promuovi`, `nuovo-agente`, `verifica`.
- Revisori in sola lettura adattati da ECC: sicurezza, Python, TypeScript, errori silenziosi, ML, LLM.
- Hook: avvisi all'avvio, guardia su `--no-verify`, `core.hooksPath` e letture di `.env` da shell, formattazione dopo le modifiche.
- Permessi di progetto: lettura di `.env` negata; force push, salto degli hook, `sudo`, `chmod 777`, `rm -rf` su percorsi assoluti e scritture su dischi negati; conferma per comandi distruttivi, `ssh`/`scp` e file delle protezioni. Nessuno script del progetto eseguibile senza conferma (uno script modificabile ed eseguito in automatico aggirerebbe i permessi).
- Difese del prompt nei revisori e in `workflow.md`, verificate con AgentShield 1.6.0.
- Controllo dei segreti corretto: file rinominati (`ACMR`), nomi con spazi, `.env.example` nelle sottocartelle, limite di dimensione, gitleaks se installato.
- Hook Git tramite `core.hooksPath` (niente più copie in `.git/hooks`).
- Livello esteso: CI con gitleaks, ADR, `worktree.baseRef = head`, `.worktreeinclude`, regole per il lavoro in parallelo.
