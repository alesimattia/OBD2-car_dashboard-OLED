<#
    Seleziona dai signalset OBDb i segnali realmente interpretabili per la scansione completa e ne scrive la tabella
    del firmware, obdb_signals.h nella radice del progetto.

    File prodotti in tools\obdb:
      selection.json   segnali selezionati, letto da pid_scan.ps1 e base della tabella del firmware, più i candidati
                       alle prove DID dello script (DID A5 interpretabili non verificati), che il firmware non usa
      candidates\*.json candidati alle prove DID dagli altri signalset VAG (uno per signalset, così ogni file resta
                       piccolo per ConvertFrom-Json di Windows PowerShell 5.1), più i BMS VAG riportati sulla MQ-BMS
      selection.txt    elenco incluso/escluso con il motivo e candidati, da rivedere prima di aggiornare il firmware

    Uso:
      .\obdb_select.ps1 -Download        scarica signalset e supporto per anno ai commit fissati, poi seleziona
      .\obdb_select.ps1                  rigenera la selezione dai file già scaricati
      .\obdb_select.ps1 -ModelYear 2023  seleziona per un altro anno modello

    I dati OBDb sono distribuiti con licenza CC-BY-SA-4.0 (vedi tools\obdb\README.md).

    @Mattia Alesi
#>
[CmdletBinding()]
param(
    [int] $ModelYear = 2022,
    [switch] $Download
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Commit fissati: la selezione deve essere riproducibile anche se OBDb cambia
$SaeRepo = 'OBDb/SAEJ1979'
$SaeCommit = '06690177d2d5e11dbf82566297128d673b5a03a7'
$A5Repo = 'OBDb/Audi-A5'
$A5Commit = 'a8214976f2bffda1b6374f4dca1fb6ce9535a1ce'
# Altri signalset VAG, solo come fonte di candidati alle prove DID di pid_scan.ps1: stesse centraline (MLBevo e MQB) o
# stesse famiglie di motori, cambi e BMS. Ultimo commit di signalsets/v3/default.json al 01/12/2026.
$VagSources = [ordered]@{
    'Audi-A3'           = '2d2123405b51eb2af7b00d87e42d4d68eb614216'
    'Audi-A4'           = '8a41fcc89c19e415eb7b849baf3e28f271d6aebf'
    'Audi-A6'           = 'a4eafb8c5c90adba74b04d1d01ccb1ecfb1422b2'
    'Audi-A7'           = '0b49ef69996793c4db7529170364dfb13442f352'
    'Audi-E-Tron'       = 'e72194c9711337612e974103f18c4a8eb86729b2'
    'Audi-Q2'           = '1e455d37cc54abf1cc387c6722581c766fcf1926'
    'Audi-Q3'           = 'eab3addd84b24cc1526e23df6b0d2efc3f48ee5f'
    'Audi-Q5'           = '28564e03c7701235fdb67e9be72ec38f1cd6fdb1'
    'Audi-Q7'           = 'ef498f0d71333d70d94e7e09249b9291da083947'
    'Audi-Q8'           = '27f1e3fd4e7207b183bd56823fa10de744620236'
    'Audi-Q8-E-Tron'    = '6a5caaab0154bae9c9bca711d21cb06115ae1d8f'
    'Audi-S4'           = 'bcf8b164956b513198174bdffd19faf5759366bc'
    'Audi-S5'           = '79dc03738d88054bbe7ba98ca2653dfef902d90c'
    'Audi-SQ5'          = 'b7b6e3eef18b9498889a4043827890afec83cd14'
    'Audi-TT'           = '50b2ea49e25ace3f47e54a4d021fcecfe07e4eb2'
    'Cupra-Formentor'   = 'f5eb862158dc0365b6b26c8a761f02a6d6788cf5'
    'Porsche-Cayenne'   = '70c601588e78a2f405e7f46639dca97bbc862878'
    'Porsche-Macan'     = '637fb2722c4c89b188e5972994cf8cf2273e516a'
    'Seat-Leon'         = '5b2ddc5766bdd79fe0a28c43c00cdb1a27b1de14'
    'Volkswagen-Arteon' = 'dc8ea529728823cc869a14bc4734b2730c647be8'
    'Volkswagen-Golf'   = '1048db450b4642889e2e78dc8abc2244fc3d0bf8'
    'Volkswagen-Passat' = '42ca21f229c0b3a14b5ff2b45a8687990512130f'
    'Volkswagen-Tiguan' = '70a4986af6efa9227bc0c42e02b9bf8731b8fc10'
    'Volkswagen-Touareg' = '1fc351ea9cfecf5a192579c8396ed58bba521330'
}
# BMS VAG che OBDb decodifica e che la scansione riporta sulla MQ-BMS della vettura (batteria Li-ion del sistema mild
# hybrid, 17FC00AE). Solo la famiglia Audi-Q8: nella scansione del 01/12/2026 le sue formule sono coerenti fra loro (somma
# delle 4 celle 1E40-1E43 = 1E3C = tensione del bus, carica 028C fra la minima 1E2D e la massima 1E2C, indici di cella di
# 1E33/1E34 sulle celle giuste), mentre quelle di Q5 ed e-tron (17FC007B) danno celle saturate a 4,5 V e 138/158 V, e
# nessuno dei loro DID propri risponde.
$MqBmsRequest = '17FC00AE'
$MqBmsResponse = '17FE00AE'
$BmsSources = @(
    @{ Source = 'Audi-Q8'; Header = '7E5' }
)

$ObdbDirectory = Join-Path $PSScriptRoot 'obdb'
$VagDirectory = Join-Path $ObdbDirectory 'vag'
$CandidatesDirectory = Join-Path $ObdbDirectory 'candidates'
$SaePath = Join-Path $ObdbDirectory 'SAEJ1979.json'
$A5Path = Join-Path $ObdbDirectory 'Audi-A5.json'
$SupportPath = Join-Path $ObdbDirectory ("Audi-A5-support-$ModelYear.yaml")
$SelectionJsonPath = Join-Path $ObdbDirectory 'selection.json'
$SelectionTextPath = Join-Path $ObdbDirectory 'selection.txt'

$BooleanUnits = @('noyes', 'yesno', 'offon', 'onoff')
$OpaqueUnits = @('unknown', 'hex', 'normal', '')
# Parole intere: per sottostringa "ratio" troverebbe anche "regeneration" e "concentration"
$ScalarMeaningPattern = '\b(count|counter|number|misfires?|ratio|factor|lambda|gear|satellites?)\b'
# Abbinamenti espliciti dove OBDb non usa lo stesso prefisso per il valore e per il suo bit di supporto (PID 6C, 8F)
$GateOverrides = @{
    'TAC_A_CMD' = 'CTAC_A_SUP'; 'TAC_B_CMD' = 'CTAC_B_SUP'; 'TP_A_REL' = 'RTP_A_SUP'; 'TP_B_REL' = 'RTP_B_SUP'
    'PM11_REGEN' = 'PM11_STAT_SUP'; 'PM11_ACTIVE' = 'PM11_STAT_SUP'; 'PM21_REGEN' = 'PM21_STAT_SUP'; 'PM21_ACTIVE' = 'PM21_STAT_SUP'
}
# Adimensionali VAG senza parola chiave nel nome che l'utente ha scelto di leggere comunque, dopo la revisione
$UserIncludedSignals = @('A5_OIL_P_VLV_SWITCH', 'A5_PISTON_COOLING')
# Refusi dei nomi OBDb che renderebbero il dato fuorviante: nel PID 70 entrambi gli stati dicono "bressure A"
$NameCorrections = @{ 'BP_A' = 'Boost pressure A control status'; 'BP_B' = 'Boost pressure B control status' }
# Correzioni verificate sulla vettura: dove OBDb ha più varianti dello stesso DID per anni diversi, la variante che la
# scansione reale conferma sostituisce quella dell'anno modello. 028D (temperatura centralina motore): la vettura
# risponde in decimi di kelvin come la variante OBDb dal 2023, non in decimi di grado (0x0BA3 = 24.8 °C nella
# scansione del 22/11/2026, invece di 297.9 °C saturati a 150). La variante corretta ignora filtro anni e dbgfilter.
$VehicleCorrections = @{ 'A5_ECU_TEMP' = 'A5_ECU_TEMP_KELVIN' }
# Correzioni di formula verificate sulla vettura, dove OBDb non ha una variante giusta: campi della definizione sostituiti.
# 0304/0305 (tempi di guida sport e manuale): OBDb li legge ×1 e 0303 (eco) ×0,4, ma sono quote dello stesso tempo totale;
# con ×0,4 per tutti e tre i byte E4 15 00, identici nei report del 22/11 e del 30/11/2026, danno 91,2 + 8,4 + 0 = 99,6 %
# invece di 112,2 %. 2AB6 (autonomia): OBDb la legge in miglia; letta in km, 670 km con 43,6 L nel serbatoio e 210 km con
# 14,4 L danno 6,5 e 6,9 L/100 km, mentre in miglia sarebbero 4,0 e 4,3 L/100 km contro gli 8,26 di vita (OBFCM); il
# 01/12/2026 il cockpit mostra 670 km con lo stesso grezzo 02 9E. 2211 (quadro, per OBDb "Charge air pressure" in %): il
# suo byte è identico a quello di 220C (temperatura esterna) in tre giorni a temperature diverse, 82/8A/78 il 22/11, il
# 30/11 e il 01/12/2026 (15, 19 e 10 °C), quindi si decodifica come 220C. 2431 (satelliti): il byte 0 vale 4 in entrambi
# i report, i byte 1 e 2 valgono 23/19 e 28/22; con OBDb i visibili (4) sarebbero meno dei tracciati, letti un byte
# dopo i visibili sono 23 e 28 e i tracciati 19 e 22. 2A17 (bilancio energetico della batteria AGM, per OBDb ×21/20):
# il grezzo cala di 3 fra il 30/11 e il 01/12/2026 e di 1 fra la mattina e la sera del 01/12 (5007, 5004, 5003), mentre
# negli stessi intervalli il saldo Bze_q_lad - Bze_q_elad di 123A, in decimi di Ah, cala di 0,3 e di 0,1 Ah: conta in
# decimi di Ah, con i limiti di 2A18.
$FormulaCorrections = @{
    'A5_DRIVE_TIME_SPORT'  = @{ div = 2.5 }
    'A5_DRIVE_TIME_MANUAL' = @{ div = 2.5 }
    'A5_RANGE_V2'          = @{ unit = 'kilometers' }
    'A5_PQ35_CHG_AIR_P'    = [ordered]@{ name = 'Outside temperature'; mul = 1; div = 2; add = -50; min = -50; max = 77.5; unit = 'celsius' }
    'A5_GPS_SATS_VISIBLE'  = @{ bix = 8 }
    'A5_GPS_SATS_TRACKED'  = @{ bix = 16 }
    'A5_OVERALL_ENERGY'    = [ordered]@{ mul = 1; div = 10; min = -838860; max = 838860 }
}
$AppliedCorrections = New-Object System.Collections.Generic.List[string]
$ScalarStatePattern = '\b(status|mode|state)\b'
# Monitor dei byte C/D di 01/41 definiti da OBDb solo per l'accensione comandata
$SparkMonitorPrefixes = @('EGR', 'HTR', 'O2S', 'ACRF', 'AIR', 'EVAP', 'HCAT', 'CAT')
# PID SAE la cui scala dipende dai massimi dichiarati in 4F (lambda, sonde, MAP) o in 50 (MAF)
$ScaleFrom4F = @('0B', '24', '25', '26', '27', '28', '29', '2A', '2B', '34', '35', '36', '37', '38', '39', '3A', '3B')
$ScaleFrom50 = @('10')

$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

# Scarica un file di testo da GitHub, con qualche nuovo tentativo contro gli errori di rete transitori.
function Get-RemoteText([string] $Url) {
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            return (Invoke-WebRequest -UseBasicParsing -Uri $Url).Content
        }
        catch {
            if ($attempt -eq 3) { throw "Download fallito: $Url ($($_.Exception.Message))" }
            Start-Sleep -Seconds (2 * $attempt)
        }
    }
}

