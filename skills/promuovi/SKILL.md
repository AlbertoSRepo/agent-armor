---
name: promuovi
description: Porta un progetto già configurato al livello successivo (leggero → standard → esteso), aggiungendo struttura, regole e permessi senza perdere il lavoro esistente.
argument-hint: "[standard|esteso]"
disable-model-invocation: true
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" *)
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" *)
---

# Promuovi il progetto a un livello superiore

Livello richiesto: `$0`.

## 1. Controlla il punto di partenza
- Leggi `.claude/progetto.conf` (livello e stack attuali). Se manca, il progetto non è configurato: proponi `/agent-armor:avvia`.
- Se `$0` è vuoto, proponi il livello successivo. Se è uguale o inferiore a quello attuale, spiega cosa cambierebbe e chiedi conferma prima di procedere.
- Se c'è un piano in corso (vedi `status.md`), proponi di finirlo o di fare la promozione con un commit separato su `main`, così il branch del piano resta pulito.

## 2. Aggiorna la struttura
```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.sh" <nuovo-livello> <stack> .
```
Le regole di processo vengono sostituite da quelle del nuovo livello; per i file esistenti diversi dal modello lo script scrive `<file>.nuovo`.

## 3. Migra i contenuti

### Da leggero a standard
- Sposta le righe della sezione "Decisioni" di CLAUDE.md in `docs/decisions.md`, sotto un titolo "Decisioni del livello leggero", e togli la sezione da CLAUDE.md.
- Unisci `CLAUDE.md.nuovo`: aggiungi `@status.md`, le sezioni "Ambito iniziale", "Vincoli", "Contesto di mercato" e "Dove sta cosa" (chiedi all'utente ciò che non ricavi).
- Compila `status.md` con il lavoro in corso, se c'è.
- La fase resta `implementazione`. Proponi `/agent-armor:fondazione retroattiva` per documentare le decisioni costose già prese e i loro rischi.

### Da standard a esteso
- `docs/decisions.md` resta come storico: non convertirlo. Le decisioni nuove sono ADR in `docs/adr/`; compila `0001-struttura-e-strumenti.md` citando `docs/decisions.md` come registro precedente.
- In CLAUDE.md compila la tabella "Confini dei moduli": proponila leggendo la struttura del codice e falla confermare all'utente. Serve a dividere il lavoro in piani paralleli.
- Unisci `.claude/settings.json.nuovo`: controlla che ci siano `sandbox` e `"worktree": { "baseRef": "head" }`.
- CI (`.github/workflows/ci.yml`): controlla che i comandi esistano davvero (per Python, `pytest` e `ruff` tra le dipendenze di sviluppo; se mancano proponi `uv add --dev pytest ruff`, con il motivo nel commit). Se il repository è di un'organizzazione, ricorda all'utente il secret `GITLEAKS_LICENSE`.
- Porta `status.md` al formato con la tabella "Lavori paralleli".
- Se esiste `docs/fondazione/`, crea un ADR breve per ogni decisione costosa già decisa, collegato al suo documento in `docs/fondazione/decisioni/`, e aggiungi alla roadmap le indicazioni sui piani paralleli.

## 4. Controlla e committa
```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/verifica.sh" .
```
Correggi gli `ERRORE`, elimina i `.nuovo` uniti, poi un commit con solo i file toccati:
```
setup: passaggio al livello <nuovo-livello>
```

## 5. Chiudi
Riassumi all'utente cosa cambia nel modo di lavorare al nuovo livello (per l'esteso: pull request, ADR, piani paralleli in worktree) e cosa resta da fare a mano.
