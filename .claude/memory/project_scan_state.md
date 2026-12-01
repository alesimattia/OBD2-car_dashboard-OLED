---
name: project_scan_state
description: Report reali in DOCS (01/12/2026 mattina a freddo e sera, scansione + campionamento) con firmware e README allineati, esiti verificati (MQ-BMS Q8 → casella MHEV da 028C, 2211/2431/2A17 corretti, porte posteriori lente, 11F1 non segue il regime), cosa resta aperto e procedura per report futuri
metadata:
  type: project
---

Fonti del report, con le stesse fasi: firmware (`/scan`, report su Serial) e `tools/pid_scan.ps1` con vLinker FS
([[reference_vlinker_fs]]), che estrae in più quanto in [[project_scope_obd2]]; report `pid_scan_<data>_<ora>.log` /
`pid_sampling_<data>_<ora>.log` accanto allo script, da spostare in `DOCS/`.

**Report in DOCS (01/12/2026):**
- mattina `pid_scan_20261201_145838.log` (39 °C, 499 s, 3 OBD + 24 UDS, prove 214/1006) + `pid_sampling_20261201_150744.log`;
  riferimento dei valori della §8 e del `19 0A` del gateway (767 supportati);
- sera `pid_scan_20261201_175425.log` (52 °C, 584 s, versione `0ceedea`) + `pid_sampling_20261201_180455.log` (30 campioni,
  4,1 s): 762 valori uguali al mattino, DTC e ⚠️ identici; porte trovate ma mute e `19 0A` troncato (difetti poi corretti).
- 30/11 (87 °C) in git `527bba9:DOCS/pid_scan_20261130_173316.log`; 22/11 in `bd0cec1`. Auto ferma dal 30/11 (`22B8` uguale).
  VCDS: `DOCS/vcds_autoscan_20261122.log`.

**Verificato:** profilo suggerito = `obd_live.h`; CVN = VCDS; `F1A1` = "Dataset Number" VCDS; `2AB6` = 670 km del cockpit;
0303+0304+0305 = 99,6 %; replay a chiave deterministico.
- MQ-BMS famiglia Audi-Q8: celle 1E40-43 sommano = 1E3C = bus; 028C fra 1E2D e 1E2C; indici di cella in 1E2C/1E2D/1E33/1E34.
- `2A17` = saldo in 0,1 Ah (Δgrezzo −3/−1 = Δ(Bze_q_lad − Bze_q_elad) di `123A` −0,3/−0,1 Ah); `2A18` = `Bze_q_elad`;
  corrente di riposo AGM ~28 mA (elad +0,6 Ah in 21 h, notte 30/11-01/12): non alta, DTC 8531970 storico.
- `2998` +1 a ogni avviamento; IPT IGNCNTR +1 al giorno; InfoType 16: 4 interi +836/+836/+796/+796 fra mattina e sera,
  compatibili con secondi di motore/minimo (solo osservazione, definizione non pubblica); OBFCM +0,29 L.
- `11F1` non segue il regime (a 800 rpm fermi 1643-2022, in accelerata 1283-1441; ingresso cambio vero = `2102`).
- Porte posteriori `73E`/`73F` (VCDS BB/BC, 8W0959595N, ODX Drive/Passe diversi): `3E 00` ~0,15 s, `22` 0,35-0,45 s.
- Mode 06: test 0x86 riscaldatore B1S1 682,3/680,7/682,5 °C vs minimo 680,1, stabile.

**Decisioni dell'utente (01/12/2026):** carica Li-ion da 028C (casella MHEV) con verifica VCDS dopo; "--" OLED / "—" web;
solo famiglia Q8; correzioni 2211, 2431, 2A17; ricerca ripetuta con sonda invariata (3E 00 + 22 F197 lento) e lettura lenta
di ogni centralina trovata; 11F1 fuori da `-Sampling`, resta ⚠️ senza esclusione; campi di soli trattini = nessun valore.

**Aperti:**
- Carica Li-ion 30 % (fine 30/11) → 65 % (avvio 01/12) senza movimento: confronto con valori di misura VCDS indirizzo 80 a
  motore acceso.
- Prossima scansione: porte lette con il timeout lungo, `19 0A` del gateway completo, nessuna riga di trattini, ~12 min.
- Prima `/scan` di `CANbus_conn` sulla vettura: porte trovate dalla raffica e lette (finestra UDS 1 s), nessuna delle 23
  centraline muta, ESP una volta sola (alias 7E4), monitor senza `--` intermittenti (finestra live 100 ms da confermare).
- `0xA4` in marcia; DTC del quadro ≥0xFF0000 solo con nuovo autoscan VCDS; AGM capacità 2A0F/2A0C ~41 Ah.
- ⚠️ README §8.8: 1033, 101A, 1158/1159, 102B/C, 10EA/EB/ED, 2142/2143, 1340, 4F00, 10D5, 11C8, 1116, 70D6, 0805, 1022,
  1221, 11F1; prove fisse o discordanti 1135, 1509, 2027/293B, 51D8, 70E 2613.

**How to apply per un report nuovo:** salvarlo in `DOCS/`; aggiornare README §6.2 (esito), §7.3-7.5, §8 (valori con
lo script descritto in [[reference_build]], ⚠️, prove), §8.9 (DTC vs VCDS); proporre il profilo suggerito per `obd_live.h`.