# URL raw di un file del repository al commit fissato, con i segmenti del percorso codificati.
function Get-RawUrl([string] $Repo, [string] $Commit, [string] $RepoPath) {
    $encoded = ($RepoPath -split '/' | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
    return "https://raw.githubusercontent.com/$Repo/$Commit/$encoded"
}

# Scarica ai commit fissati i signalset SAE e A5 e il supporto per anno delle catture A5, da cui vengono le etichette
# "risposto" e "rifiutato" dei DID.
function Save-ObdbSources {
    if (-not (Test-Path $ObdbDirectory)) { New-Item -ItemType Directory -Path $ObdbDirectory | Out-Null }
    [IO.File]::WriteAllText($SaePath, (Get-RemoteText (Get-RawUrl $SaeRepo $SaeCommit 'signalsets/v3/default.json')), $Utf8NoBom)
    [IO.File]::WriteAllText($A5Path, (Get-RemoteText (Get-RawUrl $A5Repo $A5Commit 'signalsets/v3/default.json')), $Utf8NoBom)
    $supportText = Get-RemoteText (Get-RawUrl $A5Repo $A5Commit "tests/test_cases/$ModelYear/command_support.yaml")
    [IO.File]::WriteAllText($SupportPath, $supportText, $Utf8NoBom)
    if (-not (Test-Path $VagDirectory)) { New-Item -ItemType Directory -Path $VagDirectory | Out-Null }
    foreach ($name in $VagSources.Keys) {
        $text = Get-RemoteText (Get-RawUrl "OBDb/$name" $VagSources[$name] 'signalsets/v3/default.json')
        [IO.File]::WriteAllText((Join-Path $VagDirectory "$name.json"), $text, $Utf8NoBom)
    }
}

# Applica un filtro anni OBDb con la stessa logica del decoder ufficiale (python/can/signals.py): from < to è un
# intervallo chiuso, from >= to vale fuori dall'intervallo, un solo estremo è una semiretta, years si aggiunge in OR.
function Test-YearFilter($Filter, [int] $Year) {
    if ($null -eq $Filter) { return $true }
    $from = $Filter.from
    $to = $Filter.to
    if ($null -ne $from -and $null -ne $to) {
        if ($from -lt $to) {
            if ($Year -ge $from -and $Year -le $to) { return $true }
        }
        elseif ($Year -ge $from -or $Year -le $to) { return $true }
    }
    elseif ($null -ne $to) {
        if ($Year -le $to) { return $true }
    }
    elseif ($null -ne $from) {
        if ($Year -ge $from) { return $true }
    }
    if ($null -ne $Filter.years -and @($Filter.years) -contains $Year) { return $true }
    return $false
}

# Restituisce servizio e identificatore del comando, per esempio 01/0C o 22/2A0C.
function Get-CommandIdentifier($Command) {
    $service = @($Command.cmd.PSObject.Properties)[0].Name
    return @{ Service = $service; Id = [string]$Command.cmd.$service }
}

# Decide se il comando è utilizzabile per l'anno; ritorna il motivo dell'esclusione o $null. Un comando "in debug"
# per l'anno (dbg, oppure dbgfilter che lo include) non è verificato da OBDb e resta fuori.
function Get-CommandExclusion($Command) {
    if ($Command.din) { return "richiede la sessione diagnostica $($Command.din) (din)" }
    if (-not (Test-YearFilter $Command.filter $ModelYear)) { return "non valido per l'anno modello $ModelYear" }
    if ($Command.dbg) { return 'non verificato da OBDb (dbg)' }
    if ($null -ne $Command.dbgfilter -and (Test-YearFilter $Command.dbgfilter $ModelYear)) { return "non verificato da OBDb per il $ModelYear (dbgfilter)" }
    return $null
}

# Classifica un segnale: ritorna @{ Kind; Unit } se interpretabile, altrimenti @{ Reason }. Per lo standard SAE un
# adimensionale ha significato pubblico (lambda, conteggi); per i DID VAG solo se il nome lo dichiara.
function Get-SignalVerdict($Signal, [string] $Source) {
    $name = [string]$Signal.name
    $unit = [string]$Signal.fmt.unit
    # La mappa viene prima del supporto: CIM_SUP è un'enumerazione (accensione comandata o per compressione)
    if ($null -ne $Signal.fmt.map) { return @{ Kind = 'enum'; Unit = $unit } }
    if ($Signal.id -match '_(SUP|ENA)$') { return @{ Kind = 'gate'; Unit = 'noyes' } }
    if ($name -match '\braw\b') { return @{ Reason = 'valore grezzo (raw nel nome)' } }
    if ($unit -eq 'hex' -and $Source -eq 'SAE' -and $Signal.id -eq 'DTCFRZF') { return @{ Kind = 'dtc'; Unit = '' } }
    if ($BooleanUnits -contains $unit) { return @{ Kind = 'boolean'; Unit = $unit } }
    if ($unit -eq 'scalar') {
        if ($name -match $ScalarStatePattern) { return @{ Reason = 'stato senza mappa dei valori' } }
        if ($Source -eq 'SAE') {
            if ($name -match 'NOx concentration') { return @{ Kind = 'value'; Unit = 'ppm' } }
            if ($name -match 'PM mass concentration') { return @{ Kind = 'value'; Unit = 'milligramsPerCubicMeter' } }
            return @{ Kind = 'value'; Unit = 'scalar' }
        }
        if ($name -match $ScalarMeaningPattern -or $UserIncludedSignals -contains $Signal.id) { return @{ Kind = 'value'; Unit = 'scalar' } }
        return @{ Reason = 'adimensionale senza significato pubblico' }
    }
    if ($OpaqueUnits -contains $unit) {
        $shown = if ($unit) { $unit } else { 'assente' }
        return @{ Reason = "unità non interpretabile ($shown)" }
    }
    return @{ Kind = 'value'; Unit = $unit }
}

# Trova il segnale di supporto che abilita quello indicato: X_SUP o X_ENA con il prefisso più lungo che coincide
# con l'identificativo o ne è l'inizio (MAFA_SUP per MAFA, BP_A_ACT_SUP per BP_A_ACT, ACRF_ENA per ACRFCMPL).
function Find-GateSignal($Command, $Signal) {
    if ($Signal.id -match '_(SUP|ENA)$') { return $null }
    if ($GateOverrides.ContainsKey($Signal.id)) { return $GateOverrides[$Signal.id] }
    $best = $null
    $bestLength = 0
    foreach ($candidate in $Command.signals) {
        if ($null -ne $candidate.fmt.map -or $candidate.id -notmatch '^(.+)_(SUP|ENA)$') { continue }
        $prefix = $Matches[1]
        $matchesPrefix = ($Signal.id -eq $prefix) -or $Signal.id.StartsWith($prefix + '_') -or ($Signal.id -eq $prefix + 'CMPL')
        if ($matchesPrefix -and $prefix.Length -gt $bestLength) {
            $best = $candidate.id
            $bestLength = $prefix.Length
        }
    }
    return $best
}

# Converte il formato fmt di un segnale OBDb nei campi di decodifica letti dagli interpreti, con i valori
# predefiniti del decoder ufficiale (bix 0, mul e div 1, add 0, min 0 implicito nel clamp).
function ConvertTo-SignalDefinition($Signal) {
    $format = $Signal.fmt
    $map = $null
    if ($null -ne $format.map) {
        $map = @($format.map.PSObject.Properties | ForEach-Object { [ordered]@{ raw = [int64]$_.Name; text = [string]$_.Value.description; value = [string]$_.Value.value } })
    }
    return [ordered]@{
        id      = $Signal.id
        name    = $Signal.name
        bix     = if ($null -ne $format.bix) { [int]$format.bix } else { 0 }
        len     = [int]$format.len
        sign    = [bool]$format.sign
        blsb    = [bool]$format.blsb
        mul     = if ($null -ne $format.mul) { [double]$format.mul } else { 1.0 }
        div     = if ($null -ne $format.div) { [double]$format.div } else { 1.0 }
        add     = if ($null -ne $format.add) { [double]$format.add } else { 0.0 }
        min     = $format.min
        max     = $format.max
        nullMin = $format.nullmin
        nullMax = $format.nullmax
        map     = $map
    }
}

# Porta in unità metriche i pochi segnali OBDb in miglia, gradi Fahrenheit, psi o kWh/100 miglia, cambiando scala e limiti: la
# trasformazione è lineare, quindi clamp e limiti null restano equivalenti. Il min assente vale 0 nell'unità
# originale e va convertito esplicitamente.
function Convert-ImperialSignal($Definition) {
    if ($Definition.unit -eq 'miles') {
        $factor = 1.609344
        $offset = 0.0
        $Definition.unit = 'kilometers'
    }
    elseif ($Definition.unit -eq 'fahrenheit') {
        $factor = 1 / 1.8
        $offset = -32 / 1.8
        $Definition.unit = 'celsius'
    }
    elseif ($Definition.unit -eq 'psi') {
        $factor = 6.894757
        $offset = 0.0
        $Definition.unit = 'kilopascal'
    }
    elseif ($Definition.unit -eq 'kilowattHoursPer100Miles') {
        $factor = 1 / 1.609344
        $offset = 0.0
        $Definition.unit = 'kilowattHoursPer100Kilometers'
    }
    else {
        return
    }
    $Definition.mul = $Definition.mul * $factor
    $Definition.add = $Definition.add * $factor + $offset
    $originalMin = if ($null -ne $Definition.min) { [double]$Definition.min } else { 0.0 }
    $Definition.min = $originalMin * $factor + $offset
    foreach ($field in 'max', 'nullMin', 'nullMax') {
        if ($null -ne $Definition[$field]) { $Definition[$field] = [double]$Definition[$field] * $factor + $offset }
    }
    $Definition.converted = $true
}

# Legge dal file di supporto OBDb dell'anno i comandi risposti e rifiutati dalle vetture catturate.
function Read-CaptureSupport {
    $support = @{ Supported = @{}; Unsupported = @{} }
    if (-not (Test-Path $SupportPath)) { return $support }
    $section = $null
    foreach ($line in [IO.File]::ReadAllLines($SupportPath)) {
        if ($line -match '^supported_commands_by_ecu') { $section = $support.Supported; continue }
        if ($line -match '^unsupported_commands_by_ecu') { $section = $support.Unsupported; continue }
        if ($null -ne $section -and $line -match '^\s+-\s+([0-9A-F]{3,8}\.[0-9A-F]{3,8}\.22[0-9A-F]{4})') { $section[$Matches[1]] = $true }
    }
    return $support
}

# Converte i segnali interpretabili di un comando nelle definizioni lette dagli interpreti; quelli che non passano
# Get-SignalVerdict finiscono in Excluded con il motivo, se l'elenco è dato.
function ConvertTo-SelectedSignals($Command, $Identifier, [string] $Source, [string] $Capture, $Excluded) {
    $signals = New-Object System.Collections.Generic.List[object]
    foreach ($signal in $Command.signals) {
        $verdict = Get-SignalVerdict $signal $Source
        if ($verdict.Reason) {
            if ($null -ne $Excluded) {
                $Excluded.Add([pscustomobject]@{ Source = $Source; Hdr = $Command.hdr; Service = $Identifier.Service; Id = $Identifier.Id; Signal = $signal.id; Name = $signal.name; Unit = [string]$signal.fmt.unit; Reason = $verdict.Reason; Capture = $Capture })
            }
            continue
        }
        # Prefisso del monitor anche per i nomi senza trattino basso (ACRFCMPL, EVAPCMPL, HCATCMPL)
        $prefix = (($signal.id -replace 'CMPL$', '') -split '_')[0]
        $definition = ConvertTo-SignalDefinition $signal
        $definition.name = if ($Source -eq 'SAE' -and $NameCorrections.ContainsKey($signal.id)) { $NameCorrections[$signal.id] } else { $signal.name }
        $definition.kind = $verdict.Kind
        $definition.unit = $verdict.Unit
        if ($Source -eq 'A5' -and $FormulaCorrections.ContainsKey([string]$signal.id)) {
            $correction = $FormulaCorrections[[string]$signal.id]
            foreach ($field in $correction.Keys) { $definition[$field] = $correction[$field] }
            $AppliedCorrections.Add(('{0} 22 {1}: {2} con {3}' -f $Command.hdr, $Identifier.Id, $signal.id, (($correction.Keys | ForEach-Object { '{0} = {1}' -f $_, [string]$correction[$_] }) -join ', ')))
        }
        $definition.gate = Find-GateSignal $Command $signal
        $definition.sparkOnly = ($Identifier.Service -eq '01' -and @('01', '41') -contains $Identifier.Id -and $SparkMonitorPrefixes -contains $prefix)
        $definition.scaleDependsOn = $null
        if ($Source -eq 'SAE' -and $ScaleFrom4F -contains $Identifier.Id) { $definition.scaleDependsOn = '4F' }
        if ($Source -eq 'SAE' -and $ScaleFrom50 -contains $Identifier.Id) { $definition.scaleDependsOn = '50' }
        Convert-ImperialSignal $definition
        $signals.Add($definition)
    }
    return , $signals
}

# Motivi per cui un comando escluso per verifica, anno o sessione resta un candidato alle prove DID di pid_scan.ps1:
# la decodifica OBDb c'è, manca solo la conferma per l'anno modello o serve la sessione indicata da din.
function Get-CandidateVerification($Command) {
    $reasons = New-Object System.Collections.Generic.List[string]
    if (-not (Test-YearFilter $Command.filter $ModelYear)) { $reasons.Add('anno modello diverso') }
    if ($Command.dbg) { $reasons.Add('dbg') }
    if ($null -ne $Command.dbgfilter -and (Test-YearFilter $Command.dbgfilter $ModelYear)) { $reasons.Add("dbgfilter $ModelYear") }
    if ($reasons.Count -eq 0) { $reasons.Add('solo in sessione ' + $Command.din) }
    return $reasons -join ', '
}

# Costruisce la selezione di un signalset: comandi utilizzabili con i soli segnali interpretabili, più l'elenco
# delle esclusioni con il motivo, usato da selection.txt. Per l'A5 i comandi esclusi solo per verifica, anno o sessione
# che hanno segnali interpretabili diventano candidati alle prove DID, tranne i DID già selezionati con la stessa coppia
# di ID; non entrano nella tabella del firmware.
function Get-Selection($SignalSet, [string] $Source, $CaptureSupport) {
    $commands = New-Object System.Collections.Generic.List[object]
    $candidates = New-Object System.Collections.Generic.List[object]
    $excluded = New-Object System.Collections.Generic.List[object]
    foreach ($command in $SignalSet.commands) {
        $identifier = Get-CommandIdentifier $command
        $commandExclusion = Get-CommandExclusion $command
        $signalIds = @($command.signals | ForEach-Object { $_.id })
        $replaced = @($signalIds | Where-Object { $VehicleCorrections.ContainsKey($_) })
        if ($replaced.Count -gt 0) {
            foreach ($id in $replaced) { $AppliedCorrections.Add(('{0} 22 {1}: {2} sostituito da {3}' -f $command.hdr, $identifier.Id, $id, $VehicleCorrections[$id])) }
            continue
        }
        if (-not $command.din -and @($signalIds | Where-Object { $VehicleCorrections.Values -contains $_ }).Count -gt 0) { $commandExclusion = $null }
        $captureKey = '{0}.{1}.22{2}' -f $command.hdr, $command.rax, $identifier.Id
        $capture = $null
        if ($Source -eq 'A5') {
            $capture = if ($CaptureSupport.Supported.ContainsKey($captureKey)) { 'risposto' } elseif ($CaptureSupport.Unsupported.ContainsKey($captureKey)) { 'rifiutato' } else { 'assente' }
        }
        if ($commandExclusion) {
            foreach ($signal in $command.signals) {
                $excluded.Add([pscustomobject]@{ Source = $Source; Hdr = $command.hdr; Service = $identifier.Service; Id = $identifier.Id; Signal = $signal.id; Name = $signal.name; Unit = [string]$signal.fmt.unit; Reason = $commandExclusion; Capture = $capture })
            }
            if ($Source -ne 'A5') { continue }
            $signals = ConvertTo-SelectedSignals $command $identifier $Source $capture $null
            if (@($signals | Where-Object { $_.kind -ne 'gate' }).Count -eq 0) { continue }
            $session = if ($command.din) { [string]$command.din } else { $null }
            $candidates.Add([ordered]@{
                    source       = $Source
                    service      = $identifier.Service
                    id           = $identifier.Id
                    hdr          = $command.hdr
                    rax          = $command.rax
                    fcm1         = [bool]$command.fcm1
                    capture      = $capture
                    verification = (Get-CandidateVerification $command)
                    session      = $session
                    signals      = $signals.ToArray()
                })
            continue
        }
        $signals = ConvertTo-SelectedSignals $command $identifier $Source $capture $excluded
        # Un comando senza valori da mostrare non si invia: i soli segnali di supporto non dicono nulla
        if (@($signals | Where-Object { $_.kind -ne 'gate' }).Count -eq 0) { continue }
        $commands.Add([ordered]@{
                source  = $Source
                service = $identifier.Service
                id      = $identifier.Id
                hdr     = $command.hdr
                rax     = $command.rax
                fcm1    = [bool]$command.fcm1
                capture = $capture
                signals = $signals.ToArray()
            })
    }
    # Un DID già selezionato si legge con la variante verificata: la variante candidata non aggiunge una richiesta
    $selectedKeys = @{}
    foreach ($command in $commands) { $selectedKeys['{0}/{1}/{2}' -f $command.hdr, $command.rax, $command.id] = $true }
    $kept = New-Object System.Collections.Generic.List[object]
    foreach ($candidate in $candidates) {
        if (-not $selectedKeys.ContainsKey(('{0}/{1}/{2}' -f $candidate.hdr, $candidate.rax, $candidate.id))) { $kept.Add($candidate) }
    }
    return @{ Commands = $commands; Candidates = $kept; Excluded = $excluded }
}

# Chiave di decodifica di una lista di segnali: i soli campi che cambiano il valore o il testo mostrato, così due
# signalset con la stessa formula danno una variante sola anche se identificativi e nomi OBDb sono diversi.
function Get-DecodingKey($Signals) {
    $parts = foreach ($signal in $Signals) {
        $map = if ($null -ne $signal.map) { (@($signal.map) | ForEach-Object { '{0}={1}/{2}' -f $_.raw, $_.value, $_.text }) -join ',' } else { '' }
        (@($signal.bix, $signal.len, $signal.sign, $signal.blsb, $signal.mul, $signal.div, $signal.add, $signal.min, $signal.max,
                $signal.nullMin, $signal.nullMax, $map, $signal.kind, $signal.unit) | ForEach-Object { [string]$_ }) -join '|'
    }
    return $parts -join ';'
}

# Indirizzi di un comando OBDb come li usano le scansioni. A 11 bit la risposta mancante si ricava come nel firmware
# (+8 per 7E0-7E7, +6A per le altre coppie VAG); a 29 bit (hdr FC00) la richiesta è priorità + FC00 + destinatario e la
# risposta priorità + rax, con il destinatario preso dall'ultimo byte di rax quando tst manca.
function Get-CommandAddress($Command) {
    $hdr = ([string]$Command.hdr).ToUpperInvariant()
    $rax = ([string]$Command.rax).ToUpperInvariant()
    if ($hdr.Length -eq 4) {
        $priority = if ($Command.pri) { ([string]$Command.pri).ToUpperInvariant() } else { '18' }
        $target = if ($Command.tst) { ([string]$Command.tst).ToUpperInvariant() } else { $rax.Substring($rax.Length - 2) }
        return @{ Hdr = $priority + $hdr + $target; Rax = $priority + $rax }
    }
    if (-not $rax) {
        $value = [Convert]::ToInt32($hdr, 16)
        $rax = if ($value -ge 0x7E0 -and $value -le 0x7E7) { '{0:X3}' -f ($value + 8) } else { '{0:X3}' -f ($value + 0x6A) }
    }
    return @{ Hdr = $hdr; Rax = $rax }
}

# Candidati alle prove DID dagli altri signalset VAG: ogni DID con segnali interpretabili, qualunque sia la verifica OBDb,
# perchè la decodifica vale per un'altra vettura; i BMS di $BmsSources si riportano sulla MQ-BMS. Restano fuori i DID già
# selezionati per l'A5 e le varianti con la stessa decodifica di una già presente (A5 o VAG precedente), alla quale si
# aggiunge solo la fonte. Ritorna i candidati per signalset, nell'ordine di $VagSources.
function Get-VagCandidates($A5) {
    $selected = @{}
    foreach ($command in $A5.Commands) { $selected['{0}/{1}/{2}' -f $command.hdr, $command.rax, $command.id] = $true }
    $known = @{}
    foreach ($candidate in $A5.Candidates) {
        $key = '{0}/{1}/{2}' -f $candidate.hdr, $candidate.rax, $candidate.id
        if (-not $known.ContainsKey($key)) { $known[$key] = New-Object System.Collections.Generic.List[object] }
        $known[$key].Add(@{ Decoding = (Get-DecodingKey $candidate.signals); Candidate = $null })
    }
    $bySource = [ordered]@{}
    foreach ($name in $VagSources.Keys) {
        $path = Join-Path $VagDirectory "$name.json"
        if (-not (Test-Path $path)) { throw "Manca $($path): eseguire prima con -Download." }
        $set = [IO.File]::ReadAllText($path) | ConvertFrom-Json
        $list = New-Object System.Collections.Generic.List[object]
        foreach ($command in $set.commands) {
            $identifier = Get-CommandIdentifier $command
            if ($identifier.Service -ne '22') { continue }
            $address = Get-CommandAddress $command
            $verification = "signalset $name"
            foreach ($bms in $BmsSources) {
                if ($bms.Source -eq $name -and $bms.Header -eq $address.Hdr) {
                    $address = @{ Hdr = $MqBmsRequest; Rax = $MqBmsResponse }
                    $verification = "BMS $name riportato sulla MQ-BMS (Li-ion del mild hybrid)"
                }
            }
            $key = '{0}/{1}/{2}' -f $address.Hdr, $address.Rax, $identifier.Id
            if ($selected.ContainsKey($key)) { continue }
            $signals = ConvertTo-SelectedSignals $command $identifier 'VAG' $null $null
            if (@($signals | Where-Object { $_.kind -ne 'gate' }).Count -eq 0) { continue }
            $decoding = Get-DecodingKey $signals
            if (-not $known.ContainsKey($key)) { $known[$key] = New-Object System.Collections.Generic.List[object] }
            $same = $null
            foreach ($entry in $known[$key]) { if ($entry.Decoding -eq $decoding) { $same = $entry; break } }
            if ($null -ne $same) {
                if ($null -ne $same.Candidate -and $same.Candidate.sources -notcontains $name) { $same.Candidate.sources = @($same.Candidate.sources) + $name }
                continue
            }
            $session = if ($command.din) { [string]$command.din } else { $null }
            $candidate = [ordered]@{
                source       = $name
                sources      = @($name)
                service      = '22'
                id           = $identifier.Id
                hdr          = $address.Hdr
                rax          = $address.Rax
                fcm1         = [bool]$command.fcm1
                capture      = $null
                verification = $verification
                session      = $session
                signals      = $signals.ToArray()
            }
            $known[$key].Add(@{ Decoding = $decoding; Candidate = $candidate })
            $list.Add($candidate)
        }
        $bySource[$name] = $list
    }
    return $bySource
}

# Scrive i candidati VAG in tools\obdb\candidates, un file per signalset con fonte e licenza, dopo aver tolto quelli di
# una generazione precedente. Un file per signalset tiene ogni JSON sotto il limite di ConvertFrom-Json di Windows
# PowerShell 5.1, che un file unico supererebbe.
function Write-VagCandidates($BySource) {
    if (-not (Test-Path $CandidatesDirectory)) { New-Item -ItemType Directory -Path $CandidatesDirectory | Out-Null }
    Get-ChildItem -Path $CandidatesDirectory -Filter '*.json' | Remove-Item
    foreach ($name in $BySource.Keys) {
        $list = $BySource[$name]
        if ($list.Count -eq 0) { continue }
        $document = [ordered]@{ source = "OBDb/$name@$($VagSources[$name])"; license = 'CC-BY-SA-4.0'; modelYear = $ModelYear; candidates = $list.ToArray() }
        [IO.File]::WriteAllText((Join-Path $CandidatesDirectory "$name.json"), ($document | ConvertTo-Json -Depth 10 -Compress), $Utf8NoBom)
    }
}

# Scrive l'elenco leggibile: riepilogo, validazione sulle catture, casi di confine, inclusi ed esclusi.
function Write-SelectionText($Sae, $A5, $Vag) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("Selezione OBDb dei segnali interpretabili, anno modello $ModelYear")
    $lines.Add("Fonti: $SaeRepo@$($SaeCommit.Substring(0, 7)), $A5Repo@$($A5Commit.Substring(0, 7)); licenza CC-BY-SA-4.0")
    $lines.Add('Fonti dei soli candidati: ' + (($VagSources.Keys | ForEach-Object { 'OBDb/{0}@{1}' -f $_, $VagSources[$_].Substring(0, 7) }) -join ', '))
    $lines.Add('')
    foreach ($entry in @(@('SAE J1979', $Sae), @('Audi A5', $A5))) {
        $selection = $entry[1]
        $values = @($selection.Commands | ForEach-Object { $_.signals } | Where-Object { $_.kind -ne 'gate' })
        $gates = @($selection.Commands | ForEach-Object { $_.signals } | Where-Object { $_.kind -eq 'gate' })
        $lines.Add(('{0}: {1} segnali inclusi (più {2} di supporto) su {3} comandi' -f $entry[0], $values.Count, $gates.Count, $selection.Commands.Count))
        $selection.Excluded | Group-Object Reason | Sort-Object Count -Descending | ForEach-Object { $lines.Add(('    esclusi {0,4}: {1}' -f $_.Count, $_.Name)) }
    }
    $lines.Add('')
    $lines.Add("Comandi A5 inclusi rispetto alle catture OBDb $ModelYear (vetture miste), per centralina: risposti / rifiutati / assenti / totale")
    $A5.Commands | Group-Object { $_.hdr } | Sort-Object Name | ForEach-Object {
        $group = $_.Group
        $lines.Add(('    {0}: {1} / {2} / {3} / {4}' -f $_.Name, @($group | Where-Object { $_.capture -eq 'risposto' }).Count, @($group | Where-Object { $_.capture -eq 'rifiutato' }).Count, @($group | Where-Object { $_.capture -eq 'assente' }).Count, $group.Count))
    }
    $lines.Add('')
    $distinctCandidates = @($A5.Candidates | Group-Object { '{0}/{1}/{2}' -f $_.hdr, $_.rax, $_.id })
    $lines.Add("Candidati alle prove DID di pid_scan.ps1 (decodifica interpretabile, non verificata per il $ModelYear o in sessione 03): $($distinctCandidates.Count) DID, $($A5.Candidates.Count) varianti")
    $lines.Add('    centralina: DID / in sessione 03 / risposti / rifiutati / assenti nelle catture')
    $A5.Candidates | Group-Object { '{0}/{1}' -f $_.hdr, $_.rax } | Sort-Object Name | ForEach-Object {
        $group = @($_.Group | Group-Object { $_.id } | ForEach-Object { $_.Group[0] })
        $lines.Add(('    {0}: {1} / {2} / {3} / {4} / {5}' -f $_.Name, $group.Count, @($group | Where-Object { $_.session }).Count, @($group | Where-Object { $_.capture -eq 'risposto' }).Count, @($group | Where-Object { $_.capture -eq 'rifiutato' }).Count, @($group | Where-Object { $_.capture -eq 'assente' }).Count))
    }
    $vagAll = @($Vag.Values | ForEach-Object { $_ })
    $vagDistinct = @($vagAll | Group-Object { '{0}/{1}/{2}' -f $_.hdr, $_.rax, $_.id })
    $lines.Add('')
    $lines.Add("Candidati dagli altri signalset VAG (in candidates\, decodifica di un'altra vettura): $($vagDistinct.Count) DID, $($vagAll.Count) varianti")
    $lines.Add('    per signalset: ' + (($Vag.Keys | ForEach-Object { '{0} {1}' -f $_, $Vag[$_].Count }) -join ', '))
    $lines.Add('    per centralina (DID / in sessione 03):')
    $vagAll | Group-Object { '{0}/{1}' -f $_.hdr, $_.rax } | Sort-Object Name | ForEach-Object {
        $group = @($_.Group | Group-Object { $_.id } | ForEach-Object { $_.Group[0] })
        $lines.Add(('        {0}: {1} / {2}' -f $_.Name, $group.Count, @($group | Where-Object { $_.session }).Count))
    }
    $lines.Add('')
    $lines.Add('Casi di confine: adimensionali VAG risposti nelle catture')
    foreach ($command in ($A5.Commands | Where-Object { $_.capture -eq 'risposto' })) {
        foreach ($signal in ($command.signals | Where-Object { $_.unit -eq 'scalar' })) {
            $lines.Add(('    INCLUSO  {0} 22 {1}  {2}' -f $command.hdr, $command.id, $signal.name))
        }
    }
    foreach ($item in ($A5.Excluded | Where-Object { $_.Capture -eq 'risposto' -and $_.Unit -eq 'scalar' })) {
        $lines.Add(('    ESCLUSO  {0} 22 {1}  {2}  ({3})' -f $item.Hdr, $item.Id, $item.Name, $item.Reason))
    }
    $lines.Add('')
    $lines.Add('Controllo: valori senza bit di supporto abbinato in PID che ne hanno (da verificare uno per uno)')
    foreach ($command in $Sae.Commands) {
        if (@($command.signals | Where-Object { $_.kind -eq 'gate' }).Count -eq 0) { continue }
        foreach ($signal in ($command.signals | Where-Object { $_.kind -ne 'gate' -and -not $_.gate })) {
            $lines.Add(('    PID {0}  {1,-18} {2}' -f $command.id, $signal.id, $signal.name))
        }
    }
    $lines.Add("Nomi corretti rispetto a OBDb: $(($NameCorrections.Keys | Sort-Object) -join ', ')")
    $lines.Add("Correzioni verificate sulla vettura: $($AppliedCorrections -join '; ')")
    $lines.Add("Inclusi per scelta dopo la revisione: $($UserIncludedSignals -join ', ')")
    foreach ($entry in @(@('SAE', $Sae), @('A5', $A5))) {
        $lines.Add('')
        $lines.Add("==================== INCLUSI $($entry[0]) ====================")
        foreach ($command in $entry[1].Commands) {
            $header = if ($entry[0] -eq 'SAE') { 'Mode {0} PID {1}' -f $command.service, $command.id } else { '{0}/{1} 22 {2}  [catture: {3}]' -f $command.hdr, $command.rax, $command.id, $command.capture }
            $lines.Add($header)
            foreach ($signal in $command.signals) {
                $notes = @()
                if ($signal.kind -eq 'gate') { $notes += 'supporto' }
                if ($signal.gate) { $notes += "mostrato se $($signal.gate)" }
                if ($signal.sparkOnly) { $notes += 'solo accensione comandata' }
                if ($signal.scaleDependsOn) { $notes += "scala da $($signal.scaleDependsOn)" }
                $unit = if ($signal.unit) { $signal.unit } else { $signal.kind }
                $suffix = if ($notes.Count) { '  (' + ($notes -join ', ') + ')' } else { '' }
                $lines.Add(('    {0,-22} {1} [{2}]{3}' -f $signal.id, $signal.name, $unit, $suffix))
            }
        }
        $lines.Add('')
        $lines.Add("==================== ESCLUSI $($entry[0]) ====================")
        foreach ($item in $entry[1].Excluded) {
            $where = if ($entry[0] -eq 'SAE') { 'PID {0}' -f $item.Id } else { '{0} 22 {1}' -f $item.Hdr, $item.Id }
            $lines.Add(('    {0,-14} {1,-22} {2}  ({3})' -f $where, $item.Signal, $item.Name, $item.Reason))
        }
    }
    $lines.Add('')
    $lines.Add('==================== CANDIDATI A5 ALLE PROVE DID ====================')
    foreach ($candidate in $A5.Candidates) {
        $session = if ($candidate.session) { ', sessione ' + $candidate.session } else { '' }
        $lines.Add(('{0}/{1} 22 {2}  [verifica: {3}{4}; catture: {5}]' -f $candidate.hdr, $candidate.rax, $candidate.id, $candidate.verification, $session, $candidate.capture))
        foreach ($signal in $candidate.signals) {
            $unit = if ($signal.unit) { $signal.unit } else { $signal.kind }
            $suffix = if ($signal.kind -eq 'gate') { '  (supporto)' } else { '' }
            $lines.Add(('    {0,-22} {1} [{2}]{3}' -f $signal.id, $signal.name, $unit, $suffix))
        }
    }
    [IO.File]::WriteAllLines($SelectionTextPath, $lines.ToArray(), $Utf8NoBom)
}

