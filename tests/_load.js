// Shared helper: opens game/index.html in headless Chromium and returns {browser,page,errors}.
const path=require('path');const {chromium}=require('playwright');
module.exports=async function load(opts={}){
  const browser=await chromium.launch({args:['--autoplay-policy=no-user-gesture-required']});
  const page=await browser.newPage({viewport:{width:1280,height:800}});
  const errors=[];page.on('pageerror',e=>errors.push('PAGEERR '+e.message));page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
  if(opts.fakePad)await page.addInitScript(id=>{const pad={id,index:0,connected:true,mapping:'standard',axes:[0,0,0,0],buttons:Array.from({length:18},()=>({pressed:false,value:0})),timestamp:0};window.__pad=pad;navigator.getGamepads=()=>[pad];window.__press=(i,v)=>{pad.buttons[i]={pressed:v,value:v?1:0}}},opts.fakePad);
  await page.goto('file://'+path.resolve(__dirname,'..','game','index.html'));await page.waitForTimeout(800);
  return {browser,page,errors};
};
