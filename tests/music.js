// 0.4 music and cutscenes: every style renders clean (no NaN, no clipping, sane loudness, tidy low end), every sfx plays, every story card has both languages and a sketch.
// Usage: node tests/music.js
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 const r=await page.evaluate(async()=>{const G=window.__sotouhy,out={styles:{}};
  const pairs=[['shaabi','downtown'],['takht','islamic'],['tarab','zamalek'],['mahraganat','giza'],['boss','boss'],['cassette','downtown'],['mawwal','islamic'],['pop90','zamalek'],['title','title'],['kiosk','kiosk'],['sufi','islamic']];
  for(const [st,th] of pairs){const b=await G.renderTrack(st,th,10,{maqam:'hijaz',combat:0.7,startBar:8,intensity:0.8});const L=b.getChannelData(0);let pk=0,ss=0,nan=0;
   for(const x of L){if(x!==x)nan++;else{const a=Math.abs(x);if(a>pk)pk=a;ss+=x*x}}
   // low band share via a crude one-pole lowpass at ~150 Hz
   let lp=0,ls=0;const k=1-Math.exp(-2*Math.PI*150/b.sampleRate);for(const x of L){lp+=k*((x||0)-lp);ls+=lp*lp}
   out.styles[st]={pk:+pk.toFixed(2),rms:+(10*Math.log10(ss/L.length+1e-12)).toFixed(1),low:Math.round(100*ls/(ss+1e-12)),nan}}
  out.themes=Object.keys(G.THEMES).every(k=>{const t=G.THEMES[k];return t.A.reduce((a,n)=>a+n[1],0)===64&&t.B.reduce((a,n)=>a+n[1],0)===64});
  const cards=[];const S=G.STORY;for(const k of ['prologue','ending','truend','boss'])cards.push(...S[k]);S.dist.forEach(d=>d&&cards.push(...d));
  out.cards=cards.length;out.badCards=cards.filter(c=>!c[1]||!c[2]||!/[؀-ۿ]/.test(c[2])).length;out.noScene=cards.filter(c=>!c[3]).length;
  return out});
 for(const [st,v] of Object.entries(r.styles)){console.log(st.padEnd(11),JSON.stringify(v));
  if(v.nan)fail(st+' NaN');if(v.pk>=0.99)fail(st+' clips');if(v.rms<-27||v.rms>-16)fail(st+' loudness '+v.rms);if(v.low>32)fail(st+' too much bass '+v.low+'%')}
 if(!r.themes)fail('theme sections must be 64 sixteenths');
 console.log('story cards',r.cards,'bad',r.badCards,'without a sketch',r.noScene);if(r.badCards||r.noScene)fail('story cards');
 // every sound effect plays without throwing, and the cutscene canvas draws
 await page.evaluate(()=>{document.getElementById('title').hidden=true;window.__sotouhy.playStory(window.__sotouhy.STORY.dist[3],()=>{})});await page.waitForTimeout(300);
 const fx=await page.evaluate(()=>{const G=window.__sotouhy;const n=['blip','jump','djump','land','coin','bounce','hurt','dash','boop','deliver','pick','swing','hit','kill','tell','fire','boom','throw','orb','crate'];let bad=[];for(const s of n){try{G.sfx(s)}catch(e){bad.push(s+':'+e.message)}}
  const c=document.getElementById('stArt').getContext('2d').getImageData(0,0,720,300).data;let ink=0;for(let i=0;i<c.length;i+=4)if(c[i]<90&&c[i+1]<90)ink++;return {bad,ink}});
 if(fx.bad.length)fail('sfx '+fx.bad.join(', '));if(fx.ink<500)fail('sketch not drawn '+fx.ink);console.log('sfx ok, sketch ink px',fx.ink);
 await page.waitForTimeout(300);console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
