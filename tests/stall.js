// 0.6 Am Sayed's stall: money names, buying, not enough money, rerolls get pricier, haggling, and the score still counts spent money.
// Usage: node tests/stall.js
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.evaluate(()=>{document.getElementById('title').hidden=true});
 const r=await page.evaluate(()=>{const G=window.__sotouhy,out={};const $=id=>document.getElementById(id);
  out.m=[G.money(7),G.money(100),G.money(234)];
  G.start(0,0,4242);G.step(0.2);G.run.coins=60;G.P.max=100;G.P.hp=10;G.showKiosk();
  out.open=!$('kiosk').hidden&&$('shopList').children.length===6;out.purse=$('shopPurse').textContent;
  const btn=id=>$('shopList').querySelector(`[data-id="${id}"]`);
  const s0=G.score();btn('shai').click();out.shai={hp:G.P.hp,coins:G.run.coins};out.scoreKept=G.score()===s0;
  const p1=btn('reroll').querySelector('.cost').textContent;btn('reroll').click();const p2=btn('reroll').querySelector('.cost').textContent;out.reroll=[p1,p2];
  G.run.coins=5;btn('koshary').click();out.broke=G.P.max===100&&G.run.coins===5&&$('shopMsg').textContent.length>5;
  btn('haggle').click();out.haggled=btn('haggle').disabled;
  out.perks=$('perkList').children.length;$('kiosk').hidden=true;
  return out});
 console.log(JSON.stringify(r));
 if(r.m[0]!=='7 gineih'||r.m[1]!=='1 big bareeza'||r.m[2]!=='2 big bareezas + 34 gineih')fail('money names '+r.m);
 if(!r.open||!r.purse.includes('60'))fail('stall open');if(r.shai.hp!==70||r.shai.coins!==48||!r.scoreKept)fail('buy shai');
 if(!(parseInt(r.reroll[1])>parseInt(r.reroll[0])))fail('reroll price');if(!r.broke)fail('not enough money');if(!r.haggled)fail('haggle');if(r.perks<3)fail('perks after reroll');
 // Arabic money names
 await page.evaluate(()=>document.getElementById('langBtn').click());
 const ar=await page.evaluate(()=>window.__sotouhy.money(150));console.log('ar',ar);if(ar!=='بريزة كبيرة و50 جنيه')fail('arabic money '+ar);
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
