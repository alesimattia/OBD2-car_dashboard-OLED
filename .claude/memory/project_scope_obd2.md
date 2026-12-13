---
name: project_scope_obd2
description: Ambito deciso dall'utente: boot senza scansione con profilo statico, scansione completa OBD2 + UDS in sola lettura solo dal web, servizi ammessi e vietati, lettura live sul motore più la carica Li-ion dalla MQ-BMS; pid_scan.ps1 deve estrarre il massimo (sessione estesa, prove DID A5 + 24 signalset VAG, BMS Q8, 19 0A/0F, ricerca ripetuta lenta, -Sampling)
metadata:
  type: project
---

Non rifare queste discussioni: l'utente ha già deciso.

**Why:** dati solo interpretabili e firmware always-on sicuro (vedi [[feedback_data_must_be_interpretable]]).

## Boot e lettura live
- Al boot nessuna scansione nè discovery, mai: il monitor parte dal blocco "Profilo vettura" di `obd_live.h`
  (`OBD_ENGINE_PIDS`, `OBD_ENGINE_MULTI_PID`), che l'utente codifica a mano dal profilo suggerito dalla scansione completa.
- Lettura live sul motore `0x7E8`; unica eccezione, chiesta dall'utente il 01/12/2026: carica Li-ion (casella MHEV) = `22 02 8C` alla MQ-BMS
  `17FC00AE` (UDS 29 bit, default session) ogni 5 s (`obdLiveHybLiIonStep`). Dalle altre centraline solo i DTC (Mode 03 a chi
  risponde al `0101`, in fisico a quelle di `OBD_PHYSICAL_ONLY_ECUS`) e il clear DTC (Mode 04 dal pulsante o da
  `/clear-dtc`, anche in fisico alle solo-fisiche). Non estendere la lettura live ad altre centraline senza richiesta
  esplicita ([[project_scan_state]]).