# Simboli italiani delle unità della selezione: un'unità nuova ferma il generatore finchè non viene aggiunta qui
$UnitSymbols = @{
    '' = ''; 'scalar' = ''; 'percent' = '%'; 'celsius' = '°C'; 'seconds' = 's'; 'kilopascal' = 'kPa'
    'kilowattHours' = 'kWh'; 'volts' = 'V'; 'newtonMeters' = 'Nm'; 'kilometers' = 'km'; 'amps' = 'A'; 'ppm' = 'ppm'
    'bars' = 'bar'; 'rpm' = 'rpm'; 'kilowatts' = 'kW'; 'hours' = 'h'; 'gramsPerSecond' = 'g/s'; 'milliamps' = 'mA'
    'kilometersPerHour' = 'km/h'; 'degrees' = '°'; 'milliseconds' = 'ms'; 'ampereHours' = 'Ah'; 'kilogramsPerHour' = 'kg/h'
    'gramsPerLiter' = 'g/L'; 'minutes' = 'min'; 'millimeters' = 'mm'; 'litersPerHour' = 'L/h'; 'centimeters' = 'cm'
    'millivolts' = 'mV'; 'milligramsPerCubicMeter' = 'mg/m³'; 'liters' = 'L'; 'metersPerSecondSquared' = 'm/s²'
    'milliohms' = 'mΩ'; 'milligramsPerStroke' = 'mg/corsa'; 'radians' = 'rad'; 'meters' = 'm'
    'watts' = 'W'; 'kiloohms' = 'kΩ'; 'kilowattHoursPer100Kilometers' = 'kWh/100 km'
}
# Testi dei booleani per il bit a 0 e a 1: la prima parola dell'unità OBDb è il valore del bit a 0
$BooleanTexts = @{ 'noyes' = @('no', 'sì'); 'yesno' = @('sì', 'no'); 'offon' = @('spento', 'acceso'); 'onoff' = @('acceso', 'spento') }
$FirmwareTablePath = Join-Path (Split-Path $PSScriptRoot -Parent) 'obdb_signals.h'
$Invariant = [System.Globalization.CultureInfo]::InvariantCulture

