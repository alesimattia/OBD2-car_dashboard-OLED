---
name: feedback_dashboard_content
description: Nomi delle due batterie (Li-ion / batteria sistema mild hybrid vs AGM / batteria di avviamento, mai "12 V" come nome), casella MHEV = carica Li-ion da 028C, 0x42 = tensione impianto, valore mancante -- (OLED) e — (web), nessun indicatore già nel cockpit
metadata:
  type: feedback
---

- **Nomenclatura delle batterie** (decisione del 01/12/2026, ovunque: codice, testi, report, README, memorie):
  - Li-ion del mild hybrid = "Li-ion" o "batteria (sistema) mild hybrid"; centralina MQ-BMS `17FC00AE`;
  - AGM = "AGM" o "batteria di avviamento"; DID `2A0x` del gateway (sensore J367), che OBDb chiama "Start/stop
    battery": i nomi OBDb restano, il testo intorno dice AGM;
  - mai "12 V" come nome di una batteria (lo sono entrambe); "mild hybrid 12 V" resta come nome del sistema;
  - identificatori `hybLiIon*` / `OBD_HYB_LIION_*` (`hybLiIonSocPct`, `obdLiveHybLiIonStep`, JSON `hybLiIonSoc`,
    id web `d_hyb_liion`).
- Casella **MHEV** (etichetta OLED, 4 caratteri come le altre; web "LI-ION MILD HYBRID") = carica della Li-ion: DID `028C`
  della MQ-BMS. Mai la tensione `0x42` nè la carica AGM `2A0C`, che il monitor non legge.
- `0x42` = "Tensione impianto" (alimentazione della centralina motore), solo nella diagnostica web e Serial.
- Valore non disponibile (tutte le metriche): `--` sull'OLED (font `7x14B_tr` solo ASCII, niente em dash) e `—` nel web,
  anche come segnaposto iniziale; la Serial resta `N/D`.
- Niente indicatori che duplicano il quadro strumenti: rifiutato il pallino di stato del mild hybrid, perchè veleggio e
  start-stop si vedono già nel cockpit.

**Why:** scelte dell'utente del 22/11 e del 01/12/2026, per distinguere sempre le due batterie.

**How to apply:** prima di proporre un indicatore nuovo verificare che il quadro non lo mostri già; nei testi nuovi usare i
nomi sopra. La decodifica di `028C` resta da confrontare con VCDS ([[project_scan_state]]).
