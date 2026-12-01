# Dati OBDb

I file di questa cartella derivano dal progetto [OBDb](https://github.com/OBDb), distribuito con licenza
[CC-BY-SA-4.0](https://creativecommons.org/licenses/by-sa/4.0/). La licenza consente l'adattamento sotto GPL v3,
la licenza di questo progetto; l'attribuzione resta questa pagina.

| File | Origine |
|---|---|
| `SAEJ1979.json` | `OBDb/SAEJ1979`, `signalsets/v3/default.json` al commit `06690177d2d5e11dbf82566297128d673b5a03a7` |
| `Audi-A5.json` | `OBDb/Audi-A5`, `signalsets/v3/default.json` al commit `a8214976f2bffda1b6374f4dca1fb6ce9535a1ce` |
| `Audi-A5-support-<anno>.yaml` | `OBDb/Audi-A5`, `tests/test_cases/<anno>/command_support.yaml` allo stesso commit |
| `vag/<signalset>.json` | `OBDb/<signalset>`, `signalsets/v3/default.json` ai commit di `$VagSources` in [`../obdb_select.ps1`](../obdb_select.ps1): 24 signalset VAG (Audi A3, A4, A6, A7, e-tron, Q2, Q3, Q5, Q7, Q8, Q8 e-tron, S4, S5, SQ5, TT, Cupra Formentor, Porsche Cayenne e Macan, Seat Leon, Volkswagen Arteon, Golf, Passat, Tiguan e Touareg), usati solo per i candidati alle prove DID |
| `selection.json`, `selection.txt` | selezione dei segnali interpretabili e candidati A5 alle prove DID di `pid_scan.ps1`, prodotti da [`../obdb_select.ps1`](../obdb_select.ps1) |
| `candidates/<signalset>.json` | candidati alle prove DID di `pid_scan.ps1` derivati dai signalset di `vag/`, uno per signalset, con fonte e commit; i BMS di Q8, Q5 ed e-tron riportati sulla MQ-BMS della vettura |

I file vanno rigenerati con `tools\obdb_select.ps1 -Download` quando cambiano i commit fissati nello script, e con
`tools\obdb_select.ps1` quando cambiano solo le regole di selezione.
