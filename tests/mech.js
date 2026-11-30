// 0.3: ledge mantle, fast-fall, perfect dodge, and the map's known rooms, cursor, waypoint route and room names.
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();let ok=true;const fail=m=>{ok=false;console.log('FAIL',m)};
 await page.evaluate(()=>{document.getElementById('title').hidden=true});
 const r=await page.evaluate(()=>{const G=window.__sotouhy,K=G.K,out={};const key=c=>{window.dispatchEvent(new KeyboardEvent('keydown',{code:c}));window.dispatchEvent(new KeyboardEvent('keyup',{code:c}))};
  G.start(0,0,4242);G.step(0.3);const P=G.P,L=G.L,T=L.maze.tiles;P.hp=P.max=9999;L.enemies.forEach(e=>e.dead=true);
  // mantle: find a ledge with open air on its left, put Nour beside it with the top at chest height, push right
  let spot=null;for(let r=3;r<T.length-1&&!spot;r++)for(let x=3;x<T[0].length-3;x++){if(x%32<4||x%32>27)continue;
    if(T[r][x]==='#'&&T[r-1][x]==='.'&&T[r-2][x]==='.'&&T[r-1][x+1]!=='#'&&T[r-2][x+1]!=='#'&&['.'].includes(T[r][x-1])&&T[r-1][x-1]==='.'&&T[r-2][x-1]==='.'&&T[r+1][x-1]==='.'&&T[r][x-2]==='.'){spot={x,r};break}}
  out.ledge=!!spot;if(spot){P.x=spot.x*G.TS-P.w-1;P.y=spot.r*G.TS-12;P.vx=0;P.vy=-40;P.ground=false;P.mantles=0;K.ArrowRight=true;G.step(0.25);K.ArrowRight=false;
    out.mantle=P.mantles>0&&Math.abs(P.y+P.h-spot.r*G.TS)<4}
  // fast-fall: holding down in the air goes past the normal 950 fall speed
  G.start(0,0,4242);G.step(0.3);P.hp=P.max=9999;P.y-=700;P.vy=0;P.ground=false;K.ArrowDown=true;let mx=0;for(let i=0;i<70;i++){G.step(1/120);mx=Math.max(mx,P.vy)}K.ArrowDown=false;out.fastFall=Math.round(mx);
  // perfect dodge: roll through a fireball, take no damage, get mana back
  G.start(1,0,77);G.step(0.4);const P2=G.P,L2=G.L;P2.hp=P2.max=100;P2.mana=0;L2.enemies.forEach(e=>e.dead=true);key('ShiftLeft');L2.proj.push({kind:'fire',x:P2.x+10,y:P2.y+15,vx:0,vy:0,t:0});G.step(0.05);
  out.dodge={hp:P2.hp,mana:Math.round(P2.mana),n:G.run.dodges||0};
  // map: rooms beside the start are known, a waypoint gets a route and an arrow, reaching it clears it
  G.start(0,0,4242);G.step(0.2);const m=G.L.maze;out.known=m.cells.filter(c=>G.mKnown(c.i)).length;out.seen=m.seen.reduce((a,b)=>a+b,0);
  const nb=m.adj[0][0];out.wpSet=G.setWaypoint(nb);out.path=(G.wpPath()||[]).join('>');out.aim=!!G.wpAim();
  out.unknownWp=G.setWaypoint(m.cells.findIndex(c=>!G.mKnown(c.i)));G.setWaypoint(nb);
  const c=m.cells[nb];G.P.x=c.x+CW_half();G.P.y=c.y+30;function CW_half(){return G.CW/2}G.step(0.6);out.cleared=G.MAP.wp===-1;
  // map cursor with the keyboard: Tab, move, Space sets a waypoint on a known room
  G.start(0,0,4242);G.step(0.2);key('Tab');const was=G.MAP.cur;key(m.adj[0].includes(1)?'ArrowRight':'ArrowDown');const moved=G.MAP.cur!==was;key('Space');out.keyWp=moved&&G.MAP.wp===G.MAP.cur&&!G.MAP.open;
  out.name=G.roomName(G.L.maze.cells[0]);
  return out});
 console.log(JSON.stringify(r));
 if(!r.ledge||!r.mantle)fail('ledge mantle');if(r.fastFall<1100)fail('fast-fall');if(r.dodge.hp!==100||r.dodge.mana<10||r.dodge.n<1)fail('perfect dodge');
 if(r.known<=r.seen)fail('known rooms');if(!r.wpSet||!r.path.includes('>')||!r.aim||r.unknownWp)fail('waypoint');if(!r.cleared)fail('waypoint reached');if(!r.keyWp)fail('map cursor');if(!r.name)fail('room name');
 console.log(errors.join('\n')||'no errors');if(errors.length||!ok)process.exitCode=1;await browser.close()})();
