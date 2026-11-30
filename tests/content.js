// 0.5 content: the wild kite dives and hurts, the umbrella floats you down, the new perks and workshop upgrades work, and the title and kiosk themes play.
// Usage: node tests/content.js
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.evaluate(()=>{document.getElementById('title').hidden=true});
 const r=await page.evaluate(()=>{const G=window.__sotouhy,K=G.K,out={};
  out.titleSong=G.Music.theme===G.THEMES.title;
  // kites spawn on roofs across seeds
  let kites=0,seed=1,kSeed=0;for(;seed<=40;seed++){G.start(seed%4,0,seed);const n=G.L.enemies.filter(e=>e.type==='kite').length;kites+=n;if(n&&!kSeed)kSeed=seed}out.kites=kites;
  // a kite above Nour winds up, dives and hits
  G.start(kSeed%4,0,kSeed);G.step(0.2);const P=G.P,L=G.L;P.hp=P.max=500;P.inv=0;L.enemies.forEach(e=>e.dead=true);
  const k=L.enemies.find(e=>e.type==='kite');k.dead=false;k.x=P.x-20;k.y=P.y-150;k.homeY=k.y;k.cd=0;k.state='idle';const hp0=P.hp;let dove=false;
  for(let i=0;i<240&&P.hp===hp0;i++){G.step(1/120);if(k.state==='dive')dove=true;K.ArrowLeft=K.ArrowRight=false}out.kiteDove=dove;out.kiteHit=P.hp<hp0;
  // the umbrella slows a fall while jump is held
  G.start(0,0,4242);G.step(0.3);const P2=G.P;P2.hp=P2.max=9999;G.L.enemies.forEach(e=>e.dead=true);P2.weapon='umbrella';P2.y-=500;P2.vy=0;P2.ground=false;K.Space=true;let mx=0;for(let i=0;i<90;i++){G.step(1/120);mx=Math.max(mx,P2.vy)}K.Space=false;out.umbrellaFall=Math.round(mx);
  P2.weapon='stick';P2.y-=500;P2.vy=0;P2.ground=false;K.Space=true;mx=0;for(let i=0;i<90;i++){G.step(1/120);mx=Math.max(mx,P2.vy)}K.Space=false;out.stickFall=Math.round(mx);
  // locksmith opens a vault without the key
  for(seed=1;seed<200;seed++){G.start(1,0,seed);if(G.L.locks.length)break}const lk=G.L.locks[0];G.P.hp=G.P.max=9999;G.perks().lock=true;G.L.hasKey=false;
  G.P.x=lk.x-30;G.P.y=lk.hatch?lk.y-G.P.h-2:lk.y+lk.h-G.P.h;G.step(0.05);out.locksmith=lk.open;
  // hot sauce burns an afreet next to you when you get hit
  G.start(0,0,4242);G.step(0.3);const P3=G.P;P3.hp=P3.max=500;P3.inv=0;P3.dashT=0;G.perks().shatta=true;const e=G.L.enemies.find(x=>!x.dead&&x.type==='smoke')||G.L.enemies[0];e.x=P3.x+20;e.minX=e.x-40;e.maxX=e.x+40;e.y=P3.y+P3.h-e.h;const eh=e.hp;
  G.L.proj.push({kind:'fire',x:P3.x+10,y:P3.y+15,vx:0,vy:0,t:0});G.step(0.02);out.shatta=e.hp<eh||e.dead;
  // second glass: the kiosk heals fully, and the kiosk tune plays
  G.perks().second=true;G.P.hp=10;G.showKiosk();out.second=G.P.hp===G.P.max;out.kioskSong=G.Music.theme===G.THEMES.kiosk;document.getElementById('kiosk').hidden=true;
  // Am Sayed's network: every kiosk is found from the start
  G.meta.lv.network=1;G.start(0,0,99);out.network=G.L.kiosks.every(k=>k.on);G.meta.lv.network=0;
  out.umbrellaInCrates=!!G.WEAPONS.umbrella;
  return out});
 console.log(JSON.stringify(r));
 if(!r.titleSong)fail('title theme');if(r.kites<5)fail('kites spawn '+r.kites);if(!r.kiteDove||!r.kiteHit)fail('kite dive');
 if(!(r.umbrellaFall<r.stickFall*0.6))fail('umbrella float '+r.umbrellaFall+' vs '+r.stickFall);if(!r.locksmith)fail('locksmith');if(!r.shatta)fail('hot sauce');
 if(!r.second||!r.kioskSong)fail('second glass / kiosk tune');if(!r.network)fail('network');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
