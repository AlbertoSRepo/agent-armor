# Fondazione: [[Nome progetto]]

- **Stato:** in corso
- **Livello:** {{LIVELLO}}
- **Avviata il:** {{DATA}}

<!-- Questo documento si scrive con /agent-armor:fondazione prima di implementare. Contiene solo le decisioni costose da cambiare: le altre si prendono quando servono, nel brainstorming della funzionalità. Dopo l'approvazione si modifica solo con /agent-armor:fondazione rivedi <decisione>. -->

## 1. Obiettivi e criteri di successo
[[Cosa deve fare il sistema e per chi, in poche righe.]]

| Criterio | Soglia | Come si misura |
|----------|--------|----------------|
| [[es. latenza dell'analisi di un fotogramma]] | [[es. < 50 ms]] | [[es. benchmark su 1000 fotogrammi reali]] |

## 2. Vincoli
- **Hardware e ambiente:** [[dove gira, risorse disponibili]]
- **Budget e costi ricorrenti:** [[limite]]
- **Dati:** [[provenienza, volumi, privacy]]
- **Licenze e uso:** [[personale, commerciale, cliente]]
- **Tempi:** [[scadenze o nessuna]]

## 3. Mappa delle decisioni
<!-- Classe: "costosa" se cambiarla a metà sviluppo vuol dire riscrivere parti grandi (stack, modello dei dati, hosting, protocolli, dipendenze esterne principali); "reversibile" altrimenti. Le reversibili restano qui come elenco e si decidono più avanti. -->
| # | Decisione | Classe | Stato | Scelta | Documento |
|---|-----------|--------|-------|--------|-----------|
| D1 | [[es. modello di stima della posa]] | costosa | aperta | - | `decisioni/D1-[[nome]].md` |
| D2 | [[es. formato di salvataggio delle sessioni]] | reversibile | rinviata | - | - |

Stati: aperta · in ricerca · decisa · rinviata.

## 4. Architettura
<!-- Diagrammi Mermaid: GitHub e molti editor li mostrano già disegnati. Sostituisci gli esempi e tienili allineati alle decisioni. -->

### Contesto
```mermaid
flowchart LR
  %% Esempio: sostituisci con gli attori e i sistemi reali
  utente([Utente]) --> sistema[Sistema]
  sistema --> esterno[(Servizio esterno)]
```

### Componenti
```mermaid
flowchart TB
  %% Esempio: un riquadro per componente, frecce per le dipendenze
  subgraph sistema [Sistema]
    a[Componente A] --> b[Componente B]
  end
```

### Flusso critico
```mermaid
sequenceDiagram
  %% Esempio: il flusso che, se lento o sbagliato, rende inutile il sistema
  participant U as Utente
  participant A as Componente A
  U->>A: azione
  A-->>U: risposta
```

### Modello dei dati
```mermaid
erDiagram
  %% Esempio: entità principali e relazioni
  UTENTE ||--o{ SESSIONE : registra
```

## 5. Spike
<!-- Esperimenti usa e getta sulle ipotesi più rischiose, su branch spike/<nome>. Non si uniscono mai: ciò che insegnano torna qui e nel documento della decisione. -->
| Spike | Ipotesi da verificare | Criterio di successo | Tempo massimo | Esito | Branch |
|-------|----------------------|----------------------|---------------|-------|--------|
| [[nome]] | [[ipotesi]] | [[soglia]] | [[es. 2 ore]] | da fare | `spike/[[nome]]` |

## 6. Roadmap
<!-- Il primo piano è sempre lo scheletro funzionante: la versione minima che attraversa tutti i componenti dall'inizio alla fine. Ogni piano passa poi dal flusso Superpowers, rispettando le decisioni qui sopra. -->
| # | Piano | Obiettivo | Dipende da | Rischi che verifica |
|---|-------|-----------|------------|---------------------|
| 1 | scheletro-funzionante | [[percorso minimo da un capo all'altro]] | - | [[R1, R2]] |
| 2 | [[nome]] | [[obiettivo]] | 1 | [[R..]] |

## 7. Approvazione
- [ ] Tutte le decisioni costose sono "decise" o esplicitamente "rinviate" con un motivo.
- [ ] Ogni decisione costosa ha i suoi segnali d'allarme nel registro dei rischi.
- [ ] Gli spike previsti sono conclusi e il loro esito è riportato.
- [ ] La roadmap parte dallo scheletro funzionante.

Approvata da [[nome]] il [[AAAA-MM-GG]].
