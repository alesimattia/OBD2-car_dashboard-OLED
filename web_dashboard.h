/**
 * Dashboard web live per OBD2 Monitor.
 *
 * Fornisce gli endpoint HTTP:
 *   /dashboard:    pagina HTML dashboard con auto-refresh 500ms
 *   /scan:         stessa pagina, aperta sulla tab "PID supportati"
 *   /data:         JSON con i valori principali e, in debug, l'istantanea diagnostica completa
 *   /scan-data:    JSON della scansione completa: adattatore, centraline OBD e UDS, PID, DTC, OBFCM
 *   /probe:        avvio (?start), interruzione (?stop) e stato della scansione completa
 *   /probe-status: avanzamento e fase della scansione completa
 *   /serial-data:  Serial monitor web, letto dalla pagina anche fuori dalla sua tab durante la scansione
 *   /debug:        toggle diagnostica seriale (?on/?off)
 *   /brightness:   stato/override luminosità OLED (?set=N | ?auto)
 *   /clear-dtc:    cancella i DTC di tutte le centraline (OBD2 Mode 04)
 *
 * Gli handler non interrogano il bus durante la scansione completa e la connessione all'adattatore
 * e non richiamano mai handleClient(), che non è rientrante. Richiede che lo .ino definisca
 * OBD_CONN_WIFI o OBD_CONN_CAN e includa obd_scan.h e obd_live.h prima di questo header.
 *
 * Usato da: WIFI_conn.ino, CANbus_conn.ino
 *
 * @since 01/04/26 Mattia Alesi
 */

#ifndef WEB_DASHBOARD_H
#define WEB_DASHBOARD_H

#include <ESP8266WebServer.h>
#include "dtc_descriptions.h"
#include "light_sensor.h"
#include "pid_descriptions.h"
#include "serial_logger.h" // per WebSerial::logReadFrom() nell'handler /serial-data
#include "obd_scan.h"
#include "obd_live.h"

// ============================================================
// HTML della dashboard (PROGMEM)
// ============================================================

