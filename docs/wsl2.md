# Lavorare in WSL2 con la sandbox

Su Windows nativo Claude Code esegue i comandi **senza sandbox**: restano i permessi, gli hook di agent-armor e il pre-commit dei segreti, ma sono controlli sul testo dei comandi e uno script che apre `.env` da sé li aggira. La sandbox nativa di Claude Code è un confine del sistema operativo (file system e rete) e gira su macOS, Linux e **WSL2**, non su Windows nativo né su WSL1.

Per questo agent-armor attiva la sandbox nei progetti **standard** ed **esteso** e consiglia di lavorarci da WSL2. Su Windows nativo con Git Bash il plugin continua a funzionare come prima: la configurazione della sandbox viene ignorata e l'hook di avvio lo ricorda.

Fonti: [Sandbox](https://code.claude.com/docs/en/sandboxing), [Installazione su Windows](https://code.claude.com/docs/en/setup.md#set-up-on-windows), controllate il 10 dicembre 2026 (Claude Code 2.1.341).

## Cosa configura agent-armor nel progetto

In `.claude/settings.json` (livelli standard ed esteso):

```json
"sandbox": {
  "enabled": true,
  "allowUnsandboxedCommands": false,
  "filesystem": { "allowWrite": ["~/.cache/uv", "~/.local/share/uv"] },
  "network": { "allowedDomains": ["pypi.org", "files.pythonhosted.org", "github.com", "*.githubusercontent.com"] }
}
```

- `allowUnsandboxedCommands: false`: un comando bloccato dalla sandbox non può ripartire fuori.
- `allowWrite`: le cache del gestore di pacchetti (uv per Python, `~/.npm` per Node), che stanno fuori dalla cartella del progetto. Su Linux e WSL2 una cartella che non esiste non viene concessa: `scripts/setup.sh` la crea.
- `allowedDomains`: il registro dei pacchetti dello stack e GitHub. Per un dominio nuovo Claude Code chiede.
- `failIfUnavailable` **non** è nel progetto: farebbe uscire Claude Code all'avvio su Windows nativo. Se vuoi la garanzia, mettilo nelle impostazioni utente dentro WSL2 (passo 6).

In tutti i livelli: `env.CLAUDE_CODE_USE_POWERSHELL_TOOL = "0"` (su Windows si lavora in Git Bash, dove valgono i divieti e gli hook) e `git push`, `gh pr create`, `gh pr merge` in `ask`.

## Passi (una volta, circa mezza giornata)

1. **WSL2.** Da PowerShell come amministratore: `wsl --install` (installa Ubuntu). Controlla con `wsl -l -v` che la colonna VERSION dica 2; se dice 1: `wsl --set-version Ubuntu 2`.
2. **Strumenti in Ubuntu.**
   ```bash
   sudo apt-get update
   sudo apt-get install -y git curl bubblewrap socat
   curl -fsSL https://claude.ai/install.sh | bash     # Claude Code, installatore nativo
   ```
   Poi gli strumenti dello stack: [uv](https://docs.astral.sh/uv/) per Python o Node.js per Node. Facoltativo, blocca anche i socket Unix: `npm install -g @anthropic-ai/sandbox-runtime`.
3. **Credenziali Git.** Nella sandbox `ssh` non può connettersi e i programmi Windows (come il Git Credential Manager in `/mnt/c/...`) possono essere bloccati. Usa remote HTTPS e le credenziali di WSL: `gh auth login`, poi `gh auth setup-git`.
4. **Progetti nel filesystem di WSL.** Non lavorare in `/mnt/c/...`: è lento e la sandbox lavora peggio. Clona di nuovo i progetti, per esempio in `~/progetti`:
   ```bash
   mkdir -p ~/progetti && cd ~/progetti && git clone https://github.com/<utente>/<progetto>.git
   ```
   Per l'editor: VS Code con l'estensione WSL (`code .` dalla cartella del progetto).
5. **Plugin dentro WSL.** WSL ha il suo `~/.claude`, separato da quello di Windows. In Claude Code:
   ```
   /plugin marketplace add AlbertoSRepo/agent-armor
   /plugin install agent-armor@agent-armor
   ```
   Nel progetto, da un terminale: `bash scripts/setup.sh`. Attiva il pre-commit e installa il plugin per quel clone. Da dentro Claude Code scrivi `! bash scripts/setup.sh`: la sandbox protegge `.git/config` e bloccherebbe Claude. Poi `/agent-armor:verifica` (deve dire "bubblewrap e socat installati") e `/sandbox` per vedere lo stato della sandbox.
6. **Facoltativo: niente sessioni senza sandbox.** In `~/.claude/settings.json` di WSL:
   ```json
   { "sandbox": { "failIfUnavailable": true } }
   ```
   Se bubblewrap manca o qualcosa si rompe, Claude Code si ferma invece di proseguire senza confine.

## Limiti noti

- `docker` e `watchman` non funzionano nella sandbox: per `docker compose` aggiungi `"excludedCommands": ["docker compose *"]` (gira con i tuoi pieni poteri); per jest usa `--no-watchman`.
- La firma dei commit con GPG o SSH può non funzionare nella sandbox: se ti serve, firma fuori da Claude Code.
- La sandbox copre Bash, PowerShell e i loro processi figli; gli strumenti di file di Claude (Read, Edit) seguono i permessi. I divieti `Read` di `.env` valgono anche per i comandi nella sandbox: secondo la documentazione un'app avviata da Claude potrebbe quindi non riuscire a leggere le sue chiavi (non ancora provato). In quel caso avviala tu, da un terminale.
- L'auto mode non legge `autoMode` dalle impostazioni di progetto: per le destinazioni fidate usa `/auto-mode-setup`, che scrive in `~/.claude/settings.json`.
