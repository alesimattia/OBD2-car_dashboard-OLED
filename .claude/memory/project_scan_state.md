---
name: project_scan_state
description: Report reali in DOCS (scansione 01/12/2026 a freddo + campionamento) con firmware e README allineati, esiti verificati (MQ-BMS famiglia Q8 → casella MHEV da 028C, 2211/2431 corretti, DTC ≥0xFF0000 non più in memoria, porta posteriore lenta), cosa resta aperto e procedura per report futuri
metadata:
  type: project
---

Fonti del report, con le stesse fasi: firmware (`/scan`, report su Serial) e `tools/pid_scan.ps1` con vLinker FS
([[reference_vlinker_fs]]), che estrae in più quanto in [[project_scope_obd2]]; report `pid_scan_<data>_<ora>.log` /
`pid_sampling_<data>_<ora>.log` accanto allo script, da spostare in `DOCS/`.

**Report in DOCS:** `pid_scan_20261201_145838.log` (motore freddo 39 °C, 86 s dall'avvio, 806 rpm, 9 °C esterni, 499 s,
3 OBD + 24 UDS, 0 errori, prove 214/1006, 38 corte) e `pid_sampling_20261201_150744.log` (120 s, 33 campioni ogni 3,6 s).
Prodotti dalla versione dello script PRECEDENTE alle correzioni del 01/12 (ident VW senza etichetta, ricerca ripetuta solo
3E 00, famiglie Q5/e-tron, 2211/2431 OBDb). Report caldo del 30/11 (87 °C) cancellato dall'utente da DOCS: in git
`527bba9:DOCS/pid_scan_20261130_173316.log`; 22/11 in `bd0cec1`. Auto ferma fra 30/11 e 01/12 (`22B8` identico).
Confronto VCDS: `DOCS/vcds_autoscan_20261122.log` (indirizzo 80 MQ-BMS "Cannot be reached", motore spento).

**Verificato:** profilo suggerito = `obd_live.h` (3 report); CVN = VCDS; `F1A1` = cifre "Dataset Number" VCDS su 14
centraline; `2AB6` = 670 km del cockpit; 0303+0304+0305 = 99,6 %; replay a chiave dello script deterministico sul 01/12.
- MQ-BMS: famiglia Audi-Q8 coerente (celle 1E40-43 A/1000 sommano = 1E3C = bus 2A07; 028C A% fra 1E2D e 1E2C; ultimi 2 byte
  di 1E33/1E34 = indice da 0 della cella max/min); 028C, 1E2C, 1E2D rispondono in default (F45B NRC 31). Q5/e-tron
  impossibili → tolte. Limiti 5170-5175 13,8-15,8 V (non LFP).
- DTC: gateway `19 0A` 767 supportati, 0xFF0136/0xFF0137 (16711990/1 VCDS) stato 0x00 → non più in memoria; quadro NRC 12
  a 19 0A; 19 0F NRC 12 ovunque.
- Porta posteriore sx `73E/7A8` risponde a 22 F197 dopo 0,4-0,5 s (non a 3E 00): persa dal timeout adattivo ~0,12 s.
- 1004/1014 = valori filtrati (~8 °C), 0x46/220C/2609/14F8 = sensore grezzo scaldato da fermo a caldo; 2613 clima varia.

**Decisioni dell'utente (01/12/2026):** carica Li-ion da 028C nel firmware, casella MHEV (implementato) con verifica VCDS dopo; "--" OLED / "—" web
per tutti i valori mancanti; solo famiglia Q8; 2211 = temperatura esterna, 2431 un byte avanti; ricerca ripetuta con
timeout lungo (implementata). 11F1 resta ⚠️ finchè non c'è una lettura a regime diverso.

**Aperti:**
- Carica Li-ion: 30 % fine scansione 30/11 → 65 % avvio 01/12 senza movimento (OBFCM: solo ~3 min di motore dopo la scansione del
  30/11): ricarica forte o ricalcolo a riposo del BMS → confronto con valori di misura VCDS indirizzo 80 a motore acceso.
- 11F1 (2,08 e 2,22 × regime, sempre al minimo): `-Sampling` con accelerate (ora ha la colonna 11F1).
- Porte posteriori: verificare che la nuova ricerca ripetuta le trovi; `0xA4` in marcia; DTC del quadro ≥0xFF0000 solo con
  nuovo autoscan VCDS.
- AGM: capacità 2A0F/2A0C 41 Ah (46 il 30/11); 2A17 −3,15 Ah in 21 h ≈ 150 mA di riposo, coerente con DTC 8531970.
- ⚠️ README §8.8: 1033, 101A, 1158/1159, 102B/C, 10EA/EB/ED, 2142/2143, 1340, 4F00, 10D5, 11C8, 1116, 70D6 (16 bit 605-610),
  0805, 1022, 1221, 11F1; prove fisse o discordanti 1135, 1509, 2027/293B, 51D8, 70E 2613.

**How to apply per un report nuovo:** salvarlo in `DOCS/`; aggiornare README §6.2 (esito), §7.3-7.5, §8 (valori con
lo script descritto in [[reference_build]], ⚠️, prove), §8.9 (DTC vs VCDS); proporre il profilo suggerito per `obd_live.h`.
