// Switches to the Egyptian Arabic version, plays into the first kiosk and checks RTL layout and translated text. Screenshots go to tests/out/.
const load=require('./_load');const fs=require('fs'),path=require('path');
(async()=>{const {browser,page,errors}=await load();const out=path.join(__dirname,'out');fs.mkdirSync(out,{recursive:true});
 await page.click('#langBtn');await page.waitForTimeout(400);
 const t=await page.evaluate(()=>({dir:document.documentElement.dir,start:document.getElementById('startBtn').textContent,shop:document.querySelector('#shop b').textContent}));
 await page.click('#startBtn');await page.waitForTimeout(4000);await page.screenshot({path:path.join(out,'arabic_play.png')});
 await page.evaluate(()=>{const G=window.__sotouhy;G.P.x=G.L.doorZone.x+10;G.P.y=G.L.doorZone.y+100});await page.waitForTimeout(4300);
 const k=await page.evaluate(()=>({kiosk:!document.getElementById('kiosk').hidden,title:document.getElementById('kTitle').textContent,perk:document.querySelector('#perkList b').textContent}));
 await page.screenshot({path:path.join(out,'arabic_kiosk.png')});
 await page.click('#langBtn').catch(()=>{});
 console.log(JSON.stringify(t));console.log(JSON.stringify(k));
 const ok=t.dir==='rtl'&&/[؀-ۿ]/.test(t.start+t.shop+k.title+k.perk)&&k.kiosk;console.log(ok?'arabic OK':'arabic FAILED');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close();})();
