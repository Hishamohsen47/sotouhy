// v9: shisha afreet rings, frying-pan reflect, broom reach, down-slam pogo, CSV export, game-speed setting.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.click('#startBtn');await page.waitForTimeout(3500);
 const r=await page.evaluate(()=>{const G=window.__sotouhy;G.start(0,0,4242);G.step(0.5);const P=G.P,L=G.L,out={};P.hp=P.max=9999;P.inv=0;
  // shisha: spawn one in range, let it wind up and blow rings
  const e={type:'shisha',x:P.x+240,y:P.y-60,homeY:P.y-60,w:28,h:44,hp:36,max:36,vx:0,vy:0,face:-1,state:'idle',t:0,cd:0,minX:P.x,maxX:P.x+600,flash:0,kbT:0,anim:0,dead:false};L.enemies.push(e);
  G.step(0.9);out.rings=L.proj.filter(p=>p.kind==='ring').length;out.shishaState=e.state;e.dead=true;L.proj.length=0;
  // pan reflects a fireball into an enemy
  P.weapon='pan';P.face=1;P.atk=null;const tgt={type:'lantern',x:P.x+300,y:P.y-6,homeY:P.y-6,w:24,h:40,hp:200,max:200,vx:0,vy:0,face:-1,state:'idle',t:0,cd:99,minX:P.x+300,maxX:P.x+301,flash:0,kbT:0,anim:0,dead:false};L.enemies.push(tgt);
  L.proj.push({kind:'fire',x:P.x+P.w+20,y:P.y+P.h/2-4,vx:-200,vy:0,t:0});
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyJ'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyJ'}));G.step(0.12);
  out.reflected=L.proj.some(p=>p.kind==='rfire');G.step(1.0);out.panHit=Math.round(200-tgt.hp);tgt.dead=true;
  // broom reach: an enemy 70px away gets hit
  P.weapon='broom';P.atk=null;G.step(0.4);const far={type:'smoke',x:P.x+P.w+50,y:P.y-6,w:24,h:40,hp:200,max:200,vx:0,vy:0,face:-1,state:'idle',t:0,cd:99,minX:P.x+P.w+50,maxX:P.x+P.w+51,flash:0,kbT:0,anim:0,dead:false};L.enemies.push(far);
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyJ'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyJ'}));G.step(0.3);out.broomHit=Math.round(200-far.hp);far.dead=true;
  // down-slam onto an enemy below: damage + bounce
  const low={type:'smoke',x:P.x-2,y:P.y-6,w:24,h:40,hp:200,max:200,vx:0,vy:0,face:-1,state:'idle',t:0,cd:99,minX:P.x-2,maxX:P.x-1,flash:0,kbT:0,anim:0,dead:false};L.enemies.push(low);
  P.y-=160;P.vy=0;P.ground=false;P.atk=null;G.K.ArrowDown=true;window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyJ'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyJ'}));G.K.ArrowDown=false;
  let bounced=false;for(let i=0;i<60;i++){G.step(1/120);if(P.vy<-300)bounced=true}out.slamHit=Math.round(200-low.hp);out.bounced=bounced;low.dead=true;
  return out});
 console.log(JSON.stringify(r));
 if(r.rings<1)fail('shisha did not blow rings');if(!r.reflected||r.panHit<25)fail('pan reflect');if(r.broomHit<9)fail('broom reach');if(r.slamHit<20||!r.bounced)fail('down-slam');
 // CSV export after a death
 const csv=await page.evaluate(()=>{const G=window.__sotouhy;G.P.hp=1;G.P.max=100;G.P.inv=0;G.P.dashT=0;G.P.ward=0;G.L.proj.push({kind:'fire',x:G.P.x+10,y:G.P.y+15,vx:0,vy:0,t:0});G.step(0.1);return G.state});
 await page.waitForTimeout(1800);
 const dl=page.waitForEvent('download',{timeout:3000}).catch(()=>null);await page.click('#csvBtn');const d=await dl;
 const rows=await page.evaluate(()=>(JSON.parse(localStorage.getItem('sotouhy.meta')).log||[]).length);
 console.log('death state',csv,'log rows',rows,'download',d?d.suggestedFilename():'none');if(rows<1||!d)fail('csv export');
 // game speed setting cycles and saves
 await page.evaluate(()=>{document.getElementById('over').hidden=true;document.getElementById('title').hidden=false});await page.keyboard.press('KeyO');await page.click('#setList button[data-k="speed"]');
 const sp=await page.evaluate(()=>JSON.parse(localStorage.getItem('sotouhy.settings')).speed);console.log('speed',sp);if(sp!==85)fail('speed setting');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close();})();