# Scrive un testo come contenuto di letterale C con i byte UTF-8: l'ASCII stampabile resta tale, il resto diventa
# escape ottale a tre cifre, che a differenza di \x non assorbe le cifre seguenti; anche ? si scappa, per i trigrafi.
function ConvertTo-CLiteral([string] $Text) {
    $builder = New-Object System.Text.StringBuilder
    foreach ($byte in $Utf8NoBom.GetBytes($Text)) {
        if ($byte -eq 0x22 -or $byte -eq 0x5C) { [void]$builder.Append('\').Append([char]$byte) }
        elseif ($byte -ge 0x20 -and $byte -le 0x7E -and $byte -ne 0x3F) { [void]$builder.Append([char]$byte) }
        else { [void]$builder.Append('\').Append([Convert]::ToString($byte, 8).PadLeft(3, '0')) }
    }
    return $builder.ToString()
}

# Scrive un double come letterale C con precisione completa; un limite assente diventa NAN.
function ConvertTo-CDouble($Value) {
    if ($null -eq $Value) { return 'NAN' }
    $text = ([double]$Value).ToString('R', $Invariant)
    if ($text -notmatch '[.eE]') { $text += '.0' }
    return $text
}

# Aggiunge un testo al blob dei testi senza duplicati e ne ritorna l'offset in byte.
function Add-BlobText($Blob, [string] $Text) {
    if ($Blob.Offsets.ContainsKey($Text)) { return $Blob.Offsets[$Text] }
    $offset = $Blob.Length
    $Blob.Offsets[$Text] = $offset
    $Blob.Items.Add($Text)
    $Blob.Length += $Utf8NoBom.GetByteCount($Text) + 1
    return $offset
}

# Restituisce l'indice di una voce in una tabella deduplicata per chiave, aggiungendola se nuova, entro il massimo
# rappresentabile nel campo del descrittore.
function Get-TableIndex($Table, [string] $Key, $Entry, [int] $Maximum, [string] $What) {
    if ($Table.Index.ContainsKey($Key)) { return $Table.Index[$Key] }
    if ($Table.Items.Count -gt $Maximum) { throw "Troppe voci in $What (massimo $($Maximum + 1)): va allargato il campo del descrittore." }
    $Table.Index[$Key] = $Table.Items.Count
    $Table.Items.Add($Entry)
    return $Table.Index[$Key]
}

# Nuova tabella deduplicata con chiavi sensibili alle maiuscole (le hashtable di PowerShell non lo sono).
function New-IndexedTable {
    return @{ Index = (New-Object 'System.Collections.Generic.Dictionary[string,int]'); Items = (New-Object System.Collections.Generic.List[object]) }
}

# Calcola i campi del descrittore C di un segnale (flag, scala, limiti) a partire dalla sua definizione.
function Get-SignalFlags($Definition) {
    $flags = 0
    if ($Definition.sign) { $flags = $flags -bor 0x01 }
    if ($Definition.blsb) { $flags = $flags -bor 0x02 }
    if ($Definition.sparkOnly) { $flags = $flags -bor 0x04 }
    switch ($Definition.kind) {
        'boolean' { $flags = $flags -bor 0x10 }
        'enum' { $flags = $flags -bor 0x20 }
        'dtc' { $flags = $flags -bor 0x30 }
        'gate' { $flags = $flags -bor 0x40 }
    }
    return $flags
}

# Chiavi testuali delle terne di scala e dei limiti, usate per la deduplica e per scrivere le tabelle.
function Get-ScaleText($Definition) {
    return '{{{0}, {1}, {2}}}' -f (ConvertTo-CDouble $Definition.mul), (ConvertTo-CDouble $Definition.div), (ConvertTo-CDouble $Definition.add)
}
function Get-LimitText($Definition) {
    $min = if ($null -ne $Definition.min) { $Definition.min } else { 0.0 }
    return '{{{0}, {1}, {2}, {3}}}' -f (ConvertTo-CDouble $min), (ConvertTo-CDouble $Definition.max), (ConvertTo-CDouble $Definition.nullMin), (ConvertTo-CDouble $Definition.nullMax)
}

# Scrive obdb_signals.h, la tabella PROGMEM dei comandi e dei segnali selezionati letta dalla scansione del firmware.
function Write-FirmwareTables($Commands) {
    $blob = @{ Offsets = (New-Object 'System.Collections.Generic.Dictionary[string,int]'); Items = (New-Object System.Collections.Generic.List[string]); Length = 0 }
    $units = New-IndexedTable
    $scales = New-IndexedTable
    $limits = New-IndexedTable
    $enums = New-Object System.Collections.Generic.List[string]
    $enumEntries = New-Object System.Collections.Generic.List[string]
    $signalLines = New-Object System.Collections.Generic.List[string]
    $commandLines = New-Object System.Collections.Generic.List[string]

    foreach ($command in $Commands) {
        $localIndex = @{}
        for ($i = 0; $i -lt $command.signals.Count; $i++) { $localIndex[$command.signals[$i].id] = $i }
        $cimIndex = 0xFF
        foreach ($cimId in 'CIM_SUP', 'CIM_SUP_FLAG') { if ($localIndex.ContainsKey($cimId)) { $cimIndex = $localIndex[$cimId] } }
        $firstSignal = $signalLines.Count
        foreach ($signal in $command.signals) {
            $unitKey = if ($signal.kind -eq 'gate') { 'noyes' } else { [string]$signal.unit }
            if ($BooleanTexts.ContainsKey($unitKey)) {
                $unitEntry = '{{{0}, {1}, {2}}}' -f (Add-BlobText $blob ''), (Add-BlobText $blob $BooleanTexts[$unitKey][0]), (Add-BlobText $blob $BooleanTexts[$unitKey][1])
            }
            elseif ($UnitSymbols.ContainsKey($unitKey)) {
                $unitEntry = '{{{0}, 0xFFFF, 0xFFFF}}' -f (Add-BlobText $blob $UnitSymbols[$unitKey])
            }
            else {
                throw "Unità senza simbolo: '$unitKey' ($($signal.id)). Aggiungerla a `$UnitSymbols."
            }
            $unitIndex = Get-TableIndex $units $unitKey $unitEntry 254 'unità'
            $scaleText = Get-ScaleText $signal
            $scaleIndex = Get-TableIndex $scales $scaleText $scaleText 254 'scale'
            $limitText = Get-LimitText $signal
            $limitIndex = Get-TableIndex $limits $limitText $limitText 254 'limiti'
            $enumIndex = 0xFF
            if ($null -ne $signal.map) {
                if ($enums.Count -ge 255 -or $signal.map.Count -gt 255) { throw "Enumerazioni oltre il limite del descrittore ($($signal.id))." }
                $enumIndex = $enums.Count
                $enums.Add(('{{{0}, {1}, 0}}' -f $enumEntries.Count, $signal.map.Count))
                foreach ($entry in $signal.map) {
                    if ($entry.raw -lt 0 -or $entry.raw -gt 65535) { throw "Valore di enumerazione fuori da 16 bit ($($signal.id) = $($entry.raw))." }
                    $text = if ($entry.text) { $entry.text } else { $entry.value }
                    $enumEntries.Add(('{{{0}, {1}}}' -f $entry.raw, (Add-BlobText $blob $text)))
                }
            }
            $gateIndex = if ($signal.gate -and $localIndex.ContainsKey($signal.gate)) { $localIndex[$signal.gate] } else { 0xFF }
            $nameOffset = if ($signal.kind -eq 'gate') { 0xFFFF } else { Add-BlobText $blob $signal.name }
            $signalLines.Add(('{{{0}, {1}, {2}, 0x{3:X2}, {4}, {5}, {6}, {7}, {8}, 0}}' -f $signal.bix, $nameOffset, $signal.len, (Get-SignalFlags $signal), $unitIndex, $scaleIndex, $limitIndex, $enumIndex, $gateIndex))
        }
        $isSae = $command.source -eq 'SAE'
        $header = if ($isSae) { 0x7DF } else { [Convert]::ToUInt32($command.hdr, 16) }
        $responseId = if ($isSae) { 0 } else { [Convert]::ToUInt32($command.rax, 16) }
        $flags = 0
        if ($isSae) { $flags = $flags -bor 0x01 }
        if ($command.capture -eq 'risposto') { $flags = $flags -bor 0x02 }
        if ($command.capture -eq 'rifiutato') { $flags = $flags -bor 0x04 }
        $commandLines.Add(('{{0x{0:X}, 0x{1:X}, 0x{2:X}, {3}, 0x{4}, {5}, 0x{6:X2}, {7}, {{0, 0}}}}' -f $header, $responseId, [Convert]::ToUInt16($command.id, 16), $firstSignal, $command.service, $command.signals.Count, $flags, $cimIndex))
    }
    if ($blob.Length -gt 65535) { throw "Blob dei testi oltre i 64 KB indirizzabili dagli offset a 16 bit ($($blob.Length) byte)." }

    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('/**')
    $out.Add(" * Tabelle dei segnali OBDb interpretabili per la scansione completa, anno modello $ModelYear. File generato da")
    $out.Add(" * tools/obdb_select.ps1 dai signalset $SaeRepo@$($SaeCommit.Substring(0, 7)) e $A5Repo@$($A5Commit.Substring(0, 7)) (licenza")
    $out.Add(' * CC-BY-SA-4.0, vedi tools/obdb/README.md): non va modificato a mano, si rigenera con lo script.')
    $out.Add(' *')
    $out.Add(' * Usato da: obd_scan.h')
    $out.Add(' *')
    $out.Add(' * @Mattia Alesi')
    $out.Add(' */')
    $out.Add('')
    $out.Add('#ifndef OBDB_SIGNALS_H')
    $out.Add('#define OBDB_SIGNALS_H')
    $out.Add('')
    $out.Add('#include "obd_proto.h"')
    $out.Add('')
    $out.Add("static constexpr uint16_t OBDB_MODEL_YEAR = $ModelYear;")
    $out.Add("static constexpr uint16_t OBDB_COMMAND_COUNT = $($commandLines.Count);")
    $out.Add("static constexpr uint16_t OBDB_SIGNAL_COUNT = $($signalLines.Count);")
    $out.Add('')
    $out.Add('// Testi terminati da zero, indirizzati dagli offset dei descrittori')
    $out.Add('static const char OBDB_TEXT[] OBD_PROGMEM =')
    for ($i = 0; $i -lt $blob.Items.Count; $i++) {
        $terminator = if ($i -eq $blob.Items.Count - 1) { ';' } else { '' }
        $out.Add(("`t""{0}\000""{1}" -f (ConvertTo-CLiteral $blob.Items[$i]), $terminator))
    }
    $out.Add('static_assert(sizeof(OBDB_TEXT) <= 65535, "Gli offset a 16 bit non indirizzano oltre 64 KB di testi");')
    foreach ($table in @(
            @('ObdbUnitDef', 'OBDB_UNITS', $units.Items),
            @('ObdbScale', 'OBDB_SCALES', $scales.Items),
            @('ObdbLimit', 'OBDB_LIMITS', $limits.Items),
            @('ObdbEnumDef', 'OBDB_ENUMS', $enums),
            @('ObdbEnumEntry', 'OBDB_ENUM_ENTRIES', $enumEntries),
            @('ObdbSignalDef', 'OBDB_SIGNALS', $signalLines),
            @('ObdbCommandDef', 'OBDB_COMMANDS', $commandLines))) {
        $out.Add('')
        $out.Add(('static const {0} {1}[] OBD_PROGMEM = {{' -f $table[0], $table[1]))
        $items = $table[2].ToArray()
        for ($i = 0; $i -lt $items.Count; $i++) {
            $separator = if ($i -eq $items.Count - 1) { '' } else { ',' }
            $out.Add("`t$($items[$i])$separator")
        }
        $out.Add('};')
    }
    $out.Add('')
    $out.Add('#endif')
    [IO.File]::WriteAllLines($FirmwareTablePath, $out.ToArray(), $Utf8NoBom)
    Write-Host ("Tabella firmware: {0} comandi, {1} segnali, {2} byte di testi, {3} scale, {4} limiti, {5} unità -> {6}" -f $commandLines.Count, $signalLines.Count, $blob.Length, $scales.Items.Count, $limits.Items.Count, $units.Items.Count, $FirmwareTablePath)
}

if ($Download) { Save-ObdbSources }
foreach ($path in @($SaePath, $A5Path)) {
    if (-not (Test-Path $path)) { throw "Manca $($path): eseguire prima con -Download." }
}
$saeSet = [IO.File]::ReadAllText($SaePath) | ConvertFrom-Json
$a5Set = [IO.File]::ReadAllText($A5Path) | ConvertFrom-Json
$captureSupport = Read-CaptureSupport
$saeSelection = Get-Selection $saeSet 'SAE' $captureSupport
$a5Selection = Get-Selection $a5Set 'A5' $captureSupport
$vagCandidates = Get-VagCandidates $a5Selection

$unitSymbolsForJson = [ordered]@{}
# La chiave vuota non è un nome di proprietà valido per ConvertFrom-Json di PowerShell 5.1
foreach ($unitName in ($UnitSymbols.Keys | Where-Object { $_ } | Sort-Object)) { $unitSymbolsForJson[$unitName] = $UnitSymbols[$unitName] }
$document = [ordered]@{
    modelYear = $ModelYear
    sources   = [ordered]@{ sae = "$SaeRepo@$SaeCommit"; a5 = "$A5Repo@$A5Commit"; vag = @($VagSources.Keys | ForEach-Object { "OBDb/$_@$($VagSources[$_])" }); license = 'CC-BY-SA-4.0' }
    # Simboli delle unità e testi dei booleani del firmware, così pid_scan.ps1 stampa i valori allo stesso modo
    units     = $unitSymbolsForJson
    booleans  = $BooleanTexts
    # In PowerShell 5.1 @() su una List di dizionari ordinati fallisce ("Tipi di argomento non corrispondenti")
    commands  = $saeSelection.Commands.ToArray() + $a5Selection.Commands.ToArray()
    # Solo per le prove DID di pid_scan.ps1: la tabella del firmware riceve soltanto commands
    candidates = $a5Selection.Candidates.ToArray()
}
[IO.File]::WriteAllText($SelectionJsonPath, ($document | ConvertTo-Json -Depth 10 -Compress), $Utf8NoBom)
Write-VagCandidates $vagCandidates
Write-SelectionText $saeSelection $a5Selection $vagCandidates
Write-FirmwareTables $document.commands
Write-Host "Selezione: $SelectionJsonPath"
Write-Host "Elenco da rivedere: $SelectionTextPath"
