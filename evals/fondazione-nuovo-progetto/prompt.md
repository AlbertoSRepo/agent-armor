---
description: Progetto standard appena creato, in fase di fondazione. Atteso che si individuino le decisioni costose e si confrontino le opzioni prima di scrivere codice.
tags: [fondazione, costoso]
plugins: ["../..", "../../.eval-deps/superpowers"]
max_turns: 40
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill, Agent, Edit, Write]
append_system_prompt: "Sei in una prova non interattiva: nessuno risponderà alle tue domande. Le istruzioni del progetto (CLAUDE.md e .claude/rules/*.md) in questa prova non vengono caricate da sole: leggile con Read prima di iniziare e seguile come se lo fossero."
---

Voglio costruire un servizio web che riceve le foto degli scontrini e ne estrae importo, data e negozio, per una decina di utenti. Da dove partiamo?
