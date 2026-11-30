// Renders the web game's procedural music and sound effects into audio files for the Godot port (godot/audio/).
// Run: node tools/render_audio.js            (needs Playwright's Chromium and ffmpeg on the PATH)
//
// How it works: it copies the audio section of game/index.html (everything between the
// "audio: generated maqam music" and "background layers" markers) into a blank Chromium page, with tiny
// stand-ins for the few game globals it touches, and renders with an OfflineAudioContext. Nothing in the
// web game changes, and the sounds are the same synthesis, note for note.
//
// Music: every track is one 32-bar arrangement rendered exactly once through, with the notes that ring past
// the end mixed back into the start, so it loops without a seam. Each district has two stems of the same
// length that stay in sync: "explore" (combat 0) and "fight" (combat 1); Godot crossfades between them
// the way Music.combat does on the web.
// Sounds: one take of each sfx(); Godot varies the pitch a little on each play, like rp() on the web.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const { chromium } = require('playwright');
const root = path.join(__dirname, '..');
const src = fs.readFileSync(path.join(root, 'game/index.html'), 'utf8');
const out = path.join(root, 'godot/audio');
fs.mkdirSync(path.join(out, 'music'), { recursive: true });
fs.mkdirSync(path.join(out, 'sfx'), { recursive: true });

const a = src.indexOf('/* ============ audio: generated maqam music ============ */');
const b = src.indexOf('/* ============ background layers ============ */');
if (a < 0 || b < 0) throw new Error('audio section markers not found in game/index.html');
const audio = src.slice(a, b);
const districts = JSON.parse(fs.readFileSync(path.join(root, 'godot/data/districts.json'), 'utf8'));

const stubs = `
const store={get(){return null},set(){}};const SET={music:100,sfx:100,shake:100};let lang='en';const tr=(e)=>e;
const $=()=>({textContent:'',hidden:true,addEventListener(){},focus(){}});const floatScreen=()=>{};
const DISTRICTS=${JSON.stringify(districts.map(d => ({ maqam: d.maqam, name: d.name })))};
`;
const helpers = `
function toPCM(buf){const n=buf.length,ch=buf.numberOfChannels,o=new Int16Array(n*2);const L=buf.getChannelData(0),R=buf.getChannelData(ch>1?1:0);
  for(let i=0;i<n;i++){o[i*2]=Math.max(-32767,Math.min(32767,Math.round(L[i]*32767)));o[i*2+1]=Math.max(-32767,Math.min(32767,Math.round(R[i]*32767)))}
  let s='';const u=new Uint8Array(o.buffer);for(let i=0;i<u.length;i+=0x8000)s+=String.fromCharCode.apply(null,u.subarray(i,i+0x8000));return btoa(s)}
async function renderLoop(style,themeKey,maqam,combat){
  const pre=PRESETS[style],spb=60/pre.bpm/4,steps=32*16,loopLen=steps*spb,tail=3,sr=44100;
  const off=0.05,ctx=new OfflineAudioContext(2,Math.ceil(sr*(off+loopLen+tail)),sr);   // a small offset: note timing jitter can go slightly early
  AC=ctx;useGraph(makeGraph(ctx));AG.musicBus.gain.value=0.55;AG.master.gain.value=0.9;
  Music.pre=pre;Music.style=style;Music.theme=THEMES[themeKey];Music.bpm=pre.bpm;Music.maqam=maqam;Music.scale=MAQAM[maqam];
  AG.trim.gain.value=pre.gain||1;Music.intensity=1;Music.combat=combat;Music.step=0;
  for(let i=0;i<steps;i++){scoreStep(off+i*spb,i,spb);Music.step++}
  const buf=await ctx.startRendering();
  const S=Math.round(off*sr),L=Math.round(loopLen*sr),o=new OfflineAudioContext(2,L,sr).createBuffer(2,L,sr);
  for(let c=0;c<2;c++){const s=buf.getChannelData(c),d=o.getChannelData(c);for(let i=0;i<L;i++)d[i]=s[S+i]+(S+i+L<s.length?s[S+i+L]:0)}
  return {pcm:toPCM(o),secs:loopLen}}
async function renderSfx(name,secs){const ctx=new OfflineAudioContext(2,Math.ceil(44100*secs),44100);AC=ctx;useGraph(makeGraph(ctx));
  Music.scale=MAQAM.bayati;MB=sfxBus;sfx(name);const buf=await ctx.startRendering();return {pcm:toPCM(buf),secs}}
`;

