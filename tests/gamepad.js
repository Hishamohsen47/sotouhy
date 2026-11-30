// Simulates an Xbox pad and a DualSense pad, checks detection, labels, menu select, movement and jump.
const load=require('./_load');
(async()=>{for(const id of ['Xbox Wireless Controller (STANDARD GAMEPAD)','DualSense Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)']){
 const {browser,page,errors}=await load({fakePad:id});
 const press=async(i,ms=120)=>{await page.evaluate(i=>__press(i,true),i);await page.waitForTimeout(ms);await page.evaluate(i=>__press(i,false),i);await page.waitForTimeout(120)};
 await press(0);console.log(id.split(' (')[0],'->',await page.evaluate(()=>document.getElementById('padStatus').textContent));
 await press(0);await page.waitForTimeout(3500);
 await page.evaluate(()=>{__pad.axes[0]=1});await page.waitForTimeout(600);const x=await page.evaluate(()=>window.__sotouhy.P.x);
 await press(0,250);console.log('  state',await page.evaluate(()=>window.__sotouhy.state),'moved to x',Math.round(x));
 console.log(' ',errors.join('\n')||'no errors');if(errors.length)process.exitCode=1;await browser.close()}})();
