// Supply the reviewed RIFF/metadata guard and the compiled Worker Wasm module.
export function createWebpValidator(module, dimensions) {
  const {exports: e} = new WebAssembly.Instance(module, {
    wasi_snapshot_preview1: {proc_exit() { throw Error('unexpected WASI exit'); }}
  });
  e._initialize();
  let available = true;
  return function validate(bytes) {
    if (!available) throw Error('decoder disabled');
    if (!(bytes instanceof Uint8Array) || bytes.length < 25 || bytes.length > 262144) return null;
    const size = dimensions(bytes);
    if (!size) return null;
    const [width, height] = size;
    if (![width,height].every(x=>Number.isInteger(x)&&x>=1&&x<=1280)) return null;
    let input=0;
    try {
      input=e.malloc(bytes.byteLength);
      if(!input || input+bytes.byteLength>e.memory.buffer.byteLength) throw Error('invalid allocation');
      new Uint8Array(e.memory.buffer,input,bytes.byteLength).set(bytes);
      return e.na_webp_validate(input,bytes.byteLength,width,height)===1 ? {width,height} : null;
    } catch(e) {available=false;throw e;}
    finally {if(input&&available)e.free(input);}
  };
}
