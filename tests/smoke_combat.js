// Starts a run, fights, beats the Giza boss with extra life, checks for JavaScript errors.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();
 await page.evaluate(()=>document.getElementById('gfxBtn').click());await page.click('#startBtn');await page.waitForTimeout(3300);
 for(let i=0;i<10;i++){await page.keyboard.press('KeyJ');await page.waitForTimeout(90)}
 await page.keyboard.press('KeyK');await page.keyboard.press('ShiftLeft');
 for(let i=0;i<4;i++){await page.keyboard.press('KeyN');await page.waitForTimeout(400)} // cycle radio stations
 await page.evaluate(()=>window.__sotouhy.start(3,0));await page.waitForTimeout(3300);
 await page.evaluate(()=>{const G=window.__sotouhy,b=G.L.door.bld;G.P.x=b.x+160;G.P.y=b.top-34;G.P.max=1500;G.P.hp=1500});
 const t0=Date.now();
 while(Date.now()-t0<45000){const st=await page.evaluate(()=>{const G=window.__sotouhy,B=G.L.boss;if(!B)return 'wait';if(B.dead)return 'dead';const bx=B.x+32;G.K.ArrowRight=bx>G.P.x+30;G.K.ArrowLeft=bx<G.P.x-20;return 'fight'});
   if(st==='dead')break;await page.keyboard.press('KeyJ');await page.waitForTimeout(60)}
 const r=await page.evaluate(()=>{const G=window.__sotouhy;return {bossDead:!!(G.L.boss&&G.L.boss.dead),life:G.P.hp}});
 await page.evaluate(()=>document.getElementById('gfxBtn').click());await page.waitForTimeout(500);console.log('boss beaten:',r.bossDead,'life left (of 1500):',r.life);
 console.log(errors.join('\n')||'no errors');if(errors.length)process.exitCode=1;await browser.close();})();
