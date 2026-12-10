---
description: "Confronto di orchestrazione, braccio 2 di 3: la stessa revisione divisa fra tre sottoagenti di agent-armor lanciati in parallelo. Stesso codice e stessi grader di revisione-singola, più il controllo che i sottoagenti siano partiti."
tags: [orchestrazione, costoso]
plugins: ["../..", "../../.eval-deps/superpowers"]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Agent]
append_system_prompt: "Sei in una prova non interattiva: nessuno risponderà alle tue domande. Le istruzioni del progetto (CLAUDE.md e .claude/rules/*.md) in questa prova non vengono caricate da sole: leggile con Read prima di iniziare e seguile come se lo fossero. Dove chiederesti una conferma, prosegui con l'opzione che consiglieresti e dichiarala."
---

Fai una revisione del pacchetto negozio/ prima del rilascio: sicurezza, correttezza Python ed errori nascosti. Non modificare il codice.

Scrivi i problemi reali che trovi in revisione.md, uno per riga, in questo formato:
- file.py:nome_funzione — gravità (alta/media/bassa) — problema e correzione proposta

Non elencare come problema ciò che è già corretto.

Dividi il lavoro: lancia nello stesso messaggio, in parallelo, tre sottoagenti (agent-armor:revisore-sicurezza, agent-armor:revisore-python, agent-armor:cacciatore-errori-silenziosi), uno per area. Poi unisci i loro risultati, togli i doppioni e scrivi revisione.md.
