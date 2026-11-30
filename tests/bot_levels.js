// Plays generated maze districts with a simple bot to check every level can be finished.
// The bot follows the room graph (left/right through doorways, up the shaft ladders, down through the hatches)
// and uses the real game physics. Seeds are fixed so any failure can be replayed with __sotouhy.start(district,loop,seed).
// Usage: node tests/bot_levels.js   (prints one line per level; all should say "deliver")
const load=require('./_load');
(async()=>{const {browser,page,errors}=await load();
 const out=await page.evaluate(()=>{const G=window.__sotouhy;const res=[];
  const runBot=(d,loop,seed,exitIdx,log)=>{
   G.start(d,loop,seed);const P=G.P,L=G.L,m=L.maze,K=G.K,TS=G.TS,CW=G.CW,cols=m.cols;P.max=99999;P.hp=99999;
   if(L.boss===undefined&&L.bossPending){} // the boss spawns when the bot reaches the arena
   const ex=L.exits[exitIdx||0],target=ex.cell;
   // next hop toward the exit (BFS from the target)
   const nxt=new Array(m.cells.length).fill(-1);{const q=[target];nxt[target]=target;while(q.length){const i=q.shift();for(const j of m.adj[i])if(nxt[j]<0){nxt[j]=i;q.push(j)}}}
   let escape=0,stuckCell=-1,dropT=0,hold=0,lastX=P.x,lastY=P.y,stuck=0,unstick=0,udir=1,hits=0,lastH=P.hp,frames=0;K.Space=false;
   const T=(x,y)=>G.tileAt(x,y),solidT=(x,y)=>T(x,y)==='#'||T(x,y)==='w';
   const jump=()=>{if(hold>0)return;P.buffer=0.13;hold=10};
   for(;frames<120*300&&(G.state==='play'||G.state==='cut');frames++){
    if(G.state==='cut')document.getElementById('stSkip').click(); // the first boss intro cutscene
    if(L.boss&&!L.boss.dead)L.boss.dead=true; // the bot is here to test the map, not the boss fight
    const cx=P.x+10,cy=P.y+17,cur=G.cellOf(cx,cy),c=m.cells[cur];let tx,mode='walk';
    if(cur===target){tx=ex.x+21}
    else{const n=nxt[cur];if(n===cur+1)tx=c.x+CW+60;else if(n===cur-1)tx=c.x-60;else if(n===cur+cols){mode='down';tx=c.x+15.5*TS}else{mode='up';tx=c.x+15.5*TS}}
    const dx=tx-cx;let want=Math.abs(dx)>(mode==='walk'?4:7)?Math.sign(dx):0;
    if(unstick>0){unstick--;want=udir}
    if(escape>0){escape--;want=udir}
    // pulley planks over the river
    const pl=L.oneway.find(o=>o.plank&&Math.abs(o.y-(P.y+P.h))<40&&o.mover.x0-120<cx&&cx<o.mover.x1+84+120);
    let planked=false;
    if(pl&&want){const mv=pl.mover,on=P.on===pl;planked=true;
      if(on){const arrived=want>0?pl.x>=mv.x1-2:pl.x<=mv.x0+2;if(!arrived)want=0;else if(Math.abs(dx)<4)want=0}
      else{const atEdge=want>0?(cx>mv.x0-26&&cx<mv.x0+4):(cx<mv.x1+84+26&&cx>mv.x1+80);const docked=want>0?pl.x<=mv.x0+3:pl.x>=mv.x1-3;if(atEdge&&!docked)want=0}}
    // in the air: look where this arc lands, and stop drifting if it ends in a pit but falling straight down would not
    const landsInPit=(vx)=>{let x=cx,y=P.y+P.h,vy=P.vy;for(let k=0;k<240;k++){vy=Math.min(vy+1900/60,950);const nx=x+vx/60;if(!solidT(nx+Math.sign(vx)*10,y-10))x=nx;y+=vy/60;
        if(vy>0){const t=T(x,y);if(t==='p')return true;if(t==='#'||t==='='||t==='w'||t==='P')return false}}return false};
    if(want&&!P.ground&&!planked&&landsInPit(want*270)){if(!landsInPit(0))want=0;else if(!landsInPit(-want*270))want=-want}
    K.ArrowRight=want>0;K.ArrowLeft=want<0;
    const blocked=want&&P.ground&&P.on&&P.on.plat&&Math.abs(P.vx)<5&&solidT(cx+want*14,P.y+10);
    if(blocked)dropT=40;if(dropT>0){dropT--;want=0;K.ArrowRight=K.ArrowLeft=false}
    if(cur===target&&Math.abs(dx)<40&&ex.y+ex.h>P.y+P.h+20&&P.on&&P.on.plat)dropT=30;
    K.ArrowDown=dropT>0||escape>0||(mode==='down'&&Math.abs(dx)<24);
    if(mode==='up'&&Math.abs(dx)<22&&P.ground)jump();
    else if(want&&P.ground&&!planked){
     const ax=cx+want*26,feet=P.y+P.h;
     let ground=true;for(let k=0;k<18;k++){const t=T(ax,feet+4+k*TS);if(t==='p'){ground=false;break}if(t==='#'||t==='='||t==='w'||t==='P')break}
     const step=k=>Math.floor((feet-k*TS-20)/G.CH)===Math.floor((feet-2)/G.CH)&&solidT(ax,feet-k*TS+15)&&!solidT(ax,feet-(k+1)*TS+15)&&!solidT(ax,feet-(k+2)*TS+15);
     const wall=step(1)||step(2)||step(3)||L.solids.some(s=>!s.wall&&s.y<feet-2&&s.y>feet-90&&ax>s.x&&ax<s.x+s.w)||L.hazards.some(z=>Math.abs(z.x+z.w/2-ax)<z.w/2+20&&Math.abs(z.y+z.h-feet)<20);
     let pitNear=false;for(const off of [50,80])for(let k=0;k<4;k++){const t=T(cx+want*off,feet+4+k*TS);if(t==='p'){pitNear=true;break}if(t==='#'||t==='='||t==='w')break}
     if(!ground||wall||(pitNear&&Math.abs(P.vx)>200&&T(ax,feet+4)!=='#'))jump()}
    if(hold>0)hold--;
    if(frames%180===0){if(Math.abs(P.x-lastX)<40&&Math.abs(P.y-lastY)<70&&!planked&&dropT<=0&&escape<=0){stuck++;unstick=50;udir=stuck%2?-want||-1:want||1;jump();if(stuck>=2&&stuckCell===cur){escape=240;udir=-(Math.sign(dx)||1);unstick=0}stuckCell=cur}lastX=P.x;lastY=P.y}
    if(log&&frames%6===0&&log.length<4000)log.push(`${frames} cell${cur} ${mode} x${P.x.toFixed(0)} y${P.y.toFixed(0)} vx${P.vx.toFixed(0)} vy${P.vy.toFixed(0)} g${P.ground?1:0} want${want} dn${K.ArrowDown?1:0} on${P.on?(P.on.plat?"p":"o"):"-"} hp${P.hp}`);
    G.step(1/120);if(P.hp<lastH){hits++;lastH=P.hp}}
   for(const k of ['ArrowRight','ArrowLeft','ArrowDown','Space'])K[k]=false;
   return {ok:G.state==='deliver',hits,secs:(frames/120).toFixed(0),rooms:m.seen.reduce((a,b)=>a+b,0)+'/'+m.cells.length,name:L.D.name};
  };
  for(const loop of [0,1])for(const d of [0,1,2,3])for(let trial=0;trial<3;trial++){const seed=1000+loop*100+d*10+trial;
   const r=runBot(d,loop,seed,0);res.push(`night ${loop+1} ${r.name.padEnd(14)} seed ${seed}: ${r.ok?'deliver':'NOT FINISHED'} (${r.secs}s, rooms ${r.rooms}, hits ${r.hits})`);
   if(d===0){const r2=runBot(d,loop,seed,1);res.push(`night ${loop+1} ${r2.name.padEnd(14)} seed ${seed} other exit: ${r2.ok?'deliver':'NOT FINISHED'} (${r2.secs}s, rooms ${r2.rooms})`)}}
  return res});
 console.log(out.join('\n'));console.log(errors.join('\n')||'no errors');if(errors.length||out.some(l=>l.includes('NOT')))process.exitCode=1;await browser.close();})();
