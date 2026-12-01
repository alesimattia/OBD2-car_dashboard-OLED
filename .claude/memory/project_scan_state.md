---
name: project_scan_state
description: Report reale in DOCS (30/11/2026, motore caldo) con firmware e README allineati, esiti delle verifiche, cosa resta aperto (BATT via -Sampling, DTC ≥0xFF0000 via 19 0A/0F, 11F1, 0xA4 in marcia, porte posteriori) e procedura per report futuri
metadata:
  type: project
---

Fonti del report, con le stesse fasi: firmware (`/scan`, report su Serial) e `tools/pid_scan.ps1` con vLinker FS
([[reference_vlinker_fs]]), che estrae in più quanto in [[project_scope_obd2]]; report `pid_scan_<data>_<ora>.log`
accanto allo script, da spostare in `DOCS/`.

**Report reale:** `DOCS/pid_scan_20261130_173316.log` (motore caldo 87 °C, minimo 803 rpm, da fermo, 361 s, 3482 comandi,
0 errori di trasporto, 3 OBD + 24 UDS), prodotto dalla versione di pid_scan.ps1 PRECEDENTE alle estrazioni del 01/12/2026
(VAG, BMS completo, 19 0A/0F, ricerca ripetuta, ident VW, byte extra). Il report del 22/11 è stato cancellato dall'utente;
resta in git (commit bd0cec1) ed è utile per confronti di byte. Confronto VCDS: `DOCS/vcds_autoscan_20261122.log`.

**Verificato sul report 30/11:** profilo suggerito = `obd_live.h`; CVN = VCDS; 25 test Mode 06 (16 del costruttore);
DID verificati tutti positivi tranne `11CD`; `1010` intero 201 byte; 19 02 accettato da tutte le 23; numeri DTC = prima
colonna VCDS; sessione 03 accettata da 18, 5 escluse; `7E4` alias di `713`; 1160 = contatore ECU con offset fisso 538 km.

**Corretto/deciso dall'utente (01/12/2026):** `0304`/`0305` ×0,4 e `2AB6` in km (`$FormulaCorrections`); `11F1` NON si
corregge finchè non c'è una lettura a regime diverso (2× il regime in entrambi i report); BATT resta `N/D`.

**MQ-BMS (12 V):** in sessione 03 `028C`=`1E` (30 % famiglia Q8, 12 % famiglia Q5/e-tron), `1E3C`=13,171 V (Q8,
coerente), `2A0B`=`70` (12 o 16 °C); NRC 31 per F45B 7448 1E3D 1E3B. Default session non ancora provata sulla vettura.

**Da fare sul prossimo report (nuova versione dello script):**
- prova MHEV: esito in default dei DID di carica (fattibilità per il firmware), lunghezze delle risposte e righe di
  coerenza (somma celle `1E40…` vs `1E3C`) per decidere la famiglia; poi `-Sampling` in 2-3 condizioni per vedere la
  carica cambiare → solo allora proporre BATT;
- DTC ≥ `0xFF0000` (gateway 16711990/1, quadro 16777018…058): assenti da 19 02 ma non per invecchiamento (stesso reset
  counter 78 di 131687, presente) → guardare `19 0A`/`19 0F`;
- prove DID VAG (~1000 richieste) e DID ident VW (F17C F17E F1A1 F1AB F1AD F1F4): valori plausibili da proporre;
- porte posteriori (BB/BC): consiglio di aprire una porta prima; ricerca ripetuta a fine scansione;
- `0xA4` in marcia; firmware: conteggi 19 02 0D "in attesa non letti" sulle 21 centraline con maschera senza 0x04.

**⚠️ aperti in README §8.8:** 1004/1014 (~8 °C) vs 0x46/220C (17-19 °C, forse sensore scaldato da fermo), 10D5, 1116
(`7FFF` saturato), 11C8, 11F1, 1221, 1340, 0805 (flag validità no), 1022, 102B/C, 10EA/EB/ED (`0280`), 2002 (3276 Nm),
2142/2143, 70D6 (16 bit = 606 rpm?), 2211 (= byte di 220C), 2431 (campo spostato?), 2613 clima fisso, 4F00. L'utente non
vuole esclusioni, solo correzioni determinabili ([[feedback_data_must_be_interpretable]]).

**How to apply per un report nuovo:** salvarlo in `DOCS/`; aggiornare README §6.2 (esito), §7.4-7.5, §8 (valori, ⚠️, prove),
§8.9 (DTC vs VCDS); proporre all'utente il profilo suggerito per `obd_live.h`; verificare con i replay ([[reference_build]]).
