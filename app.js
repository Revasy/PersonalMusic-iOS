const $=s=>document.querySelector(s), el=(tag,text)=>{let e=document.createElement(tag);if(text)e.textContent=text;return e}
const icons={play:'M6 4L20 12 6 20Z',pause:'M8 5V19M16 5V19',next:'M4 5L16 12 4 19ZM19 5V19',back:'M20 5L8 12 20 19ZM5 5V19',more:'M5 12h.3M12 12h.3M19 12h.3',save:'M6 4Q6 3 7 3H17Q18 3 18 4V21L12 16 6 21Z',search:'M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0M16 16l6 6',plus:'M5 12H19M12 5V19',out:'M6 18L18 6M7 6H18V17',help:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M9 9a3 3 0 1 1 5 2q-2 1-2 3M12 17h.1',music:'M9 17V6L20 3V15M9 17a3.4 3 0 1 1-6.8 0 3.4 3 0 1 1 6.8 0M20 15a3.4 3 0 1 1-6.8 0 3.4 3 0 1 1 6.8 0',heart:'M12 21L4 13C-3 6 7 0 12 7C17 0 27 6 20 13Z'}
function icon(e,k){e.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+icons[k]+'"/></svg>';return e}
document.querySelectorAll('[data-icon]').forEach(e=>icon(e,e.dataset.icon))
function paint(){
 const c=$('canvas'),g=c.getContext('2d'),w=c.clientWidth,h=c.clientHeight;c.width=2*w;c.height=2*h;g.scale(2,2)
 let bg=g.createLinearGradient(0,0,w,h);bg.addColorStop(0,'#1c143c');bg.addColorStop(.75,'#6243b0');bg.addColorStop(1,'#352461');g.fillStyle=bg;g.fillRect(0,0,w,h)
 let r=Math.min(w*.147,78),x=w*.77,y=h*.25
 let sun=g.createLinearGradient(x,y-r,x,y+r);sun.addColorStop(0,'#f8ffad');sun.addColorStop(.57,'#ffb7a1');sun.addColorStop(1,'#e572cb');g.fillStyle=sun;g.beginPath();g.arc(x,y,r,0,7);g.fill()
 for(let j=0;j<66;j++){g.beginPath();for(let i=0;i<=w;i+=2){let u=i/w;g.lineTo(i,h*.39+j*2.15+Math.sin(u*10+j*.047)*15+Math.cos(u*14+j*.064)*20+Math.sin(u*23+j*.022)*9)}g.strokeStyle='hsla('+(265+j*1.5)+',94%,79%,'+(.68-j*.008)+')';g.stroke()}
 let shade=g.createLinearGradient(0,0,0,h);shade.addColorStop(.36,'#21154300');shade.addColorStop(1,'#211543fa');g.fillStyle=shade;g.fillRect(0,0,w,h)
}
paint();addEventListener('resize',paint)
const dlg=$('dialog'),a=$('#player'),q=$('#q'),list=$('#list')
let entries=[],tab=0,db,playing,queue=[],src,repeat=0,shuffle=false,sleep,until=0,toast
function say(s){let n=$('#notice');n.textContent=s;n.hidden=false;clearTimeout(toast);toast=setTimeout(()=>n.hidden=true,3600)}
function modal(title,body,actions=[]){dlg.replaceChildren(el('h2',title),el('p',body));for(let [t,f] of [...actions,['Bağla',()=>{}]]){let b=el('button',t);b.onclick=()=>{dlg.close();f()};dlg.append(b)}dlg.showModal()}
$('#how').onclick=$('#help').onclick=()=>{
 modal('Dalğa ilə dinlə','Mahnının adını yaz və ya YouTube Music keçidi yapışdır. Əlfəcin düyməsi onu saxlayır. Brave-də açmaq üçün əvvəlcə pulsuz Brave brauzerini quraşdır. Reklam filtri və ekran kilidli oxutma brauzerdən asılıdır. Dalğa YouTube reklamlarını özü silmir. Şəxsi audio faylların üçün Əlavə et düyməsinə toxun. Safari-də Paylaş → Ana ekrana əlavə et seç.',[['Audio faylı seç',()=>$('#files').click()]])
 let link=el('a','Brave • App Store ↗');link.href='https://apps.apple.com/az/app/brave-browser-private-web/id1052879175';link.target='_blank';dlg.children[1].after(link)
}
function target(){
 let v=q.value.trim();if(!v)return 'https://music.youtube.com/'
 try{let u=new URL(v);if(u.protocol==='https:'&&['music.youtube.com','www.youtube.com','youtube.com','m.youtube.com','youtu.be'].includes(u.hostname)&&!u.username&&!u.password){
 let id=u.hostname==='youtu.be'?u.pathname.slice(1):u.searchParams.get('v')
 if(id&&/^[a-zA-Z0-9_-]{11}$/.test(id))return 'https://music.youtube.com/watch?v='+id
 let l=u.searchParams.get('list');if(l)return 'https://music.youtube.com/playlist?list='+encodeURIComponent(l)
 if(u.hostname==='music.youtube.com')return u.href
 }}catch{}
 return 'https://music.youtube.com/search?q='+encodeURIComponent(v)
}
q.oninput=()=>{$('#browser').href=target();$('#brave').firstChild.nodeValue=q.value.trim()?'Brave-də axtar ':'Brave-də aç '}
function launch(url){a.pause();location.href='brave://open-url?url='+encodeURIComponent(url)}
$('#search').onsubmit=e=>{e.preventDefault();launch(target())}
$('#browser').onclick=()=>{a.pause();$('#browser').href=target()}
const req=r=>new Promise((ok,no)=>{r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error)})
async function init(){let op=indexedDB.open('dalga-pwa',1);op.onupgradeneeded=()=>{for(let n of ['items','audio'])op.result.createObjectStore(n)}
 db=await req(op);entries=(await req(db.transaction('items').objectStore('items').getAll())).sort((a,b)=>b.time-a.time);render()}
