#!/usr/bin/env bash
set -Eeuo pipefail
stage='validate build inputs'
trap 'status=$?; printf "Build failed during %s (line %s, exit %s).\n" "$stage" "$LINENO" "$status" >&2' ERR
# Inputs must be independently reviewed. Never translate lack of a pin into a default.
: "${WEBP_SOURCE_DIR:?set to clean upstream checkout}"
: "${WEBP_COMMIT:?set full reviewed upstream SHA}"
: "${EMSDK_VERSION:?set reviewed Emscripten version}"
: "${OUTPUT_DIR:?set new output directory}"
[[ "$WEBP_COMMIT" =~ ^[a-f0-9]{40}$ ]]
[[ "$EMSDK_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
for tool in git emcc emcmake cmake node sha256sum; do
  command -v "$tool" >/dev/null || { printf 'Missing tool: %s\n' "$tool" >&2; exit 1; }
done
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
src="$(cd -- "$WEBP_SOURCE_DIR" && pwd)"
stage='verify libwebp checkout'
actual_sha="$(git -C "$src" rev-parse HEAD)"
if [[ "$actual_sha" != "$WEBP_COMMIT" ]]; then
  printf 'libwebp SHA mismatch: expected %s, observed %s.\n' "$WEBP_COMMIT" "$actual_sha" >&2
  exit 1
fi
checkout_status="$(git -C "$src" status --porcelain --untracked-files=all)"
if [[ -n "$checkout_status" ]]; then
  printf 'libwebp checkout contains uncommitted files.\n' >&2
  exit 1
fi
case "$(git -C "$src" remote get-url origin)" in
  https://chromium.googlesource.com/webm/libwebp|https://chromium.googlesource.com/webm/libwebp.git) ;;
  *) printf 'Expected upstream origin\n' >&2; exit 1;;
esac
stage='verify libwebp patch ancestry'
for fix in 6178b1db7e5564da10c1ad41ea3a52706fd9dcd1; do
  git -C "$src" merge-base --is-ancestor "$fix" "$WEBP_COMMIT"
done
stage='read Emscripten version banner'
if compiler="$(emcc --version)"; then
  printf 'emcc --version output:\n%s\n' "$compiler"
else
  status=$?
  printf 'emcc --version failed (exit %s). Captured stdout:\n%s\n' "$status" "$compiler" >&2
  exit "$status"
fi
stage='verify Emscripten numeric release'
reported_version="$(emcc -dumpversion)"
# Upstream emcc reports the pinned release with or without its -git suffix.
case "$reported_version" in
  "$EMSDK_VERSION"|"$EMSDK_VERSION-git")
    printf 'emcc version accepted: %s.\n' "$reported_version" ;;
  *)
    printf 'Emscripten version mismatch: expected %s (or %s-git), observed %q.\n' \
      "$EMSDK_VERSION" "$EMSDK_VERSION" "$reported_version" >&2
    exit 1 ;;
esac
stage='prepare build directories'
mkdir -- "$OUTPUT_DIR"
out="$(cd -- "$OUTPUT_DIR" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export TZ=UTC LC_ALL=C SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH="$(git -C "$src" show -s --format=%ct HEAD)"
stage='configure libwebp decoder with CMake'
emcmake cmake -S "$src" -B "$tmp/build" -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF -DWEBP_USE_THREAD=OFF -DWEBP_ENABLE_SIMD=OFF \
  -DWEBP_BUILD_ANIM_UTILS=OFF -DWEBP_BUILD_CWEBP=OFF -DWEBP_BUILD_DWEBP=OFF \
  -DWEBP_BUILD_GIF2WEBP=OFF -DWEBP_BUILD_IMG2WEBP=OFF -DWEBP_BUILD_VWEBP=OFF \
  -DWEBP_BUILD_WEBPINFO=OFF -DWEBP_BUILD_WEBPMUX=OFF -DWEBP_BUILD_EXTRAS=OFF
stage='compile libwebp decoder'
cmake --build "$tmp/build" --config Release --target webpdecoder --parallel 2
lib="$(find "$tmp/build" -name libwebpdecoder.a -print)"
[[ -f "$lib" ]]
stage='link standalone WASM'
emcc "$here/decode.c" -I "$src/src" "$lib" -O3 --no-entry \
  -sSTANDALONE_WASM=1 -sINITIAL_MEMORY=33554432 -sMAXIMUM_MEMORY=33554432 \
  -sALLOW_MEMORY_GROWTH=0 \
  -sEXPORTED_FUNCTIONS='["_na_webp_validate","_na_webp_version","_malloc","_free"]' \
  -o "$out/codec.wasm"
stage='check WASM ABI'
node "$here/check-abi.mjs" "$out/codec.wasm" > "$out/ABI.json"
stage='write licenses and checksums'
cp "$src/COPYING" "$src/PATENTS" "$out/"
printf 'libwebp_commit=%s\nemsdk_version=%s\n%s\n' "$WEBP_COMMIT" "$EMSDK_VERSION" "$compiler" > "$out/BUILD_INFO.txt"
(cd "$out" && sha256sum codec.wasm ABI.json COPYING PATENTS BUILD_INFO.txt > SHA256SUMS.txt)