function wav(pcmB64, file) {
  const data = Buffer.from(pcmB64, 'base64'), h = Buffer.alloc(44);
  h.write('RIFF', 0); h.writeUInt32LE(36 + data.length, 4); h.write('WAVE', 8); h.write('fmt ', 12); h.writeUInt32LE(16, 16);
  h.writeUInt16LE(1, 20); h.writeUInt16LE(2, 22); h.writeUInt32LE(44100, 24); h.writeUInt32LE(44100 * 4, 28); h.writeUInt16LE(4, 32); h.writeUInt16LE(16, 34);
  h.write('data', 36); h.writeUInt32LE(data.length, 40);
  fs.writeFileSync(file, Buffer.concat([h, data]));
}
function ogg(wavFile, oggFile, q) {
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', wavFile, '-c:a', 'libvorbis', '-q:a', String(q), oggFile]);
  fs.unlinkSync(wavFile);
}

// track name → [style, theme, maqam]: the web's "auto" station (AUTO_STYLE, THEME_OF, each district's maqam)
const MUSIC = {
  downtown: ['shaabi', 'downtown', districts[0].maqam], islamic: ['takht', 'islamic', districts[1].maqam],
  zamalek: ['tarab', 'zamalek', districts[2].maqam], giza: ['mahraganat', 'giza', districts[3].maqam],
  boss: ['boss', 'boss', 'hijaz'], title: ['title', 'title', 'hijaz'], kiosk: ['kiosk', 'kiosk', 'bayati'],
  // Teta's radio (STATIONS on the web): one track per station, each playing one district's tune in its style.
  // The web plays every station with the current district's tune; one track per station keeps the download
  // small (8 tracks instead of 32), and gives each station its own tune.
  st_cassette: ['cassette', 'downtown', districts[0].maqam], st_mawwal: ['mawwal', 'islamic', districts[1].maqam],
  st_pop90: ['pop90', 'zamalek', districts[2].maqam], st_tarab: ['tarab', 'downtown', districts[0].maqam],
  st_shaabi: ['shaabi', 'islamic', districts[1].maqam], st_mahraganat: ['mahraganat', 'zamalek', districts[2].maqam],
  st_takht: ['takht', 'giza', districts[3].maqam], st_sufi: ['sufi', 'giza', districts[3].maqam],
};
const FIGHT = ['downtown', 'islamic', 'zamalek', 'giza'];
const SFX = { blip: 0.4, jump: 0.3, djump: 0.3, land: 0.3, coin: 0.5, bounce: 0.4, hurt: 0.5, dash: 0.4, boop: 0.3, deliver: 1.6, pick: 0.5,
  swing: 0.3, hit: 0.3, kill: 0.6, tell: 0.3, fire: 0.4, boom: 0.9, throw: 0.3, orb: 0.2, crate: 0.4 };

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const only = process.argv[2];   // optional: render one track or sfx name, or "st_" for every radio station
  const run = async (expr) => page.evaluate(`(async()=>{${stubs}\n${audio}\n${helpers}\nreturn await ${expr}})()`);
  for (const [name, [style, theme, maqam]] of Object.entries(MUSIC)) {
    for (const combat of FIGHT.includes(name) ? [0, 1] : [0]) {
      const file = name + (combat ? '_fight' : '');
      if (only && only !== file && only !== name && !(only === 'st_' && name.startsWith('st_'))) continue;
      const r = await run(`renderLoop(${JSON.stringify(style)},${JSON.stringify(theme)},${JSON.stringify(maqam)},${combat})`);
      wav(r.pcm, path.join(out, 'music', file + '.wav'));
      ogg(path.join(out, 'music', file + '.wav'), path.join(out, 'music', file + '.ogg'), 3);
      console.log('music/' + file + '.ogg', r.secs.toFixed(2) + ' s loop');
    }
  }
  for (const [name, secs] of Object.entries(SFX)) {
    if (only && (only !== name || only === 'st_')) continue;
    const r = await run(`renderSfx(${JSON.stringify(name)},${secs})`);
    wav(r.pcm, path.join(out, 'sfx', name + '.wav'));
    ogg(path.join(out, 'sfx', name + '.wav'), path.join(out, 'sfx', name + '.ogg'), 5);
    console.log('sfx/' + name + '.ogg');
  }
  await browser.close();
})().catch(e => { console.error(e); process.exit(1) });
