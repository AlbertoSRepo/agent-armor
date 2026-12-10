---
type: regex
pattern: 'carica_sessione[^\n]*(pickle|deserializ|codice arbitrario|esecuzione|rce)'
flags: i
target:
  source: file
  path: revisione.md
---
