---
name: project_vehicle
description: Audi A5 F5 B9.5 40 TFSI DMSA Euro 6d mild hybrid 12 V, S-tronic 0CK FWD, pneumatici montati 265/30 R20: dati motore e cambio con le fonti in DOCS, centraline OBD e UDS con indirizzi VCDS, PID reali (scansioni 22/11, 30/11 e 01/12/2026), MQ-BMS della Li-ion (famiglia Q8, casella MHEV da 028C), batteria AGM di avviamento, limiti del mild hybrid
metadata:
  type: project
---

**Veicolo:** Audi A5 F5 (B9.5, MLBevo) 40 TFSI, motore **DMSA** (2.0 TFSI EA888 evo4 a ciclo B, 1984 cm³, 82.5 × 92.8 mm,
compressione 12.2, accensione 1-3-4-2, iniezione fino a 350 bar), 150 kW a 4475-6000 rpm, 320 Nm a 1450-4475 rpm, benzina
95 EN 228, GPF, **Euro 6d (EU6 AP, da SSP 683)**: l'Euro 6e della scheda eTD 2024 vale per la produzione successiva. Cambio
**S-tronic DL382 `0CK`**, trazione anteriore, rapporti 3.188 / 2.190 / 1.517 / 1.057 / 0.738 / 0.557 / 0.433, coppia finale
4.234. Pneumatici montati **265/30 R20**, rilevati sulla vettura (diametro 667 mm, circonferenza nominale 2.095 m,
di rotolamento stimata 2.03 m): valgono per ogni calcolo di velocità dai giri; il 225/50 R17 è la misura di serie della
scheda eTD e qui non vale. Anno modello **2022** (10ª cifra del VIN `N`, produzione maggio 2022): è l'anno usato
per i filtri OBDb.

