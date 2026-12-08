import {readFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
const root=new URL('../',import.meta.url);
const manifest=JSON.parse(await readFile(new URL('original-ui.sha256.json',root),'utf8'));
for(const [path,expected] of Object.entries(manifest.files)) {
 const actual=createHash('sha256').update(await readFile(new URL(path,root))).digest('hex');
 if(actual!==(manifest.overrides?.[path]?.sha256||expected))throw Error(`Original UI changed: ${path}. Access additions must not rewrite this file.`);
}
console.log(`Verified ${Object.keys(manifest.files).length} baseline files verified against ${manifest.reference}, including ${Object.keys(manifest.overrides||{}).length} documented user-requested override(s).`);
