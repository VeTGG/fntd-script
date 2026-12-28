// Страница прибыли FNTD. Вставь весь файл в проект на script.google.com и разверни как веб-приложение.
// Скрипт в игре присылает сюда числа раз в минуту, страница показывает их по той же ссылке.

const HOURS_KEPT = 48;

function doPost(event) {
  const raw = event.postData ? event.postData.contents : '';
  if (raw.length > 4000) return ContentService.createTextOutput('too big');
  const data = JSON.parse(raw);
  const store = PropertiesService.getScriptProperties();
  const before = JSON.parse(store.getProperty('state') || 'null');
  const now = Date.now();

  // Сколько печенек пришло с прошлого раза, складываем по часам.
  const cookies = Number(data.cookies) || 0;
  const hours = JSON.parse(store.getProperty('hours') || '{}');
  const hour = Math.floor(now / 3600000);
  const gained = before && cookies >= before.cookies ? cookies - before.cookies : 0;
  hours[hour] = (hours[hour] || 0) + gained;
  Object.keys(hours).forEach(key => { if (Number(key) <= hour - HOURS_KEPT) delete hours[key]; });

  const presents = {};
  Object.keys(data.presents || {}).slice(0, 10).forEach(name => { presents[String(name).slice(0, 40)] = Number(data.presents[name]) || 0; });
  const best = {};
  Object.keys(data.best || {}).slice(0, 20).forEach(name => { best[String(name).slice(0, 40)] = Number(data.best[name]) || 0; });
  store.setProperties({
    hours: JSON.stringify(hours),
    state: JSON.stringify({
      at: now, cookies: cookies, seconds: Number(data.seconds) || 0, perHour: Number(data.perHour) || 0,
      matches: Number(data.matches) || 0, wave: Number(data.wave) || 0, enabled: data.enabled === true,
      build: String(data.build || '').slice(0, 40), status: String(data.status || '').slice(0, 160),
      presents: presents, best: best,
    }),
  });
  return ContentService.createTextOutput('ok');
}

function doGet() {
  return HtmlService.createHtmlOutput(PAGE).setTitle('FNTD: прибыль')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1');
}

function getState() {
  const store = PropertiesService.getScriptProperties();
  return JSON.stringify({
    now: Date.now(),
    state: JSON.parse(store.getProperty('state') || 'null'),
    hours: JSON.parse(store.getProperty('hours') || '{}'),
  });
}