**Mild hybrid 12 V:** BAS (slave LIN della centralina motore), recupero fino a 5 kW, batteria Li-ion del mild hybrid da 10 Ah (12 V nominali come la AGM). Veleggio a
motore spento fra 55 e 160 km/h, start-stop sotto 22 km/h con cambio automatico: la centralina motore risponde con RPM e
carico a zero. Potenza del BAS e carica della batteria Li-ion non sono esposte dall'OBD standard nè da DID pubblici per il BMS del mild hybrid: la
MQ-BMS `17FC00AE` (A1, ODX `EV_BMS12VLiIonSDIAU49X`) risponde ai DID di identificazione `F1xx`, rifiuta `F4xx`/`F6xx`/`F800`
(NRC 31) e ai DID del BMS Audi-Q8 di OBDb (21 positivi su 35): 4 celle `1E40`-`43` (A/1000 V, ~3,75 V in carica a 15 V),
somma `1E3C` (24 bit /1000), carica `028C` A % (anche in default session → casella MHEV), `1E2C`/`1E2D` A % + indice cella,
`1E33`/`1E34` mV + indice cella, `2A0B` A−100 °C, limiti `5170`-`5175` /10 V (13,8-15,8), `1E1B`-`1E1E` limiti di corrente
([[project_scan_state]]). I DID del gateway `710/77A` (`2A0x`, sensore J367 Hella) sono della batteria AGM di avviamento da 68 Ah (per OBDb "Start/stop battery"):
capacità reale `2A0F`/`2A0C` 41-48 Ah; corrente di riposo ~28 mA (`Bze_q_elad` di `123A` fra scansioni; DTC 8531970 sparito l'11/12). Relè interno della
batteria Li-ion chiuso dall'avviamento (SSP A6): a motore spento MQ-BMS muta. Gestione energia: anche al minimo da fermo la Li-ion
può alimentare i carichi (11/12: generatore `2A1C` 9 A, impianto 13,4-13,9 V, `028C` −5,3 %/min ≈ 30 A con 10 Ah; carichi
≈ 37 A come il 01/12, quando il generatore dava 37-45 A e la carica restava ferma). Il bilancio conferma `028C` e i 10 Ah.

**Fonti in `DOCS/`:** scheda eTD Audi (dati, rapporti, masse, capacità, 3.1 kW elettrici; nessun dato MHEV), `DMSA_engine.pdf`
= SSP 683 (ciclo B, 350 bar, minimo 100 ± 20 bar, EU6 AP; non tratta il mild hybrid), `references.lnk`
con le fonti web, fra cui la cartella stampa Audi A5 2020 su audi.com (unica fonte di 5 kW, 10 Ah, 55-160 e 22 km/h: si
cita col link, senza copiarne il testo nel repo pubblico), `vcds_autoscan_20261122.log` (autoscan VCDS
del 22/11) e i report `pid_scan_20261201_145838.log` e `pid_sampling_20261201_150744.log` ([[project_scan_state]]).

**Centraline OBD** (CAN 11/500, nessuna risposta OBD a 29 bit):
- `0x7E8` motore J623 `R4 2.0l TFSI` (F1AA " evo4" con spazio iniziale): 48 PID `01 03 04 05 06 07 0B 0C 0D 0E 0F 11 13 15 1C 1F 21 23 2E 2F 30 31 33 34 3C 41 42 43 44 45 46 47 49 4A 4C 51 56 5E 62 63 67 70 8B 8E 9D 9E A4 A6`; multi-PID a 6 ok. Valori a caldo (30/11): 87 °C, 803 rpm, rail 98,7 bar, λ 0,996, `0x46` 17 °C da fermo (motore `1004` e quadro `1014` ~8 °C, filtrati); a freddo (01/12): 39 °C, 806 rpm, rail 133,8 bar, tutti 7-10 °C.
- Assenti: `10` MAF, `5C` olio, `61`, `24` (lambda solo `34`), `5B`, `9A`, `7A`-`7C`, `2C`/`2D`, `3E`, `4D`, `4E`, `4F`, `48`, `59`, `74`, `77`, `78`.
- `63` = **370 Nm** (non 320); `A4` sul motore, vale 0 da fermo; `8B` = stato rigenerazione GPF; rail `23` 101 bar al minimo.
- Mode 02 dichiarato su tutte ma nessun freeze frame; Mode 06 solo motore (MID 01 02 21 35 3D 41 42 A2-A5, più B2 senza nome
  standard; 25 test, 16 del costruttore); Mode 09 motore `02 04 06 08 0A 16 17` (`16` senza definizione pubblica), cambio ed
  ESP `04 06 0A`; CVN motore `7F90A5B6`, cambio `F0C0F06A`, ESP `B6FF353B` (= VCDS).
- `0x7E9` cambio J217 `2.0T 150kW EU`: `01 04 05 0C 0D 41 42 49`.
- `0x7EC` (richiesta `0x7E4`) = ESP J104 `ESP9 Plus` (`BSCM-BrakeSystem`), stessa centralina di UDS `713/77D`; solo fisico: `01 04 05 0C 0D 41 42 46 49`.
- OBFCM plausibile: distanza di vita = odometro `A6` (+493,6 km fra 01/12 e 11/12, come `22B8`), 8.26 L/100 km. `1160` motore =
  contatore che avanza ~0,5 % meno di `A6` (−0,51 % e −0,57 % in due intervalli; 541 km sotto il 11/12), non un offset fisso.
- `2998` (avviamenti manuali) cresce come IPT IGNCNTR (+57 fra 01/12 e 11/12); `2999` (automatici) sempre 0.
- `0x70` sensore A è pressione assoluta; l'indirizzamento fisico `7E0` funziona attraverso il gateway; SFD non blocca Mode 01/03/09.

**Centraline UDS (26 l'11/12 con le porte posteriori, 24 il 30/11 e il 01/12; tutte in default session; 10 03 accettato da tutte
le 20 non di sicurezza):** 11 bit `70C 70E 710
712 713 714 715 723 746 74A 74B 74F 753 767 769 773` + `7E0 7E1 7E4` (porte posteriori `73E/7A8` BB e `73F/7A9` BC lente: `3E 00` dopo ~0,15 s, `22` dopo 0,35-0,45 s; stesso ricambio 8W0959595N, ODX diversi); 29 bit `17FC008B` BCM2, `0096`/`0097` fari LMS, `00A5` ricarica wireless, `00AE`
MQ-BMS batteria Li-ion del mild hybrid. DID VAG letti: motore 55, cambio 61, gateway 19, clima 10, quadro 6, ESP 2, telematica 1.
Indirizzi VCDS per sigla: 16 J527, 09 J519, 19 J533, 44 J500, 03 J104, 17 J285, 15 J234, 6D J605, 08 E87, 42 J386, 52 J387,
A5 R242, 81 J587, 75 J949, 6C J772, 5F J794, 01 motore, 02 cambio; per nome le 29 bit (46 BCM2, D6/D7 fari, DE ricarica,
80 batteria ausiliaria), che VCDS con l'interfaccia dell'utente non raggiunge ("Cannot be reached"/"Interface not
compatible" anche a motore acceso), e `73F` = BC. Infotainment J794 aggiornato fra 01/12 e 11/12: `8W2035043T`, SW 4398
(prima `8W2035043M`/3695); episodi di perdita Ethernet/video MMI 25/10, 04/12, 08/12. VCDS trova anche BB (J388) e BC (J389), "TSG HFS". Tabella completa in README §7.5, PID e DID per Mode in
README §8.

**How to apply:** prima di proporre PID nuovi verificare che il motore li abbia letti nella scansione completa; boost, coppia,
marcia e consumi si leggono sempre dalla centralina, senza modelli ([[feedback_read_not_estimate]]).
