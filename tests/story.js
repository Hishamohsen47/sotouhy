// Story: first-run prologue, kiosk radio lines, notebook unlocks and the ending cutscene.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load({fresh:true});let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.evaluate(()=>localStorage.removeItem('sotouhy.meta'));await page.reload();await page.waitForTimeout(800);
 await page.click('#startBtn');await page.waitForTimeout(200);
 const pro=await page.evaluate(()=>({open:!document.getElementById('story').hidden,count:document.getElementById('stCount').textContent,who:document.getElementById('stWho').hidden}));
 if(!pro.open||pro.count!=='1 / 6')fail('prologue '+JSON.stringify(pro));
 for(let i=0;i<6;i++){await page.click('#stNext');await page.waitForTimeout(60)}
 await page.waitForTimeout(3400);
 const st=await page.evaluate(()=>({state:window.__sotouhy.state,story:JSON.parse(localStorage.getItem('sotouhy.meta')).story}));
 if(st.state!=='play'||!st.story.includes('city'))fail('after prologue '+JSON.stringify(st));
 console.log('prologue:',JSON.stringify(pro),'->',JSON.stringify(st));
 // deliver Downtown -> kiosk with radio lines and a new page
 await page.evaluate(()=>{const G=window.__sotouhy;G.P.x=G.L.doorZone.x+40;G.P.y=G.L.doorZone.y+G.L.doorZone.h-G.P.h-2;G.step(0.05)});
 await page.waitForTimeout(2800);
 const k=await page.evaluate(()=>({kiosk:!document.getElementById('kiosk').hidden,lines:document.querySelectorAll('#kRadio>div').length,txt:document.getElementById('kRadio').textContent.slice(0,60),story:JSON.parse(localStorage.getItem('sotouhy.meta')).story}));
 if(!k.kiosk||k.lines!==2||!k.story.includes('downtown'))fail('kiosk '+JSON.stringify(k));
 console.log('kiosk:',JSON.stringify(k));
 // Giza: boss down, deliver -> ending cutscene -> results
 await page.evaluate(()=>{document.getElementById('kiosk').hidden=true;const G=window.__sotouhy;G.start(3,0,777);G.step(3.2);G.spawnBoss()});
 await page.waitForTimeout(200);
 const bi=await page.evaluate(()=>({open:!document.getElementById('story').hidden,count:document.getElementById('stCount').textContent,state:window.__sotouhy.state}));
 if(!bi.open||bi.count!=='1 / 4'||bi.state!=='cut')fail('boss intro '+JSON.stringify(bi));
 await page.click('#stSkip');console.log('boss intro:',JSON.stringify(bi));
 await page.evaluate(()=>{const G=window.__sotouhy;if(G.state!=='play')throw new Error('not back to play');G.L.boss.dead=true;G.P.x=G.L.doorZone.x+40;G.P.y=G.L.doorZone.y+G.L.doorZone.h-G.P.h-2;G.step(0.05)});
 await page.waitForTimeout(2800);
 const en=await page.evaluate(()=>({open:!document.getElementById('story').hidden,count:document.getElementById('stCount').textContent}));
 if(!en.open||en.count!=='1 / 10')fail('ending '+JSON.stringify(en));
 await page.click('#stSkip');await page.waitForTimeout(200);
 const ov=await page.evaluate(()=>!document.getElementById('over').hidden&&document.getElementById('loopBtn').hidden===false);
 if(!ov)fail('results after ending');
 console.log('ending:',JSON.stringify(en),'results',ov);
 // notebook in Arabic
 await page.evaluate(()=>{document.getElementById('over').hidden=true;document.getElementById('title').hidden=false});
 await page.click('#langBtn');await page.click('#nbBtn');await page.waitForTimeout(100);
 const nb=await page.evaluate(()=>({n:document.querySelectorAll('#pageList .page').length,open:document.querySelectorAll('#pageList .page:not(.locked)').length,count:document.getElementById('pageCount').textContent,first:document.querySelector('#pageList .page b').textContent}));
 if(nb.n!==12||nb.open<3)fail('notebook '+JSON.stringify(nb));
 console.log('notebook:',JSON.stringify(nb));
 await page.keyboard.press('Escape');await page.click('#langBtn');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close();})();
