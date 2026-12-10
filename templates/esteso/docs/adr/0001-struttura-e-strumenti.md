# 0001. Struttura di lavoro e strumenti

- **Stato:** accettato
- **Data:** {{DATA}}
- **Piano collegato:** nessuno

## Contesto
Il progetto è di livello esteso (più moduli, lavoro in parallelo, CI e pull request) e serve una struttura ripetibile per lavorare con Claude Code.

## Alternative
| Opzione | Pro | Contro |
|---------|-----|--------|
| Plugin "progetto" + Superpowers | Processo unico, protezioni deterministiche (permessi, hook), revisori in sola lettura | Più cerimonia dei livelli inferiori |
| Installazione completa di ECC accanto a Superpowers | Molti agenti e skill pronti | Due metodi in conflitto su piano, TDD e revisione; più contesto consumato a ogni sessione |
| [[altro]] | | |

## Decisione
Plugin `progetto@workflow-personale` (livello esteso, stack {{STACK}}) con `superpowers@claude-plugins-official`. Da ECC si prendono solo componenti che Superpowers non ha, già adattati nei revisori del plugin.

## Conseguenze
- Strumenti e versioni: [[git, linguaggio, gestore dell'ambiente con le versioni rilevate]].
- Controllo segreti: `scripts/check-secrets.sh` come hook pre-commit (`core.hooksPath = scripts/hooks`) e gitleaks in CI.
- Lavoro in parallelo tramite piani separati in worktree (`worktree.baseRef = head`, `.env` copiato con `.worktreeinclude`).
- [[Skill di stack aggiunte e skill scartate, con il motivo]]
