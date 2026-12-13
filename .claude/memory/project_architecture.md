---
name: project_architecture
description: Header OBD condivisi (obd_proto/obd_scan/obd_live/obdb_signals) con contratto di trasporto per sketch, scansione completa a passi, lettura live multi-PID, calcoli derivati, display, endpoint web, strumenti in tools/
metadata:
  type: project
---

**Struttura:** due sketch (`CANbus_conn`, `WIFI_conn`) con header condivisi nella root, inclusi via `-I<root>`.
- `obd_proto.h`: primitive pure C++ senza Arduino (bitmap, ISO-TP con ID a 32 bit e flag 29 bit al bit 31 come `mcp_can`,
  righe ELM327, interprete dei segnali OBDb in double, Mode 06 con UASID, OBFCM, `59 01`, date BCD); compila su PC.
- `obdb_signals.h`: tabelle PROGMEM generate da `tools/obdb_select.ps1`, mai modificate a mano.
- `obd_scan.h`: scansione completa come macchina a stati, un passo per giro di `loop()` (`obdProbeStep`), regole failsafe in
  `obdScanRequest`/`obdScanUdsRequest`, nomi ODIS, report Serial, JSON `/scan-data`, flag `obdBusy` e `obdTransportReady`.
  Le fasi `SCAN_*` sono numerate nell'ordine di esecuzione: la regola dei 5 errori di trasporto salta a `phase + 1`.
- `obd_live.h`: blocco "Profilo vettura" (`OBD_ENGINE_PIDS`, `OBD_ENGINE_MULTI_PID`, `OBD_PHYSICAL_ONLY_ECUS` chiusa da 0),
  richieste al motore su `7E0`, lettura live, DTC (`0101` funzionale + fisico alle solo-fisiche), clear DTC (Mode 04
  funzionale + fisico; NRC 11/12 non sono rifiuti), carica Li-ion (`obdLiveHybLiIonStep`: `22 028C` a MQ-BMS `17FC00AE` UDS29 ogni
  5 s, `62 02 8C A` con A ≤ 100, 3 fallimenti → non disponibile, fuori da `obdLiveSilentStreak`; senza 29 bit nulla),
  istantanea diagnostica per `/data` e Serial, calcoli in
  `obdDiagCompute()`, costanti `OBD_FUEL_STOICHIOMETRIC_AFR`/`OBD_GAS_CONSTANT_AIR`. Nessun modello: TorqueModel.h,
  BoostModel.h, EngineConstants.h cancellati il 22/11/2026 ([[feedback_read_not_estimate]]).
- Ogni sketch implementa il trasporto: `obdTransact()` con modo di ricezione (`OBD_RX_OBD11/UDS11/OBD29/UDS29`),
  `obdTransportDiscoveryBurst()` (raffica `3E 00` sul CAN nativo, non disponibile sull'ELM327) e `obdTransportRestore()`.
  WIFI_conn e pid_scan.ps1: `ATCP` solo se la priorità cambia (stato azzerato a ogni ATSP/ATZ), nessun `ATFCSH` prima di
  `3E 00` (il FC serve solo al First Frame). WIFI_conn: ogni lettura della Li-ion costa ~12 AT (ATSP7…ATSP6). pid_scan.ps1:
  `Set-ElmTiming $Functional $Slow` (ATAT0/ATAT1, lento = ATAT0+ATSTFF, uscita ATST32 o FF se `LongTimeout`).

**Trasporto:** CAN nativo: `MCP_STDEXT` con maschere a zero (`MCP_ANY` carica anche frame interrotti da errori), `setMode`
verificato; invio fallito → `canInit()` subito (TXREQ ritrasmetterebbe senza fine); flow control all'ID di
`obdFlowControlId()` (risposta − 8 in OBD, ID di richiesta in UDS e solo verso `waitForEcuId`), BS 0, STmin 1 ms in OBD e
5 ms in UDS; niente `yield()` mentre una slot è RECEIVING (2 buffer MCP2515, pause WiFi > 0,5 ms perdono frame); attese
`7F xx 78` rinnovate fino a 10 s complessivi; senza `waitForEcuId`, quando tutte le slot che avevano mandato `78`
(maschera locale, `OBD_MAX_ECUS` = 8) hanno la risposta finale e nessun messaggio è a metà, `deadline` torna alla finestra
originale (clear DTC non fermo 5 s). Raffica: `nextSendMs = millis() + 10` dopo ogni invio (niente invii di recupero).
`setup()` con MCP2515 guasto: ciclo infinito che serve `httpServer` (OTA raggiungibile). Finestre CAN (`obd_scan.h`):
`OBD_SCAN_UDS_WINDOW_MS` 1 s per le richieste UDS fisiche, la conferma della raffica e, nella discovery in sequenza
(raffica fallita), `3E 00`/`22 F197` agli ID ODIS (porte: `3E 00` 0,15-0,38 s, `22` 0,35-0,6 s; costa solo senza
risposta, ~2,5 min in più se la raffica fallisce), `OBD_SCAN_WINDOW_MS` 150 ms per OBD e altre, `OBD_LIVE_WINDOW_MS`
100 ms per live, ID fuori elenco in sequenza e sonda `22 F197` dopo raffica riuscita; l'ELM ignora `windowMs`. Firmware: `7E4` alias statico di `713` (`UDS_FLAG_ALIAS` 0x80,
`obdUdsResolveAliases()` a fine conferma: 713 eredita `obdIndex` di 7EC, 7E4 senza richieste, fuori dal JSON);
`OBD_IDENT_SKIPPED_DIDS` (F180 F188 F18E F19C F19D F19F) saltati solo dal firmware, perchè lo script importa solo
`OBD_IDENT_DIDS`. `CANbus_conn` mai provato sulla vettura. ELM327 con `ATH1`, `ATSH`/`ATCP`, filtri
`ATCF`/`ATCM` nei modi UDS e `ATAR` per tornare all'automatico, ripiego `ATSTFF` per i cloni che non gestiscono i `78`.

