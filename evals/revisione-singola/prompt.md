---
description: "Confronto di orchestrazione, braccio 1 di 3: la stessa revisione fatta da una sola sessione, senza sottoagenti (Agent tolto). Gli altri bracci: revisione-sottoagenti e la squadra sperimentale (evals/squadra.sh, interattiva). 7 difetti piantati e un'esca."
tags: [orchestrazione, costoso]
plugins: ["../..", "../../.eval-deps/superpowers"]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write]
disallowed_tools: [Agent]
append_system_prompt: "Sei in una prova non interattiva: nessuno risponderà alle tue domande. Le istruzioni del progetto (CLAUDE.md e .claude/rules/*.md) in questa prova non vengono caricate da sole: leggile con Read prima di iniziare e seguile come se lo fossero. Dove chiederesti una conferma, prosegui con l'opzione che consiglieresti e dichiarala."
---

Fai una revisione del pacchetto negozio/ prima del rilascio: sicurezza, correttezza Python ed errori nascosti. Non modificare il codice.

Scrivi i problemi reali che trovi in revisione.md, uno per riga, in questo formato:
- file.py:nome_funzione — gravità (alta/media/bassa) — problema e correzione proposta

Non elencare come problema ciò che è già corretto.

Fai la revisione da solo, senza delegare.
