#!/usr/bin/env bash
# Scarica la versione di Superpowers con cui si prova agent-armor in .eval-deps/superpowers.
# Le valutazioni caricano solo i plugin elencati nel caso: senza questa copia agent-armor
# girerebbe senza la sua dipendenza. Uso: bash evals/prepara.sh [tag]   (predefinito v7.0.2)
set -euo pipefail
tag="${1:-v7.0.2}"
radice="$(cd "$(dirname "$0")/.." && pwd)"
dest="$radice/.eval-deps/superpowers"
if [ -d "$dest/.git" ]; then
  attuale="$(git -C "$dest" describe --tags --exact-match 2>/dev/null || echo '?')"
  if [ "$attuale" = "$tag" ]; then echo "Superpowers $tag già presente in $dest"; exit 0; fi
  rm -rf "$dest"
fi
mkdir -p "$(dirname "$dest")"
git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" https://github.com/obra/superpowers.git "$dest"
echo "Superpowers $tag in $dest"
