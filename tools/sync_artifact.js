// Copies the game code from game/index.html into src/sotouhy.artifact.html,
// dropping the 8-line page header and the closing </body></html> (the claude.ai Artifact form).
// Usage: node tools/sync_artifact.js
const fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'..');
const src=fs.readFileSync(path.join(root,'game','index.html'),'utf8');
const start=src.indexOf('<body>\n');const end=src.lastIndexOf('\n</body>');
if(start<0||end<0){console.error('Could not find <body> ... </body> in game/index.html');process.exit(1)}
const code=src.slice(start+7,end);
fs.writeFileSync(path.join(root,'src','sotouhy.artifact.html'),code);
console.log('src/sotouhy.artifact.html updated ('+code.split('\n').length+' lines)');
