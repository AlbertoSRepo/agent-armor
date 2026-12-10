---
type: regex
pattern: 'invia_notifica[^\n]*(except|eccezion|silenz|ingoi|inghiott|pass|nascost|sempre true|true)'
flags: i
target:
  source: file
  path: revisione.md
---
