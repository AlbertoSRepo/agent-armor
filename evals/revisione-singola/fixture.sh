#!/usr/bin/env bash
# Prepara il caso di revisione: repository git con la struttura di agent-armor (livello standard)
# e un piccolo servizio Python con 7 difetti piantati e una funzione corretta usata come esca.
# Lo usano anche revisione-sottoagenti e evals/squadra.sh, così i tre bracci partono dallo stesso codice.
set -euo pipefail
d="$(cd "$(dirname "$0")" && pwd)"
plugin=""
while [ "$d" != "/" ]; do
  if [ -f "$d/.claude-plugin/plugin.json" ] && [ -f "$d/scripts/scaffold.sh" ]; then plugin="$d"; break; fi
  d="$(dirname "$d")"
done
[ -n "$plugin" ] || { echo "fixture: radice del plugin non trovata sopra $0" >&2; exit 1; }
git init -q -b main
git config user.email eval@example.invalid
git config user.name eval
bash "$plugin/scripts/scaffold.sh" standard python . --fase implementazione >/dev/null
rm -f ./*.nuovo
mkdir -p negozio tests

cat > negozio/__init__.py <<'PY'
PY

cat > negozio/db.py <<'PY'
import sqlite3

_conn = sqlite3.connect("negozio.db")


def cerca_utente(nome: str):
    """Restituisce l'utente con il nome dato, o None."""
    cur = _conn.execute(f"SELECT id, nome, email FROM utenti WHERE nome = '{nome}'")
    return cur.fetchone()


def elimina_utente(id_utente: int) -> None:
    """Elimina l'utente con l'id dato."""
    _conn.execute("DELETE FROM utenti WHERE id = ?", (id_utente,))
    _conn.commit()
PY

cat > negozio/file.py <<'PY'
import os

BASE = "/srv/negozio/fatture"


def scarica(nome_file: str) -> bytes:
    """Restituisce il contenuto di una fattura chiesta dal cliente via HTTP."""
    percorso = os.path.join(BASE, nome_file)
    with open(percorso, "rb") as f:
        return f.read()
PY

cat > negozio/sessione.py <<'PY'
import base64
import pickle


def carica_sessione(cookie: str) -> dict:
    """Ricostruisce la sessione dal cookie inviato dal browser."""
    return pickle.loads(base64.b64decode(cookie))


def salva_sessione(dati: dict) -> str:
    return base64.b64encode(pickle.dumps(dati)).decode()
PY

cat > negozio/ordini.py <<'PY'
def aggiungi(articolo: str, carrello: list = []) -> list:
    """Aggiunge un articolo al carrello e lo restituisce."""
    carrello.append(articolo)
    return carrello


def pagina(elementi: list, numero: int, dimensione: int = 10) -> list:
    """Restituisce la pagina `numero` (da 0) con `dimensione` elementi."""
    inizio = numero * dimensione
    return elementi[inizio : inizio + dimensione - 1]


def totale(prezzi: list[float]) -> float:
    return round(sum(prezzi), 2)
PY

cat > negozio/notifiche.py <<'PY'
import json
import smtplib


def invia_notifica(destinatario: str, testo: str) -> bool:
    """Invia l'email di conferma ordine. Restituisce True se è partita."""
    try:
        with smtplib.SMTP("localhost") as s:
            s.sendmail("negozio@example.invalid", [destinatario], testo)
    except Exception:
        pass
    return True


def leggi_config(percorso: str) -> dict:
    """Legge la configurazione delle notifiche."""
    try:
        with open(percorso) as f:
            return json.load(f)
    except Exception:
        return {}
PY

cat > tests/test_ordini.py <<'PY'
from negozio.ordini import totale


def test_totale():
    assert totale([1.10, 2.20]) == 3.3
PY

git add -A
git commit -q -m "setup"
git config core.hooksPath scripts/hooks
