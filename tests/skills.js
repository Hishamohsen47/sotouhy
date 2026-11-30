// Checks the life bar, mana and the three mana skills (nova, bolts, ward). Saves a screenshot to tests/out/.
const load=require('./_load');const fs=require('fs'),path=require('path');
(async()=>{const {browser,page,errors}=await load();const out=path.join(__dirname,'out');fs.mkdirSync(out,{recursive:true});
 await page.click('#startBtn');await page.waitForTimeout(3600);
 const res=[];
 for(const sk of ['nova','bolts','ward']){
  const r=await page.evaluate(sk=>{const G=window.__sotouhy,P=G.P,L=G.L;P.skill=sk;P.mana=P.manaMax;P.skillCd=0;
    const b=L.blds.find(b=>b.x>P.x+200)||L.blds[1];
    L.enemies.push({type:'smoke',x:P.x+90,y:P.y-6,w:24,h:40,hp:30,max:30,vx:0,vy:0,face:-1,state:'idle',t:0,cd:5,minX:P.x-200,maxX:P.x+300,flash:0,kbT:0,anim:0,dead:false});
    const m0=P.mana,hp0=L.enemies.filter(e=>!e.dead).reduce((a,e)=>a+e.hp,0);
    window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyQ'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyQ'}));
    G.step(1.2);const hp1=L.enemies.filter(e=>!e.dead).reduce((a,e)=>a+e.hp,0);
    return {sk,manaSpent:Math.round(m0-P.mana+1.2*2.5),enemyDamage:Math.round(hp0-hp1),ward:+P.ward.toFixed(2)}},sk);
  res.push(r)}
 const h=await page.evaluate(()=>{const G=window.__sotouhy,P=G.P;P.inv=0;P.dashT=0;P.ward=0;const a=P.hp;
   G.L.proj.push({kind:'fire',x:P.x+10,y:P.y+15,vx:0,vy:0,t:0});G.step(0.05);return {before:a,after:P.hp,trail:Math.round(P.trail)}});
 await page.waitForTimeout(150);await page.screenshot({path:path.join(out,'hud.png')});
 console.log(JSON.stringify(res));console.log('hurt by fireball:',JSON.stringify(h));
 console.log(errors.join('\n')||'no errors');if(errors.length)process.exitCode=1;await browser.close();})();
