// Runs in a private WebKit content world. No cookie or network access needed.
(function(){
const thread = /^\/messages\/(?:e2ee\/)?t\/[\w.-]+\/?$/;
const unread = /(?:^|[,.:•·\s])(?:unread(?: messages?)?|non lu(?:e)?s?|غير مقروءة?|no le[ií]do[s]?|ungelesen|não lida[s]?|non lett[oa])(?=$|[,.:•·\s])/iu;
const own = /^(you|vous|toi|tu|tú|du|io|أنت|انت|eu)(?:\s*[:：]| sent | avez envoyé | as envoyé )/iu;
const age = /^(?:(?:just )?now|à l.instant|maintenant|الآن|yesterday|hier|أمس|\d+\s*(?:s|sec|min|m|h|d|j|w|wk|mo|y|a|د|ث|س|ي|seconds?|minutes?|hours?|days?|weeks?)(?: ago)?|\d{1,2}:\d\d(?:\s*[ap]m)?)$/iu;
const fresh = /^(?:just now|now|à l.instant|maintenant|الآن|\d+\s*(?:s|sec|ث|seconds?)(?: ago)?|1\s*(?:m|min|د|minute)(?: ago)?)$/iu;
function parse(text){
 const parts=text.replace(/[\u200e\u200f\u202a-\u202e\u2066-\u2069]/g,'').split(/\n|[·•]/).map(s=>s.trim()).filter(Boolean);
 const time=parts.findLast(s=>age.test(s)) || '';
 const content=parts.filter(s=>!age.test(s)&&!(/^(unread( messages?)?|non lu[e]?s?|غير مقروءة?|online|active now|en ligne)$/iu.test(s)));
 const name=content.shift()||'Messenger';
 const body=content.join(' ').replace(/\s+/g,' ').slice(0,220);
 return {name:name.slice(0,100),body,time,own:own.test(body)};
}
class Tracker {
 constructor(){this.reset()}
 reset(){this.rows=new Map();this.last=0;this.top='';this.total=null;this.fallbackUntil=0}
 step(rows,now,total=rows.filter(r=>r.unread).length){
  if(!rows.length)return [];
  if(now-this.last>90000||now<this.last)this.reset();
  const initial=this.total===null;
  const alerts=[];
  const increased=!initial&&total>this.total;
  let accounted=false;
  rows.forEach((r,i)=>{
   const prev=this.rows.get(r.id);
   const rising=!!prev&&!prev.unread&&r.unread;
   const changed=!!prev&&prev.body!==r.body;
   const newTop=!prev&&i===0&&!initial;
   const recent=fresh.test(r.time);
   const dated=!!r.time&&!recent;
   if((rising||newTop)&&r.unread)accounted=true;
   // A real read-to-unread transition takes priority over a stale preview.
   // Suppress backfilled list entries and unchanged rows across re-renders.
   const newPreview=prev?.unread&&changed&&(!dated||i===0&&this.top!==r.id);
   const candidate=rising||newPreview||(newTop&&!dated);
   const followUp=prev?.genericUntil>now&&prev.unread&&changed;
   const generic=rising&&(!changed||r.own||dated);
   let genericUntil=0;
   if(!initial&&candidate&&r.unread&&!r.muted&&!followUp&&(!r.own||rising&&increased&&!changed)){
    alerts.push({id:r.id,name:r.name,body:generic?'':r.body});
    if(generic)genericUntil=now+2000;
   }
   this.rows.set(r.id,{body:r.body,unread:r.unread,genericUntil:changed||!r.unread?genericUntil:genericUntil||prev?.genericUntil||0});
  });
  // Sometimes Messenger updates the tab count before any row gets an unread dot.
  if(increased&&!accounted&&!alerts.length&&total>rows.filter(r=>r.unread).length&&
     !rows.some(r=>r.unread&&r.muted)&&!rows[0].own){
   alerts.push({id:'row:inbox',name:'Marsul',body:''});
   this.fallbackUntil=now+2500;
  }else if(this.fallbackUntil>now&&accounted&&alerts.length){
   alerts.shift();this.fallbackUntil=0;
  }
  this.last=now;this.top=rows[0].id;this.total=total;
  return alerts;
 }
}
// Facebook shares SVG layout classes across avatars, controls and mute icons.
// Only an explicit status or an unmute action is evidence of a muted chat.
function isMuted(labels){
 return labels.some(label=>/^(?:(?:this )?(?:chat|conversation) (?:is )?muted|muted(?: conversation)?|notifications (?:are )?(?:muted|off|silenced)|unmute(?: notifications| chat| conversation)?|notifications (?:désactivées|en sourdine)|conversation en sourdine|réactiver les notifications|تم كتم (?:الإشعارات|إشعارات المحادثة)|إلغاء كتم (?:الصوت|الإشعارات)|notificaciones silenciadas)(?:$|[,.،: ](?:until |for |jusqu|pendant |حتى |$))/iu.test(label.trim()));
}
function threadID(path,standalone){
 const key=standalone&&!path.startsWith('/messages/')?'/messages'+path:path;
 return thread.test(key)?key.replace(/\/$/,''):null;
}
if(typeof module!=='undefined'){module.exports={Tracker,parse,threadID,isMuted};return}
const standalone=['www.messenger.com','messenger.com'].includes(location.hostname);
if((!standalone&&location.hostname!=='www.facebook.com')||location.protocol!=='https:')return;
// Hide only Facebook's site navigation while the Messenger workspace is open.
const compact=new CSSStyleSheet();
compact.replaceSync(`
html[data-marsul-inbox], html[data-marsul-inbox] body,
html[data-marsul-inbox] [data-pagelet="root"],
html[data-marsul-inbox] .__fb-light-mode,
html[data-marsul-inbox] .__fb-dark-mode {
 --header-height:0px !important;
 --header-height-for-shell:0px !important;
 --header-height-for-shell-non-sticky:0px !important;
}
html[data-marsul-inbox] [data-marsul-fill] {
 height:100dvh !important; max-height:100dvh !important; min-height:100dvh !important;
}
html[data-marsul-inbox] body {font-family:-apple-system,BlinkMacSystemFont,sans-serif}
html[data-marsul-inbox] [data-marsul-sidebar] {
 isolation:isolate;
 border-inline-end:1px solid rgba(128,128,128,.22) !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] header h1,
html[data-marsul-inbox] [data-marsul-sidebar] [data-marsul-title] {
 visibility:hidden !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] [role="tablist"] {
 border-radius:10px; background:rgba(128,128,128,.12) !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] [role="tab"] {
 border-radius:8px !important; min-height:26px !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] [role="tab"][aria-selected="true"] {
 background:rgba(128,128,128,.17) !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] [role="row"] a[href*="/t/"] {
 border-radius:11px !important;
}
html[data-marsul-inbox] [data-marsul-sidebar] [role="row"] a[href*="/t/"]:hover {
 background-color:rgba(128,128,128,.12) !important;
}
html[data-marsul-inbox] [role="banner"],
html[data-marsul-inbox] [data-pagelet="BlueBar"] {display:none !important}
`);
function layout(){
 const enabled=!standalone && /^\/messages(?:\/|$)/.test(location.pathname);
 if(enabled&&!document.adoptedStyleSheets.includes(compact))document.adoptedStyleSheets=[...document.adoptedStyleSheets,compact];
 document.documentElement.toggleAttribute('data-marsul-inbox',enabled);
 if(!enabled)return;
 // Some Messenger builds subtract a fixed header from the shell even when hidden.
 const nav=document.querySelector('[role=navigation]:has([role=grid]),[role=navigation]:has(a[href*="/t/"])');
 if(!nav)return;
 if(!nav.hasAttribute('data-marsul-sidebar'))nav.setAttribute('data-marsul-sidebar','');
 const heading=nav.querySelector('h1,[role="heading"][aria-level="1"]');
 if(heading&&!heading.hasAttribute('data-marsul-title'))heading.setAttribute('data-marsul-title','');
 const fill=[];
 for(let node=nav;node&&node!==document.body;node=node.parentElement){
  const rect=node.getBoundingClientRect();
  if(Math.abs(rect.top)<2 && Math.abs(innerHeight-rect.bottom-56)<4)fill.push(node);
 }
 for(const node of fill.reverse()){
  if(Math.abs(innerHeight-node.getBoundingClientRect().bottom-56)<4)node.setAttribute('data-marsul-fill','');
 }
}
// WebKit runs this at document start, before the first banner can render.
layout();
addEventListener('resize',()=>requestAnimationFrame(layout));
addEventListener('popstate',layout);
addEventListener('pageshow',layout);
function previewOf(node){
 const copy=node.cloneNode(true);
 for(const img of copy.querySelectorAll('img[alt]'))img.replaceWith(img.alt);
 return copy.textContent.replace(/[\u200e\u200f]/g,'').replace(/\s+/g,' ').trim().slice(0,220);
}
const tracker=new Tracker(), bridge=window.webkit.messageHandlers.inbox;
let last='',queued=false,missing=0;
function extractRow(row,path){
  const text=row.innerText.trim();
  if(!text)return null;
  const data=parse(text);
  if(!data.body){
   const lines=[...row.querySelectorAll('span[dir=auto],div[dir=auto]')]
     .filter(e=>!e.querySelector('[dir=auto]')).map(e=>e.innerText.trim()).filter(Boolean);
   if(lines.length>=2)Object.assign(data,parse(lines.join('\n')));
  }
  const name=row.querySelector('span.xlyipyv')?.textContent.trim();
  const snippet=row.querySelector('div.xi81zsa span');
  if(name)data.name=name.slice(0,100);
  if(snippet){
   const preview=previewOf(snippet);
   if(preview){data.body=preview;data.own=own.test(preview)}
  }
  const id=path||'row:'+data.name;

  const labels=[row,...row.querySelectorAll('[aria-label],[title],img[alt]')].map(e=>e.getAttribute('aria-label')||e.title||e.alt||'').join(', ');
  const marked=!!row.querySelector('[role="button"] .x1spa7qu')||unread.test(labels.replace(/mark as unread|marquer comme non lu/ig,''))||text.split('\n').some(x=>unread.test(x)&&x.length<20&&/^(unread|non lu|غير مقروء)/iu.test(x));
  const dot=!marked&&[...row.querySelectorAll('div:empty,span:empty')].some(e=>{
   const w=e.offsetWidth;if(w<7||w>16||w!==e.offsetHeight)return false;
   const c=getComputedStyle(e).backgroundColor.match(/^rgb\((\d+), (\d+), (\d+)\)/);
   return c&&+c[3]>190&&+c[1]<110&&+c[2]<185;
  });
  return {...data,id,unread:marked||dot,muted:isMuted([...row.querySelectorAll('[aria-label],[title]')].flatMap(e=>[e.getAttribute('aria-label')||'',e.getAttribute('title')||'']))};
}
globalThis.marsulTestIncoming=()=>{
 // Detached fixture, never inserted into the Facebook page.
 const row=document.createElement('div');
 row.setAttribute('role','row');
 const name=document.createElement('span');name.className='xlyipyv';name.textContent='Marsul';
 const preview=document.createElement('div');preview.className='xi81zsa';
 const body=document.createElement('span');body.textContent='Test message';
 const button=document.createElement('div');button.setAttribute('role','button');
 preview.append(body);row.append(name,preview,button);
 const sample=()=>extractRow(row,'row:test');
 const avatar=document.createElementNS('http://www.w3.org/2000/svg','svg');
 avatar.setAttribute('class','x14rh7hd');row.append(avatar);
 const probe=new Tracker();
 probe.step([sample()],100000);
 const dot=document.createElement('i');dot.className='x1spa7qu';button.append(dot);
 const alerts=probe.step([sample()],101000);
 if(alerts.length!==1||probe.step([sample()],102000).length)throw Error('Inbox detection failed');
 bridge.postMessage({test:true,count:1,alerts});
 return true;
};
function scan(){
 layout();
 if(!standalone&&!location.pathname.startsWith('/messages/')&&location.pathname!='/messages'){
  tracker.reset();last='';if(!missing)bridge.postMessage({count:0,alerts:[],read:[]});missing=1;return
 }
 const nav=document.querySelector('[role=navigation]:has(a[href*="/t/"])');
 const tabs=nav?.querySelector('[role=tablist] [role=tab]');
 if(tabs?.getAttribute('aria-selected')==='false'||nav?.querySelector('input[type=search]')?.value){
  tracker.reset();return;
 }
 const rows=[],seen=new Set();

 const candidates=new Map();
 for(const a of (nav||document).querySelectorAll('a[href*="/t/"]')){
  const key=threadID(a.pathname,standalone);
  if(!key||a.origin!==location.origin||!a.getClientRects().length||a.closest('[role=log]'))continue;
  const row=a.closest('[role=row],[role=listitem]')||a;
  candidates.set(row,key);
 }
 // Messenger can render the chat list as a grid without anchors.
 const grid=[...document.querySelectorAll('[role=grid]')].find(g=>
  !g.closest('[role=main],[role=log],[role=dialog]')&&g.querySelector('[role=row]')&&g.getClientRects().length);
 if(grid&&!candidates.size){
  for(const row of grid.querySelectorAll('[role=row]')){
   if(row.getClientRects().length)candidates.set(row,null);
  }
 }
 for(const [row,path] of candidates){
  const entry=extractRow(row,path);
  if(!entry||seen.has(entry.id))continue;
  seen.add(entry.id);rows.push(entry);
  if(rows.length>=100)break;
 }
 if(!rows.length){if(!missing)missing=Date.now();if(Date.now()-missing>5000&&last){tracker.reset();last='';bridge.postMessage({count:0,alerts:[],read:[]})}return}
 missing=0;

 const count=rows.filter(r=>r.unread).length;
 const title=document.title.match(/^\((\d+)\+?\)\s*(?:Messenger|Messages|Chats)/i);
 const total=title?Math.max(count,Number(title[1])):count;
 const alerts=tracker.step(rows,Date.now(),total);
 const read=rows.filter(r=>!r.unread).map(r=>r.id);
 const key=JSON.stringify([total,read,rows.map(r=>r.id)]);
 if(key!==last||alerts.length){
  bridge.postMessage({count:total,alerts,read,unreadIDs:rows.filter(r=>r.unread).map(r=>r.id),mutedIDs:rows.filter(r=>r.muted).map(r=>r.id),loaded:rows.length,linked:rows.filter(r=>r.id.startsWith("/")).length});
  last=key
 }
}
function schedule(){if(!queued){queued=true;setTimeout(()=>{queued=false;scan()},550)}}
// Keep unread detection on the fully parsed inbox.
function startMonitoring(){
new MutationObserver(schedule).observe(document.documentElement,{childList:true,subtree:true,characterData:true,attributes:true,attributeFilter:['aria-label','title','href','class']});
addEventListener('online',()=>tracker.reset());
addEventListener('pageshow',e=>{if(e.persisted)tracker.reset()});
setInterval(scan,3500);scan();
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',startMonitoring,{once:true});
else startMonitoring();
})();