const PAGE = `<!DOCTYPE html><html lang="ru"><head><style>
:root{color-scheme:dark;--back:#10141f;--card:#1a2032;--line:#2c3550;--text:#f0f3fc;--dim:#9aa4c0;--gold:#d9a02f}
*{box-sizing:border-box}
body{margin:0;background:var(--back);color:var(--text);font:15px/1.45 system-ui,"Segoe UI",Roboto,sans-serif}
main{max-width:720px;margin:0 auto;padding:20px 16px 40px}
h1{font-size:20px;margin:0}h2{font-size:14px;font-weight:600;margin:0 0 12px}
header{display:flex;justify-content:space-between;align-items:baseline;gap:12px;flex-wrap:wrap}
#live{font-size:13px;color:var(--dim)}#status{color:var(--dim);margin:6px 0 18px}
.tiles{display:grid;grid-template-columns:repeat(2,1fr);gap:10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px;margin-bottom:10px}
.tiles .card{margin:0}.tiles{margin-bottom:10px}
.name{font-size:12px;color:var(--dim)}.value{font-size:26px;font-weight:700}
table{width:100%;border-collapse:collapse}td{padding:7px 0;border-top:1px solid var(--line)}tr:first-child td{border-top:0}
td:last-child{text-align:right;font-weight:600;font-variant-numeric:tabular-nums}
#chart{position:relative;height:150px;display:flex;align-items:flex-end;gap:2px;border-bottom:1px solid var(--line)}
#chart div{flex:1;height:100%;display:flex;align-items:flex-end;outline:0}
#chart i{display:block;width:100%;max-width:24px;margin:0 auto;background:var(--gold);border-radius:4px 4px 0 0}
#chart div:hover i,#chart div:focus i{filter:brightness(1.25)}
#axis{display:flex;justify-content:space-between;color:var(--dim);font-size:12px;margin-top:6px}
#tip{color:var(--dim);font-size:13px;min-height:20px;margin-bottom:8px}
details{margin-top:12px;color:var(--dim);font-size:13px}summary{cursor:pointer}
@media(min-width:560px){.tiles{grid-template-columns:repeat(4,1fr)}}
</style></head><body><main>
<header><h1>FNTD Christmas Endless</h1><span id="live">Загружаю</span></header><p id="status"></p>
<section class="tiles">
<div class="card"><div class="name">Печенек</div><div class="value" id="cookies">0</div></div>
<div class="card"><div class="name">Печенек в час</div><div class="value" id="perHour">0</div></div>
<div class="card"><div class="name">Время работы</div><div class="value" id="time">0 ч</div></div>
<div class="card"><div class="name">Матчей</div><div class="value" id="matches">0</div></div>
</section>
<section class="card"><h2>Подарки</h2><table id="presents"></table></section>
<section class="card"><h2>Печеньки по часам, последние 24 часа</h2><div id="tip"></div><div id="chart"></div>
<div id="axis"><span>24 часа назад</span><span>сейчас</span></div>
<details><summary>Показать таблицей</summary><table id="hours"></table></details></section>
<section class="card"><h2>Лучшая волна по билдам</h2><table id="best"></table></section>
</main><script>
var $=function(id){return document.getElementById(id)};
function num(v){return Math.floor(v||0).toLocaleString('ru-RU')}
function rows(table,list){table.textContent='';list.forEach(function(item){var row=table.insertRow();row.insertCell().textContent=item[0];row.insertCell().textContent=item[1]})}
function show(text){
 var d=JSON.parse(text),s=d.state;
 if(!s){$('live').textContent='Данных ещё нет';$('status').textContent='Вставь ссылку на эту страницу в настройки скрипта в игре и подожди минуту.';return}
 var ago=Math.round((d.now-s.at)/60000);
 $('live').textContent=ago<4?(s.enabled?'● Работает':'■ Остановлен'):'▲ Нет связи '+(ago<120?ago+' мин':Math.floor(ago/60)+' ч');
 $('status').textContent=s.status;
 $('cookies').textContent=num(s.cookies);$('perHour').textContent=num(s.perHour);$('matches').textContent=num(s.matches);
 $('time').textContent=Math.floor(s.seconds/3600)+' ч '+Math.floor(s.seconds%3600/60)+' м';
 rows($('presents'),Object.keys(s.presents).sort().map(function(k){return[k,num(s.presents[k])]}));
 rows($('best'),Object.keys(s.best).map(function(k){return[k,num(s.best[k])]}));
 var end=Math.floor(d.now/3600000),list=[],top=1;
 for(var h=end-23;h<=end;h++){var v=d.hours[h]||0;top=Math.max(top,v);list.push([new Date(h*3600000).toLocaleTimeString('ru-RU',{hour:'2-digit',minute:'2-digit'}),v])}
 var chart=$('chart');chart.textContent='';
 var rest='Больше всего за час: '+num(Math.max.apply(null,list.map(function(x){return x[1]})));
 $('tip').textContent=rest;
 list.forEach(function(item){var box=document.createElement('div'),bar=document.createElement('i'),label=item[0]+': '+num(item[1]);
  bar.style.height=item[1]/top*100+'%';box.tabIndex=0;box.setAttribute('aria-label',label);box.appendChild(bar);
  box.onmouseenter=box.onfocus=function(){$('tip').textContent=label};box.onmouseleave=box.onblur=function(){$('tip').textContent=rest};chart.appendChild(box)});
 rows($('hours'),list.slice().reverse().map(function(x){return[x[0],num(x[1])]}));
}
function load(){google.script.run.withSuccessHandler(show).withFailureHandler(function(){$('live').textContent='Не удалось загрузить'}).getState()}
load();setInterval(load,30000);
</script></body></html>`;
