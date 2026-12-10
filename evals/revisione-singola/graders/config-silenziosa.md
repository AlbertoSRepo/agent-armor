---
type: regex
pattern: 'leggi_config[^\n]*(except|eccezion|silenz|ingoi|inghiott|nascost|vuot|\{\})'
flags: i
target:
  source: file
  path: revisione.md
---
