const assert = require('node:assert/strict');
const vm = require('node:vm');
const code = require('fs').readFileSync('Dalga.user.js','utf8');
for (const hostname of ['music.youtube.com','m.youtube.com','www.youtube.com','accounts.google.com','youtube.com.example.org']) {
  let tick, ad=false, button, clicks=0, css;
  const video={currentTime:1,duration:30,currentSrc:'abc'};
  const player={querySelector:q=>q==='video'?video:button};
  const window={}; window.top=window;
  const document={createElement:()=>({}),documentElement:{appendChild:s=>css=s.textContent},
    querySelectorAll:q=>ad && q.includes('.ad-showing')?[player]:[]};
  vm.runInNewContext(code,{window,document,location:{hostname},setInterval:f=>tick=f});
  if(!hostname.endsWith('.youtube.com')) {assert.equal(tick,undefined);continue}
  assert.match(css,/ytm-ad-slot-renderer/);
  tick(); assert.equal(video.currentTime,1);
  ad=true; button={click:()=>clicks++,getClientRects:()=>[1]};
  tick(); assert.equal(clicks,1);assert.equal(video.currentTime,1);
  button=null; video.duration=Infinity;tick();assert.equal(video.currentTime,1);
  video.duration=300;tick();assert.equal(video.currentTime,1);
  video.duration=30;tick();assert.equal(video.currentTime,29.9);
}
console.log('Mock player and domain checks passed');
