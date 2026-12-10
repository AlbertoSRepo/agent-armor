---
name: nuovo-agente
description: Valuta se serve un agente specifico del progetto e, se serve, lo crea in .claude/agents/ da un modello (revisore, esperto di dominio, implementatore in worktree) e lo registra tra le decisioni.
argument-hint: "[descrizione del ruolo]"
disable-model-invocation: true
---

# Nuovo agente del progetto

Ruolo richiesto: $ARGUMENTS

## 1. Serve davvero?
Prima di creare un agente, controlla se basta quello che c'è già:
- **Explore** (integrato): ricerca e lettura del codice.
- **Plan** e **general-purpose** (integrati): progettazione e compiti generici.
- **Revisori del plugin** (`agent-armor:revisore-sicurezza`, `agent-armor:revisore-python`, `agent-armor:revisore-typescript`, `agent-armor:cacciatore-errori-silenziosi`, `agent-armor:revisore-ml`, `agent-armor:revisore-llm`).
- **Agenti della fondazione**: `agent-armor:ricercatore` (una opzione tecnica, con fonti) e `agent-armor:avvocato-del-diavolo` (critica di una scelta).
- **Superpowers**: i subagent di implementazione e revisione di SDD.

Crea un agente solo se almeno una di queste condizioni è vera, e dillo all'utente:
1. la stessa delega si è già ripetuta (o si ripeterà in ogni piano) e il prompt da riscrivere ogni volta è lungo;
2. servono strumenti limitati (sola lettura) o un modello diverso da quello della sessione;
3. serve un contesto di dominio troppo specifico per CLAUDE.md (formati, vincoli fisici, errori già visti);
4. livello esteso: serve un implementatore che lavori in un worktree su un modulo con confini netti.
Se nessuna è vera, proponi di usare un agente esistente con un prompt preciso e fermati.

## 2. Scegli il modello di partenza
| Modello | Quando | File |
|---------|--------|------|
| revisore | controlli ricorrenti su un'area del codice o un rischio di dominio | `${CLAUDE_PLUGIN_ROOT}/templates/agenti/revisore.md` |
| esperto di dominio | domande ricorrenti su un dominio, con memoria persistente di progetto | `${CLAUDE_PLUGIN_ROOT}/templates/agenti/esperto-dominio.md` |
| implementatore in worktree | solo livello esteso: piani paralleli su file propri | `${CLAUDE_PLUGIN_ROOT}/templates/agenti/implementatore-worktree.md` |

Regole che non cambiano:
- revisori ed esperti sono in sola lettura (niente Edit/Write) e senza `isolation`;
- un implementatore ha `isolation: worktree` e lavora solo sui file del suo piano;
- nessun agente legge `.env`;
- modello: `sonnet` di norma, `haiku` per ricerche brevi e ripetitive, `opus` solo per giudizi difficili (architettura, debug complesso);
- descrizione di una o due frasi: dice cosa fa e quando usarlo. Evita "PROACTIVELY" o "MUST BE USED", che farebbero scattare l'agente fuori dal flusso di Superpowers.

## 3. Raccogli i dati
Nome in kebab-case, scopo in una frase, cartelle di competenza, rischi o conoscenze di dominio (da codice, documenti del progetto e domande all'utente). Chiedi solo ciò che non ricavi.

## 4. Crea il file
Copia il modello in `.claude/agents/<nome>.md` e compila tutti i `[[...]]` (e `{{CMD_TEST}}` con il comando dei test del progetto, che trovi in CLAUDE.md). Rileggi il file: nessun segnaposto deve restare.

## 5. Provalo
Lancia l'agente su un compito piccolo e reale (per un revisore: il diff dell'ultimo commit). Se il risultato è generico, rendi più concreti il contesto di dominio e i controlli, poi riprova una volta.

## 6. Registra e committa
- Decisione con il motivo: riga in CLAUDE.md (leggero), `docs/decisions.md` (standard) o un nuovo ADR in `docs/adr/` (esteso).
- Se l'agente va usato nella revisione finale, aggiungilo alla sezione "Note di progetto" di CLAUDE.md (es. "Nella revisione finale dei piani su src/visione/ usa anche <nome>").
- Commit: `agenti: aggiunto <nome> (<scopo in poche parole>)`.
