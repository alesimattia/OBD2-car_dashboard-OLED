# `obdb_select.ps1`

Genera le tabelle dei segnali che la scansione completa sa decodificare. Le usano il firmware e `pid_scan.ps1`.

## A cosa serve

Lo script parte dai signalset [OBDb](https://github.com/OBDb), le definizioni pubbliche per decodificare i PID OBD2
(`OBDb/SAEJ1979`) e i DID UDS dell'Audi A5 (`OBDb/Audi-A5`). Tiene solo i segnali realmente interpretabili per l'anno
modello scelto e scarta quelli opachi, in debug o non validi per quell'anno. I criteri sono nel README, §12.4.
Quando OBDb ha più varianti dello stesso DID per anni diversi e la scansione della vettura conferma quella di un altro
anno, la tabella `$VehicleCorrections` dello script la sostituisce: oggi `028D`, che la vettura riporta in kelvin. Quando
nessuna variante OBDb è giusta ma la vettura permette di determinare la formula, la tabella `$FormulaCorrections` ne
sostituisce i campi: oggi `0304` e `0305` (scala ×0,4 come `0303`), `2AB6` (autonomia in km invece che in miglia), `2211`
(temperatura esterna come `220C`, di cui ripete il byte), `2431` (satelliti letti un byte più avanti) e `2A17` (bilancio
energetico della batteria AGM in decimi di Ah, come il saldo di `123A`).

I DID dell'A5 esclusi solo perchè non verificati per l'anno (`dbg`, `dbgfilter`, filtro anni) o perchè chiedono la
sessione 03 (`din`), ma con segnali interpretabili, diventano **candidati alle prove DID** di `pid_scan.ps1`. Lo
diventano anche i DID interpretabili di altri 24 signalset VAG (`$VagSources`, a commit fissati): una decodifica uguale
a una già presente si fonde con quella e ne accumula la fonte, e il BMS di Audi Q8, l'unico coerente sulla vettura, si
riporta sulla MQ-BMS (`17FC00AE`). I candidati non entrano nella tabella del firmware, e un
DID già selezionato con la stessa coppia di ID non diventa candidato.

Produce questi file:

| File | Chi lo usa |
|---|---|
| `obdb_signals.h` (radice del progetto) | il firmware, compilato insieme agli sketch |
| `tools/obdb/selection.json` | `pid_scan.ps1`, che lo legge all'avvio: `commands` per le letture verificate, `candidates` per le prove DID dell'A5 |
| `tools/obdb/candidates/*.json` | `pid_scan.ps1`: candidati degli altri signalset VAG, un file per signalset perchè ognuno resti piccolo per Windows PowerShell 5.1 |
| `tools/obdb/selection.txt` | tu: elenco dei segnali inclusi ed esclusi con il motivo, più i candidati con verifica, sessione e catture |

I file sono già generati e presenti nel progetto. Non va lanciato prima di compilare il firmware nè prima di
`pid_scan.ps1`, che non lo richiama.

## Quando lanciarlo

Solo se cambia qualcosa nella selezione:

- vuoi un altro anno modello;
- hai cambiato le regole di selezione nello script, per esempio per includere un segnale escluso;
- vuoi aggiornare i dati OBDb a una versione più recente, cambiando i commit fissati in testa allo script.

## Come si usa

Da PowerShell, nella radice del progetto:

```powershell
.\tools\obdb_select.ps1                    # rigenera dai file già scaricati in tools\obdb, anno 2022
.\tools\obdb_select.ps1 -ModelYear 2023    # rigenera per un altro anno modello
.\tools\obdb_select.ps1 -Download          # riscarica i dati OBDb ai commit fissati, poi rigenera
```

Se la policy di esecuzione blocca gli script locali:
`powershell -ExecutionPolicy Bypass -File .\tools\obdb_select.ps1`.

`-Download` richiede la connessione a internet. Senza `-Download` lo script lavora offline sui file di `tools\obdb`.

Dopo l'esecuzione:

1. rileggi `tools/obdb/selection.txt` per controllare cosa è entrato e cosa no;
2. ricompila e carica il firmware;
3. `pid_scan.ps1` usa la nuova selezione da solo, al lancio successivo.

`obdb_signals.h` non va mai modificato a mano: ogni modifica si perde alla rigenerazione successiva.

## Licenza dei dati

I dati OBDb sono distribuiti con licenza CC-BY-SA-4.0: l'attribuzione è in `tools/obdb/README.md`.
