---
name: project_scan_state
description: Report reali in DOCS (11/12/2026 riferimento della §8 + autoscan VCDS; 01/12 mattina/sera; 30/11 e 22/11 in git) con firmware e README allineati, esiti verificati (028C in scarica e bilancio 10 Ah, 18 DTC = VCDS, porte lette, 19 02 AF completo, MMI aggiornato, 1160 −0,5 %, 1004 ⚠️), cosa resta aperto e procedura per report futuri
metadata:
  type: project
---

Fonti del report, con le stesse fasi: firmware (`/scan`, report su Serial) e `tools/pid_scan.ps1` con vLinker FS
([[reference_vlinker_fs]]), che estrae in più quanto in [[project_scope_obd2]]; report `pid_scan_<data>_<ora>.log` /
`pid_sampling_<data>_<ora>.log` accanto allo script, da spostare in `DOCS/`.

**Report in DOCS:**
- 11/12/2026 (riferimento dei valori della README §8): `pid_scan_20261211_202231.log` (versione `189e1bd`, 707 s, 67 °C,
  106 s dopo una ripartenza, 3 OBD + 26 UDS), `pid_sampling_20261211_203751.log` (32 campioni, 3,8 s),
  `vcds_autoscan_20261211.log` (20:48, VIN mascherato come quello del 22/11; l'originale con VIN non è nel repo).
- 01/12 mattina `pid_scan_20261201_145838.log` (39 °C) + `pid_sampling_20261201_150744.log`; sera
  `pid_scan_20261201_175425.log` (52 °C) + `pid_sampling_20261201_180455.log`.
- 30/11 (87 °C) in git `527bba9:DOCS/pid_scan_20261130_173316.log`; 22/11 in `bd0cec1`; VCDS 22/11 `DOCS/vcds_autoscan_20261122.log`.

**Verificato (11/12, con analisi nello scratchpad: ridecodifica indipendente di >1000 valori dai byte = 0 errori;
replay di firmware e script sulla traccia):**
- traccia: solo servizi di lettura, ogni `10 03` con `10 01`, S3 mai scaduto, ripetizioni solo nelle eccezioni (+`0100`).
- porte `73E/73F` trovate dalla ricerca ripetuta e lette per intero (timeout lungo); `19 0A` gateway intero (3071 byte,
  762 stati `00` + 5 `08` = lista `19 02`); `19 02 AF` elenca anche i DTC ≥ `0xFF0000` se in memoria.
- 18 DTC = VCDS 11/12 (gateway 5, quadro 7, ESP 2 `0x20`, clima 1 B1092, infotainment 3); spariti 8531970 e 196722.
- maschere di disponibilità `59 02`: `FF` ESP/motore/cambio, `99` gateway/servosterzo/leva/MQ-BMS, `19` le altre.
- identificazioni = VCDS su 20 centraline; infotainment aggiornato fra 01/12 e 11/12 (`8W2035043M`/3695 →
  `8W2035043T`/4398); episodi MMI J794 (U1054, B13B9, U1645, U122D) 04/12 17:15 e 08/12 15:16, già 25/10.
- VCDS dell'utente non raggiunge le 29 bit (46/80/D7 "Cannot be reached", D6/DE "Interface not compatible").
- Li-ion: scansione 66 % fisso; campionamento 55→45 % in 118 s al minimo, gen `2A1C` 9 A (01/12: 37-45 A), `0x42`
  13,92→13,44 V, celle 3,56→3,43 V, AGM +1,6 A; pendenza −5,3 %/min × 10 Ah ≈ 30 A → carichi ≈ 37 A = 01/12 sera.
- `2A17` +19 grezzo = +1,9 Ah = Δ saldo `123A` (terza conferma); `2998` +57 = IPT IGNCNTR +57; `1160` −0,51 %
  rispetto a `0xA6` (offset 541,4 km, non fisso; −0,57 % fra 22 e 30/11); OBFCM +40,6 L su 493,6 km.
- firmware sulle risposte reali: multi-PID 6 PID → 23 byte ben formati (`0x70` ha 10 byte di dati), boost +0,00 bar,
  coppia 4 Nm, `028C` 66 %; buffer 72 byte basta (solo `1010` del cambio è più lungo, decodifica 2 byte).
- Mode 06: limiti VVT (MID 35) variabili fra scansioni; MID 21 TID 84 = `FFFF` al limite (⚠️).
- IUMPR vita ≥ 2,0; periodo 01-11/12 sonda a valle 6/13. LTFT al minimo 4,7→7,0 %, preaccensioni +1 cil. 1 e 4.

**Verificato in precedenza:** profilo suggerito = `obd_live.h` (4 scansioni); CVN = VCDS; `F1A1` = "Dataset Number";
MQ-BMS famiglia Q8 (celle 1E40-43 = 1E3C = bus, indici di cella in 1E2C/1E2D/1E33/1E34); `11F1` non segue il regime;
porte: `3E 00` 0,15-0,38 s, `22` 0,35-0,6 s; corrente di riposo AGM ~28 mA (30/11-01/12).

**Aperti:** `0xA4` in marcia; `1004` ⚠️ (−0,82 °C con 4 sensori a 11-12,5 °C: filtro lento o decodifica?); prima `/scan`
di `CANbus_conn` sulla vettura (porte dalla raffica, finestra live 100 ms); 30→65 % del 30/11-01/12 solo interpretato
(ricarica ~70 A × 3 min, entro `1E1B`/`1E1D`). ⚠️ README §8.8: 1033, 101A, 1158/1159, 102B/C, 10EA/EB/ED, 2142/2143,
1340, 4F00, 10D5, 11C8, 1116, 70D6, 0805, 1022, 1221, 11F1, 1004, 1189/118A, 2AB7, 2002 (`0CCC` a caldo); prove
discordanti 1135, 1509, 2027/293B, 4490, 13A0, 51D8 (Q2), 70E 2613.

**How to apply per un report nuovo:** salvarlo in `DOCS/` (log VCDS rinominato `vcds_autoscan_<data>.log` con VIN e
chilometri mascherati alla riga "VIN:" e righe "License Plate"/"Repair Order" tolte, a byte con perl: è ISO-8859 + CRLF);
aggiornare README §6.2 (esito), §7.3-7.5, §8 (valori con lo script per cella di [[reference_build]], poi a mano le celle
con commenti e la colonna "Riscontro" delle prove), §8.9 (DTC vs VCDS); proporre il profilo suggerito per `obd_live.h`.
