const {Tracker,parse}=require('./Monitor.js'), assert=require('node:assert/strict');
let clock=100000;
const t=new Tracker(),row=(body,time='now',id='a',unread=true)=>({...parse('Mina\n'+body+' · '+time),unread,id});
function check(n,...rows){clock+=1200;assert.equal(t.step(rows,clock).length,n)}
check(0,row('old'));clock+=7000;
check(0,row('old','1m'));check(0,row('old','2m'));check(0,row('older','4h','b'),row('old'));
check(1,row('hello'));check(0,row('hello'));check(1,row('again'));check(0,row('You: hi'));check(0,row('Vous : test'));check(0,row('أنت: مرحبا'));
check(0,row('read','now','a',false));check(1,row('read'));check(0,row('read'));check(1,row('new chat','now','c'));
clock+=120000;check(0,row('after sleep'));t.reset();check(0,row('reload'));clock+=7500;check(0,{...row('silent'),muted:true});
console.log('Inbox regression tests passed')
const {threadID}=require('./Monitor.js');
for(const p of ['/t/123','/e2ee/t/123','/t/a_b-9']){
 assert.equal(threadID(p+'/',true),threadID('/messages'+p,false));
 assert.equal(threadID(p,false),null);
}
for(const p of ['/login/','/new/','/t/123/extra','/t/'])assert.equal(threadID(p,true),null);
console.log('Messenger and Facebook link checks passed')
t.reset();check(0,row('repeat','3h','a',false));clock+=7000;
check(1,row('repeat'));check(0,row('repeat','1m'));
check(0,row('repeat','1m','a',false));check(0,row('waiting for dot','now','a',false));check(1,row('waiting for dot'));
check(0,row('waiting for dot'));check(0,row('old replay','1d'));
console.log('Delayed unread markers and repeated text passed')
t.reset();check(0,row('previous','3m','a',false));clock+=7000;
check(0,row('previous','now','a',false));check(1,row('previous'));check(0,row('updated'));check(0,row('updated'));
check(0,row('same','now','a',false));check(1,row('same'));check(0,row('same'));check(0,row('same'));check(0,row('same'));
console.log('Unread-first and missing preview tests passed')
t.reset();
const unchanged=row('unchanged','2h','abc',false);
check(0,unchanged);
assert.deepEqual(t.step([{...unchanged,unread:true}],clock+=100),[{name:'Mina',id:'abc',body:''}]);
check(0,{...unchanged,unread:true});
t.reset();check(0,unchanged);
assert.equal(t.step([unchanged],clock+=400,1)[0].id,'row:inbox');
check(0,{...unchanged,unread:true});
t.reset();check(0,unchanged);check(0,{...unchanged,unread:true,muted:true});
t.reset();check(0,unchanged);check(1,row('reply','now','abc'));check(1,row('reply two','now','abc'));check(1,row('reply','now','abc'));
console.log('Immediate transition, stale text protection, badge fallback, muted and rapid replies passed')
const {isMuted}=require('./Monitor.js');
assert.equal(isMuted(['Active now','Profile photo','Mute notifications','More']),false);
for(const marker of ['Notifications muted','Muted','Unmute notifications','Notifications désactivées','تم كتم الإشعارات']){
 assert.equal(isMuted([marker]),true);
}
console.log('Explicit mute markers passed')
