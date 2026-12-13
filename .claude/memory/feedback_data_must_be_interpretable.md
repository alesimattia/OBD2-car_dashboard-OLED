---
name: feedback_data_must_be_interpretable
description: Leggere e proporre solo dati con decodifica pubblica (regole OBDb della selezione), niente valori grezzi fuori dalle prove DID di pid_scan.ps1; DTC UDS VAG come conteggi nel firmware, con numero e stato nello script; in dashboard descrizioni testuali, mai indirizzi hex
metadata:
  type: feedback
---

Si leggono e si propongono solo dati con decodifica e significato fisico da fonte pubblica e verificata: SAE J1979,
ISO 14229, signalset OBDb validati sulle catture reali. Mai byte grezzi nei report, nè valori di sensori dichiarati non
supportati.

**Why:** richiesta ripetuta dell'utente ("solo pid realmente interpretabili"), valida anche per il reverse engineering con
`pid_scan.ps1` ("non ha senso interrogare DID non interpretabili"); esclusi per questo il brute force dei DID, i DID VAG
senza decodifica pubblica e gli indirizzi dei PID in dashboard.

**Regole della selezione OBDb** (applicate da `tools/obdb_select.ps1`, firmware e `pid_scan.ps1` usano la stessa):
- il segnale ha un'unità fisica, una mappa di valori testuali o è booleano; non `unknown`, `hex`, `normal`, nè con "raw";
- uno `scalar` VAG passa solo se il nome contiene come parola intera count, counter, number, misfire, ratio, factor, lambda,
  gear o satellite, e non status, mode o state;
- il comando non richiede `din` e vale per il 2022, non in debug (`dbg` o `dbgfilter` che include il 2022);
- un valore si mostra solo se il suo bit di supporto vale sì; i monitor C/D dei PID `01`/`41` solo con accensione comandata;
- i PID con scala da `4F`/`50` si escludono se quei PID dichiarano massimi non predefiniti.
- Polarità dei booleani: la prima parola dell'unità OBDb (`noyes`, `yesno`, `offon`) è il valore del bit a 0.

**DID con valori sospetti:** la selezione non esclude DID per valori implausibili letti sulla vettura; si applicano solo
correzioni determinabili: `$VehicleCorrections` di `tools/obdb_select.ps1` per varianti OBDb esistenti (028D: variante
Kelvin, confermata da `0x0BA3` = 24.8 °C) e `$FormulaCorrections` per campi della formula quando un vincolo fisico la
determina (0304/0305 ×0,4 come 0303: tre quote dello stesso tempo devono sommare 100 %; 2AB6 in km: consumi plausibili e cockpit;
2211 = formula di 220C: stesso byte in tre giorni; 2431 un byte avanti: visibili ≥ tracciati; 2A17 in 0,1 Ah: Δgrezzo =
Δ saldo di 123A in due intervalli). 11F1 non segue il regime (campionamento del 01/12 sera): resta ⚠️, senza esclusione.
Un campo di identificazione di soli trattini è "nessun valore", come un campo vuoto; così le date BCD fittizie VW
`00 01 01`/`01 01 01` (2000/2001-01-01). Un PID `F4xx` letto via UDS con lunghezza diversa da J1979 non è interpretabile
(clima `F405`/`F40D`). Valori fisicamente impossibili di DID verificati: solo ⚠️ nel README, mai esclusi (11/12: `1004`,
`1189`/`118A`, `2AB7`, Mode 06 MID 21 TID 84 `FFFF`).
**Eccezione ai byte grezzi:** solo in `pid_scan.ps1`: prova DID MHEV, prove dei DID candidati, byte oltre la decodifica dei
DID verificati, InfoType 09 `16` e tabella di `-Sampling` ([[project_scope_obd2]]). Valori saturati dal clamp OBDb: lo
script li segnala con il valore della formula (spesso sono valori di sostituzione come `7FFF`).
**DTC UDS VAG:** formato ISO 14229-1, numero del costruttore (quello della prima colonna di VCDS), descrizione e codice SAE da
una tabella VW proprietaria: il firmware ne riporta solo i conteggi per stato, `pid_scan.ps1` anche numero e bit di stato.
**Mode 06:** nel firmware nome del monitor ed esito per i MID standard, valore e limiti per i TID `01`-`0C`; in
`pid_scan.ps1` anche MID senza nome e TID del costruttore, perchè la scala UASID è pubblica anche quando il nome del test
non lo è.

**How to apply:** prima di proporre un PID, DID o TID verificare formula, unità e significato pubblici; se è interpretabile
solo in parte dichiararlo e aspettarsi un rifiuto. In dashboard descrizioni italiane da `pid_descriptions.h` e nomi delle
centraline, mai indirizzi esadecimali. Vedi [[project_scope_obd2]].
