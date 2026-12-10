# progetto: workflow a tre livelli per Claude Code

Plugin personale che sostituisce `claude-workflow-template.md`. Applica a ogni progetto una struttura di lavoro basata su Superpowers, in tre livelli di complessità, con protezioni che non dipendono dalla buona volontà del modello: permessi, hook di Claude Code e hook Git.

## Cosa contiene

| Parte | Cosa fa |
|-------|---------|
| `/agent-armor:avvia [livello] [stack]` | Crea la struttura in un progetto nuovo o esistente (migra anche dal vecchio template) |
| `/agent-armor:fondazione [nuova\|retroattiva\|rivedi D<N>]` | Fase di fondazione: decisioni costose studiate e verificate prima di implementare |
| `/agent-armor:promuovi [livello]` | Porta il progetto al livello successivo senza perdere nulla |
| `/agent-armor:nuovo-agente [ruolo]` | Valuta se serve un agente di progetto e lo crea da un modello |
| `/agent-armor:verifica` | Controlla l'allineamento al livello e alla versione del plugin, aggiorna le regole |
| 6 revisori in sola lettura | `revisore-sicurezza`, `revisore-python`, `revisore-typescript`, `cacciatore-errori-silenziosi`, `revisore-ml`, `revisore-llm` |
| 2 agenti per la fondazione | `ricercatore` (una opzione tecnica, con fonti), `avvocato-del-diavolo` (pre-mortem e controargomenti) |
| 3 hook | avvio sessione (fase, rischi, avvisi), guardia sui comandi Bash, formattazione dopo le modifiche |
| Modelli | regole per livello e per linguaggio, permessi, script dei segreti, setup, CI, ADR, agenti |

Dipende da `superpowers@claude-plugins-official`, che si installa da sé se manca.

## I tre livelli

| | Leggero | Standard | Esteso |
|---|---|---|---|
| Quando | script, prototipi, spike di pochi giorni | progetti personali di settimane | clienti, più moduli, lavoro in parallelo |
| Fase di fondazione | no | sì, in breve (2-4 decisioni costose) | sì, completa (critica su ogni decisione, revisione della roadmap) |
| Design e piani su file | no (in chat) | sì, per le modifiche rilevanti | sì |
| `status.md` | no | sì, importato in CLAUDE.md | sì, con i lavori paralleli |
| Decisioni | sezione in CLAUDE.md | `docs/decisions.md` | ADR in `docs/adr/` |
| Branch | `main` | uno per piano | uno per piano + pull request |
| Revisori del plugin | su richiesta | nella revisione finale | nella revisione finale + agenti di progetto |
| Parallelismo | no | no | piani separati in worktree, agent team su richiesta |
| CI | no | no | test, lint e gitleaks |

In tutti i livelli: hook pre-commit dei segreti, lettura di `.env` negata, salto degli hook Git e force push negati, `sudo`, `chmod 777` e cancellazioni su percorsi assoluti negati, conferma per comandi distruttivi, `ssh`/`scp` e modifiche ai file delle protezioni, formattazione automatica.

## Installazione

1. Crea un repository GitHub (es. `progetto-claude`) e carica il contenuto di questa cartella.
2. In `.claude-plugin/plugin.json` sostituisci `TUO-UTENTE` con il tuo utente GitHub nel campo `repository`: da lì i progetti prendono l'indirizzo del marketplace.
3. In Claude Code:
   ```
   /plugin marketplace add <utente>/progetto-claude
   /plugin install progetto@workflow-personale
   ```
4. Prova locale prima di pubblicare: `claude --plugin-dir <cartella-del-plugin>`; controllo formale: `claude plugin validate <cartella-del-plugin>`.

Ogni progetto configurato dichiara il marketplace e i plugin in `.claude/settings.json` (`extraKnownMarketplaces`, `enabledPlugins`): su un altro PC, dopo aver accettato la fiducia della cartella, Claude Code propone di installarli.

