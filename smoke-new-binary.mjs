import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createWebpValidator} from './worker-adapter.mjs';
import {dimensions} from './riff-preflight.mjs';
const wasm = new WebAssembly.Module(readFileSync(process.argv[2]));
const validate = createWebpValidator(wasm, dimensions);
const fixtures = JSON.parse(readFileSync(new URL('synthetic-fixtures.json', import.meta.url), 'utf8'));
const fixture = name => Uint8Array.from(Buffer.from(fixtures[name], 'base64'));
assert.deepEqual(validate(fixture('valid')),{width:40,height:20});
assert.deepEqual(validate(fixture('lossy')),{width:1280,height:20});
assert.deepEqual(validate(fixture('load')),{width:1280,height:1280});
for (const value of [fixture('large'), fixture('metadata'), new Uint8Array(262145)]) {
  assert.equal(validate(value),null);
}
const corrupt=fixture('valid').slice(0,26), v=new DataView(corrupt.buffer);
v.setUint32(4,18,true);v.setUint32(16,6,true);
assert.deepEqual(dimensions(corrupt),[40,20]);
assert.equal(validate(corrupt),null);
console.log('New binary decode and rejection checks passed in Node.');
