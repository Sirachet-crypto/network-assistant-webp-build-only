// Simple single-frame WebP profile. No metadata-bearing or extended containers.
export const MAX = 256 * 1024;
export function dimensions(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.length < 25 || bytes.length > MAX) return null;
  const v = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const tag = (i, s) => Array.from(s).every((c, j) => bytes[i + j] === c.charCodeAt(0));
  if (!tag(0, 'RIFF') || !tag(8, 'WEBP') || v.getUint32(4, true) !== bytes.length - 8) return null;
  const n = v.getUint32(16, true);
  if (20 + n + (n & 1) !== bytes.length || ((n & 1) && bytes.at(-1) !== 0)) return null;
  let w = 0, h = 0;
  if (tag(12, 'VP8L') && n > 5 && bytes[20] === 47) {
    const b = v.getUint32(21, true);
    if (b >>> 29) return null;
    w = (b & 16383) + 1;
    h = ((b >>> 14) & 16383) + 1;
  } else if (tag(12, 'VP8 ') && n > 10 && !(bytes[20] & 1) && bytes[23] === 157 && bytes[24] === 1 && bytes[25] === 42) {
    w = v.getUint16(26, true) & 16383;
    h = v.getUint16(28, true) & 16383;
  }
  return w >= 1 && h >= 1 && w <= 1280 && h <= 1280 ? [w, h] : null;
}