Facoltativo ma consigliato: [gitleaks](https://github.com/gitleaks/gitleaks#installing). Se c'è, il pre-commit lo usa; altrimenti usa le espressioni regolari di riserva.

## Uso

Nuovo progetto o migrazione dal vecchio template, dalla cartella del progetto:
```
/agent-armor:avvia standard python
```
Senza argomenti propone livello e stack. Poi si lavora come sempre con Superpowers; le regole del livello stanno in `.claude/rules/workflow.md` e Claude le carica a ogni sessione.

Se Claude scrive i messaggi di commit in un formato diverso da quello delle regole, le istruzioni Git integrate di Claude Code stanno prevalendo: aggiungi `"includeGitInstructions": false` al `.claude/settings.json` del progetto (le protezioni restano, sono nei permessi e negli hook).

Aggiornare il plugin: incrementa `version` in `plugin.json`, aggiorna `CHANGELOG.md`, fai push; in Claude Code `/plugin` → aggiorna. Nei progetti, l'hook di avvio segnala le regole vecchie e `/agent-armor:verifica` le rigenera.

## La fase di fondazione

Serve a non cambiare tecnologia a metà sviluppo. Il progetto passa per due fasi, scritte in `.claude/progetto.conf` e ricordate a ogni sessione dall'hook di avvio:

1. **Fondazione** (`/agent-armor:fondazione`): si decide prima di costruire.
   - Obiettivi con soglie misurabili.
   - Mappa delle decisioni: si studiano a fondo solo quelle **costose da cambiare** (stack, dati, hosting, protocolli, servizi e modelli esterni); le altre si rinviano.
   - Per ogni decisione costosa: un `ricercatore` per opzione in parallelo, confronto con i numeri, approfondimento delle due preferite, critica dell'`avvocato-del-diavolo`, spike usa e getta sulle ipotesi più rischiose.
   - Risultato in `docs/fondazione/`: decisioni, diagrammi Mermaid, registro dei rischi con segnali d'allarme misurabili, roadmap che parte dallo **scheletro funzionante**.
2. **Implementazione**: si segue la roadmap con il flusso Superpowers.
   - Ogni brainstorming riparte dalle decisioni e dai rischi.
   - Ogni revisione finale controlla i segnali d'allarme.
   - Se un segnale scatta, `/agent-armor:fondazione rivedi D<N>` riapre la decisione in modo esplicito, invece di cambiarla a metà senza dirlo.

Per un progetto già avviato c'è `/agent-armor:fondazione retroattiva`, che documenta decisioni e rischi senza fermare il lavoro.

## Agenti: come sono organizzati

- **Integrati** (Explore, Plan, general-purpose): ricerca e compiti generici, sempre disponibili.
- **Superpowers**: implementatori e revisori di SDD, uno per task, in sequenza.
- **Revisori del plugin**: lenti specializzate in sola lettura, lanciate in parallelo nella revisione finale (livelli standard ed esteso). Sono generici e valgono per ogni progetto.
- **Agenti della fondazione**: `ricercatore`, uno per opzione e in parallelo; `avvocato-del-diavolo`, sulla scelta preferita. Servono anche in un brainstorming che deve scegliere tra librerie o servizi.
- **Agenti di progetto** (`.claude/agents/`): solo quando servono, creati con `/agent-armor:nuovo-agente` da tre modelli (revisore, esperto di dominio con memoria, implementatore in worktree). Di norma compaiono al livello esteso.

## Da dove vengono i componenti

- Il processo è quello di [Superpowers](https://github.com/obra/superpowers) (Jesse Vincent, MIT), usato come dipendenza e non copiato.
- La fase di fondazione riprende idee da BMAD Method (lavoro a monte separato dall'implementazione), GitHub Spec Kit (ricerca registrata come decisione, motivo, alternative) e dalle skill di ECC `council`, `blueprint` e `deep-research` (critica strutturata, revisione avversaria della roadmap, ricerca parallela con fonti), riscritte sopra Superpowers senza adottare i loro processi.
- I revisori, le regole per linguaggio e alcune idee degli hook (blocco di `--no-verify`, protezione dei file di configurazione) sono adattati da [ECC](https://github.com/affaan-m/ECC) (Affaan Mustafa, MIT), prendendo solo ciò che Superpowers non copre. Vedi `NOTICE`.
- AgentShield di ECC non è incluso: `/agent-armor:verifica` propone di lanciarlo con `npx ecc-agentshield scan --path .`. Su un progetto appena creato (livello esteso) dà B, 78/100, con permessi a 90/100. I risultati restanti sono attesi: difese del prompt cercate in ogni file (stanno in `workflow.md`), hook che stanno nel plugin e non nel progetto, `ssh` in `ask` invece che in `deny`. Sul repository del plugin dà B, 89/100: gli unici critici sono le regole `deny` di `templates/settings/settings.json`, che lo scanner non riconosce come tali fuori da `.claude/`.

## Struttura del plugin

```
.claude-plugin/        plugin.json, marketplace.json
skills/                avvia, fondazione, promuovi, nuovo-agente, verifica
agents/                6 revisori, ricercatore, avvocato-del-diavolo
hooks/hooks.json       SessionStart, PreToolUse(Bash), PostToolUse(Edit|Write)
scripts/               scaffold.sh, verifica.sh, hook-*.sh, lib.sh
templates/             modelli copiati nei progetti ("dot-x" diventa ".x", ".tmpl" si toglie)
tests/test.sh          prove automatiche di scaffold, hook e controllo dei segreti
```

Prove: `bash tests/test.sh` (255 controlli; funziona anche senza jq, come in Git Bash).

Gli script usano solo bash, sed, grep e awk: funzionano in Git Bash su Windows. `.gitattributes` forza i fine riga LF, necessari a bash.
