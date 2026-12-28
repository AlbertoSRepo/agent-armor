---
name: avvia
description: Configura un progetto, nuovo o esistente, con la struttura di lavoro del plugin a uno dei tre livelli (leggero, standard, esteso). Anche per migrare un progetto dal vecchio claude-workflow-template.
argument-hint: "[leggero|standard|esteso] [python|node|altro]"
disable-model-invocation: true
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" *)
---

# Avvia un progetto con il plugin agent-armor

Argomenti ricevuti: livello `$0`, stack `$1` (possono mancare).

## 1. Guarda il progetto
- `git rev-parse --show-toplevel`: se la cartella non è un repository, chiedi all'utente se eseguire `git init` (e su quale branch principale, di norma `main`).
- Se esiste già `.claude/progetto.conf`, il progetto è già configurato: fermati e proponi `/agent-armor:promuovi` o `/agent-armor:verifica`.
- Nota se c'è il vecchio template (CLAUDE.md con la sezione "Regole di lavoro", status.md con "Passi attivi", `scripts/check-secrets.sh` senza `--diff-filter=ACMR`): è una migrazione, segui anche il passo 5.

## 2. Scegli il livello
Se `$0` è vuoto, proponi un livello con questi criteri e fallo confermare con una sola domanda (prima l'opzione consigliata):

| Livello | Quando |
|---------|--------|
| leggero | script, prototipo o spike di pochi giorni; un solo modulo; niente dati o utenti reali |
| standard | progetto personale di settimane; più funzionalità; design, piani e decisioni da tenere |
| esteso | lavoro per un cliente o di squadra; più moduli con confini netti; lavoro in parallelo; CI e pull request |

## 3. Scegli lo stack
Se `$1` è vuoto: `pyproject.toml` o `uv.lock` → `python`; `package.json` → `node`; altrimenti chiedi tra `python`, `node`, `altro`.

## 4. Crea la struttura
Scegli la fase:
- **progetto nuovo** (nessun codice ancora) ai livelli standard ed esteso: fase `fondazione`, il valore predefinito;
- **progetto già avviato** (c'è codice, o è una migrazione dal vecchio template): fase `implementazione`.

Esegui dalla radice del progetto:
```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" <livello> <stack> .                         # progetto nuovo
bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" <livello> <stack> . --fase implementazione  # progetto già avviato
```
Lo script non sovrascrive i file del progetto: per ogni file esistente e diverso scrive `<file>.nuovo` (riga `DA UNIRE`).

## 5. Unisci i file DA UNIRE
Per ogni `<file>.nuovo`: confrontalo con il file esistente, unisci tenendo i contenuti del progetto e la struttura nuova, poi elimina il `.nuovo`. Casi tipici di migrazione dal vecchio template:
- **CLAUDE.md**: tieni il Contesto; togli "Processo" e "Regole di lavoro" (ora sono in `.claude/rules/workflow.md`); riduci la mappa dei file a ciò che non si ricava dal codice; aggiungi `@status.md` (livelli standard ed esteso).
- **status.md**: porta il piano attivo nel nuovo formato ("Attivo", "Punti aperti").
- **scripts/check-secrets.sh**: usa il nuovo, riportando nella sezione "FILE PESANTI" i pattern specifici del progetto.
- **scripts/setup.sh**: usa il nuovo (attiva l'hook con `core.hooksPath`), riportando i passi specifici del progetto.
- **.claude/settings.json**: unisci le liste `allow`, `ask`, `deny` e le altre chiavi, senza perdere le regole già presenti.

## 6. Compila i segnaposto
Lo script elenca i file con segnaposto `[[...]]`. Ricava ciò che puoi da README, codice, `pyproject.toml`/`package.json` e `git log`; chiedi il resto all'utente in un'unica domanda. Non inventare obiettivi, vincoli o contesto di mercato: se l'utente non lo sa ancora, scrivi "da definire".
Adatta anche:
- i pattern dei file pesanti in `scripts/check-secrets.sh` e in `.gitignore` (pesi di modelli, video, dataset del progetto);
- `.env.example` con i nomi delle chiavi reali, mai con i valori.

## 7. Registra strumenti e decisioni
Rileva le versioni (`git --version` e `uv --version`/`python --version` oppure `node --version`/`npm --version`) e registrale con le scelte del setup:
- leggero: una riga nella sezione "Decisioni" di CLAUDE.md;
- standard: `docs/decisions.md`;
- esteso: `docs/adr/0001-struttura-e-strumenti.md`.

## 8. Attiva e controlla
```bash
bash scripts/setup.sh
bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" .
```
`setup.sh` attiva il pre-commit e installa il plugin per questa cartella. Se finisce con "Incompleto", di solito la sandbox protegge `.git/config` o la cartella dei plugin: non aggirarla, chiedi all'utente di scrivere `! bash scripts/setup.sh`, poi rilancia la verifica.
Correggi ogni riga `ERRORE`. Riporta all'utente gli `AVVISO` che richiedono una sua azione (per esempio installare gitleaks, o correggere il repository del plugin se in `.claude/settings.json` compare `TUO-UTENTE`).

## 9. Primo commit
Metti in staging solo i file creati, aggiornati o uniti dallo script e i file che hai modificato nei passi precedenti (mai `git add -A` su un progetto esistente: mostra `git status` e chiedi per gli altri file non tracciati). Poi:
```
setup: struttura di lavoro con il plugin agent-armor (livello <livello>)
```
Il pre-commit controlla i segreti: se blocca, correggi lo staging, non usare `--no-verify`.

## 10. Chiudi
In poche righe all'utente: livello, stack e fase, cosa è stato creato o migrato, cosa resta da fare.
Il prossimo passo dipende dalla fase:
- `fondazione`: `/agent-armor:fondazione`, prima di scrivere codice;
- `implementazione` ai livelli standard ed esteso: facoltativo `/agent-armor:fondazione retroattiva`, per documentare decisioni e rischi già presenti.

Se `verifica.sh` segnala Windows nativo ai livelli standard ed esteso, spiega in una frase che lì la sandbox non c'è e che `docs/wsl2.md` (repository del plugin) spiega come lavorare in WSL2.

Suggerimenti facoltativi, senza eseguirli:
- `/auto-mode-setup`, se l'utente lavora in auto mode: descrive all'auto mode le destinazioni fidate (scrive nelle impostazioni utente, perché quelle di progetto per l'auto mode non vengono lette);
- `/doctor prompt-audit` per controllare istruzioni vecchie o in conflitto;
- una scansione della configurazione con AgentShield (`npx ecc-agentshield scan --path .`), da lanciare solo se l'utente vuole.
