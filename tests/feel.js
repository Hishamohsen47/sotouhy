// Checks the v7 feel pass: charged heavy attack, wall slide + wall jump, and the settings menu.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 // settings menu from the title
 await page.keyboard.press('KeyO');await page.waitForTimeout(100);
 const s=await page.evaluate(()=>({open:!document.getElementById('settings').hidden,title:!document.getElementById('title').hidden,n:document.querySelectorAll('#setList button').length}));
 if(!s.open||s.title||s.n!==6)fail('settings did not open '+JSON.stringify(s));
 await page.click('#setList button[data-k="shake"]');
 const saved=await page.evaluate(()=>JSON.parse(localStorage.getItem('sotouhy.settings')||'{}').shake);
 if(saved!==50)fail('shake not saved: '+saved);
 await page.keyboard.press('Escape');await page.waitForTimeout(100);
 const back=await page.evaluate(()=>!document.getElementById('title').hidden&&document.getElementById('settings').hidden);
 if(!back)fail('settings did not close back to the title');
 console.log('settings:',JSON.stringify(s),'shake saved',saved,'closed',back);
 await page.click('#startBtn');await page.waitForTimeout(3600);
 // heavy attack: hold J, then release
 const hv=await page.evaluate(()=>{const G=window.__sotouhy,P=G.P,L=G.L;P.weapon='stick';P.atk=null;P.chg=-1;
   const e={type:'smoke',x:P.x+P.w+10,y:P.y-6,w:24,h:40,hp:500,max:500,vx:0,vy:0,face:-1,state:'idle',t:0,cd:99,minX:P.x+P.w+10,maxX:P.x+P.w+11,flash:0,kbT:0,anim:0,dead:false};L.enemies.push(e);P.face=1;
   window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyJ'}));G.step(0.6);const charged=P.chg>=0.42;
   e.x=P.x+P.w+10;window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyJ'}));G.step(0.02);const heavy=!!(P.atk&&P.atk.heavy);G.step(0.5);
   return {charged,heavy,damage:Math.round(500-e.hp)}});
 if(!hv.charged||!hv.heavy||hv.damage<40)fail('heavy attack '+JSON.stringify(hv));
 console.log('heavy:',JSON.stringify(hv));
 // wall slide and wall jump on the side of a building
 const wj=await page.evaluate(()=>{const G=window.__sotouhy,P=G.P,L=G.L,K=G.K;const b=L.blds[2];
   P.x=b.x-P.w-1;P.y=b.top+70;P.vx=100;P.vy=300;P.ground=false;P.dashT=0;P.wallJ=0;P.inv=5;K.ArrowRight=true;G.step(0.15);
   const sliding=P.sliding,vy=Math.round(P.vy);
   window.dispatchEvent(new KeyboardEvent('keydown',{code:'Space'}));G.step(0.03);const vx2=Math.round(P.vx),vy2=Math.round(P.vy);
   window.dispatchEvent(new KeyboardEvent('keyup',{code:'Space'}));K.ArrowRight=false;return {sliding,vy,vx2,vy2,wallJ:P.wallJ}});
 if(!wj.sliding||wj.vy>170||wj.vx2>=0||wj.vy2>=0)fail('wall jump '+JSON.stringify(wj));
 console.log('wall:',JSON.stringify(wj));
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close();})();
