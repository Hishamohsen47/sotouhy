// Plays generated districts with a simple bot to check every level can be finished.
// Seeds are fixed so any failure can be replayed with __sotouhy.start(district,loop,seed).
// Usage: node tests/bot_levels.js   (prints one line per level; all should say "deliver")
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();
 const out=await page.evaluate(()=>{const G=window.__sotouhy;const res=[];
  for(const loop of [0,1])for(const d of [0,1,2])for(let trial=0;trial<3;trial++){
   G.start(d,loop,1000+loop*100+d*10+trial);const P=G.P,L=G.L;P.max=9999;P.hp=9999;let hold=0,hits=0,lastH=P.hp;G.K.Space=false;
   for(let i=0;i<120*150&&G.state==='play';i++){
    let go=true;const plank=L.oneway.find(o=>o.plank&&o.mover.x0>P.x-10&&o.mover.x0<P.x+140),onPlank=P.on&&P.on.plank;
    if(plank&&P.ground&&!onPlank&&plank.x>plank.mover.x0+4&&P.x+P.w>plank.mover.x0-30)go=false;
    if(onPlank)go=P.on.x>=P.on.mover.x1-2;G.K.ArrowRight=go;
    const ax=P.x+P.w+18,ay=P.y+P.h+4;
    const ground=L.solids.some(s=>ax>s.x&&ax<s.x+s.w&&s.y<ay+110&&s.y+s.h>ay-4)||L.oneway.some(o=>o.plank&&ax>o.x&&ax<o.x+o.w&&Math.abs(ay-o.y)<30);
    const dish=L.dishes.some(dd=>dd.x>P.x&&dd.x<P.x+140);
    const wall=L.solids.some(s=>s.y<P.y+P.h-2&&s.y>P.y-80&&s.x>=P.x+P.w-1&&s.x<P.x+P.w+30)||L.hazards.some(z=>z.x>P.x&&z.x<P.x+60);
    if(go&&P.ground&&!dish&&!plank&&!onPlank&&(!ground||wall)&&hold<=0){P.buffer=0.13;hold=40;G.K.Space=true}
    if(go&&onPlank&&wall&&hold<=0){P.buffer=0.13;hold=40;G.K.Space=true}
    if(hold>0&&--hold===0)G.K.Space=false;
    G.step(1/120);if(P.hp<lastH){hits++;lastH=P.hp}}
   res.push(`night ${loop+1} ${L.D.name.padEnd(14)} seed ${1000+loop*100+d*10+trial}: ${G.state==='deliver'?'deliver':'NOT FINISHED'} (hits ${hits})`)}
  return res});
 console.log(out.join('\n'));console.log(errors.join('\n')||'no errors');if(errors.length||out.some(l=>l.includes('NOT')))process.exitCode=1;await browser.close();})();
