// Teta's radio: cycles every station (each plays ~1.5 s with drums on) and fails on any audio/JS error.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();await page.click('#startBtn');await page.waitForTimeout(3400);const seen=[];
 for(let i=0;i<9;i++){await page.keyboard.press('KeyN');await page.waitForTimeout(1500);seen.push(await page.evaluate(()=>document.getElementById('radioBtn').textContent))}
 const st=await page.evaluate(()=>({ac:window.__sotouhy.state}));
 console.log(seen.join(' | '));const names=new Set(seen);if(names.size<8){console.log('FAIL: only',names.size,'stations');process.exitCode=1}
 console.log(errors.join('\n')||'no errors');if(errors.length)process.exitCode=1;await browser.close();})();
