// 0.6 combat: combos build and break, elite traits (armoured, fiery, quick), Al-Mansi's third phase and the photograph storm, pigeons that scatter.
// Usage: node tests/combat6.js
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.evaluate(()=>{document.getElementById('title').hidden=true});
 const r=await page.evaluate(()=>{const G=window.__sotouhy,out={};const key=c=>{window.dispatchEvent(new KeyboardEvent('keydown',{code:c}));window.dispatchEvent(new KeyboardEvent('keyup',{code:c}))};
  // combo: hit a tough dummy 8 times, the counter grows and damage rises, a hit breaks it
  G.start(0,0,4242);G.step(0.3);const P=G.P,L=G.L;P.hp=P.max=9999;L.enemies.forEach(e=>e.dead=true);
  const d=L.enemies.find(e=>e.type==='smoke');d.dead=false;d.hp=d.max=99999;d.cd=99;d.elite=false;d.armor=0;
  const dmgs=[];for(let i=0;i<8;i++){d.x=P.x+28;d.y=P.y+P.h-d.h;d.minX=d.x-5;d.maxX=d.x+5;d.state='idle';d.cd=99;P.face=1;P.atk=null;P.dashT=0;const h0=d.hp;key('KeyJ');G.step(0.45);dmgs.push(Math.round(h0-d.hp))}
  out.combo=P.combo;out.best=G.run.bestCombo;out.dmgs=dmgs.join(',');P.inv=0;P.dashT=0;L.proj.push({kind:'fire',x:P.x+10,y:P.y+15,vx:0,vy:0,t:0});G.step(0.02);out.broken=P.combo===0;
  // armoured elite: plain hits are blocked, a crit breaks the armour
  const a=d;a.elite=true;a.trait='armor';a.armor=3;a.hp=100;G.damageEnemy(a,10,0,false);out.armorBlock=a.hp===100&&a.armor===2;G.damageEnemy(a,10,0,true);out.armorBreak=a.armor===0&&a.hp<100;
  // fiery elite bursts into fireballs
  const f=L.enemies.find(e=>e!==a&&e.type==='smoke')||L.enemies.find(e=>e!==a);f.dead=false;f.elite=true;f.trait='fiery';f.hp=1;f.armor=0;const p0=L.proj.length;G.damageEnemy(f,5,0,false);out.fiery=L.proj.filter(p=>p.kind==='fire').length>=6&&f.dead;
  // elites get traits from the maze generator
  const tr={};for(let s=1;s<=30;s++){G.start(s%4,0,s);for(const e of G.L.enemies)if(e.elite)tr[e.trait]=(tr[e.trait]||0)+1}out.traits=JSON.stringify(tr);
  // boss: phase 3 below a quarter of its life, then a photograph storm that can hurt
  G.start(3,0,777);G.step(1);G.spawnBoss();document.getElementById('story').hidden=true;if(G.state==='cut'){document.getElementById('stSkip').click()}
  const b=G.L.boss;G.P.hp=G.P.max=9999;G.P.x=b.x-150;G.P.y=b.top-G.P.h-2;G.P.vy=0;b.phase=2;b.hp=b.max*0.2;b.cd=0;b.state='idle';for(let i=0;i<240&&!G.L.proj.some(p=>p.kind==='photo');i++)G.step(1/120);
  out.phase3=b.phase===3;const ph=G.L.proj.filter(p=>p.kind==='photo');out.photos=ph.length;
  if(ph[0]){G.P.inv=0;G.P.dashT=0;const p=ph[0];p.t=0;p.x=G.P.x+10;p.y=G.P.y-30;const h=G.P.hp;for(let i=0;i<60&&G.P.hp===h;i++){G.step(1/120);G.P.inv=Math.min(G.P.inv,0)}out.photoHit=G.P.hp<h}
  // pigeons on a hut fly off when Nour comes close
  let found=false;for(let s=1;s<200&&!found;s++)for(let dd=0;dd<4&&!found;dd++){G.start(dd,0,s);if(G.L.perch&&G.L.perch.length){found=true;const pb=G.L.perch[0];G.P.x=pb.x-40;G.P.y=pb.y-G.P.h;G.P.vy=0;G.step(0.1);out.pigeons=G.L.perch.some(x=>x.st)}}
  return out});
 console.log(JSON.stringify(r));
 const dm=r.dmgs.split(',').map(Number);
 if(r.combo<8||r.best<8)fail('combo count');if(!(dm[7]>dm[0]))fail('combo damage bonus '+r.dmgs);if(!r.broken)fail('combo breaks on hit');
 if(!r.armorBlock||!r.armorBreak)fail('armoured elite');if(!r.fiery)fail('fiery elite');
 const t=JSON.parse(r.traits);if(!t.quick||!t.armor||!t.fiery)fail('elite traits '+r.traits);
 if(!r.phase3||r.photos<5||!r.photoHit)fail('boss phase 3 / photographs');if(!r.pigeons)fail('pigeons');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