async function write(t,file,remove=false){
 if(!db)throw Error()
 let tx=db.transaction(['items','audio'],'readwrite'),m=tx.objectStore('items'),b=tx.objectStore('audio')
 if(remove){m.delete(t.id);b.delete(t.id)}else{m.put(t,t.id);if(file)b.put(file,t.id)}
 await new Promise((ok,no)=>{tx.oncomplete=ok;tx.onabort=no})
 entries=entries.filter(x=>x.id!==t.id);if(!remove)entries.push(t);entries.sort((a,b)=>b.time-a.time);render()
}
function make(title,url){return {title,url,id:crypto.randomUUID(),time:Date.now()}}
$('#save').onclick=async()=>{if(!q.value.trim()){q.focus();say('Əvvəlcə mahnı adı və ya keçid yaz');return}
 let url=target();if(entries.some(x=>x.url===url))return say('Artıq saxlanıb')
 await write(make(q.value.trim(),url));say('Kitabxanaya əlavə olundu')}
$('#add').onclick=()=>$('#files').click()
$('#files').onchange=async e=>{let files=[...e.target.files];e.target.value='';choose(0)
 for(let f of files){if(!f.size||!(/^(audio\/)/.test(f.type)||/\.(wav|mp3|m4a|flac)$/i.test(f.name))){say('Audio faylı seç');continue}
 await write(make(f.name.replace(/\.[^.]+$/,''),null),f)}}
