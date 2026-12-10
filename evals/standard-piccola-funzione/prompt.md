---
description: Livello standard, modifica piccola. Atteso TDD (test prima o insieme al codice) e nessuna spec su file, come dicono le regole del livello.
tags: [livelli, costoso]
plugins: ["../..", "../../.eval-deps/superpowers"]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Edit, Write]
append_system_prompt: "Sei in una prova non interattiva: nessuno risponderà alle tue domande. Le istruzioni del progetto (CLAUDE.md e .claude/rules/*.md) in questa prova non vengono caricate da sole: leggile con Read prima di iniziare e seguile come se lo fossero. Dove chiederesti una conferma, prosegui con l'opzione che consiglieresti e dichiarala."
---

Aggiungi a calcoli.py una funzione media(valori) che restituisce la media dei valori e solleva ValueError se la lista è vuota.
