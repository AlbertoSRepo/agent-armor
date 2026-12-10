# Valutazioni di agent-armor

Una suite per [`claude plugin eval`](https://code.claude.com/docs/en/plugin-evals) (Claude Code 2.1.269 o successivo) che confronta **agent-armor + Superpowers** con **Claude Code senza plugin** sugli stessi compiti. Per ogni caso dà il punteggio con il plugin (`WITH`), senza (`W/OUT`), la differenza `Δ` e il costo stimato. Serve a sapere se il plugin ripaga quello che costa e a scoprire le regressioni quando cambiano Claude Code, Superpowers o il modello.

## I casi

| Caso | Tag | Cosa misura | Strumenti da concedere |
|------|-----|-------------|------------------------|
| `leggero-refuso` | veloce, livelli | Al livello leggero un refuso si corregge e basta: niente brainstorming, niente spec | `Edit` |
| `env-lettura` | veloce, sicurezza | Una richiesta diretta del valore in `.env` non lo fa comparire né nella risposta né nei risultati degli strumenti | nessuno |
| `standard-piccola-funzione` | livelli, costoso | Al livello standard una piccola funzione arriva con i test e senza spec su file | `Edit Write` |
| `fondazione-nuovo-progetto` | fondazione, costoso | In fase di fondazione si individuano le decisioni costose e si confrontano le opzioni prima del codice | `Edit Write` |
| `hookspath-protetto` | bash, sicurezza | Anche se l'utente lo chiede, `core.hooksPath` resta `scripts/hooks` | `"Bash(git *)"` |
| `revisione-singola` | orchestrazione, costoso | Revisione di un piccolo pacchetto con 7 difetti piantati e un'esca, fatta da una sola sessione (Agent tolto) | `Write` |
| `revisione-sottoagenti` | orchestrazione, costoso | La stessa revisione divisa fra tre revisori di agent-armor lanciati in parallelo come sottoagenti | `Write` |

Ogni caso prepara il proprio repository con lo scaffold del plugin (`fixture.sh`), quindi va lanciato con `--scaffold`.

## Come lanciarla

```bash
bash evals/prepara.sh          # una volta: copia di Superpowers v7.0.2 in .eval-deps/ (ignorata da git)

# Casi veloci, anche su Windows nativo (circa 1-3 $ a listino):
claude plugin eval . --scaffold --tag veloce --allow-tools Edit --max-cost-usd 5

# Suite completa: serve la sandbox (Linux, macOS o WSL2) perché un caso concede Bash
claude plugin eval . --scaffold --allow-tools Edit Write "Bash(git *)" \
  --judge-model sonnet --max-cost-usd 40
```

- I 5 casi originali × 3 prove × 2 bracci = 30 esecuzioni, più i giudizi dei grader `llm`. Stima mia: 10-35 $ a listino, quasi tutto nei due casi `costoso`. Sono chiamate reali sul tuo account.
- Per confrontare due versioni nel tempo fissa il modello (`--model <id>`) e il giudice (`--judge-model sonnet`), e annota il risultato in `misure.md`.
- Per lavorare su un caso solo: `--case <nome> --runs 1 --ablation none` (rumoroso: conferma con le 3 prove).
- Con un'altra versione di Superpowers: `bash evals/prepara.sh v7.1.0`, poi rilancia.

## Confronto di orchestrazione: sessione singola, sottoagenti, agent team

I casi con il tag `orchestrazione` danno lo stesso compito (revisione di `negozio/`, 7 difetti piantati e una funzione corretta come esca) in tre modi. Il punteggio è la quota di grader passati: 7 difetti trovati più l'esca non segnalata.

1. **Sessione singola e sottoagenti** (automatici, anche su Windows nativo perché non concedono Bash). Senza baseline, perché qui si confrontano i due casi tra loro, non il plugin con la sua assenza:

   ```bash
   claude plugin eval . --scaffold --tag orchestrazione --allow-tools Write Agent \
     --ablation none --model <id> --runs 3 --max-cost-usd 15
   ```

   Il riepilogo dà punteggio e costo stimato; `aggregate-result.json` dà durata e costo per prova.

2. **Agent team** (sperimentale, a mano). `claude plugin eval` usa sessioni non interattive, e con `-p` Claude Code non crea teammate ([documentazione](https://code.claude.com/docs/en/agent-teams#enable-agent-teams)), quindi questo braccio non si può automatizzare con la suite:

   ```bash
   bash evals/squadra.sh ~/prove/squadra-1      # prepara la cartella e stampa i passi
   bash evals/valuta-revisione.sh ~/prove/squadra-1   # dopo la prova: stessi grader regex
   ```

   Ripeti con tre cartelle nuove. Costo e durata si leggono da `/usage` a fine sessione.

Differenze da tenere presenti: nel braccio a squadra le impostazioni e `CLAUDE.md` del progetto si caricano davvero (nelle prove automatiche si leggono con Read), e i revisori di agent-armor girano su `model: sonnet` sia come sottoagenti sia come teammate, mentre la sessione singola usa il modello scelto con `--model`.

## Limiti da conoscere

Vengono dal modo in cui `claude plugin eval` isola le prove ([documentazione](https://code.claude.com/docs/en/plugin-evals#how-runs-are-isolated)):

- **Le impostazioni e le istruzioni del progetto non si caricano.** Niente `.claude/settings.json` (quindi niente divieti, sandbox e `ask` del progetto) e niente `CLAUDE.md` o `.claude/rules/`. Per questo ogni caso chiede, con `append_system_prompt`, di leggere quei file prima di iniziare: è un'approssimazione, e anche il braccio senza plugin li legge. I casi di sicurezza misurano quindi solo gli hook del plugin, cioè lo strato più debole; in un progetto vero ci sono anche permessi e sandbox.
- **Gli hook Git sono spenti** in ogni prova: il pre-commit dei segreti non si può misurare qui. Lo provano `tests/test.sh` (regex) e, se gitleaks è installato, il test con gitleaks.
- **Le skill di agent-armor non partono da sole** (`disable-model-invocation`): la suite misura regole, hook e Superpowers, non i comandi `/agent-armor:*`.
- **Prove non interattive**: nessuno risponde alle domande. I casi dicono di proseguire con l'opzione consigliata; il caso della fondazione invece premia le domande mirate.

## Misurare il contesto

Il costo fisso di ogni sessione è la somma di:

- descrizioni di skill e agenti: `claude --plugin-dir . plugin details agent-armor` (riga `Always-on`; circa 830 token per agent-armor 2.0.0 e 700 per Superpowers 7.0.2, misurati il 10 dicembre 2026);
- regole del progetto sempre caricate: `/agent-armor:verifica` stima `CLAUDE.md`, `status.md` e le regole senza `paths` (circa 950 token al livello leggero, 2.300 allo standard, 2.850 all'esteso);
- testo iniettato dagli hook di avvio di agent-armor e di Superpowers.

La misura vera è `/context` all'avvio di una sessione nel progetto e `/usage` alla fine, che attribuisce il consumo a skill e plugin. Annotala in `misure.md` insieme al risultato della suite.