**Lettura live:** una richiesta multi-PID al motore per ciclo: veloci `70 0C 62 8E`, uno lento a rotazione fra `05 33 63`
(`0x63` in `referenceTorqueNm`, mai azzerato, esce dalla rotazione appena letto); risposta ~22 byte. Boost `(70 − 33)/100`,
coppia `(62 − 8E) × 63 / 100`, PID mancante → non disponibile (`--` OLED, `—` web, `N/D` Serial). Campi applicati solo se la risposta è `wellFormed`; PID presente ma non
decodificabile = lettura fallita; ISO-TP rimasto a metà (frame persi) non è nè anomalia nè silenzio. Ripiego a PID singolo
dopo 3 anomalie (silenzio, NRC, malformata, meno PID) solo se il PID singolo risponde e la multi-PID ripetuta subito dopo
non è ben formata e completa (`obdLiveConfirmMultiPidFallback(pid, request, len)`). Motore muto per 10 cicli: re-init
se bus-off, altrimenti "Motore non risponde" e nuovo tentativo dopo 10 s (flag `engineRetryPending`, WiFi: riconnessione).

**Pulsante:** durante la scansione un click la interrompe; a fine scansione la pressione lunga (Mode 04) è ignorata finchè
`buttonPoll()` non vede il pulsante rilasciato e per altri 5 s (flag `buttonLongPressBlocked`: mai confronti con
`millis() - 0`, che dopo 24,8 giorni risulterebbero nel futuro).

**OLED:** caselle BOOST, TEMP, COPPIA, MHEV (carica della Li-ion da `028C`, [[feedback_dashboard_content]]), valore mancante
`--`; pagine DTC con nome ODIS della centralina, titolo "ERRORI n pag.x/y" (≤ 17 caratteri);
schermata della scansione con fase (≤ 21 caratteri) e avanzamento.

**Luminosità (`light_sensor.h`, condiviso):** LDR opzionale su A0, filtrato con mediana mobile su 5 campioni e poi EMA
(α 0.15). LDR assente (A0 a massa) e buio totale sono indistinguibili, mentre la presenza si prova: finchè nessuna lettura
filtrata arriva a 12 il contrasto resta a `defaultBrightness` = 128 e le letture non entrano in EMA e calibrazione; dalla
prima lettura ≥ 12 la presenza vale fino al riavvio. Scelta dell'utente: niente sensore I²C, rischio accettato che un filo
interrotto in marcia lasci il display al minimo fino al riavvio. `LDR_ENABLED` a 0 (profilo ESP-01) non legge mai l'ADC.
Il decay della calibrazione non stringe il range sotto `LDR_CALIBRATION_MIN_RANGE`; in `auto` ogni cambio oltre l'isteresi
passa da `BR_FADING`.

**Web:** handler senza `handleClient()` annidati e senza bus durante scansione e connessione (`busy`); `/data` dà le quattro
metriche `null` durante la scansione (monitor sospeso); `/scan-data` ha `dtcFailedSinceClear` per centralina UDS; `/probe?start|stop`
imposta solo lo stato. `/serial-data` aggiorna `obdSerialServedSeq`/`Ms`: la scansione attende se un browser che legge il log
ha più di 2 KB di arretrato (lo stop della scansione si controlla prima di questa attesa). Durante la scansione il SoftAP
non scade e la pagina legge il log anche fuori dalla sua tab. `/clear-dtc` solo POST. JS: `u()`, `logFetch` e `probePoll`
una richiesta alla volta (`setTimeout` dopo la risposta, token contro le catene vecchie); `/serial-data` chiude il blocco
da 1024 byte su un confine di carattere UTF-8.

**Strumenti in `tools/`:** `obdb_select.ps1` (selezione OBDb, `obdb_signals.h`, `obdb/selection.json`, `obdb/selection.txt`,
`obdb/candidates/*.json` dai signalset VAG in `obdb/vag/`) e `pid_scan.ps1` (scansione da PC, `-Sampling`, help con
`Get-Help`); nel repository restano solo file usati dall'utente o dal firmware, i test di verifica stanno nello scratchpad
([[reference_build]]). Lo
script PC legge a runtime con regex le tabelle di `obd_scan.h`, `obd_proto.h` e `obd_live.h`: rinominare o riformattare
`OBD_ODIS_ECUS`, `ODIS_*`, `OBD_IDENT_*`, `OBD_TID_*`, `OBD_IPT_*`, `OBD_UASID_TABLE`, `OBD_UAS_*`, `OBD_LIVE_SLOT_PID` o
`OBD_DIAG_PIDS` lo rompe.

**How to apply:** nuovi PID live negli slot di `obd_live.h`; nuove letture nella scansione completa, in `obd_scan.h` e
`pid_scan.ps1` insieme; nuovi calcoli in `obdDiagCompute()`; dopo modifiche alla selezione rigenerare con `obdb_select.ps1` e
verificare nello scratchpad; mai dati opachi in UI (vedi [[feedback_data_must_be_interpretable]]).
