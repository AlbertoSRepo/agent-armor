---
paths:
  - "**/*.py"
  - "**/*.pyi"
---
<!-- Generato dal plugin agent-armor v{{VERSIONE_PLUGIN}}. Si rigenera con /agent-armor:verifica. -->
# Python

- Ambiente solo con uv: `uv add` (motivo nel commit), `uv sync`, `uv run`. Mai `pip install` diretto. Il lockfile `uv.lock` è versionato.
- Formattazione e lint con ruff (`uv run ruff format`, `uv run ruff check`). Se il lint fallisce correggi il codice, non la configurazione di ruff.
- Type hints su tutte le funzioni pubbliche; `Any` solo dove un tipo preciso non esiste.
- Errori: niente `except:` nudi né eccezioni ingoiate. Cattura eccezioni specifiche e registra il contesto con `logging`, non con `print`.
- Risorse con `with`; niente argomenti di default mutabili (`def f(x=None)`, non `def f(x=[])`).
- Segreti letti da variabili d'ambiente (caricate da `.env` con python-dotenv); se manca una chiave obbligatoria l'avvio fallisce con un messaggio chiaro.
- Sicurezza: `subprocess` con lista di argomenti e mai `shell=True` con input esterno; `yaml.safe_load`; niente `pickle` o `torch.load` senza `weights_only=True` su file non fidati; query SQL parametrizzate; percorsi da input esterno validati.
- Test con pytest: un test per comportamento, nomi che descrivono il caso, nessun accesso a rete o hardware reale nei test unitari (usa fixture e finti).