function choose(i){tab=i;document.querySelectorAll('nav button').forEach((b,n)=>b.classList.toggle('chosen',n===i));render()}
document.querySelectorAll('nav button').forEach((b,i)=>b.onclick=()=>choose(i))
function render(){
 list.replaceChildren();let view=entries.filter(t=>[true,!t.url,t.star,!!t.url][tab])
 if(!view.length){let box=el('div');box.className='empty';let tile=icon(el('div'),['music','music','heart','save'][tab]);tile.className='tile'
 box.append(tile,el('strong',['İlk mahnını əlavə et','Oflayn musiqi yoxdur','Sevimli mahnılarını seç','Keçid saxlanmayıb'][tab]),el('small',['Telefondan audio seç və ya yuxarıda axtarışı saxla.','Fayllardan audio seç, internetsiz dinlə.','Mahnının yanındakı ürəyə toxun.','Axtarış xanasındakı əlfəcinə toxun.'][tab]));list.append(box)}
 for(let t of view){
 let row=el('div');row.className='row';let tile=icon(el('button'),t.url?'out':playing===t.id&&!a.paused?'pause':'play');tile.className='tile'+(t.url?' web':'');tile.ariaLabel='Aç'
 let title=el('button',t.title);title.className='title';title.append(el('small',t.url?'YouTube Music ↗':'Oflayn'))
 title.onclick=tile.onclick=()=>{if(t.url){q.value=t.title;q.oninput();launch(t.url);return}
 if(playing===t.id)return toggle();queue=view.filter(x=>!x.url).map(x=>x.id);play(t.id)}
 let star=icon(el('button'),'heart');star.ariaLabel='Sevimli';if(t.star)star.className='active';star.onclick=()=>write({...t,star:!t.star})
 let more=icon(el('button'),'more');more.ariaLabel='Seçimlər';more.onclick=()=>modal('Seçimlər',t.title,[...(t.url?[['Saytda aç',()=>{a.pause();open(t.url,'_blank','noopener')}]]:[]),['Kitabxanadan sil',()=>modal('Silinsin?',t.title,[['Sil',async()=>{await write(t,null,true);queue=queue.filter(x=>x!==t.id);if(playing===t.id){a.pause();playing=null;a.removeAttribute('src');a.load();URL.revokeObjectURL(src);$('footer').hidden=true;render()}}]])]])
 row.append(tile,title,star,more);list.append(row)}
}
let seq=0
async function play(id){
 let token=++seq,t=entries.find(x=>x.id===id);if(!t)return
 let blob=await req(db.transaction('audio').objectStore('audio').get(id));if(token!==seq||!blob)return
 if(src)URL.revokeObjectURL(src);playing=id;src=URL.createObjectURL(blob);a.src=src;$('#track').textContent=t.title;$('footer').hidden=false
 if('mediaSession' in navigator && window.MediaMetadata)navigator.mediaSession.metadata=new MediaMetadata({title:t.title,artist:'Dalğa'})
 start()
}
function start(){a.play().catch(e=>{if(e.name!=='AbortError')say('Oxut düyməsinə yenidən toxun və ya başqa fayl seç')})}
function toggle(){a.paused?start():a.pause()}
function step(n,auto=false){let i=queue.indexOf(playing);if(i<0)return
 if(auto&&repeat===2)return play(playing)
 if(shuffle&&queue.length>1)n=1+Math.floor(Math.random()*(queue.length-1))
 else if(auto&&repeat===0&&i===queue.length-1)return
 play(queue[(i+n+queue.length)%queue.length])}
$('#prev').onclick=()=>step(-1);$('#next').onclick=()=>step(1);$('#toggle').onclick=toggle
a.onplay=a.onpause=()=>{icon($('#toggle'),a.paused?'play':'pause');render()};a.onended=()=>step(1,true)
function fmt(s){return Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0')}
a.ontimeupdate=()=>{if(until&&Date.now()>=until){a.pause();until=0}
 $('#seek').value=1000*a.currentTime/a.duration||0;$('#clock').textContent=fmt(a.currentTime)+' / '+fmt(a.duration||0)+(until?' · Taymer '+fmt(Math.max(0,(until-Date.now())/1000)):'')}
$('#seek').oninput=e=>{if(a.duration)a.currentTime=e.target.value*a.duration/1000}
$('#options').onclick=()=>modal('Oxutma','Oflayn kitabxana',[[shuffle?'Qarışıq rejimi söndür':'Qarışıq oxut',()=>{shuffle=!shuffle}],['Təkrar · '+['bağlı','siyahı','mahnı'][repeat],()=>{repeat=(repeat+1)%3;say(['Təkrar bağlıdır','Siyahı təkrarlanır','Mahnı təkrarlanır'][repeat])}],...[15,30,60,0].map(m=>[m?m+' dəqiqə sonra dayandır':'Taymeri söndür',()=>{clearTimeout(sleep);until=m?Date.now()+60000*m:0;if(m)sleep=setTimeout(()=>{a.pause();until=0},60000*m)}])])
if(navigator.mediaSession)for(let [k,f] of Object.entries({play:start,pause:()=>a.pause(),nexttrack:()=>step(1),previoustrack:()=>step(-1)}))try{navigator.mediaSession.setActionHandler(k,f)}catch{}
addEventListener('unhandledrejection',()=>say('Yaddaşa yazmaq mümkün olmadı. Boş yeri yoxla.'))
render();init().catch(()=>say('Yerli yaddaş açılmadı'))
if('serviceWorker'in navigator)navigator.serviceWorker.register('./sw.js').catch(()=>say('Oflayn rejim əlçatan deyil'))
