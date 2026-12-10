#!/usr/bin/env bash
# Stesso codice di partenza del caso revisione-singola.
set -euo pipefail
exec bash "$(cd "$(dirname "$0")" && pwd)/../revisione-singola/fixture.sh"
