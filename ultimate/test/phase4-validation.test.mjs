import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const route=fs.readFileSync(new URL('../umrah-hajj.mjs',import.meta.url),'utf8');
test('Umrah create SQL placeholder count matches all inserted values',()=>{
 const n=route.match(/Array\(cols\.length\+(\d+)\)\.fill\('\?'\)/);
 assert.ok(n,'insert placeholder expression exists');
 assert.equal(Number(n[1]),4);
});
