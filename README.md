# agent-armor

**Un workflow a tre livelli per Claude Code, sopra [Superpowers](https://github.com/obra/superpowers), con protezioni che non dipendono dalla buona volontà del modello.**

*English in short: a Claude Code plugin that sets up any project at one of three complexity levels (light, standard, extended), adds a "foundation" phase to decide costly choices before coding, and enforces safety with permissions, hooks (Bash, PowerShell and Read), a secrets pre-commit and the native sandbox under WSL2/Linux/macOS. Docs and generated rules are in Italian.*

agent-armor applica a ogni progetto una struttura di lavoro basata su Superpowers, in tre livelli di complessità, con una fase di fondazione prima di implementare e più strati di sicurezza: permessi di Claude Code, hook del plugin, hook Git dei segreti e, dove c'è, la sandbox del sistema operativo.

## Requisiti

- **Claude Code 2.1.295 o successivo** (provato con la 2.1.341). Serve per `onFailure` negli hook.
- **Git.** Su Windows: [Git for Windows](https://git-scm.com/downloads/win), perché gli script girano in Git Bash; oppure, consigliato per i livelli standard ed esteso, **WSL2** con `bubblewrap` e `socat` per la sandbox (vedi [docs/wsl2.md](docs/wsl2.md)).
- **Superpowers** si installa da solo come dipendenza, dal marketplace ufficiale `claude-plugins-official`.
- Facoltativi: [gitleaks](https://github.com/gitleaks/gitleaks#installing) per il pre-commit (altrimenti restano le espressioni regolari), `jq`, `uv` o `node` secondo lo stack.

## Installazione

In Claude Code:

```
/plugin marketplace add AlbertoSRepo/agent-armor
/plugin install agent-armor@agent-armor
```

Oppure dal terminale: `claude plugin marketplace add AlbertoSRepo/agent-armor` e `claude plugin install agent-armor@agent-armor`.

Per provarlo senza installarlo: `git clone https://github.com/AlbertoSRepo/agent-armor.git` e `claude --plugin-dir ./agent-armor` (Superpowers deve essere già installato, altrimenti Claude Code non carica il plugin).

Ogni progetto configurato dichiara il marketplace e i plugin in `.claude/settings.json` (`extraKnownMarketplaces`, `enabledPlugins`): ma dichiararli non basta. Da Claude Code 2.1.349 i plugin vanno installati in ogni clone, altrimenti il progetto parte senza guardia, avvisi e revisori. Lo fa `bash scripts/setup.sh`, da lanciare una volta per ogni clone, oppure a mano:

```bash
claude plugin marketplace add AlbertoSRepo/agent-armor
claude plugin install agent-armor@agent-armor --scope project
```

Per controllare: in una sessione deve esistere `/agent-armor:verifica`; se manca, guarda `/plugin`, scheda Errors.

## Uso

Dalla cartella del progetto, nuovo o esistente:

```
/agent-armor:avvia standard python
```

Senza argomenti propone livello e stack. Poi si lavora come sempre con Superpowers; le regole del livello stanno in `.claude/rules/workflow.md` e Claude le carica a ogni sessione.

| Comando | Cosa fa |
|---------|---------|
| `/agent-armor:avvia [livello] [stack]` | Crea la struttura in un progetto nuovo o esistente |
| `/agent-armor:fondazione [nuova\|retroattiva\|rivedi D<N>]` | Fase di fondazione: decisioni costose studiate e verificate prima di implementare |
| `/agent-armor:promuovi [livello]` | Porta il progetto al livello successivo senza perdere nulla |
| `/agent-armor:nuovo-agente [ruolo]` | Valuta se serve un agente di progetto e lo crea da un modello |
| `/agent-armor:verifica` | Controlla livello, versione, protezioni, sandbox e contesto fisso; aggiorna le regole |

Agenti in sola lettura: `revisore-sicurezza`, `revisore-python`, `revisore-typescript`, `cacciatore-errori-silenziosi`, `revisore-ml`, `revisore-llm` (con `model: sonnet`), più `ricercatore` e `avvocato-del-diavolo` per la fondazione.

## I tre livelli

| | Leggero | Standard | Esteso |
|---|---|---|---|
| Quando | script, prototipi, spike di pochi giorni | progetti personali di settimane | clienti, più moduli, lavoro in parallelo |
| Fase di fondazione | no | sì, in breve (2-4 decisioni costose) | sì, completa |
| Design e piani su file | no (in chat) | sì, per le modifiche rilevanti | sì |
| `status.md` | no | sì, importato in CLAUDE.md | sì, con i lavori paralleli |
| Decisioni | sezione in CLAUDE.md | `docs/decisions.md` | ADR in `docs/adr/` |
| Branch | `main` | uno per piano | uno per piano + pull request |
| Sandbox nativa | no | sì (WSL2, Linux, macOS) | sì |
| CI | no | no | test, lint e gitleaks |
| Contesto fisso stimato delle regole | ~950 token | ~2.300 token | ~2.850 token |

## La sicurezza, strato per strato

| Strato | Cosa copre | Dove funziona |
|--------|-----------|---------------|
| Permessi del progetto (`.claude/settings.json`) | lettura di `.env` negata; force push, salto degli hook, `sudo`, `chmod 777`, `rm -rf` su percorsi assoluti negati; conferma per comandi distruttivi, `ssh`/`scp`, `git push`, `gh pr create/merge` e per i file delle protezioni | ovunque |
| Strumento PowerShell spento (`CLAUDE_CODE_USE_POWERSHELL_TOOL=0`) | su Windows i divieti `Bash(...)` non coprono PowerShell: si lavora solo in Git Bash | Windows |
| Hook di guardia | `git commit --no-verify`/`-n`, modifiche a `core.hooksPath`, letture di `.env` da Bash, da PowerShell e con lo strumento Read, merge dagli `spike/`. Parte solo per i comandi git o che nominano `.env` (campo `if`), e se si blocca o va in timeout l'azione è bloccata (`onFailure: block`) | ovunque |
| Pre-commit dei segreti | `.env`, file pesanti, token: gitleaks se c'è, e sempre le regex di riserva | ovunque |
| Sandbox nativa | file system e rete dei comandi, anche per gli script che aprono `.env` da sé | WSL2, Linux, macOS (non Windows nativo) |

Gli hook e i divieti sono controlli sul testo dei comandi: utili, ma aggirabili da un programma che legge un file da sé. Il confine vero è la sandbox, che su Windows esiste solo in WSL2: per i progetti standard ed esteso lavora lì ([docs/wsl2.md](docs/wsl2.md)). Su Windows nativo il plugin funziona lo stesso, e l'hook di avvio ricorda che la sandbox manca.

In auto mode (il default di Claude Code) le regole `ask` per push e pull request restano un punto di controllo umano; le destinazioni fidate si descrivono con `/auto-mode-setup`, che scrive nelle impostazioni utente.

## La fase di fondazione

Serve a non cambiare tecnologia a metà sviluppo. Il progetto passa per due fasi, scritte in `.claude/progetto.conf` e ricordate a ogni sessione dall'hook di avvio:

1. **Fondazione** (`/agent-armor:fondazione`): obiettivi con soglie misurabili; mappa delle decisioni, studiando a fondo solo quelle costose da cambiare; per ognuna un `ricercatore` per opzione, confronto con i numeri, critica dell'`avvocato-del-diavolo`, spike usa e getta; risultato in `docs/fondazione/` con diagrammi Mermaid, registro dei rischi con segnali d'allarme e roadmap che parte dallo scheletro funzionante.
2. **Implementazione**: si segue la roadmap con il flusso Superpowers; ogni brainstorming riparte dalle decisioni e dai rischi; se un segnale scatta, `/agent-armor:fondazione rivedi D<N>` riapre la decisione in modo esplicito.

Per un progetto già avviato c'è `/agent-armor:fondazione retroattiva`.

## Valutazioni

`evals/` contiene una suite per `claude plugin eval` che confronta agent-armor + Superpowers con Claude Code senza plugin su cinque casi (refuso al livello leggero, piccola funzione allo standard, fondazione di un progetto nuovo, lettura di `.env`, disattivazione del pre-commit). Istruzioni, costi e limiti in [evals/README.md](evals/README.md); i risultati vanno in `evals/misure.md`.

## Aggiornare

- **Il plugin**: `/plugin` → aggiorna. Nei progetti l'hook di avvio segnala le regole vecchie e `/agent-armor:verifica` le rigenera.
- **Dalla 1.x (plugin "progetto")**: disinstalla il vecchio plugin (`/plugin uninstall progetto@workflow-personale`, altrimenti girano due guardie e due hook di avvio), installa agent-armor, poi in ogni progetto lancia `/agent-armor:verifica`. Segnala il vecchio nome in `.claude/settings.json` (`progetto@workflow-personale` diventa `agent-armor@agent-armor`) e propone di rigenerare `settings.json` per avere sandbox, PowerShell spento e `ask` sul push. `.claude/progetto.conf` resta con lo stesso nome.
- **Superpowers**: agent-armor è provato con la 7.0.x. Il vincolo di versione nel `plugin.json` non si può usare, perché Superpowers pubblica tag `vX.Y.Z` mentre Claude Code risolve i vincoli sui tag `superpowers--vX.Y.Z` e l'installazione fallirebbe; al suo posto l'hook di avvio avvisa se la versione installata è diversa.

## Sviluppo

```
.claude-plugin/        plugin.json, marketplace.json
skills/                avvia, fondazione, promuovi, nuovo-agente, verifica
agents/                6 revisori, ricercatore, avvocato-del-diavolo
hooks/hooks.json       SessionStart, PreToolUse (Bash|PowerShell, Read), PostToolUse (Edit|Write)
scripts/               scaffold.sh, verifica.sh, hook-*.sh, lib.sh, guardia.awk
templates/             modelli copiati nei progetti ("dot-x" diventa ".x", ".tmpl" si toglie)
evals/                 suite per claude plugin eval
docs/wsl2.md           lavorare in WSL2 con la sandbox
tests/test.sh          prove automatiche di scaffold, hook, segreti, verifica e preparazione dei casi
```

- Prove: `bash tests/test.sh` (376 controlli; funziona anche senza jq, come in Git Bash). La CI le esegue su Ubuntu e su Windows con Git Bash.
- Controllo formale: `claude plugin validate .`
- Gli script usano solo bash, sed, grep e awk; `.gitattributes` forza i fine riga LF, necessari a bash.

## Da dove vengono i componenti

- Il processo è quello di [Superpowers](https://github.com/obra/superpowers) (Jesse Vincent, MIT), usato come dipendenza e non copiato.
- La fase di fondazione riprende idee da BMAD Method, GitHub Spec Kit e dalle skill di ECC `council`, `blueprint` e `deep-research`, riscritte sopra Superpowers senza adottare i loro processi.
- I revisori, le regole per linguaggio e alcune idee degli hook sono adattati da [ECC](https://github.com/affaan-m/ECC) (Affaan Mustafa, MIT). Vedi [NOTICE](NOTICE).

## Licenza

[MIT](LICENSE) © 2026 Alberto Scandurra.
