---
name: reference_vlinker_fs
description: Vgate vLinker FS USB per la scansione completa da PC Windows con tools\pid_scan.ps1 (README §6.2, dettagli ELM/STN in §12.6): cosa fa lo script, comandi ELM/STN usati, driver FTDI, baud, vincoli USB e seriali; il Ross-Tech HEX-V2 non è utilizzabile da script
metadata:
  type: reference
---

La scansione completa da PC Windows si fa con il **Vgate vLinker FS USB** e `tools\pid_scan.ps1` (README §6.2), Windows
PowerShell 5.1 senza dipendenze, file UTF-8 con BOM. Esegue le fasi e le regole failsafe del firmware ed estrae in più
quanto elencato in [[project_scope_obd2]] (sessione estesa, prove DID, alias, `19 02 AF`, Mode 06 e CVN, niente limiti di
buffer); si lancia a motore acceso. Legge segnali e candidati da `tools\obdb\selection.json` e tabelle dagli header del
firmware, e scrive `pid_scan_<data>_<ora>.log` nella cartella dello script anche dopo un errore o un Ctrl+C, con riepilogo,
profilo suggerito e traccia TX/RX in coda. Ogni richiesta passa da `Assert-ReadOnlyRequest`, che ammette solo i servizi di
lettura, `10 01`/`10 03` e blocca il VIN; eco obbligatoria nelle risposte positive (`Test-ScanEcho`).
Con dot-source non parte (guard finale): i test nello scratchpad lo caricano e sostituiscono `Send-ScanRequest` con un
modello delle centraline (sessioni, rifiuti, DTC), oppure `Invoke-ElmCommand`; sul Mac gira con `pwsh` 7.7 ([[reference_build]]).
In PowerShell 5.1 `Group-Object`/`Measure-Object` con un nome di proprietà non leggono le chiavi delle hashtable: si usa un
blocco `{ $_.Chiave }`; `Get-ByteSlice` restituisce l'array come oggetto unico, quindi non va messo in pipeline.

**Comandi ELM327/STN dello script:** `ATS1` e `ATH1` (riga a 29 bit in 4 token di ID), protocollo trovato con `ATSP0` e poi
fissato, gemello a 29 bit (`ATSP7` per il 6, `ATSP9` per l'8) con `ATCP`; `ATAT0` per le richieste funzionali, `ATAT1` per
le fisiche; in UDS `ATFCSH`, `ATFCSD300005`, `ATFCSM1` e, se `STI` risponde, la coppia registrata con `STCFCPA` o `STCAFCP`.
`ATCP` solo se la priorità cambia e nessun `ATFCSH` prima di `3E 00` (datasheet ELM327: CP persiste fino a AT D/WS/Z; FC
usato solo al First Frame). Buffer ELM 512 byte: con STmin 5 ms e 115200 baud le risposte lunghe non lo riempiono. Si ferma
se le righe non portano l'header. Verificati sull'auto il 30/11/2026: 26 attese `78` risolte, `ATFCSM1`, `ATAT1`, `ATSP7`,
`STCFCPA` accettato, ~0,17 s per richiesta di prova; scansione 361 s con la versione precedente, ~9 min con quella attuale.

**Adattatore**
- Bridge USB FTDI con driver VCP, spesso già presente in Windows: compare come porta COM.
- 115200 baud di fabbrica. Dal firmware 2.2.92 un'utility Vgate può cambiarlo in modo permanente, per questo lo script prova anche 38400, 230400 e 500000.
- A `ATI` risponde come ELM327 v2.3 (unità dell'utente: STN1170 v4.3.2 a `STI`, su COM3 a 115200): è un compatibile, non il chip ELM originale. Ha anche comandi proprietari `VT...`.
- Le unità prodotte prima del 7/2/2025 hanno problemi su alcune porte USB 3.0 e vanno collegate tramite un hub USB 2.0.
- La latenza FTDI di default (16 ms) rallenta le risposte ma non le altera.
- La porta COM è esclusiva: con FORScan o VCDS aperti lo script non la apre.

**Seriale**: 8N1 senza handshaking, con RTS e DTR non asseriti, perchè RTS è l'ingresso di interruzione dell'ELM327, attivo
basso. Prima del comando successivo si attende sempre il prompt `>`. Non si invia mai un CR da solo, perchè l'ELM
ripeterebbe l'ultimo comando: per interromperlo si invia uno spazio.

**Ross-Tech HEX-V2**: non è utilizzabile da script. Si presenta come dispositivo HID, senza porta COM nè set di comandi
ELM327, e non ha un driver J2534. Con il solo VCDS i PID OBD2 si leggono dal pulsante [OBD-II] o dalla Channel Map
dell'indirizzo 33.

Collegate: [[reference_endpoints]] per l'adattatore ELM327 WiFi degli sketch, [[project_vehicle]], [[project_scan_state]].
