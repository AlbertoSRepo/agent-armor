# Decisioni

Registro delle decisioni rilevanti (architettura, strumenti, dipendenze, skill, agenti) con la motivazione. Le più recenti in fondo.

## {{DATA}}: plugin e skill di Claude Code

| Componente | Fonte | Motivo |
|------------|-------|--------|
| Superpowers | plugin `superpowers@claude-plugins-official` | Processo: brainstorming → piano → esecuzione → revisione per ogni modifica |
| Progetto | plugin `progetto@workflow-personale`, livello {{LIVELLO}} | Struttura, regole, hook di sicurezza e revisori in sola lettura |
| [[skill di stack]] | [[autore/repo@skill]] | [[motivo]] |

Scartati: [[componenti valutati e perché no, es. installazione completa di ECC: si sovrappone a Superpowers]].

## {{DATA}}: strumenti e versioni rilevate

| Strumento | Versione | Note |
|-----------|----------|------|
| [[git]] | [[versione]] | |
| [[linguaggio]] | [[versione (pin in file)]] | [[perché questa versione]] |

## {{DATA}}: struttura e ambiente
- Stack {{STACK}}, ambiente ricostruibile con `bash scripts/setup.sh`.
- Controllo segreti: `scripts/check-secrets.sh` come hook Git pre-commit tramite `core.hooksPath = scripts/hooks` (sempre allineato alla versione nel repository, valido anche nei worktree).
- Permessi di Claude Code in `.claude/settings.json`: lettura di `.env` negata, force push e `--no-verify` negati, conferma per comandi distruttivi e per i file di configurazione delle protezioni.
