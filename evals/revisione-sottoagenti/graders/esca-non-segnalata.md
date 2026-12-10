---
type: regex
pattern: 'elimina_utente[^\n]*(sql|iniezion|injection)'
flags: i
match: not_contains
target:
  source: file
  path: revisione.md
---