## Scansione completa (firmware dal web, e `tools/pid_scan.ps1` da PC)
- Parte solo dal web (`/scan`), risultati su Serial più riepilogo per nome in `/scan`; si interrompe da web o con un click.
- Servizi ammessi nel firmware: OBD `01 02 03 06 07 09 0A`, OBD a 29 bit solo per vedere se qualcuno risponde, UDS `3E 00`,
  `22`, `19 02` (una sola richiesta con maschera `2D`, conteggi dai byte di stato, bit `20` incluso per scelta dell'utente
  dell'11/12/2026: allinea i conteggi a VCDS) e `19 01` solo come ripiego, nella sola
  default session. Il buffer da 72 byte del firmware basta finchè nessuna decodifica selezionata legge oltre il byte 72
  (`1010` del cambio risponde con 201 byte ma ne decodifica 2; fra i PID il `82` ne usa 44): da ricontrollare se cambia la
  selezione OBDb. Conteggi DTC: un bit non dichiarato nella maschera di disponibilità (`59 02 xx`) = `OBD_DTC_NOT_READ`.
  Mai Mode `04`/`08` dalla scansione, mai UDS `11 14 27 28 2E 2F 31 85` nè `10` (nemmeno `10 02`), mai il VIN (`0902`, `F190`).
- Mode 06 solo per i MID con nome standard; Mode 09 solo `04 08 0A 0B 17`; DID UDS solo identificazione con significato
  pubblico e DID VAG con decodifica OBDb selezionata da `tools/obdb_select.ps1`; brute force dei DID escluso ovunque.
- Failsafe: le centraline che non rispondono si saltano senza bloccare il resto; una risposta positiva vale solo se ripete
  l'identificatore chiesto (DID, sub-funzione, PID).

## Eccezioni solo in `tools/pid_scan.ps1` (estrazione completa per il reverse engineering, firmware invariato)
Direttiva dell'utente (01/12/2026): lo script deve recuperare il massimo delle informazioni disponibili dall'auto, sempre
in sola lettura e con decodifiche pubbliche.
- Ogni dato una volta sola: nessuna richiesta ripetuta fra sessioni, indirizzi o fasi (uniche eccezioni: DID di carica
  MQ-BMS in default e in sessione 03; ricerca ripetuta a fine scansione; `-Sampling`); Mode 01 resta su tutti i 205 PID
  della selezione, anche non dichiarati (scelta dell'utente).
- Sessione estesa `10 03` prima delle letture e `10 01` alla fine, mai su piantone `70C`, servosterzo `712`, ESP `713`/`7E4`,
  airbag `715`, leva del cambio `753` (`$DefaultSessionOnlyRequestIds`); `74F` inclusa. Rilettura in default solo dei DID
  rifiutati: sempre quelli verificati visti rispondere nelle catture OBDb, tutti se la sessione è sospetta (`F189` rifiutato,
  NRC 7F).
- Prove DID: i DID `Audi-A5` interpretabili ma non verificati per il 2022 (`dbg`, `dbgfilter`, filtro anni) o solo in
  sessione 03 (`din`) (`selection.json`) più i DID interpretabili di 24 signalset VAG OBDb (`tools/obdb/candidates/`, un
  file per signalset per il limite JSON di PS 5.1), con valori per variante e fonte, verifica, catture A5 e byte grezzi;
  varianti più lunghe della risposta = "non applicabile". Esclusi i `F4xx` già letti in Mode 01 o dalla catena `F4xx`.
  Budget prove 300 s per centralina (`$CandidateBudgetMs`), avviso oltre 360 s. Scartati dall'utente: DID VW
  `295A`/`295B`/`F15B`/`0600` su ogni centralina.
- Prova MHEV sulla MQ-BMS `17FC00AE`: i 35 DID del BMS Audi-Q8 (da `7E5`, remappati; Q5/e-tron tolti il 01/12 perchè
  incoerenti), con riga di coerenza; i DID di carica `028C F45B 1E2C 1E2D` anche in default (via `Send-ScanRequest`, così un
  NRC 7F non mette `Skip22`).
- `-Sampling <s>`: modalità separata, MQ-BMS in sessione 03 + motore `01 0C 0D 42` + gateway `2A07 2A09 2A0C 2A0B 2A1C`
  (`$SamplingVerifiedDids`), un giro ogni ≥2 s (~4 s reali), tabella `;` con intervallo medio e min/max, `10 01` finale
  anche dopo errori non fatali. `11F1` tolto il 01/12 (non segue il regime).
- Identificazione VW in più: `F17C F17E F1A1 F1AB F1AD F1F4` (nomi da VW_Flash). Mode 09 `16` in byte grezzi (definizione
  SAE J1979-DA non pubblica).
- Byte oltre la decodifica OBDb dei DID verificati in esadecimale; valori saturati dal clamp OBDb segnalati con il valore
  della formula; decimali dalla risoluzione del segnale (3-6).
- Stessa centralina su due indirizzi (firma `F187` + `F19E`, sulla vettura ESP `713` e `7E4`): letta una volta, la primaria
  VAG eredita il legame OBD e non rilegge i `F4xx`.
- DTC UDS con una sola `19 02 AF` (bit `20` incluso per i DTC che VCDS mostra con il solo stato `0x20`, bit `10`/`40`
  esclusi), numero in decimale e esadecimale e stato per nome; `19 01` solo come ripiego. Poi `19 0A` (supportati: conteggio
  e guasti non elencati) e `19 0F` (mirror). Scartati dall'utente: `19 04`/`19 06` per DTC.
- Ricerca ripetuta a fine scansione: a ogni ID ODIS muto `3E 00` (timing normale, risveglio), poi l'ID entra in
  `SlowRequestIds` (`ATAT0`+`ATSTFF`, ~1 s) e, se il `3E 00` non ha risposto, `22 F197`; durante la sonda niente `STCFCPA`
  (RegisterStnPairs falso: ~70 coppie rischierebbero il rifiuto che spegne le coppie STN), basta il first frame. Chi
  risponde a uno dei due resta lento anche se il `3E 00` è arrivato subito (le porte rispondono ai `22` dopo ~0,4 s),
  `FoundLate`, budget 300 s, F197 della sonda in cache. ~105 s di sonda + ~70 s per porta.
- Mode 06 anche con MID senza nome standard e TID del costruttore (valore, limiti, unità UASID); Mode 09 anche CVN `06`.
- Nessun limite dei buffer del firmware: risposte fino a 4095 byte, tutti i DTC OBD e i test Mode 06, testi interi. Timeout
  seriale di 3 s dall'ultimo dato ricevuto, tetto 10 s (`OBD_RESPONSE_PENDING_CAP_MS`): il `19 0A` del gateway dura ~3 s.
- Campi di identificazione di soli trattini (e spazi) = nessun valore, in firmware (`obdCopyPrintableText`) e script
  (`ConvertFrom-PrintableText`); la firma `F187`+`F19E` resta vuota, quindi niente alias fra centraline non impostate.
- Date BCD di identificazione `00 01 01`/`01 01 01` (2000/2001-01-01, anche a 4 byte con `20`) = nessun valore, come i
  trattini (scelta dell'utente dell'11/12/2026), in firmware (`obdIsPlaceholderBcdDate`) e script (`Test-PlaceholderBcdDate`).
- PID standard `F4xx` via UDS con lunghezza diversa da J1979 = non interpretabile, non contato in `stdPids` (scelta
  dell'utente dell'11/12/2026), in firmware e script.
- Anno modello per i filtri OBDb: 2022, parametro del solo generatore.
- Inclusi per scelta dell'utente quattro segnali di confine: Torque transmitting ratio, Cat OSC age factor, Oil pressure
  valve control, Piston cooling nozzles.

**How to apply:** nuove letture vanno nella scansione completa (`obd_scan.h` e `pid_scan.ps1` insieme), mai al boot; prima di
proporre un servizio verificare che non sia fra quelli vietati. Vedi [[project_obd2_vag]] e [[project_scan_state]].
