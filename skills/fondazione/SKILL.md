---
name: fondazione
description: Fase di fondazione del progetto, prima di implementare. Individua le decisioni costose da cambiare, le studia con ricerche parallele, critica e spike, e produce decisioni, diagrammi, registro dei rischi e roadmap. Modalità nuova, retroattiva (progetto già avviato) o rivedi (riapre una decisione).
argument-hint: "[nuova | retroattiva | rivedi <decisione>]"
disable-model-invocation: true
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" --fondazione *)
---

# Fondazione del progetto

Modalità richiesta: `$ARGUMENTS` (vuoto = `nuova`).

Scopo: non trovarsi a cambiare tecnologia a metà sviluppo. Si ottiene in tre modi, e servono tutti e tre:
1. analizzare a fondo **solo le decisioni costose da cambiare**, rinviando le altre;
2. **verificare con spike** le ipotesi più rischiose, perché le ricerche danno sicurezza ma non prove;
3. scrivere per ogni rischio un **segnale d'allarme misurabile**, così un eventuale cambio avviene presto e per scelta.

## Prima di iniziare
- Leggi `.claude/progetto.conf`. Al livello `leggero` la fondazione non serve (lo spike è già l'analisi): dillo e proponi `/agent-armor:promuovi standard` se il progetto è cresciuto.
- Crea i documenti mancanti, senza sovrascrivere quelli esistenti:
  ```bash
  bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" --fondazione .
  ```
  Crea `docs/fondazione/fondazione.md`, `docs/fondazione/rischi.md` e `docs/fondazione/decisioni/modello-decisione.md`.
- Lavora sul branch `fondazione` (crealo da `main` se non esiste). Si unisce a `main` all'approvazione.
- Proporzione: al livello `standard` di solito bastano 2-4 decisioni costose, 2-3 opzioni ciascuna, la critica solo sulle una o due più rischiose, al massimo uno o due spike. Al livello `esteso` 3-5 opzioni, critica su ogni decisione costosa, spike per ogni rischio alto, revisione critica della roadmap.
- La fondazione può durare più sessioni: dopo ogni passo aggiorna `status.md` (fase fondazione, decisione in corso, prossima azione) e riporta nei documenti i risultati dei subagenti prima che il contesto si riempia.

## Modalità `nuova`

### 1. Obiettivi, criteri e vincoli
Conversazione in stile brainstorming: una domanda alla volta, poi riassumi ciò che hai capito e chiedi cosa manca. Compila le sezioni 1 e 2 di `fondazione.md`. Ogni criterio di successo ha una soglia numerica e un modo per misurarla: senza soglie non si possono confrontare le opzioni.

### 2. Mappa delle decisioni
Proponi l'elenco delle decisioni e classifica ognuna come **costosa** o **reversibile**, con il motivo in una frase. Di solito sono costose:
- linguaggio, runtime e framework principale;
- modello dei dati e persistenza;
- hosting, deploy e ambiente di esecuzione (incluso l'hardware);
- protocolli e formati di scambio con altri sistemi;
- servizi esterni a pagamento o con lock-in, modelli di ML o LLM;
- autenticazione, sicurezza, licenze.

Le reversibili restano nella mappa come "rinviata": si decidono più avanti, nel brainstorming della funzionalità che le richiede. Fai confermare la mappa all'utente, poi commit `fondazione: obiettivi e mappa delle decisioni`.

### 3. Una decisione costosa alla volta
Parti da quelle da cui dipendono le altre. Per ognuna copia `decisioni/modello-decisione.md` in `decisioni/D<N>-<nome-breve>.md`.

a. **Opzioni**: elenca le candidate, includendo quando ha senso la più semplice che potrebbe funzionare e "comprare invece di costruire". Scarta subito, con il motivo, quelle che violano un vincolo.

b. **Ricerca in parallelo**: lancia nello stesso messaggio un subagente `agent-armor:ricercatore` per ogni opzione rimasta (massimo 5 insieme). A ognuno passa: la decisione, l'opzione, i criteri con le soglie, i vincoli e i file di contesto da leggere.

c. **Confronto**: riporta nel documento la tabella con i valori e le fonti, compresa la riga "costo di un cambio successivo". Segnala dove i ricercatori si contraddicono.

d. **Approfondimento** delle due preferite: limiti documentati, issue aperte, licenza, costi a regime, maturità. Per le domande ancora aperte lancia un altro `agent-armor:ricercatore` mirato.

e. **Critica**: lancia `agent-armor:avvocato-del-diavolo` sull'opzione preferita, passandogli il documento della decisione e `fondazione.md`.

f. **Spike**: tra quelli proposti dalla critica scegli i più economici che rispondono alle ipotesi più rischiose. Ogni spike richiede il sì dell'utente e segue le regole degli spike di Superpowers:
   - branch `spike/<nome>` usa e getta, con un tempo massimo e un criterio di successo numerico;
   - niente test né revisione, e lo spike non si unisce mai: ciò che insegna torna nel documento e nella tabella della sezione 5.

g. **Scelta**: presenta all'utente la raccomandazione con i numeri decisivi, l'alternativa di riserva e il costo di passarci. L'utente decide. Poi:
   - completa la sezione "Scelta" del documento;
   - porta i segnali d'allarme nel registro dei rischi (`rischi.md`), ognuno con soglia, momento del controllo e mitigazione;
   - aggiorna la mappa e fai il commit `fondazione: D<N> decisa (<scelta>)`.

### 4. Architettura
Con le decisioni prese, sostituisci gli esempi dei diagrammi Mermaid della sezione 4: contesto, componenti, flusso critico, modello dei dati. Se l'utente vuole vederli prima di approvarli, offri il visual companion di Superpowers.

### 5. Roadmap
Ordina i piani per anticipare i rischi: il primo è sempre `scheletro-funzionante`, la versione minima che attraversa tutti i componenti da un capo all'altro. Subito dopo vanno i piani che verificano i rischi più alti. Ogni riga dice quali rischi il piano mette alla prova.
Al livello `esteso`:
- indica i piani che possono andare in parallelo (con la tabella "Confini dei moduli" di CLAUDE.md) e il piano contratti che li precede;
- lancia `agent-armor:avvocato-del-diavolo` sulla roadmap per cercare dipendenze mancanti e rischi verificati troppo tardi.

### 6. Registrazione e approvazione
- Registra ogni decisione in breve, con il collegamento al suo documento: `docs/decisions.md` (standard) o un ADR in `docs/adr/` (esteso).
- Aggiorna "Approccio" in CLAUDE.md con le scelte principali.
- Ripassa con l'utente la checklist della sezione 7. All'approvazione:
  - in `fondazione.md` imposta "Stato: approvata il <data>";
  - in `.claude/progetto.conf` imposta `fase=implementazione`;
  - in `status.md`: "Prossimo: brainstorming del piano scheletro-funzionante".
- Commit `fondazione: approvata (N decisioni, M rischi, K piani)`, poi unisci il branch con finishing-a-development-branch (pull request al livello esteso).

## Modalità `retroattiva`
Per un progetto già in sviluppo (per esempio migrato dal vecchio template). La fase resta `implementazione`.
1. Crea i documenti con lo scaffold, come sopra.
2. Ricostruisci obiettivi e vincoli da CLAUDE.md, README, codice, decisioni e `git log`; chiedi all'utente le soglie che mancano.
3. Compila la mappa con le decisioni già prese ("decisa, già in uso") e quelle costose ancora aperte. Per ogni decisione costosa già presa stima il costo di cambiarla adesso.
4. Lancia `agent-armor:avvocato-del-diavolo` sulle decisioni costose già prese: un pre-mortem basato sulle prove raccolte finora. Ne escono i rischi con i segnali per `rischi.md`.
5. Se una decisione già presa risulta fragile, non cambiarla qui: proponi `/agent-armor:fondazione rivedi D<N>`. Le decisioni costose ancora aperte seguono il passo 3 della modalità `nuova`.
6. Roadmap dei piani rimanenti, poi commit `fondazione: documentata a posteriori (N decisioni, M rischi)`.

## Modalità `rivedi <decisione>`
Quando scatta un segnale d'allarme, quando un requisito nuovo contraddice una decisione, o quando l'utente vuole cambiare una scelta costosa.
1. Individua la decisione e il motivo. Se è un segnale, porta il rischio a "scattato".
2. Ferma il piano in corso: in `status.md` scrivi il blocco "D<N> in revisione".
3. Ripeti i passi 3a-3g solo per quella decisione, aggiungendo due elementi: il costo del cambio adesso, con il percorso di migrazione, e l'opzione "tenere la scelta attuale con una mitigazione".
4. Se la scelta cambia:
   - nuovo ADR che sostituisce il vecchio (esteso) o nuova voce in `docs/decisions.md` (standard);
   - aggiornamento di `fondazione.md` e dei diagrammi;
   - un piano di migrazione nella roadmap, da fare con writing-plans.
5. Se resta: scrivi perché e rivedi la soglia del segnale.
6. Commit `fondazione: D<N> rivista (<esito>)`.
