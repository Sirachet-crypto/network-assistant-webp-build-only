import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const module = new WebAssembly.Module(readFileSync(process.argv[2]));
const imports = WebAssembly.Module.imports(module);
for (const item of imports) {
  assert.deepEqual(item,{module:'wasi_snapshot_preview1',name:'proc_exit',kind:'function'});
}
const {exports:e} = new WebAssembly.Instance(module,{
  wasi_snapshot_preview1:{proc_exit(){throw Error('unexpected WASI exit');}}
});
for(const name of ['malloc','free','na_webp_validate','na_webp_version','_initialize'])
  assert.equal(typeof e[name],'function',name);
assert.ok(e.memory instanceof WebAssembly.Memory);
e._initialize();
assert.ok(e.na_webp_version()>0);
assert.equal(e.na_webp_validate(0,0,0,0),0);
console.log(JSON.stringify({imports,exports:WebAssembly.Module.exports(module),version:e.na_webp_version()},null,2));
