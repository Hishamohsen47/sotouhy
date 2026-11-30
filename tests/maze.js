// 0.1 maze: every room template is reachable, and keys, vaults, chests, secrets, kiosks, the map and exits work.
// Usage: node tests/maze.js
const load=require('./_load');
// approximate template reachability: standable tiles + jump arcs
function check(t){
  const errs=[];const g=t.rows;
  if(g.length!==18)errs.push('rows '+g.length);
  g.forEach((r,i)=>{if(r.length!==32)errs.push(`row ${i} len ${r.length}`)});
  if(errs.length)return errs;
  const grid=g.map(r=>r.split(''));
  const roof=t.kind==='roof'||t.kind==='arena';
  for(let r=roof?0:12;r<=15;r++){grid[r][0]=grid[r][1]='.';grid[r][30]=grid[r][31]='.'}
  const inb=(c,r)=>r>=0&&r<18&&c>=0&&c<32;
  const solid=(c,r)=>inb(c,r)&&grid[r][c]==='#';
  const sup=(c,r)=>inb(c,r)&&(solid(c,r)||grid[r][c]==='='||grid[r][c]==='P'||grid[r][c]==='~');
  const air=(c,r)=>r<0||!solid(c,r);
  const stand=(c,r)=>sup(c,r)&&air(c,r-1)&&air(c,r-2);
  if(!t.noShaft){for(let r=16;r<18;r++)for(let c=12;c<20;c++)if(grid[r][c]!=='#')errs.push(`centre floor ${c},${r}`)}
  for(const c of [0,1,2,29,30,31])for(const r of [16,17])if(grid[r][c]!=='#')errs.push(`side floor ${c},${r}`);
  const key=(c,r)=>c+','+r;
  function reach(sc,sr){
    const seen=new Set([key(sc,sr)]),q=[[sc,sr]];
    while(q.length){
      const [c,r]=q.shift();
      const add=(c2,r2)=>{if(c2<0||c2>31||!stand(c2,r2))return;const k=key(c2,r2);if(!seen.has(k)){seen.add(k);q.push([c2,r2])}};
      for(const d of [-1,1]){
        const c2=c+d;
        if(stand(c2,r))add(c2,r);
        else if(air(c2,r)&&air(c2,r-1)&&air(c2,r-2)){let r2=r;while(r2<18&&!sup(c2,r2))r2++;if(r2<18)add(c2,r2)}
      }
      for(let dr=-3;dr<=6;dr++){
        const up=-dr,maxdx=up>=3?1:up===2?3:up===1?4:5;
        let head=true;
        for(let k=1;k<=Math.max(2,up+2);k++){if(!air(c,r-k)){head=false;break}}
        if(!head&&up>0)continue;
        for(let dc=-maxdx;dc<=maxdx;dc++){if(dc||dr)add(c+dc,r+dr)}
      }
    }
    return seen;
  }
  const pts={L:[1,16],R:[30,16]};if(!t.noShaft)pts.C=[15,16];
  for(const a in pts){
    const s=reach(...pts[a]);
    for(const b in pts)if(!s.has(key(...pts[b])))errs.push(`${a}->${b} unreachable`);
    if(a!=='L')continue;
    for(let r=0;r<18;r++)for(let c=0;c<32;c++){
      const m=g[r][c];if(!'$cKxt'.includes(m))continue;
      if(m==='c'){let ok=false;for(let k=0;k<=3;k++)for(let dc=-1;dc<=1;dc++)if(s.has(key(c+dc,r+1+k)))ok=true;if(!ok)errs.push(`coin ${c},${r} unreachable`);continue}
      let r2=r;while(r2<18&&!sup(c,r2))r2++;
      if(!s.has(key(c,r2)))errs.push(`marker ${m} at ${c},${r} unreachable`);
    }
  }
  return errs;
}
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 const rooms=await page.evaluate(()=>window.__sotouhy.ROOMS);
 for(const t of rooms){const e=check(t);if(e.length)fail(`room ${t.id}: ${e.join('; ')}`)}
 console.log(`rooms checked: ${rooms.length}`);
 const r=await page.evaluate(()=>{const G=window.__sotouhy,out={};document.getElementById('title').hidden=true;
  // same seed, same city
  G.start(0,0,777);const a=JSON.stringify(G.L.maze.cells.map(c=>c.tpl+c.flip));G.start(0,0,777);out.same=a===JSON.stringify(G.L.maze.cells.map(c=>c.tpl+c.flip));
  out.exits=G.L.exits.map(e=>e.to).sort().join(',');
  // find a seed with a vault and test key + lock + trunk
  let seed=1;for(;seed<200;seed++){G.start(1,0,seed);if(G.L.key&&G.L.locks.length)break}
  const L=G.L,P=G.P;P.hp=P.max=9999;const lk=L.locks[0];
  P.x=lk.x-40;P.y=lk.y+lk.h-P.h;G.step(0.1);out.lockedSolid=L.solids.includes(lk);
  P.x=L.key.x-10;P.y=L.key.y-17;G.step(0.05);out.key=!!L.hasKey;
  P.x=lk.x-30;P.y=lk.hatch?lk.y-P.h-2:lk.y+lk.h-P.h;G.step(0.05);out.unlocked=lk.open&&!L.solids.includes(lk);
  const ch=L.chests.find(c=>c.big);const coins=G.run.coins;P.x=ch.x+6;P.y=ch.y;G.step(0.05);out.trunk=ch.open&&G.run.coins>coins;
  // cracked walls break after two hits
  let cs=null;for(seed=1;seed<300&&!cs;seed++){G.start(0,0,seed);cs=G.L.solids.find(s=>s.crack)}
  if(cs){const lows=G.L.solids.filter(s=>s.crack&&s.x===cs.x).sort((a,b)=>b.y-a.y);cs=lows[0];}
  if(cs){const L2=G.L,right=G.tileAt(cs.x+45,cs.y+15)!=='#'&&G.tileAt(cs.x+45,cs.y+15)!=='w';
    for(let i=0;i<3;i++){G.P.x=right?cs.x+31:cs.x-21;let fy=cs.y+30;while(G.tileAt(right?cs.x+45:cs.x-15,fy+2)==='.'&&fy<cs.y+200)fy+=30;G.P.y=fy-G.P.h;G.P.vy=0;G.P.face=right?-1:1;G.P.atk=null;G.P.dashT=0;
      window.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyJ'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'KeyJ'}));G.step(0.3)}
    out.crack=!L2.solids.includes(cs)}
  // kiosk travel and the map
  for(seed=1;seed<100;seed++){G.start(0,0,seed);if(G.L.kiosks.length>=2)break}
  const ks=G.L.kiosks;ks.forEach(k=>k.on=true);const k0=ks[0],k1=ks[ks.length-1];G.P.x=k0.x+20;G.P.y=k0.y+k0.h-G.P.h;G.step(0.1);
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'ArrowDown'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'ArrowDown'}));out.mapTravel=G.MAP.open&&G.MAP.travel;
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'ArrowLeft'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'ArrowLeft'}));
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'Space'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'Space'}));G.step(0.1);
  out.travelled=!G.MAP.open&&Math.abs(G.P.x-(k1.x+20))<40;
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'Tab'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'Tab'}));const open=G.MAP.open;
  window.dispatchEvent(new KeyboardEvent('keydown',{code:'Escape'}));window.dispatchEvent(new KeyboardEvent('keyup',{code:'Escape'}));out.mapToggle=open&&!G.MAP.open&&G.state==='play';
  out.rooms=G.L.maze.seen.reduce((a,b)=>a+b,0);
  // Downtown's second exit sets the route to the other district
  G.start(0,0,777);const ex=G.L.exits[1];G.P.x=ex.x+10;G.P.y=ex.y+ex.h-G.P.h;G.step(0.1);out.route=G.run.route[1]===ex.to&&G.state==='deliver';
  // 0.2: placement sweep (nothing inside walls, on rebar or dishes, or stacked), elites, district rooms
  const ov=(a,b)=>a.x<b.x+b.w&&a.x+a.w>b.x&&a.y<b.y+b.h&&a.y+a.h>b.y;const bad=[];let elites=0,vaultGuard=0,vaults=0,wrongDist=0;
  for(const loop of [0,1])for(let d=0;d<4;d++)for(let sd=1;sd<=12;sd++){G.start(d,loop,sd);const L=G.L,id=d+','+loop+','+sd,walls=L.solids.filter(o=>o.wall||o.tank||o.hut||o.lock||o.crack);
   const things=L.kiosks.concat(L.exits,L.chests);
   for(const t of things){if(walls.some(w=>ov({x:t.x+3,y:t.y+3,w:t.w-6,h:t.h-6},w)))bad.push('in wall '+id);
     if(L.hazards.some(h=>ov(t,h))||L.dishes.some(b=>ov(t,{x:b.x,y:b.y-20,w:b.w,h:b.h+20})))bad.push('on hazard '+id);
     for(const u of things)if(u!==t&&ov(t,u))bad.push('stacked '+id)}
   for(const e of L.enemies)if(walls.some(w=>ov({x:e.x+2,y:e.y+2,w:e.w-4,h:e.h-4},w)))bad.push('enemy in wall '+id);
   if(L.kiosks.length!==L.maze.kioskCells.length)bad.push('kiosk missing '+id);
   elites+=L.enemies.filter(e=>e.elite).length;
   if(L.maze.vault>=0){vaults++;const v=L.maze.cells[L.maze.vault];if(L.enemies.some(e=>e.elite&&Math.floor(e.x/G.CW)===v.c&&Math.floor((e.y+e.h-2)/G.CH)===v.r))vaultGuard++}
   for(const c of L.maze.cells){const t=G.ROOMS.find(t=>t.id===c.tpl);if(t.dist&&!t.dist.includes(d))wrongDist++}}
  out.bad=bad.slice(0,5);out.badN=bad.length;out.elites=elites;out.vaultGuard=vaultGuard+'/'+vaults;out.wrongDist=wrongDist;
  // an elite drops more and counts toward the run stats
  G.start(1,0,5);G.P.hp=G.P.max=9999;const el=G.L.enemies.find(e=>e.elite)||G.L.enemies[0];el.elite=true;const o0=G.L.orbs.length;el.hp=1;G.P.x=el.x-30;G.P.y=el.y+el.h-G.P.h;
  const dmgE=window.__sotouhy.damageEnemy;if(dmgE)dmgE(el,5,0,false);else{el.hp=0}
  out.eliteDrops=G.L.orbs.length-o0;out.eliteStat=G.run.elites||0;
  return out});
 console.log(JSON.stringify(r));
 if(r.badN)fail('placement: '+r.bad.join(', '));if(r.elites<10||r.vaultGuard.split('/')[0]!==r.vaultGuard.split('/')[1])fail('elites '+r.elites+' vault '+r.vaultGuard);if(r.wrongDist)fail('district rooms in the wrong district');
 if(r.eliteDrops<6||r.eliteStat<1)fail('elite drops/stat');
 if(!r.same)fail('seeded layout not repeatable');if(r.exits!=='1,2')fail('Downtown exits '+r.exits);
 if(!r.lockedSolid||!r.key||!r.unlocked||!r.trunk)fail('key / vault');if(r.crack===false)fail('cracked wall');
 if(!r.mapTravel||!r.travelled||!r.mapToggle)fail('kiosk travel / map');if(!r.route)fail('second exit route');
 await page.waitForTimeout(300);
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
