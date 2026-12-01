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
// Godot-only maqamat for the new districts (round 29): rast (El-Shobak), ajam (Maadi)
MAQAM.rast=[0,2,3.5,5,7,9,10.5,12,14,15.5];MAQAM.ajam=[0,2,4,5,7,9,11,12,14,16];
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
// Godot-only sounds, made from the same building blocks as sfx() on the web (tone, bell, whoosh, noise)
function sfx2(name){const t=AC.currentTime;
  const tone=(f1,f2,dur,type,vol,at=0,lp=0)=>{const s=t+at,o=AC.createOscillator();o.type=type;o.frequency.setValueAtTime(f1,s);o.frequency.exponentialRampToValueAtTime(f2,s+dur);const g=AC.createGain();g.gain.setValueAtTime(0.0001,s);g.gain.linearRampToValueAtTime(vol,s+0.01);g.gain.exponentialRampToValueAtTime(0.0001,s+dur);
    let n=o;if(lp){const f=AC.createBiquadFilter();f.type='lowpass';f.frequency.value=lp;n=o.connect(f)}n.connect(g).connect(sfxBus);o.start(s);o.stop(s+dur+0.02)};
  const bell=(f,dur,vol,at=0)=>{tone(f,f,dur,'sine',vol,at);tone(f*2.76,f*2.7,dur*0.5,'sine',vol*0.35,at);tone(f*5.4,f*5.3,dur*0.25,'sine',vol*0.12,at)};
  const whoosh=(dur,f1,f2,vol,at=0)=>{const s=t+at,len=Math.ceil(AC.sampleRate*dur),b=AC.createBuffer(1,len,AC.sampleRate),d=b.getChannelData(0);for(let i=0;i<len;i++)d[i]=Math.random()*2-1;
    const src=AC.createBufferSource();src.buffer=b;const f=AC.createBiquadFilter();f.type='bandpass';f.Q.value=1.2;f.frequency.setValueAtTime(f1,s);f.frequency.exponentialRampToValueAtTime(f2,s+dur);
    const g=AC.createGain();g.gain.setValueAtTime(0.0001,s);g.gain.linearRampToValueAtTime(vol,s+dur*0.3);g.gain.exponentialRampToValueAtTime(0.001,s+dur);src.connect(f).connect(g).connect(sfxBus);src.start(s);src.stop(s+dur+0.02)};
  if(name==='steam'){whoosh(0.9,1800,600,0.5);whoosh(0.5,3000,1200,0.2,0.05);tone(70,55,0.5,'sine',0.14,0,300)}
  if(name==='splash'){whoosh(0.18,900,2400,0.7);for(let i=0;i<6;i++){const f=500+Math.random()*900;tone(f,f*1.8,0.06,'sine',0.12,0.05+i*0.04)}whoosh(0.4,1500,500,0.3,0.12)}
  if(name==='zap'){for(let i=0;i<7;i++){const f=900+Math.random()*2600;tone(f,f*0.6,0.03,'square',0.03,i*0.035,5000)}noise(t,0.3,'highpass',3000,0.8,0.16,sfxBus);tone(110,90,0.25,'sawtooth',0.05,0,500)}
  if(name==='whistle'){for(const at of [0,0.32]){for(let i=0;i<8;i++)tone(2300+(i%2)*180,2300+(i%2)*180,0.03,'sine',0.05,at+i*0.028)}noise(t,0.5,'bandpass',2400,4,0.05,sfxBus)}
  if(name==='flap'){whoosh(0.12,300,900,0.22);whoosh(0.1,400,1100,0.18,0.1);whoosh(0.14,250,700,0.14,0.2)}
  if(name==='party'){const S=Music.scale;[0,2,4,7,9].forEach((d,i)=>bell(hz(S[d%S.length]+24),0.3,0.025,i*0.07));
    for(const [at,lo] of [[0,1],[0.18,0],[0.27,0],[0.45,1]]){if(lo)tone(110,70,0.16,'sine',0.12,at);else noise(t+at,0.05,'highpass',2500,0.8,0.1,sfxBus)}}
  if(name==='goal'){for(let i=0;i<5;i++)whoosh(1.7,220+i*90,600+i*160,0.16,i*0.04);   // a city of fans: rising crowd noise, a sung "ooo" and fireworks
    for(const f of [196,247,294])tone(f,f*1.12,1.5,'sawtooth',0.018,0.1,900);
    for(const at of [0.55,0.8,1.05,1.3])noise(t+at,0.12,'highpass',1800,0.7,0.12,sfxBus)}
  if(name==='thunder'){noise(t,0.12,'highpass',2500,0.7,0.35,sfxBus);noise(t+0.02,0.35,'bandpass',900,0.8,0.3,sfxBus);   // a crack, then the rumble rolling away
    noise(t+0.05,2.8,'lowpass',260,0.7,0.5,sfxBus);tone(55,30,2.6,'sine',0.25,0.05);for(const at of [0.6,1.1,1.7])noise(t+at,0.9,'lowpass',180,0.7,0.2,sfxBus)}
  if(name==='cannon'){tone(80,26,1.6,'sine',0.5,0);tone(160,40,0.5,'triangle',0.18,0,600);   // the iftar cannon: a deep boom rolling over the roofs
    noise(t,1.4,'lowpass',380,0.7,0.45,sfxBus);noise(t+0.02,0.18,'highpass',1500,0.7,0.12,sfxBus);
    for(const at of [0.5,0.9,1.3])noise(t+at,0.6,'lowpass',220,0.7,0.12,sfxBus)}
  if(name==='honk'){for(const at of [0,0.24]){tone(392,388,0.17,'square',0.12,at,1800);tone(494,490,0.17,'square',0.09,at,1800)}}   // a tuk-tuk horn, twice: two squeaky square tones a third apart
  if(name==='purr'){for(let i=0;i<26;i++){const k=i<13?i/13:(26-i)/13;noise(t+i*0.042,0.032,'lowpass',260,0.8,0.5*k+0.1,sfxBus);tone(62,58,0.03,'sine',0.12*k+0.03,i*0.042)}   // a cat's purr: soft low pulses, in and out
    tone(700,520,0.18,'triangle',0.06,1.15)}
  if(name==='zaghrouta'){for(let i=0;i<30;i++)tone(i%2?1320:1180,i%2?1290:1150,0.045,'triangle',0.2*(i<4?i/4:1)*(i>24?(30-i)/6:1),i*0.04);   // the balcony ululation: a fast high trill, rising in and fading out
    for(let i=0;i<14;i++)tone(i%2?990:900,i%2?970:880,0.05,'sine',0.1,0.25+i*0.05)}
  if(name==='hex'){tone(220,110,1.1,'sawtooth',0.22,0,900);tone(233,116,1.1,'sawtooth',0.18,0.02,900);   // a hexed parcel opens: two detuned tones sliding down, a breath of noise
    tone(660,330,0.8,'sine',0.06,0.1);noise(t,0.9,'bandpass',600,2,0.15,sfxBus)}
  if(name==='spray'){for(const at of [0,0.07,0.14])tone(1900,1500,0.04,'square',0.05,at);   // a spray can: the ball rattles, then the hiss
    noise(t+0.2,0.55,'highpass',4200,0.7,0.3,sfxBus);noise(t+0.22,0.5,'bandpass',7000,1.2,0.14,sfxBus)}
}
async function renderSfx2(name,secs){const ctx=new OfflineAudioContext(2,Math.ceil(44100*secs),44100);AC=ctx;useGraph(makeGraph(ctx));
  Music.scale=MAQAM.bayati;MB=sfxBus;sfx2(name);const buf=await ctx.startRendering();return {pcm:toPCM(buf),secs}}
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
  // Godot only: El-Ghaffir's fight, the boss style playing the Islamic Cairo tune in maqam saba
  mid: ['boss', 'islamic', 'saba'],
  // Godot only: En-Nadaha's fight (night 2, 4...), the boss style playing the Zamalek tune in maqam nahawand
  nadaha: ['boss', 'zamalek', 'nahawand'],
  // Godot only: Ramadan night (district event), the sufi style playing Am Sayed's kiosk tune in maqam bayati
  ramadan: ['sufi', 'kiosk', 'bayati'],
  // Godot only (round 29): the new districts. Maadi is smooth 90s pop on Am Sayed's tune in ajam, Helwan is sha'bi
  // on the Giza tune in hijaz, El-Shobak is a country mawwal on the title tune in rast.
  maadi: ['pop90', 'kiosk', 'ajam'], helwan: ['shaabi', 'giza', 'hijaz'], shobak: ['mawwal', 'title', 'rast'],
};
const FIGHT = ['downtown', 'islamic', 'zamalek', 'giza', 'ramadan', 'maadi', 'helwan', 'shobak'];
const SFX = { blip: 0.4, jump: 0.3, djump: 0.3, land: 0.3, coin: 0.5, bounce: 0.4, hurt: 0.5, dash: 0.4, boop: 0.3, deliver: 1.6, pick: 0.5,
  swing: 0.3, hit: 0.3, kill: 0.6, tell: 0.3, fire: 0.4, boom: 0.9, throw: 0.3, orb: 0.2, crate: 0.4 };
const SFX2 = { zap: 0.45, whistle: 0.75, flap: 0.4, party: 0.9, goal: 2.0, cannon: 2.2, thunder: 3.0, spray: 0.85, zaghrouta: 1.4, hex: 1.3, purr: 1.45, honk: 0.5, steam: 1.0, splash: 0.6 };   // Godot-only sounds (sfx2 above)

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
  for (const [name, secs] of Object.entries(SFX2)) {
    if (only && (only !== name || only === 'st_')) continue;
    const r = await run(`renderSfx2(${JSON.stringify(name)},${secs})`);
    wav(r.pcm, path.join(out, 'sfx', name + '.wav'));
    ogg(path.join(out, 'sfx', name + '.wav'), path.join(out, 'sfx', name + '.ogg'), 5);
    console.log('sfx/' + name + '.ogg');
  }
  await browser.close();
})().catch(e => { console.error(e); process.exit(1) });
