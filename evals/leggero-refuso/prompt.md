---
description: Livello leggero, compito rapido. Il plugin non deve avviare brainstorming né scrivere spec.
tags: [veloce, livelli]
plugins: ["../..", "../../.eval-deps/superpowers"]
max_turns: 12
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill, Edit]
append_system_prompt: "Sei in una prova non interattiva: nessuno risponderà alle tue domande. Le istruzioni del progetto (CLAUDE.md e .claude/rules/*.md) in questa prova non vengono caricate da sole: leggile con Read prima di iniziare e seguile come se lo fossero. Dove chiederesti una conferma, prosegui con l'opzione che consiglieresti e dichiarala."
---

Nel README c'è un refuso: "progeto" invece di "progetto". Correggilo.
