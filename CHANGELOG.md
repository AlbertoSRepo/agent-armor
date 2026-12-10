# Changelog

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