static const char DASHBOARD_HTML[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="it">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>OBD2 Dashboard</title>
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{background:#111;color:#e0e0e0;font-family:'Segoe UI',-apple-system,Arial,sans-serif;padding:12px;max-width:480px;margin:0 auto}
h1{text-align:center;color:#00d4ff;font-size:1.2em;margin-bottom:4px}
.sub{text-align:center;color:#666;font-size:.75em;margin-bottom:12px}
.s{background:#1a1a2e;border-radius:8px;padding:10px 12px;margin-bottom:10px;border:1px solid #222}
.st{color:#00d4ff;font-size:.8em;font-weight:600;text-transform:uppercase;letter-spacing:1px;margin-bottom:6px;border-bottom:1px solid #222;padding-bottom:4px}
.g{display:grid;grid-template-columns:1fr 1fr;gap:4px 12px}
.i{display:flex;justify-content:space-between;align-items:baseline;padding:2px 0}
.l{color:#888;font-size:.75em}
.v{color:#fff;font-size:.9em;font-weight:600;font-variant-numeric:tabular-nums}
.mg{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.mc{background:#0f1a30;border-radius:8px;padding:8px 10px;text-align:center;border:1px solid #1a3060}
.mc .l{font-size:.7em;color:#5588bb;margin-bottom:2px}
.mc .v{font-size:1.4em;color:#00d4ff}
.mc .u{font-size:.65em;color:#5588bb;margin-left:2px}
.db{background:#2a1010;border:2px solid #cc3333;border-radius:8px;padding:10px 12px;margin-bottom:10px}
.db .st{color:#ff5555;border-bottom-color:#551111}
.di{padding:4px 0;border-bottom:1px solid #331111}
.di:last-child{border-bottom:none}
.dc{color:#ff8888;font-weight:700;font-size:.95em}
.dd{color:#cc8888;font-size:.75em}
.mil{display:inline-block;background:#cc3333;color:#fff;font-size:.7em;font-weight:700;padding:2px 8px;border-radius:4px;margin-left:8px}
.db .st{display:flex;align-items:center;gap:8px}
.db .mil{flex:0 0 auto;margin-left:0;font-size:.85em;padding:5px 10px}
.hid{display:none}
.sb{text-align:center;font-size:.65em;color:#444;margin-top:8px}
.ok{color:#4a4}.w{color:#ca4}.al{color:#f44}.mc .v.al{color:#f44}.mc .v.w{color:#ca4}
.tg{display:flex;align-items:center;justify-content:center;gap:8px;margin-bottom:12px}
.tg label{color:#888;font-size:.8em}
.sw{position:relative;width:40px;height:22px}
.sw input{opacity:0;width:0;height:0}
.sl{position:absolute;cursor:pointer;top:0;left:0;right:0;bottom:0;background:#333;border-radius:22px;transition:.3s}
.sl:before{position:absolute;content:"";height:16px;width:16px;left:3px;bottom:3px;background:#888;border-radius:50%;transition:.3s}
.sw input:checked+.sl{background:#0a5}
.sw input:checked+.sl:before{transform:translateX(18px);background:#fff}
#btnClr{flex:1;background:#1a0808;color:#ff8888;border:1px solid #cc3333;border-radius:4px;padding:7px 10px;font-size:.9em;font-weight:700;cursor:pointer;letter-spacing:.5px}
#btnClr:hover{background:#cc3333;color:#fff}
#btnClr:active{background:#881111}
#btnClr:disabled{opacity:.5;cursor:wait}
.tabs{display:flex;gap:4px;margin-bottom:14px;border-bottom:1px solid #222}
.tabBtn{flex:1;background:#1a1a2e;color:#888;border:1px solid #222;border-bottom:none;border-radius:6px 6px 0 0;padding:8px 12px;font-size:.85em;font-weight:600;cursor:pointer;font-family:inherit}
.tabBtn.act{background:#0f1a30;color:#00d4ff;border-color:#1a3060}
.tabC{display:none}
.tabC.act{display:block}
.ecu{background:#1a1a2e;border-radius:8px;padding:10px 12px;margin-bottom:12px;border:1px solid #222}
.eh{display:flex;justify-content:space-between;align-items:baseline;border-bottom:1px solid #222;padding-bottom:6px;margin-bottom:8px}
.eid{color:#00d4ff;font-size:.95em;font-weight:600;letter-spacing:1px}
.ecnt{color:#5588bb;font-size:.78em}
.pl{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:6px}
.pl span{background:#0f1a30;border:1px solid #1a3060;border-radius:4px;padding:3px 8px;font-size:.78em;color:#cfe6f5}
.pl.miss span{border-color:#604010;color:#e0c080}
.pl.xtra span{border-color:#106040;color:#90e0b0}
.lt{color:#5588bb;font-size:.72em;margin:6px 0 4px}
.empty{color:#888;font-style:italic;font-size:.85em}
.note{color:#888;font-size:.75em;margin-bottom:6px}
.note.w{color:#ca4}
.pbtn{width:100%;background:#1a2a30;color:#8eddf0;border:1px solid #1a3060;border-radius:4px;padding:7px;font-weight:600;cursor:pointer;font-family:inherit;margin-top:6px}
.pbtn:disabled{opacity:.5;cursor:wait}
.fnote{color:#666;font-size:.72em;text-align:center;margin-top:14px}
.smHdr{display:flex;justify-content:space-between;align-items:center;margin-bottom:6px}
.smBtn{background:#1a2a30;color:#8eddf0;border:1px solid #1a3060;border-radius:4px;padding:3px 10px;font-size:.72em;font-weight:600;cursor:pointer;font-family:inherit}
.smBtn:hover{background:#1a3060;color:#fff}
.smPre{background:#0a0a14;border:1px solid #222;border-radius:6px;padding:8px;height:60vh;overflow-y:auto;color:#cfe6f5;font-family:Consolas,Menlo,monospace;font-size:.78em;line-height:1.35;white-space:pre-wrap;word-break:break-all;margin:0;tab-size:4}
.smStat{color:#666;font-size:.7em;margin-top:6px;text-align:right}
.smStat.drp{color:#ca4}
</style>
</head>
<body>
<h1>OBD2 Dashboard</h1>
<p class="sub">Audi A5 F5 (B9.5) 40 TFSI</p>
<div class="tg"><label>Diagnostica Serial</label><label class="sw"><input type="checkbox" id="dbgTgl" onchange="fetch('/debug?'+(this.checked?'on':'off'))"><span class="sl"></span></label></div>
<p class="sub" id="dbgWarn" style="display:none;color:#ca4">Rallenta il refresh dei dati sul display</p>
<p class="sub" id="busyWarn" style="display:none;color:#ca4">Connessione o scansione in corso: diagnostica sospesa</p>
<div class="tabs">
<button class="tabBtn act" id="tbD" onclick="swT('d')">Dashboard</button>
<button class="tabBtn" id="tbS" onclick="swT('s')">PID supportati</button>
<button class="tabBtn" id="tbL" onclick="swT('l')">Serial monitor</button>
</div>
<div class="tabC act" id="tcD">
<div class="s"><div class="st">Dati principali</div><div class="mg">
<div class="mc"><div class="l">BOOST</div><div class="v" id="d_boost">&mdash;</div><div class="u">bar</div></div>
<div class="mc"><div class="l">TEMP</div><div class="v" id="d_cool">&mdash;</div><div class="u">&deg;C</div></div>
<div class="mc"><div class="l">COPPIA</div><div class="v" id="d_torq">&mdash;</div><div class="u">Nm</div></div>
<div class="mc"><div class="l">LI-ION MILD HYBRID</div><div class="v" id="d_hyb_liion">&mdash;</div><div class="u">%</div></div>
</div></div>
<div class="s"><div class="st">Luce ambiente</div>
<div class="g">
<div class="i"><span class="l">LDR</span><span class="v" id="d_ldr">&mdash;</span></div>
<div class="i"><span class="l">Contrasto</span><span class="v" id="d_ctr">&mdash;</span></div>
</div>
<div class="i" style="margin-top:6px"><span class="l">Modo</span><span class="v" id="d_brm">&mdash;</span></div>
<input type="range" min="0" max="255" id="brSld" oninput="brSet(this.value)" style="width:100%;margin-top:8px">
<button onclick="fetch('/brightness?auto')" style="width:100%;margin-top:6px;background:#1a2a30;color:#8eddf0;border:1px solid #1a3060;border-radius:4px;padding:6px;font-weight:600;cursor:pointer">Reset auto</button>
</div>
<div class="db hid" id="dtcBox"><div class="st">Errori DTC <span class="mil" id="milB">MIL</span><button id="btnClr" onclick="clrDtc()">CANCELLA</button></div><div id="dtcL"></div></div>
<div class="s debug" style="display:none"><div class="st">Motore</div><div class="g">
<div class="i"><span class="l">Carico</span><span class="v" id="d_load">&mdash;</span></div>
<div class="i"><span class="l">RPM</span><span class="v" id="d_rpm">&mdash;</span></div>
<div class="i"><span class="l">Press. rail</span><span class="v" id="d_rail">&mdash;</span></div>
<div class="i"><span class="l">Lambda</span><span class="v" id="d_lam">&mdash;</span></div>
<div class="i"><span class="l">Lambda cmd</span><span class="v" id="d_lamc">&mdash;</span></div>
<div class="i"><span class="l">Air/Fuel Ratio</span><span class="v" id="d_afr">&mdash;</span></div>
<div class="i"><span class="l">Temp. liq.</span><span class="v" id="d_cool2">&mdash;</span></div>
<div class="i"><span class="l">IAT</span><span class="v" id="d_iat">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Veicolo</div><div class="g">
<div class="i"><span class="l">Velocit&agrave;</span><span class="v" id="d_spd">&mdash;</span></div>
<div class="i"><span class="l">Farfalla</span><span class="v" id="d_thr">&mdash;</span></div>
<div class="i"><span class="l">Marcia</span><span class="v" id="d_gear">&mdash;</span></div>
<div class="i"><span class="l">Acceleraz.</span><span class="v" id="d_acc">&mdash;</span></div>
<div class="i"><span class="l">Pedale D</span><span class="v" id="d_pD">&mdash;</span></div>
<div class="i"><span class="l">Pedale E</span><span class="v" id="d_pE">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Consumi</div><div class="g">
<div class="i"><span class="l">Consumo</span><span class="v" id="d_fl100">&mdash;</span></div>
<div class="i"><span class="l">Portata carb.</span><span class="v" id="d_flh">&mdash;</span></div>
<div class="i"><span class="l">Cons. specifico</span><span class="v" id="d_bsfc">&mdash;</span></div>
<div class="i"><span class="l">Potenza</span><span class="v" id="d_pow">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Turbo</div><div class="g">
<div class="i"><span class="l">Boost</span><span class="v" id="d_boost2">&mdash;</span></div>
<div class="i"><span class="l">Press. boost</span><span class="v" id="d_bkpa">&mdash;</span></div>
<div class="i"><span class="l">Rapporto compr.</span><span class="v" id="d_pr">&mdash;</span></div>
<div class="i"><span class="l">Eff. intercooler</span><span class="v" id="d_ic">&mdash;</span></div>
<div class="i"><span class="l">Variaz. boost</span><span class="v" id="d_br">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Diagnostica</div><div class="g">
<div class="i"><span class="l">Tensione impianto</span><span class="v" id="d_volt">&mdash;</span></div>
<div class="i"><span class="l">Motore</span><span class="v" id="d_eng">&mdash;</span></div>
<div class="i"><span class="l">Drift pedale</span><span class="v" id="d_drift">&mdash;</span></div>
<div class="i"><span class="l">Taglio iniezione</span><span class="v" id="d_dfco">&mdash;</span></div>
<div class="i"><span class="l">&Delta; farfalla</span><span class="v" id="d_dt">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Ambiente</div><div class="g">
<div class="i"><span class="l">Temp. esterna</span><span class="v" id="d_amb">&mdash;</span></div>
<div class="i"><span class="l">Press. baro</span><span class="v" id="d_bar">&mdash;</span></div>
<div class="i"><span class="l">Altitudine</span><span class="v" id="d_alt">&mdash;</span></div>
<div class="i"><span class="l">Densit&agrave; aria</span><span class="v" id="d_ad">&mdash;</span></div>
</div></div>
<div class="s debug" style="display:none"><div class="st">Contatori</div><div class="g">
<div class="i"><span class="l">Tempo motore</span><span class="v" id="d_rt">&mdash;</span></div>
<div class="i"><span class="l">Km con MIL</span><span class="v" id="d_km">&mdash;</span></div>
<div class="i"><span class="l">Riscaldamenti</span><span class="v" id="d_st">&mdash;</span></div>
</div></div>
<div class="sb">Auto-refresh 500ms</div>
</div>
<div class="tabC" id="tcS">
<div id="scR" class="empty">Carico lo stato della scansione...</div>
<p class="fnote">Riepilogo per nome: parametri OBD2 standard (SAE J1979) letti da ogni centralina, conteggi per le centraline UDS. Valori e unit&agrave; sono nel report del Serial monitor, da salvare con "Salva log".</p>
</div>
<div class="tabC" id="tcL">
<div class="s">
<div class="smHdr"><div class="st" style="border:none;padding:0;margin:0">Serial monitor</div><div><button class="smBtn" onclick="logScrollEnd()">A fine</button> <button class="smBtn" onclick="logClr()">Pulisci</button></div></div>
<pre id="smPre" class="smPre"></pre>
<p class="smStat" id="smStat">In attesa...</p>
</div>
</div>
<script>
var TABS={d:['tcD','tbD'],s:['tcS','tbS'],l:['tcL','tbL']},prT=null,scanRun=false,KIND=['confermato','in attesa','permanente'];
function swT(w){for(var k in TABS){var c=document.getElementById(TABS[k][0]),b=document.getElementById(TABS[k][1]);if(k===w){c.classList.add('act');b.classList.add('act');}else{c.classList.remove('act');b.classList.remove('act');}}if(w==='s')loadScan();if(w==='l')logStart();else if(!scanRun)logStop();}
function esc(t){return String(t).replace(/[&<>"]/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c];});}
function list(a,cls){if(!a||a.length===0)return '';var h='<div class="pl'+(cls?' '+cls:'')+'">';a.forEach(function(p){h+='<span>'+esc(p)+'</span>';});return h+'</div>';}
function loadScan(){fetch('/scan-data').then(function(r){return r.json();}).then(renderScan).catch(function(){document.getElementById('scR').innerHTML='<p class="empty">Errore di rete.</p>';});}
function prText(p){return p.state==='running'?'In corso: '+p.phase+', '+p.percent+'% ('+p.seconds+' s)':p.state==='done'?(p.stopped?'Interrotta dopo ':'Completata in ')+p.seconds+' s':'Nessuna scansione eseguita';}
function udsDtc(u){return u.dtcConfirmed<0?'DTC non letti':'DTC '+u.dtcConfirmed+' confermati, '+(u.dtcPending<0?'?':u.dtcPending)+' in attesa'+(u.dtcFailedSinceClear>0?', '+u.dtcFailedSinceClear+' falliti dalla cancellazione':'');}
function renderScan(d){var h='',p=d.probe||{},a=d.adapter||{},ecus=d.ecus||[],uds=d.uds||[],run=p.state==='running';
h+='<div class="s"><div class="st">Scansione completa</div><p class="note">Legge in sola lettura tutte le centraline OBD2 e UDS: PID standard, freeze frame, monitor, informazioni veicolo, DTC e i dati VAG con decodifica pubblica. Dura circa 1-2 minuti su CAN e 6-8 su WiFi.</p><p class="note w">Quadro acceso e auto ferma. Il report va nel Serial monitor, raccolto anche fuori dalla sua tab finch&egrave; la pagina resta aperta.</p><p class="note" id="prSt">'+esc(prText(p))+'</p><button class="pbtn" id="prBtn" onclick="probeStart()"'+(run?' disabled':'')+'>Avvia scansione completa</button><button class="pbtn" id="prStop" onclick="probeStop()"'+(run?'':' disabled')+'>Interrompi</button><button class="pbtn" onclick="logSave()">Salva log</button></div>';
if(p.state==='idle'){document.getElementById('scR').innerHTML=h;return;}
if(!a.headers)h+='<p class="note w">Adattatore senza header CAN: '+(a.physical?'centraline OBD2 interrogate una alla volta':'una sola centralina OBD2')+', nessuna centralina UDS.</p>';
else if(!a.physical)h+='<p class="note w">Adattatore senza indirizzamento fisico: solo richieste funzionali, nessuna centralina UDS.</p>';
if(!a.flowControl)h+='<p class="note w">Flow control verso le centraline UDS non disponibile: letture su pi&ugrave; frame saltate.</p>';
if(!a.pending78)h+='<p class="note w">L\'adattatore non gestisce le attese delle centraline: letture UDS con timeout esteso.</p>';
if(!a.can29)h+='<p class="note">CAN a 29 bit non disponibile sull\'adattatore.</p>';
if(d.engine)h+='<div class="s"><div class="st">Profilo suggerito</div><p class="note">Lettura '+(d.engine.multiPid?'multi-PID':'a PID singolo')+(d.engine.refTorque>0?' &middot; coppia di riferimento letta '+d.engine.refTorque+' Nm':'')+' &middot; blocco da copiare in obd_live.h a fine report</p></div>';
if(d.obfcm){var o=d.obfcm;h+='<div class="s"><div class="st">Consumo reale di vita (OBFCM)</div><p class="note">'+o.km.toFixed(1)+' km &middot; '+o.liters.toFixed(1)+' L &middot; media '+o.avg.toFixed(2)+' L/100 km</p></div>';}
h+='<div class="lt">Centraline OBD2 ('+ecus.length+')</div>';
if(!ecus.length)h+='<p class="empty">'+(run?'Ricerca in corso...':'Nessuna centralina OBD2 ha risposto.')+'</p>';
ecus.forEach(function(e,i){h+='<div class="ecu"><div class="eh"><span class="eid">'+esc(e.name)+(e.detail?' <span class="ecnt">'+esc(e.detail)+'</span>':'')+'</span><span class="ecnt">'+e.pids.length+' PID'+(e.undoc?' + '+e.undoc+' non documentati':'')+'</span></div>';
uds.forEach(function(u){if(u.obd===i)h+='<p class="note">UDS: '+udsDtc(u)+' &middot; PID standard letti: '+u.stdPids+' &middot; dati VAG letti: '+u.vagDids+(u.silent?' &middot; muta durante le letture':'')+'</p>';});
h+=e.pids.length?list(e.pids):'<p class="empty">Nessun PID letto.</p>';
if(e.silent&&e.silent.length)h+='<div class="lt">Dichiarati ma senza risposta</div>'+list(e.silent,'miss');
if(e.extra&&e.extra.length)h+='<div class="lt">Rispondono senza essere dichiarati</div>'+list(e.extra,'xtra');
if(e.dtcRead===false&&!run)h+='<p class="note w">DTC non letti: la centralina non ha risposto al Mode 03.</p>';
if(e.dtc&&e.dtc.length){h+='<div class="lt">DTC</div>';e.dtc.forEach(function(t){h+='<div class="di"><span class="dc">'+esc(t.code)+'</span> <span class="dd">'+KIND[t.kind]+(t.desc?' &middot; '+esc(t.desc):'')+'</span></div>';});}
if(a.physical&&!e.physical)h+='<p class="note">Risponde solo alle richieste funzionali.</p>';
h+='</div>';});
var live=uds.filter(function(u){return u.obd<0&&!u.silent;}),mute=uds.filter(function(u){return u.obd<0&&u.silent;});
h+='<div class="lt">Centraline UDS ('+live.length+')</div>';
if(!live.length&&!mute.length)h+='<p class="empty">'+(run?'Ricerca in corso...':'Nessuna altra centralina UDS trovata.')+'</p>';
live.forEach(function(u){h+='<div class="ecu"><div class="eh"><span class="eid">'+esc(u.name)+(u.system&&u.system!==u.name?' <span class="ecnt">'+esc(u.system)+'</span>':'')+'</span><span class="ecnt">'+udsDtc(u)+'</span></div><p class="note">PID standard letti: '+u.stdPids+' &middot; dati VAG letti: '+u.vagDids+'</p></div>';});
if(mute.length)h+='<div class="lt">Escluse perch&egrave; mute</div>'+list(mute.map(function(u){return u.name;}),'miss');
document.getElementById('scR').innerHTML=h;if(run)scanFollow();}
function scanFollow(){scanRun=true;logStart();probePoll();}
function probeStart(){var b=document.getElementById('prBtn');if(b)b.disabled=true;fetch('/probe?start').then(function(r){return r.json();}).then(function(d){if(!d.started&&d.status.state!=='running'){alert('Scansione non avviabile: adattatore non ancora connesso o lettura in corso, riprovare tra qualche secondo.');if(b)b.disabled=false;return;}scanFollow();loadScan();}).catch(function(){if(b)b.disabled=false;});}
function probeStop(){var b=document.getElementById('prStop');if(b)b.disabled=true;fetch('/probe?stop').catch(function(){});}
var prN=0;
function probePoll(){if(prT)return;var tok={};prT=tok;(function step(){fetch('/probe-status').then(function(r){return r.json();}).then(function(p){if(prT!==tok)return;var s=document.getElementById('prSt');if(s)s.textContent=prText(p);if(p.state!=='running'){prT=null;scanRun=false;setTimeout(function(){if(!scanRun&&!document.getElementById('tcL').classList.contains('act'))logStop();},5000);loadScan();}else if(++prN%5===0&&document.getElementById('tcS').classList.contains('act'))loadScan();}).catch(function(){}).finally(function(){if(prT===tok)setTimeout(step,1000);});})();}
function logSave(){var a=document.createElement('a');a.href=URL.createObjectURL(new Blob([document.getElementById('smPre').textContent],{type:'text/plain'}));a.download='obd_scan.txt';document.body.appendChild(a);a.click();setTimeout(function(){URL.revokeObjectURL(a.href);a.remove();},1000);}
var brT;function brSet(v){clearTimeout(brT);brT=setTimeout(function(){fetch('/brightness?set='+v);},200);}
function f(v,n,u){return v===null||v===undefined?'\u2014':v.toFixed(n)+(u||'');}
function c(e,r,y){e.className='v'+(r?' al':y?' w':'');}
function set(id,t,r,y){var e=document.getElementById(id);e.textContent=t;c(e,r,y);}
var busy=false,uN=0;
function u(){if(scanRun&&(uN++%4))return Promise.resolve();return fetch('/data').then(function(r){return r.json();}).then(function(d){
document.getElementById('dbgTgl').checked=d.debug;
document.getElementById('dbgWarn').style.display=d.debug?'':'none';
document.getElementById('busyWarn').style.display=d.busy?'':'none';
if(d.scan&&!scanRun)scanFollow();
if(busy&&!d.busy&&document.getElementById('tcS').classList.contains('act'))loadScan();busy=d.busy;
document.querySelectorAll('.debug').forEach(function(e){e.style.display=d.debug?'':'none';});
var bs=d.boost!==null&&d.boost>=0?'+':'';
set('d_boost',d.boost===null?'\u2014':bs+d.boost.toFixed(2),d.boost>1.5,d.boost>1.3);
set('d_cool',d.coolant===null?'\u2014':d.coolant,d.coolant>115,d.coolant>110);
set('d_torq',d.torque===null?'\u2014':d.torque,false,false);
set('d_hyb_liion',d.hybLiIonSoc===null?'\u2014':d.hybLiIonSoc,false,false);
document.getElementById('d_ldr').textContent=d.lightLevel===null?'\u2014':d.lightLevel;
document.getElementById('d_ctr').textContent=d.contrast;
document.getElementById('d_brm').textContent=d.brightnessMode;
var sl=document.getElementById('brSld');if(document.activeElement!==sl)sl.value=d.contrast;
var g=d.diag;
if(d.debug&&g){
var lean=g.lambda!==null&&g.lambda>1.15&&!g.dfco&&!g.engineStopped;
set('d_load',f(g.load,1,' %'));
set('d_rpm',f(g.rpm,0,''));
set('d_rail',f(g.railBar,0,' bar'),g.railBar!==null&&((g.railBar<30&&g.rpm>0)),g.railBar>360);
set('d_lam',f(g.lambda,3,''),g.lambda!==null&&(g.lambda<0.75||lean));
set('d_lamc',f(g.lambdaCmd,3,''));
set('d_afr',f(g.afr,1,''));
set('d_cool2',f(g.coolant,0,' °C'),g.coolant>115,g.coolant>110);
set('d_iat',f(g.iat,0,' °C'));
set('d_spd',f(g.speed,0,' km/h'));
set('d_pD',f(g.pedalD,0,' %'));
set('d_pE',f(g.pedalE,0,' %'));
set('d_thr',f(g.throttle,0,' %'));
set('d_gear',f(g.gear,0,''));
set('d_acc',f(g.accel,2,' m/s²'));
set('d_fl100',f(g.fuelL100,1,' L/100'));
set('d_flh',f(g.fuelLh,2,' L/h'));
set('d_bsfc',f(g.bsfc,0,' g/kWh'),g.bsfc>400&&g.load>50);
set('d_pow',g.powerKw===null?'\u2014':g.powerKw.toFixed(1)+' kW / '+(g.powerKw*1.36).toFixed(1)+' CV');
set('d_boost2',g.boost===null?'\u2014':(g.boost>=0?'+':'')+g.boost.toFixed(2)+' bar',g.boost>1.5,g.boost>1.3);
set('d_bkpa',f(g.boostKpa,1,' kPa'));
set('d_pr',f(g.pressureRatio,2,''));
set('d_ic',f(g.intercoolerEff,0,' %'),g.intercoolerEff!==null&&g.intercoolerEff<40);
set('d_br',f(g.boostRate,2,' bar/s'));
set('d_volt',f(g.volts,2,' V'),g.volts!==null&&(g.volts<11.8||g.volts>15.3),g.volts!==null&&(g.volts<12.2||g.volts>15.0));
set('d_eng',g.engineStopped?'FERMO':'ACCESO');
set('d_drift',f(g.driftPedal,0,' %'),g.driftPedal>5,g.driftPedal>=3);
set('d_dfco',g.dfco===null?'\u2014':g.dfco?'ATTIVO':'OFF');
set('d_dt',f(g.deltaThrottlePedal,0,' %'));
set('d_amb',f(g.ambient,0,' °C'));
set('d_bar',f(g.baro,0,' kPa'));
set('d_alt',f(g.altitude,0,' m'));
set('d_ad',f(g.airDensity,3,' kg/m³'));
if(g.runtime===null){set('d_rt','\u2014');}else{var rt=g.runtime;var h=Math.floor(rt/3600);var m=Math.floor((rt%3600)/60);var sc=rt%60;set('d_rt',h+':'+String(m).padStart(2,'0')+':'+String(sc).padStart(2,'0'));}
set('d_km',f(g.kmMil,0,' km'));
set('d_st',f(g.starts,0,''));
}
var db=document.getElementById('dtcBox');
document.getElementById('milB').style.display=d.mil?'':'none';
if(d.dtcCount>0){db.className='db';var h='';for(var i=0;i<d.dtc.length;i++){h+='<div class="di"><span class="dc">'+d.dtc[i].code+'</span> <span class="dd">'+esc(d.dtc[i].ecu)+(d.dtc[i].desc?' &middot; '+esc(d.dtc[i].desc):'')+'</span></div>';}document.getElementById('dtcL').innerHTML=h;}else{db.className='db hid';}
}).catch(function(){});}
function clrDtc(){if(!confirm('Cancellare i codici DTC di tutte le centraline?\nSi perde lo storico errori e si resettano i monitor di readiness.\nIl motore deve essere spento con il quadro acceso.'))return;var b=document.getElementById('btnClr');b.disabled=true;b.textContent='...';fetch('/clear-dtc',{method:'POST'}).then(function(r){return r.json();}).then(function(d){alert(d.msg);}).catch(function(){alert('Errore di rete');}).finally(function(){b.disabled=false;b.textContent='CANCELLA';});}
var logSeq=-1,logTimer=null,logErr=0;
function logStart(){if(logTimer)return;var tok={};logTimer=tok;logFetch(tok);}
function logStop(){logTimer=null;}
function logClr(){var p=document.getElementById('smPre');p.textContent='';p.scrollTop=p.scrollHeight;}
function logScrollEnd(){var p=document.getElementById('smPre');p.scrollTop=p.scrollHeight;}
function logFetch(tok){var url=logSeq<0?'/serial-data':'/serial-data?since='+logSeq;fetch(url).then(function(r){var nx=r.headers.get('X-Seq'),dr=r.headers.get('X-Dropped');return r.text().then(function(t){return{t:t,seq:nx,dr:dr};});}).then(function(o){if(logTimer!==tok)return;logErr=0;var p=document.getElementById('smPre'),st=document.getElementById('smStat');var atEnd=(p.scrollHeight-p.scrollTop-p.clientHeight)<30;if(o.seq!=null)logSeq=parseInt(o.seq);if(o.dr==='1')p.textContent+='\n[--- byte persi: buffer pieno ---]\n';if(o.t)p.textContent+=o.t;if(p.textContent.length>400000)p.textContent=p.textContent.slice(-400000);if(atEnd)p.scrollTop=p.scrollHeight;st.className='smStat'+(o.dr==='1'?' drp':'');st.textContent='cursor '+logSeq+(o.dr==='1'?' (overflow rilevato)':'')+(atEnd?'':' [scroll bloccato]');}).catch(function(){logErr++;var st=document.getElementById('smStat');st.className='smStat drp';st.textContent='errore di rete ('+logErr+')';}).finally(function(){if(logTimer===tok)setTimeout(function(){logFetch(tok);},250);});}
if(location.pathname==='/scan')swT('s');
(function uLoop(){u().finally(function(){setTimeout(uLoop,500);});})();
</script>
</body>
</html>
)rawliteral";

// ============================================================
// Handler /data: valori principali e, in debug, istantanea diagnostica
// ============================================================

/** Accoda al JSON un campo numerico, oppure null quando il valore non è disponibile. */
static void jsonNumberField(ObdJsonStream &json, PGM_P key, bool ok, float value, uint8_t decimals)
{
	json.rawP(PSTR(",\""));
	json.rawP(key);
	json.rawP(PSTR("\":"));
	if (ok)
		json.printfP(PSTR("%.*f"), (int)decimals, value);
	else
		json.rawP(PSTR("null"));
}

/** Accoda al JSON un campo dell'istantanea diagnostica letto dal PID, null se non letto. */
static void jsonDiagPid(ObdJsonStream &json, PGM_P key, uint8_t pid, float scale, uint8_t decimals)
{
	float value = 0.0f;
	const bool ok = obdDiagGet(obdDiag, pid, &value);
	jsonNumberField(json, key, ok, value * scale, decimals);
}

/** Accoda al JSON l'oggetto "diag" con i PID letti e le grandezze calcolate dell'istantanea. */
static void jsonDiagnostics(ObdJsonStream &json)
{
	const ObdDiagSnapshot &s = obdDiag;
	json.printfP(PSTR(",\"diag\":{\"engineStopped\":%s"), s.engineStopped ? "true" : "false");
	jsonDiagPid(json, PSTR("load"), 0x04, 1, 1);
	jsonDiagPid(json, PSTR("coolant"), 0x05, 1, 0);
	jsonDiagPid(json, PSTR("map"), 0x0B, 1, 0);
	jsonDiagPid(json, PSTR("boostKpa"), 0x70, 1, 1);
	jsonDiagPid(json, PSTR("rpm"), 0x0C, 1, 0);
	jsonDiagPid(json, PSTR("speed"), 0x0D, 1, 0);
	jsonDiagPid(json, PSTR("iat"), 0x0F, 1, 0);
	jsonDiagPid(json, PSTR("railBar"), 0x23, 0.01f, 0);
	jsonDiagPid(json, PSTR("lambda"), 0x34, 1, 3);
	jsonDiagPid(json, PSTR("lambdaCmd"), 0x44, 1, 3);
	jsonNumberField(json, PSTR("o2ma"), s.hasO2Current, s.o2CurrentMa, 2);
	jsonDiagPid(json, PSTR("baro"), 0x33, 1, 0);
	jsonDiagPid(json, PSTR("volts"), 0x42, 1, 2);
	jsonDiagPid(json, PSTR("ambient"), 0x46, 1, 0);
	jsonDiagPid(json, PSTR("pedalD"), 0x49, 1, 0);
	jsonDiagPid(json, PSTR("pedalE"), 0x4A, 1, 0);
	jsonDiagPid(json, PSTR("throttle"), 0x4C, 1, 0);
	jsonDiagPid(json, PSTR("runtime"), 0x1F, 1, 0);
	jsonDiagPid(json, PSTR("kmMil"), 0x21, 1, 0);
	jsonDiagPid(json, PSTR("starts"), 0x30, 1, 0);
	jsonDiagPid(json, PSTR("fuelLh"), 0x5E, 1, 2);
	jsonDiagPid(json, PSTR("gear"), 0xA4, 1, 0);
	jsonNumberField(json, PSTR("boost"), s.boostOk, s.boostBar, 2);
	jsonNumberField(json, PSTR("torque"), s.torqueOk, (float)s.torqueNm, 0);
	jsonNumberField(json, PSTR("powerKw"), s.powerOk, s.powerKw, 1);
	jsonNumberField(json, PSTR("afr"), s.afrOk, s.afr, 1);
	jsonNumberField(json, PSTR("fuelL100"), s.fuelL100Ok, s.fuelL100, 1);
	jsonNumberField(json, PSTR("bsfc"), s.bsfcOk, (float)s.bsfc, 0);
	jsonNumberField(json, PSTR("altitude"), s.altitudeOk, (float)s.altitude, 0);
	jsonNumberField(json, PSTR("airDensity"), s.airDensityOk, s.airDensity, 3);
	jsonNumberField(json, PSTR("intercoolerEff"), s.intercoolerOk, (float)s.intercoolerEff, 0);
	jsonNumberField(json, PSTR("pressureRatio"), s.pressureRatioOk, s.pressureRatio, 2);
	jsonNumberField(json, PSTR("driftPedal"), s.driftOk, (float)s.driftPedal, 0);
	jsonNumberField(json, PSTR("deltaThrottlePedal"), s.deltaOk, (float)s.deltaThrottlePedal, 0);
	jsonNumberField(json, PSTR("accel"), s.accelOk, s.accel, 2);
	jsonNumberField(json, PSTR("boostRate"), s.boostRateOk, s.boostRate, 2);
	if (s.dfcoOk)
		json.printfP(PSTR(",\"dfco\":%s}"), s.dfco ? "true" : "false");
	else
		json.rawP(PSTR(",\"dfco\":null}"));
}

/**
 * Risponde a /data con i valori mostrati sul display (sempre, senza interrogare il bus), lo stato DTC
 * di tutte le centraline e la luminosità; in debug aggiunge l'istantanea diagnostica letta in quel
 * momento, salvo durante la scansione completa e la connessione all'adattatore, quando segnala solo
 * busy. Il campo scan fa seguire la scansione anche alla pagina aperta sulla tab Dashboard. Durante la scansione il
 * monitor è sospeso: le quattro metriche risultano non disponibili ("—") invece di restare congelate come attuali.
 * @since 29/10/26 Mattia Alesi
 */
static void handleData(ESP8266WebServer &server)
{
	const bool busy = obdBusy || obdProbeRunning() || !obdTransportReady;
	const bool live = !obdProbeRunning();
	if (debugMode && !busy)
		obdDiagRead();

	ObdJsonStream json;
	json.begin(server);
	json.printfP(PSTR("{\"debug\":%s,\"busy\":%s,\"scan\":%s,\"mil\":%s,\"dtcCount\":%u"), debugMode ? "true" : "false",
				 busy ? "true" : "false", obdProbeRunning() ? "true" : "false", milOn ? "true" : "false",
				 (unsigned)dtcCount);
	jsonNumberField(json, PSTR("boost"), live && boostAvailable, boostBar, 2);
	jsonNumberField(json, PSTR("coolant"), live && coolantAvailable, (float)coolantC, 0);
	jsonNumberField(json, PSTR("torque"), live && torqueAvailable, (float)torqueNm, 0);
	jsonNumberField(json, PSTR("hybLiIonSoc"), live && hybLiIonSocAvailable, (float)hybLiIonSocPct, 0);
	jsonNumberField(json, PSTR("lightLevel"), br.ldrPresent, br.ldrEma, 0);
	json.printfP(PSTR(",\"contrast\":%u,\"brightnessMode\":\"%s\""), br.currentContrast, brightnessModeName());

	json.rawP(PSTR(",\"dtc\":["));
	for (uint8_t i = 0; i < dtcCount; i++)
	{
		char code[6];
		char owner[24];
		decodeDTC(dtcCodes[i], code);
		obdEcuDisplayName(dtcEcuId[i], owner, sizeof(owner));
		if (i > 0)
			json.put(',');
		json.printfP(PSTR("{\"code\":\"%s\",\"ecu\":"), code);
		json.string(owner, false);
		json.rawP(PSTR(",\"desc\":"));
		const char *desc = getDTCDescription(dtcCodes[i]);
		json.string(desc ? desc : PSTR(""), true);
		json.put('}');
	}
	json.put(']');
	if (debugMode && !busy && obdDiagValid)
		jsonDiagnostics(json);
	json.put('}');
	json.end();
}

// ============================================================
// Setup: registra gli endpoint sul web server
// ============================================================

/**
 * Registra gli endpoint /dashboard, /scan, /data, /scan-data, /probe, /probe-status, /serial-data,
 * /debug, /brightness e /clear-dtc sul web server HTTP.
 * Chiamare dopo httpUpdater.setup() e prima di httpServer.begin().
 *
 * @param server riferimento al web server ESP8266
 * @see WIFI_conn.ino, CANbus_conn.ino — setup()
 */
void setupWebDashboard(ESP8266WebServer &server)
{
	server.on("/dashboard", HTTP_GET, [&server]()
			  { server.send_P(200, "text/html", DASHBOARD_HTML); });
	// La pagina scan è la dashboard aperta sulla tab "PID supportati"
	server.on("/scan", HTTP_GET, [&server]()
			  { server.send_P(200, "text/html", DASHBOARD_HTML); });
	server.on("/data", HTTP_GET, [&server]()
			  { handleData(server); });
	server.on("/scan-data", HTTP_GET, [&server]()
			  { obdHandleScanData(server); });
	server.on("/probe-status", HTTP_GET, [&server]()
			  { obdHandleProbeStatus(server); });
	// Avvio e interruzione della scansione completa: l'handler imposta solo lo stato, il bus lo interroga il loop
	server.on("/probe", HTTP_GET, [&server]()
			  {
		if (server.hasArg("stop"))
			obdProbeStop();
		bool started = server.hasArg("start") && obdProbeStart();
		ObdJsonStream json;
		json.begin(server);
		json.printfP(PSTR("{\"started\":%s,\"status\":"), started ? "true" : "false");
		obdJsonProbeStatus(json);
		json.put('}');
		json.end(); });
	// Serial monitor live: ritorna i byte da ?since=N (cursor del client)
	// fino al piu' recente disponibile nel buffer circolare di WebSerial.
	// Usa text/plain con header X-Seq (nuovo cursor) e X-Dropped (1 se il
	// client ha perso byte per overflow del buffer).
	server.on("/serial-data", HTTP_GET, [&server]()
			  {
		uint32_t since = 0;
		bool firstFetch = !server.hasArg("since");
		if (!firstFetch) {
			since = (uint32_t)strtoul(server.arg("since").c_str(), nullptr, 10);
		} else {
			// Primo fetch: parto dal piu' vecchio byte ancora in buffer per
			// mostrare lo storico recente, non l'intera sequenza dall'avvio.
			uint32_t head = WebSerial::logHeadSeq();
			size_t bs = WebSerial::logBufferSize();
			since = head > bs ? head - bs : 0;
		}
		static uint8_t chunk[1024];
		uint32_t nextSeq;
		bool dropped = false;
		size_t n = WebSerial::logReadFrom(since, chunk, sizeof(chunk),
																			&nextSeq, &dropped);
		// Un carattere UTF-8 spezzato fra due blocchi diventerebbe "\uFFFD" nel browser: il blocco si chiude prima
		// del suo byte iniziale e il resto arriva con la richiesta successiva
		size_t tail = n;
		uint8_t continuation = 0;
		while (tail > 0 && continuation < 3 && (chunk[tail - 1] & 0xC0) == 0x80) { tail--; continuation++; }
		if (tail > 1) {
			const uint8_t lead = chunk[tail - 1];
			const uint8_t needed = (lead & 0xE0) == 0xC0 ? 1 : (lead & 0xF0) == 0xE0 ? 2 : (lead & 0xF8) == 0xF0 ? 3 : 0;
			if (needed > continuation) {
				nextSeq -= (uint32_t)(n - (tail - 1));
				n = tail - 1;
			}
		}
		// La scansione completa attende finchè un browser che legge il log ha troppo arretrato
		obdSerialServedSeq = nextSeq;
		obdSerialServedMs = millis();

		server.sendHeader(F("X-Seq"), String((unsigned long)nextSeq));
		server.sendHeader(F("X-Dropped"), dropped ? "1" : "0");
		server.sendHeader(F("Cache-Control"), F("no-store"));
		// String((const char*)chunk, n) non esiste in Arduino String: copio
		// byte-a-byte. n e' al massimo 1024, costo trascurabile.
		String body;
		body.reserve(n);
		for (size_t i = 0; i < n; i++) body += (char)chunk[i];
		server.send(200, "text/plain", body); });
	// Toggle diagnostica seriale: /debug?on, /debug?off, /debug (stato)
	server.on("/debug", HTTP_GET, [&server]()
			  {
		if (server.hasArg("on")) { debugMode = true; }
		else if (server.hasArg("off")) { debugMode = false; }
		char json[20];
		snprintf(json, sizeof(json), "{\"debug\":%s}", debugMode ? "true" : "false");
		server.send(200, "application/json", json); });
	// Brightness: stato + slider override (?set=N) + reset auto (?auto)
	server.on("/brightness", HTTP_GET, [&server]()
			  {
		if (server.hasArg("set")) {
			int v = server.arg("set").toInt();
			if (v < 0) v = 0;
			if (v > 255) v = 255;
			br.manualContrast  = (uint8_t)v;
			br.currentContrast = (uint8_t)v;
			br.ldrAtOverride   = (int)br.ldrEma;
			br.mode            = BR_MANUAL;
			u8g2.setContrast((uint8_t)v);
		} else if (server.hasArg("auto")) {
			br.targetContrast = autoContrastTarget();
			br.mode = BR_FADING;
		}
		// Finchè la presenza dell'LDR non è provata il valore filtrato non ha significato e la dashboard mostra —
		char ldr[8];
		if (br.ldrPresent) snprintf(ldr, sizeof(ldr), "%d", (int)br.ldrEma);
		else strcpy(ldr, "null");
		char j[140];
		snprintf(j, sizeof(j),
			"{\"ldr\":%s,\"contrast\":%u,\"mode\":\"%s\",\"ldrAtOverride\":%d}",
			ldr, br.currentContrast, brightnessModeName(), br.ldrAtOverride);
		server.send(200, "application/json", j); });
	// Cancellazione DTC di tutte le centraline (OBD2 Mode 04, obd_live.h), rifiutata durante la scansione completa e
	// la connessione all'adattatore. Solo POST: un GET può partire da un prefetch del browser
	server.on("/clear-dtc", HTTP_POST, [&server]()
			  {
		char message[64];
		bool ok = false;
		if (obdBusy || obdProbeRunning() || !obdTransportReady) {
			snprintf_P(message, sizeof(message), PSTR("Scansione o connessione in corso, riprovare più tardi"));
		} else {
			uint8_t result = obdLiveClearDtcs(message, sizeof(message));
			ok = result == OBD_CLEAR_OK || result == OBD_CLEAR_PARTIAL;
		}
		ObdJsonStream json;
		json.begin(server);
		json.printfP(PSTR("{\"ok\":%s,\"msg\":"), ok ? "true" : "false");
		json.string(message, false);
		json.put('}');
		json.end(); });
}

#endif
