const vm = require('node:vm'), fs = require('node:fs'), assert = require('node:assert/strict');
const script = fs.readFileSync('Background.js','utf8');
for (const host of ['music.youtube.com','accounts.google.com']) {
  const handlers = {}, window = {};
  let plays = 0, time = 0;
  const media = {paused:false,play(){ plays++; return Promise.resolve() }};
  const document = {hidden:false,querySelectorAll:()=>[media],
    addEventListener:(k,f)=>(handlers[k]??=[]).push(f)};
  window.top=window;
  vm.runInNewContext(script,{document,window,location:{hostname:host},navigator:{audioSession:{}},performance:{now:()=>time}});
  if (host!=='music.youtube.com') {assert.deepEqual(handlers,{});continue}
  const emit=k=>handlers[k].forEach(f=>f({target:media}));
  emit('play'); emit('pause'); assert.equal(plays,0);
  document.hidden=true; emit('visibilitychange');media.paused=true;
  emit('pause'); emit('pause'); assert.equal(plays,1);
  emit('visibilitychange'); emit('pause'); assert.equal(plays,1);
  media.paused=false;emit('visibilitychange');time=2000;emit('pause');assert.equal(plays,1);
}
console.log('Background transition simulations passed');
