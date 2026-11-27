#!/usr/bin/env bash
set -euo pipefail
: "${OUTPUT_DIR:?new output directory required}"
[[ ! -e "$OUTPUT_DIR" && "$(uname -s)" = Linux && "$(uname -m)" = x86_64 ]]
for tool in git cmake curl tar node sha256sum; do command -v "$tool" >/dev/null; done
kit="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

export WEBP_COMMIT=d7bc35d2a5df1e5dac63c07936acce0f8b20079b EMSDK_VERSION=5.0.7
emsdk_commit=41190c21c662e9cc1962aea94e71cbae9fd2fc87
release_commit=6cd98e86d7749ff98b82b7f2ae78eb4f01942788
sdk_sha=f96cc4df9263e386d70ad37c731959886cb2a7e983b7a68bdc9ccf32402be1bd
curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
  --output "$tmp/sdk.tar.xz" \
  "https://storage.googleapis.com/webassembly/emscripten-releases-builds/linux/$release_commit/wasm-binaries.tar.xz"
printf '%s  %s\n' "$sdk_sha" "$tmp/sdk.tar.xz" | sha256sum --check
mkdir "$tmp/sdk"
tar --extract --xz --file "$tmp/sdk.tar.xz" --directory "$tmp/sdk" --strip-components=1 --no-same-owner
export PATH="$tmp/sdk/emscripten:$PATH"
export EM_CONFIG="$tmp/emscripten.config"
export EM_CACHE="$tmp/cache"
cat > "$EM_CONFIG" <<EOF
LLVM_ROOT = '$tmp/sdk/bin'
BINARYEN_ROOT = '$tmp/sdk'
NODE_JS = ['$(command -v node)']
EOF

git clone --quiet --no-checkout https://chromium.googlesource.com/webm/libwebp.git "$tmp/libwebp"
git -C "$tmp/libwebp" checkout --quiet --detach "$WEBP_COMMIT"
for patch in 6178b1db7e5564da10c1ad41ea3a52706fd9dcd1 1844042d1ca751e62e61df7617dba19c98588339 f9c049d57323a51b51390bf6a1ad71c4dc008bb2; do
  git -C "$tmp/libwebp" merge-base --is-ancestor "$patch" "$WEBP_COMMIT"
done
export WEBP_SOURCE_DIR="$tmp/libwebp"
if [[ -d "$tmp/sdk/emscripten/cache" ]]; then
  cp -a "$tmp/sdk/emscripten/cache" "$tmp/cache-1"
  cp -a "$tmp/sdk/emscripten/cache" "$tmp/cache-2"
fi
EM_CACHE="$tmp/cache-1" OUTPUT_DIR="$tmp/repeat-1" bash "$kit/build.sh"
EM_CACHE="$tmp/cache-2" OUTPUT_DIR="$tmp/repeat-2" bash "$kit/build.sh"
cmp "$tmp/repeat-1/codec.wasm" "$tmp/repeat-2/codec.wasm"
node "$kit/smoke-new-binary.mjs" "$tmp/repeat-1/codec.wasm" | tee "$tmp/repeat-1/SMOKE.log"
cp "$tmp/sdk/emscripten/LICENSE" "$tmp/repeat-1/EMSCRIPTEN-LICENSE"
{
 printf 'emsdk_installer_commit=%s\n' "$emsdk_commit"
 printf 'emscripten_release_commit=%s\nemscripten_linux_archive_sha256=%s\n' "$release_commit" "$sdk_sha"
 printf 'runner_image=%s %s\n' "${ImageOS:-local}" "${ImageVersion:-unreported}"
 printf 'node=%s\n' "$(node --version)"
 printf 'cmake=%s\n' "$(cmake --version | sed -n '1p')"
 printf 'clean_build_wasm_sha256_match=true\n'
} >> "$tmp/repeat-1/BUILD_INFO.txt"
(cd "$tmp/repeat-1" && sha256sum codec.wasm ABI.json COPYING PATENTS EMSCRIPTEN-LICENSE BUILD_INFO.txt SMOKE.log > SHA256SUMS.txt && cat BUILD_INFO.txt SHA256SUMS.txt)
mkdir -- "$OUTPUT_DIR"
cp -a "$tmp/repeat-1/." "$OUTPUT_DIR/"
