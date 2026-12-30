import fs from 'node:fs';
import path from 'node:path';

const root=process.cwd();
const out=path.join(root,'www');
const required=['index.html','privacy.html','terms.html','manifests.webmanifest','timovo-app-icon.svg'];
fs.mkdirSync(out,{recursive:true});
for(const file of required){
 const source=path.join(root,file);
 if(!fs.existsSync(source)) throw new Error('Required Android web asset is missing: '+file);
 fs.copyFileSync(source,path.join(out,file));
}
console.log('TIMOVO local Android web bundle prepared.');
