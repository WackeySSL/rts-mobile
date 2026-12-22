# rts-mobile (working title)

An original real-time strategy game for phones: build a base, harvest ore and command tank
battles in 8-10 minute matches against the computer. Built with Godot 4.7 and developed with
Claude Code.

Status: pre-alpha. See [docs/ROADMAP.md](docs/ROADMAP.md).

## Build and test
- Godot 4.7.2 with the Compatibility renderer.
- For the C++ sim kernels in `native/sim_kernels/`: SCons 4.9.1 (`pipx install scons==4.9.1`), g++,
  binutils and `clang-format` 20.1.8 (`pipx install clang-format==20.1.8`). godot-cpp is fetched at
  a pinned commit, not committed.
- `bash scripts/build-native.sh` builds the Linux library and writes the git-ignored
  `native/sim_kernels.gdextension`; without it the project is plain GDScript.
  `--platform android` (arm64) needs the Android NDK that `scripts/ci/install-ndk.sh` installs
  (the pinned `NDK_VERSION`, r29); it runs in CI, or in a cloud session after `scripts/cloud/install-android.sh`.
  `--compiler clang --optimize speed` builds it as the `native-clang` CI job does.
  `--sanitize undefined` builds it with g++ under UBSan (the `sanitizers` CI job, on pull requests that touch
  `native/`, `game/sim/`, `data/`, `tests/sim/native/`, `tests/sim/support/`, `scripts/build-native.sh`,
  `scripts/ci/run-sanitizer-harness.sh` or `.github/workflows/ci.yml`); `bash scripts/ci/run-sanitizer-harness.sh <folder>`
  runs the AddressSanitizer harness over `core/` (needs g++ with libasan and libubsan).
- `bash scripts/verify.sh` runs the native build, format, lint, import, tests, the C++ format check
  and a headless AI-vs-AI smoke run.
- `bash scripts/run-tests.sh` runs the gdUnit4 tests only.
- `bash scripts/run-sim-smoke.sh --matches N` runs headless AI-vs-AI matches with fixed seeds
  (a stub until the simulation exists).
- `bash scripts/export-web.sh` builds the web preview into `build/web`. It needs the Godot 4.7.2
  web export templates.
- `bash scripts/export-android.sh` builds the debug APK into `build/android` (CI on every run). A cloud
  session first runs `bash scripts/cloud/install-android.sh` (about 1.5 GB: JDK 17, the Android SDK and NDK,
  Godot's Android template, a debug keystore; it prints the environment and the export command, and a
  second run downloads nothing). Its first run needs `--accept-android-sdk-licenses`, which accepts the
  Android SDK licences on behalf of AppCode ApS: pass it only with the owner's consent. Without the flag it
  installs nothing through sdkmanager, and stops with exit 5 when cmdline-tools, platform-tools, build-tools
  or the NDK is missing.
- `bash scripts/export-android.sh --aab` builds the Play bundle (preset "Android internal", Gradle, package
  `dk.appcode.rts`, the AdMob plugin enabled for that run only, Google's test App ID) into `build/android` and
  checks it with `scripts/ci/check-aab.sh` (bundletool 1.18.3 pinned by SHA-256). CI runs it on pull requests
  (`android-aab`, not required, a generated key, nothing uploaded). It needs the release keystore variables,
  `bash scripts/ci/install-godot.sh --android-source` and the Android SDK; Google's Maven is blocked in cloud
  sessions, so only CI runs it.
- `bash scripts/export-android.sh --release` builds the perf APK of the gate into `build/android`: the release
  template with the dev menu (preset "Android perf", package `dk.appcode.rts.perf`, so it installs beside the
  debug APK), signed with a key that CI generates for each run and
  checked for debuggability, the `dev_menu` feature and the release engine library. CI builds it after
  `verify` on a push to `main` and on a manual run; `android-perf-release` is its rolling pre-release. It
  needs the release keystore variables (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`) and
  `bash scripts/ci/install-godot.sh --android-release`.

## Licence
- Code: MIT, see [LICENSE](LICENSE);
  what it covers and what it does not is in [NOTICE.md](NOTICE.md).
- Assets: the game's own art, audio and model data (the SVGs, model data and audio authored in
  this repository under `assets/`, and the store graphics in `docs/store/`) are Copyright (c) 2026
  AppCode ApS, all rights reserved from the commit that adds [assets/LICENSE.md](assets/LICENSE.md)
  (2026-11-15, ADR 0046). Versions published before that commit remain under MIT. Third-party files are listed with their
  licence in [assets/CREDITS.md](assets/CREDITS.md).
- Engine: the game runs on the Godot Engine (MIT), which bundles third-party components under
  their own licences. Godot's `LICENSE.txt` and `COPYRIGHT.txt` for 4.7.2-stable are in
  [docs/licenses/godot-4.7.2/](docs/licenses/godot-4.7.2/), and every web build ships them as
  `THIRD_PARTY_LICENSES.txt` next to `index.html`.
- C++ bindings: the native sim kernels are built against godot-cpp (MIT), pinned at the commit of
  tag `godot-4.5-stable` and fetched at build time. Its licence text is in
  [docs/licenses/godot-cpp-4.5-stable/](docs/licenses/godot-cpp-4.5-stable/), and the
  `THIRD_PARTY_LICENSES.txt` of every Android and web build includes it.
- C++ runtime: the Godot export templates use LLVM libc++ (Apache-2.0 WITH LLVM-exception), which
  every Android build ships as `libc++_shared.so`. Its licence text (LLVM `llvmorg-21.1.0`) is in
  [docs/licenses/llvm-libc++/](docs/licenses/llvm-libc++/), and the `THIRD_PARTY_LICENSES.txt` of
  every Android and web build includes it.
- Fonts: the HUD uses Roboto Condensed, Inter and IBM Plex Mono (SIL Open Font License 1.1), the unmodified
  upstream files in [assets/art/fonts/](assets/art/fonts/), each family with its `OFL.txt`; their
  sources and authors are in [assets/CREDITS.md](assets/CREDITS.md). Every web build and APK ships
  each `OFL.txt` in `THIRD_PARTY_LICENSES.txt` and in its pack.
- The game's name and logo are not covered by the MIT licence and remain the property of
  AppCode ApS.

## Contributing
Issues and pull requests are welcome. By contributing code you agree that your contribution is
licensed under the MIT licence. Contributions to `assets/` are accepted only by written agreement
with AppCode ApS. The rules in [CLAUDE.md](CLAUDE.md) apply to humans too.
