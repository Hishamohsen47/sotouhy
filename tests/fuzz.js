// Bug sweep: mashes random inputs in every district (both languages, both graphics modes) and fails on any JS error or NaN in the player state.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let bad=[];
 const keys=['ArrowLeft','ArrowRight','Space','KeyJ','KeyK','KeyQ','ShiftLeft','KeyO','KeyP'];
 for(const [d,lp,lang,gfx] of [[0,0,'en','full'],[1,0,'ar','full'],[2,1,'en','light'],[3,0,'ar','light'],[3,1,'en','full']]){
  const r=await page.evaluate(async([d,lp,lang,gfx,keys])=>{
   localStorage.setItem('sotouhy.lang',lang);localStorage.setItem('sotouhy.gfx',gfx);
   const G=window.__sotouhy;['title','kiosk','over','settings'].forEach(id=>document.getElementById(id).hidden=true);
   G.start(d,lp,4242+d);G.step(3.2);G.P.hp=G.P.max=99999;const held=new Set();let rnd=1;const R=()=>(rnd=(rnd*16807)%2147483647)/2147483647;
   for(let i=0;i<900;i++){ // ~45 s of play in 0.05 s slices
     const k=keys[Math.floor(R()*keys.length)];
     if(k==='KeyO'||k==='KeyP'){if(R()<0.02){window.dispatchEvent(new KeyboardEvent('keydown',{code:k}));window.dispatchEvent(new KeyboardEvent('keyup',{code:k}));window.dispatchEvent(new KeyboardEvent('keydown',{code:'Escape'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'Escape'}));}}
     else if(held.has(k)){held.delete(k);window.dispatchEvent(new KeyboardEvent('keyup',{code:k}))}else{held.add(k);window.dispatchEvent(new KeyboardEvent('keydown',{code:k}))}
     if(R()<0.5&&!held.has('ArrowRight')){held.add('ArrowRight');window.dispatchEvent(new KeyboardEvent('keydown',{code:'ArrowRight'}))}
     if(document.getElementById('settings').hidden===false){document.getElementById('setBack').click()}
     if(i%40===0)await new Promise(r=>setTimeout(r,16)); // let a few real frames render
     G.step(0.05);if(G.state!=='play')break;
     const P=G.P;if(![P.x,P.y,P.vx,P.vy,P.hp,P.mana].every(Number.isFinite))return {d,err:'NaN in player',P:{x:P.x,y:P.y,vx:P.vx,vy:P.vy}};
   }
   for(const k of held)window.dispatchEvent(new KeyboardEvent('keyup',{code:k}));
   return {d,lp,lang,gfx,state:G.state,x:Math.round(G.P.x),len:G.L.len,kills:G.run.kills}},[d,lp,lang,gfx,keys]);
  console.log(JSON.stringify(r));if(r.err)bad.push(r);
  await page.evaluate(()=>{const G=window.__sotouhy;if(G.state==='play'){}});
 }
 await page.waitForTimeout(300);
 console.log(errors.join('\n')||'no errors');if(errors.length||bad.length)process.exitCode=1;await browser.close();})();
