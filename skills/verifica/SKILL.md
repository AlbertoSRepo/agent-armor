---
name: verifica
description: Controlla che il progetto sia allineato al suo livello e alla versione del plugin (regole, hook dei segreti, permessi, .gitignore, documenti) e aggiorna le regole generate. Usalo dopo un aggiornamento del plugin o quando qualcosa non torna.
disable-model-invocation: true
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" --aggiorna-regole *)
---

# Verifica del progetto

## 1. Controllo
```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" .
```

## 2. Correzioni
Per ogni riga `ERRORE` o `AVVISO` proponi la correzione e applicala dopo la conferma dell'utente:
- **regole non aggiornate o di un altro livello**: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" --aggiorna-regole .`, poi riassumi all'utente cosa è cambiato con `git diff .claude/rules/`;
- **fase mancante in `.claude/progetto.conf`** (progetti creati con la v1.0): la rigenerazione delle regole la aggiunge come `implementazione`; poi proponi `/agent-armor:fondazione retroattiva` (facoltativo);
- **fondazione approvata ma fase ancora `fondazione`**: imposta `fase=implementazione`;
- **rischi scattati**: proponi `/agent-armor:fondazione rivedi <decisione>` prima di continuare il piano in corso;
- **hook pre-commit non attivo**: `bash scripts/setup.sh` (non modificare `core.hooksPath` a mano); se finisce con "Incompleto" lo lancia l'utente con `! bash scripts/setup.sh`;
- **setup.sh che non installa il plugin** (progetti creati prima della 2.1): riporta nel file del progetto le parti nuove di `${CLAUDE_PLUGIN_ROOT}/templates/comune/scripts/setup.sh` (`da_rifare`, blocchi "Hook Git" e "Plugin agent-armor", chiusura), con `AlbertoSRepo/agent-armor` al posto del segnaposto `REPO_PLUGIN`;
- **worktree.baseRef mancante**: aggiungi `"worktree": { "baseRef": "head" }` a `.claude/settings.json`;
- **script dei segreti vecchio**: sostituiscilo con `${CLAUDE_PLUGIN_ROOT}/templates/comune/scripts/check-secrets.sh`, riportando i pattern dei file pesanti del progetto;
- **.gitignore o settings.json incompleti**: aggiungi le righe o le regole mancanti, senza togliere quelle del progetto;
- **.env tracciato da Git**: `git rm --cached .env`, poi avvisa l'utente che i segreti sono nella storia e vanno revocati e rigenerati;
- **file `.nuovo`**: uniscili al file originale e poi eliminali;
- **vecchio nome del plugin** (`progetto@workflow-personale`): in `.claude/settings.json` sostituisci la voce di `enabledPlugins` con `agent-armor@agent-armor` e il marketplace in `extraKnownMarketplaces` con `"agent-armor": { "source": { "source": "github", "repo": "AlbertoSRepo/agent-armor" } }`;
- **sandbox, PowerShell o push in `ask` mancanti** (progetti creati prima della 2.0): rilancia lo scaffold con il livello e lo stack del progetto e unisci `settings.json.nuovo`, poi `bash scripts/setup.sh` (crea le cartelle delle cache che la sandbox deve poter scrivere);
- **Windows nativo** ai livelli standard ed esteso: spiega che la sandbox non c'è e proponi WSL2 (`docs/wsl2.md` nel repository del plugin); non è un errore da correggere nel progetto;
- **bubblewrap o socat mancanti** (Linux, WSL2): proponi `sudo apt-get install bubblewrap socat`, da lanciare all'utente;
- **Superpowers diverso dalla versione provata**: avvisa l'utente; se nota cambi di comportamento, la suite in `evals/` del plugin misura le differenze;
- **contesto fisso oltre 4000 token**: proponi tagli a CLAUDE.md e status.md; la misura reale è `/context`;
- **CLAUDE.md lungo o con le vecchie regole di processo**: proponi i tagli (le regole ora sono in `.claude/rules/workflow.md`; via alberi di cartelle e liste di dipendenze che si ricavano dal codice).

## 3. Controlli più profondi (facoltativi, solo se l'utente li vuole)
- `/doctor prompt-audit`: comando integrato di Claude Code che cerca istruzioni vecchie o in conflitto in CLAUDE.md, rules, skill e agenti. Lo lancia l'utente.
- AgentShield, lo scanner di configurazione di ECC: `npx ecc-agentshield scan --path .` (scarica il pacchetto da npm). Riassumi i risultati per gravità e proponi le correzioni. Risultati attesi, da non correggere:
  - "Missing prompt defense" su CLAUDE.md e sulle regole per linguaggio: le difese stanno in `.claude/rules/workflow.md`, che Claude carica sempre insieme a loro;
  - "No PreToolUse security hooks": gli hook stanno nel plugin, non nel settings del progetto, e lo scanner non li vede;
  - "Missing deny rule: SSH": `ssh` e `scp` sono in `ask` di proposito (servono per dispositivi come il Raspberry Pi); se il progetto non li usa mai, spostali in `deny`.

## 4. Commit
Solo i file toccati:
```
setup: verifica e allineamento al plugin v<versione>
```
