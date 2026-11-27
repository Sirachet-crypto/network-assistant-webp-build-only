# WebP WASM build-only

This public repository contains an isolated WebP decoder build kit and synthetic test images. It uses one manual GitHub Actions job on the standard Ubuntu 24.04 runner with a 20-minute timeout and one-day artifact retention.

- libwebp is pinned to `d7bc35d2a5df1e5dac63c07936acce0f8b20079b`. The build checks ancestry for the reviewed decoder hardening commits. The artifact includes upstream COPYING (BSD 3-Clause) and PATENTS.
- Emscripten 5.0.7 is pinned by the upstream installer mapping and verified Linux x64 archive SHA-256. The artifact includes the compiler's runtime license.
- Independently configured builds must produce identical WASM bytes. The smoke checks compile and instantiate the WASM, check the imports and exports, exercise full decode of synthetic WebP images, and reject invalid or out-of-policy inputs.
- The smoke checks run in Node.js. Target runtime performance and Cloudflare account behavior require separate evidence.

The workflow checks out the exact dispatch SHA, uses read-only repository permissions, and publishes only the named binary and build evidence. It uses no account secrets.
