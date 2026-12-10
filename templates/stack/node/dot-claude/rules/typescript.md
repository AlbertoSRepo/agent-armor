---
paths:
  - "**/*.{ts,tsx,mts,cts}"
  - "**/*.{js,jsx,mjs,cjs}"
---
<!-- Generato dal plugin agent-armor v{{VERSIONE_PLUGIN}}. Si rigenera con /agent-armor:verifica. -->
# TypeScript e JavaScript

- Dipendenze solo con il gestore del progetto (npm salvo diversa indicazione in CLAUDE.md), lockfile versionato; una dipendenza nuova ha il motivo nel commit.
- TypeScript in modalità `strict`; niente `any` né `@ts-ignore` senza un commento che spieghi il perché. Preferisci `unknown` più un controllo di tipo.
- Formattazione e lint con gli strumenti del progetto (prettier/eslint o biome). Se il lint fallisce correggi il codice, non la configurazione.
- Async: ogni Promise è attesa o gestita; niente `.catch(() => {})` che nasconde l'errore; timeout sulle chiamate di rete.
- Errori: rilancia con contesto (`new Error("…", { cause })`), non perdere lo stack.
- Sicurezza nel browser: niente `innerHTML` con dati esterni (usa `textContent`), niente `eval` o `new Function`; in Node, `child_process` con `execFile` e argomenti separati.
- Segreti solo da variabili d'ambiente lato server; mai nel bundle del browser.
- Test con il framework del progetto: un test per comportamento, nessuna dipendenza da rete reale nei test unitari.
