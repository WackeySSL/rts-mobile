# Branch clean-up list, 2026-12-02

Made read-only by lane s10 for Michael (our tokens get 403 on branch deletes). Nothing was deleted.

- Source: `git ls-remote --heads origin` (1351 branches) and the REST pull list (all states, 1019 PRs), read 2026-12-02 about 22:45Z, main at the time `c09bae288`. The hand-off branch `claude/branch-cleanup-list` is added by hand (KEEP).
- Each branch is in exactly one group. Tip = the branch's last commit; date = that commit's date.
- Open PRs: #1022 (`claude/b36-neutral-grey`), #1024 (`claude/p888-flashes`), #1025 (`claude/p731-facet-2`), all on base `main`, so no listed branch is the base of an open PR.
- A branch is SAFE only when its tip **is** the merged or closed PR's head (or is already in main). A branch that moved after its PR is in KEEP.
- Plain name lists per group, one per line: `docs/ops/branch-cleanup/{safe,proof,diagnostic,keep}.txt`.

| Group | Branches |
|---|---|
| (a) SAFE | 1016 |
| (b) PROOF | 82 |
| (c) DIAGNOSTIC | 124 |
| (d) KEEP | 130 |

## Questions for you before deleting

1. **P198b reference (68ae485).** No branch has 68ae485 as its tip; 19 `claude/p198b-*` branches contain it (closest: `claude/p198b-exp-2`, 3 commits after it). All 19 are in KEEP until you or the lead name the one to keep.
2. **12 closed, unmerged PRs** are in SAFE because their tips are those PRs' heads. They are abandoned work; skim them if you want to keep any (search SAFE for "closed, unmerged").
3. **s9's P195g probes** from today (`claude/p195e*`) are in KEEP: delete only after s9 says the lane is done.
4. **31 KEEP branches have no PR, but their row merged from another branch** ("likely superseded"). They are probably safe, but nothing proves it.

## (a) SAFE: merged or closed PR heads, or already in main (1016)

| Branch | Tip | Date | Why |
|---|---|---|---|
| `claude/a-phase6-docs` | `8d65fca10` | 2026-11-29 | head of merged PR #751 (merge c0f285ba4) |
| `claude/adr-0016-checkpoint-cost` | `143f1aea0` | 2026-10-22 | head of merged PR #160 (merge 8e557fdfe) |
| `claude/adr-0022-oblique-buildings` | `320c7be1d` | 2026-10-26 | head of merged PR #186 (merge fb3979242) |
| `claude/adr-0023-iso-factions` | `f436d802c` | 2026-10-26 | head of merged PR #200 (merge baeaabc52) |
| `claude/adr-0024-collapsible-build-menu` | `0dae9f0a0` | 2026-10-31 | head of merged PR #255 (merge 1bbb36ae0) |
| `claude/adr-0025-hud-v2` | `5ef1f2666` | 2026-11-02 | head of merged PR #259 (merge b9534287c) |
| `claude/adr-0057-ai-voices` | `b22711c55` | 2026-11-29 | head of merged PR #762 (merge 64dc19ec0) |
| `claude/adr0033-seat-symmetry` | `09a3edf59` | 2026-11-09 | head of merged PR #386 (merge 53093b990) |
| `claude/adr0061-clumps` | `a85e7f804` | 2026-11-30 | head of merged PR #836 (merge ce20ec156) |
| `claude/ads1a-consent-retry` | `54b1f3819` | 2026-11-30 | head of merged PR #856 (merge 27ba79470) |
| `claude/ads1b-release-guard` | `309767bea` | 2026-11-30 | head of merged PR #855 (merge 13cad764b) |
| `claude/ai1-docs` | `e6374a9d0` | 2026-12-01 | head of merged PR #968 (merge 758b2bb97) |
| `claude/ai1-flowcache` | `7cefe63c7` | 2026-11-30 | head of merged PR #858 (merge af9fc72bd) |
| `claude/ai1-matches-end` | `4fc04665f` | 2026-11-30 | head of merged PR #881 (merge 20ca38d0e) |
| `claude/ai2a-assembly` | `b46726d3b` | 2026-12-01 | head of merged PR #979 (merge d48f1b8a3) |
| `claude/ai2b-siege` | `f6bf4ab74` | 2026-12-01 | head of merged PR #984 (merge c7c31bcd3) |
| `claude/ai2d-hard-spend` | `23c1dbdbc` | 2026-12-02 | head of merged PR #1000 (merge 886df8aa9) |
| `claude/ai3-decision` | `6f2ce5694` | 2026-12-02 | head of merged PR #1008 (merge bb28494fd) |
| `claude/app-icon` | `aa7251e29` | 2026-10-26 | head of merged PR #199 (merge 05afc2d90) |
| `claude/art-style-probe` | `df3bbf29e` | 2026-10-26 | head of closed, unmerged PR #183 |
| `claude/artgen-skip-detail` | `d3ac18ee2` | 2026-11-27 | head of merged PR #716 (merge d25a93000) |
| `claude/atlas-budget-plan` | `09d07347e` | 2026-11-29 | head of merged PR #790 (merge 7a4c677c6) |
| `claude/b1-tools-test-paths` | `d5c3377b5` | 2026-11-29 | head of merged PR #753 (merge 6f1bd0e40) |
| `claude/b10-music-picker-baseline` | `ca70f9195` | 2026-11-29 | head of merged PR #803 (merge 73a3d04af) |
| `claude/b11-total-fallback` | `91e863c4e` | 2026-11-30 | head of merged PR #823 (merge 3bd42b97f) |
| `claude/b12-preview-live-wait` | `299dea062` | 2026-11-30 | head of merged PR #820 (merge d3ae663c2) |
| `claude/b13-mapcheck-idempotent` | `bb83847f5` | 2026-11-30 | head of merged PR #827 (merge 265030ebe) |
| `claude/b14-atlas-premultiply` | `f1cc6df27` | 2026-12-01 | head of merged PR #955 (merge e056fa542) |
| `claude/b15-banner-after-fade` | `894dd4561` | 2026-11-30 | head of merged PR #871 (merge a6c052c4b) |
| `claude/b17-atlas-bake-cache` | `95cfdcfde` | 2026-11-30 | head of merged PR #879 (merge d72ff309a) |
| `claude/b19-main-ci-full` | `ef5586d63` | 2026-11-30 | head of merged PR #900 (merge 752daade4) |
| `claude/b2-setup-python-node24` | `f2047090d` | 2026-11-29 | head of merged PR #752 (merge 884cff04e) |
| `claude/b20-curl-retry` | `6ca07a6d5` | 2026-11-30 | head of closed, unmerged PR #907 |
| `claude/b21-ramp-cheek` | `1c800db82` | 2026-12-01 | head of merged PR #983 (merge f5e932bff) |
| `claude/b22-cover-clock` | `c77bec8b0` | 2026-12-01 | head of merged PR #961 (merge ac34e0703) |
| `claude/b23-bridge-symmetry` | `92e8737e9` | 2026-12-01 | head of merged PR #976 (merge 79deb286a) |
| `claude/b24-shutter-char` | `976050427` | 2026-12-02 | head of merged PR #999 (merge ed59b1d40) |
| `claude/b26-gas-jet` | `cd708668a` | 2026-12-01 | head of merged PR #986 (merge 579113d5a) |
| `claude/b27-settings-sliders` | `a9e284c51` | 2026-12-01 | head of merged PR #971 (merge 267ce46e4) |
| `claude/b28-gas-dark` | `7f3b5c313` | 2026-12-01 | head of merged PR #973 (merge 5585f7e3a) |
| `claude/b29-music-default` | `e2704c472` | 2026-12-01 | head of merged PR #974 (merge 97d7baed3) |
| `claude/b3-ring-size-leak` | `ab3763dd2` | 2026-11-29 | head of merged PR #763 (merge 376d497ce) |
| `claude/b30-dev-tools-out` | `ba0aa47e0` | 2026-12-01 | head of merged PR #989 (merge 7ffd0e819) |
| `claude/b31-play-drops-dev` | `0e677603a` | 2026-12-01 | head of merged PR #990 (merge 7353d2a1d) |
| `claude/b32-main-default-off-dev` | `ee146e9b2` | 2026-12-01 | head of merged PR #996 (merge 363369f1f) |
| `claude/b33-high-ground-plate` | `582436606` | 2026-12-02 | head of merged PR #1013 (merge 25bd76f37) |
| `claude/b34-captive-atlas` | `4b6473795` | 2026-12-02 | head of merged PR #1015 (merge 61319241d) |
| `claude/b35-enemy-faction-sheet` | `ee51ccd42` | 2026-12-02 | head of merged PR #1018 (merge 1cc93c7a2) |
| `claude/b4-touchscroll-top-overlay` | `9aaa14dce` | 2026-11-29 | head of merged PR #771 (merge f2c0a576e) |
| `claude/b5-prerender-nits` | `fc8348638` | 2026-11-29 | head of merged PR #756 (merge bb3da32e4) |
| `claude/b6-runtime-user-paths` | `e54c84057` | 2026-11-29 | head of merged PR #757 (merge 1bd2cde28) |
| `claude/b7-collapse-count-leak` | `70a0ad829` | 2026-11-29 | head of merged PR #775 (merge 8c1563216) |
| `claude/b8-mapgen-budget-fallback` | `79be524e1` | 2026-11-29 | head of merged PR #787 (merge ab1b35908) |
| `claude/b9-wall-band-packer` | `6b9939459` | 2026-11-29 | head of merged PR #806 (merge ebb41b4e6) |
| `claude/bal-ref-ai2a` | `d48f1b8a3` | 2026-12-01 | tip is an ancestor of main |
| `claude/bal-ref-p809s` | `0021c9992` | 2026-12-01 | tip is an ancestor of main |
| `claude/c1-capture-director` | `3bd1f7408` | 2026-11-30 | head of merged PR #850 (merge 7d27afb70) |
| `claude/ci-apt-update` | `3d2aaa920` | 2026-11-25 | head of merged PR #662 (merge 4f309b6b5) |
| `claude/ci-exit-leak-fix` | `b011e30ce` | 2026-11-27 | head of merged PR #710 (merge 41a524a98) |
| `claude/ci-shard-weights` | `0a9b64770` | 2026-11-27 | head of merged PR #706 (merge 32ab3843e) |
| `claude/ci-verify-shards` | `15bb6fb1e` | 2026-11-27 | head of merged PR #703 (merge 5657700e2) |
| `claude/ci-verify-timeout` | `d1cc7195b` | 2026-11-03 | head of merged PR #298 (merge e1d3955c1) |
| `claude/ci-verify-timeout-100` | `84b8d084f` | 2026-11-26 | head of merged PR #675 (merge d4203a682) |
| `claude/ci-verify-timeout-130` | `0604df5fa` | 2026-11-27 | head of closed, unmerged PR #701 |
| `claude/ci1-ci-hygiene` | `c0f403dd8` | 2026-11-30 | head of merged PR #854 (merge ef5ed8864) |
| `claude/ctrl1-ground-double-tap` | `6d86ea10c` | 2026-11-30 | head of merged PR #857 (merge 1351a2e34) |
| `claude/cv1-commander-voice-plan` | `9a272abb6` | 2026-11-30 | head of merged PR #904 (merge 5df04fe15) |
| `claude/cv10-commander-proof` | `12fd385e0` | 2026-12-01 | head of merged PR #930 (merge 154bd8318) |
| `claude/cv3-commander-queue` | `3977cb136` | 2026-11-30 | head of merged PR #905 (merge d6c26f799) |
| `claude/cv4-commander-watch` | `2ed29eb20` | 2026-11-30 | head of merged PR #911 (merge ff2e0ec51) |
| `claude/cv5a-commander-bus` | `f08a92e8a` | 2026-11-30 | head of merged PR #912 (merge 0f895f96f) |
| `claude/cv5b-commander-wiring` | `c79519c68` | 2026-12-01 | head of merged PR #921 (merge fdf13d12b) |
| `claude/cv6-commander-settings` | `daf59d9c2` | 2026-12-01 | head of merged PR #915 (merge 5f9123b55) |
| `claude/cv7-voicegen-commander` | `1b1a11845` | 2026-11-30 | head of merged PR #913 (merge 5bc73524e) |
| `claude/cv7b-voice-ogg` | `c1c896994` | 2026-12-01 | head of merged PR #917 (merge 34b4890f4) |
| `claude/cv8a-ironward-lines` | `0b4e4b20a` | 2026-12-01 | head of merged PR #935 (merge b642fcd1d) |
| `claude/cv8b-facet-lines` | `e6b2ebc8d` | 2026-12-01 | head of merged PR #969 (merge ea0b52f8a) |
| `claude/cv9-beeps-go` | `e6b9d1e16` | 2026-12-01 | head of merged PR #972 (merge d6638f0a2) |
| `claude/damage-states-plan` | `9bbfb5303` | 2026-11-03 | head of merged PR #291 (merge 8a67b955e) |
| `claude/docs-after-wave-y` | `72f565249` | 2026-11-03 | head of merged PR #290 (merge e0fbc2777) |
| `claude/docs-p26ar` | `21b601df1` | 2026-11-03 | head of merged PR #297 (merge 4b5c26d6a) |
| `claude/docs-p26as` | `9c37456fc` | 2026-11-04 | head of merged PR #301 (merge e525409b1) |
| `claude/docs-p26au` | `ef02f434d` | 2026-11-04 | head of merged PR #311 (merge 496094e36) |
| `claude/docs-p26av` | `e89118c64` | 2026-11-04 | head of merged PR #317 (merge c064c21cc) |
| `claude/docs-p26aw` | `f66904951` | 2026-11-04 | head of merged PR #322 (merge 26f1c86e7) |
| `claude/docs-p26ax` | `b00cf3481` | 2026-11-05 | head of merged PR #327 (merge 95c0662e6) |
| `claude/docs-p26ay` | `936d96cf1` | 2026-11-05 | head of merged PR #330 (merge 857ff4153) |
| `claude/docs-p26az` | `36d43e5c6` | 2026-11-05 | head of merged PR #334 (merge 51251de97) |
| `claude/docs-p26ba` | `28e555527` | 2026-11-05 | head of merged PR #339 (merge 1de56d71e) |
| `claude/docs-p26bb` | `0cc812873` | 2026-11-05 | head of merged PR #341 (merge d33c30e67) |
| `claude/docs-p26bc` | `84dbae434` | 2026-11-05 | head of merged PR #344 (merge f51e3ffcd) |
| `claude/docs-sweep-adr-0056-0060` | `543abf898` | 2026-11-30 | head of merged PR #859 (merge 06c7e4917) |
| `claude/dreamy-keller-70kz1e` | `700166243` | 2026-10-20 | head of closed, unmerged PR #876 |
| `claude/eco1-answers` | `e083bc806` | 2026-11-30 | head of merged PR #869 (merge fc941e51d) |
| `claude/eco1-plan` | `d82aefdd1` | 2026-11-30 | head of merged PR #866 (merge 84975cdbd) |
| `claude/eco1a-support-counters` | `e500d4c6c` | 2026-11-30 | head of merged PR #867 (merge 49532c88e) |
| `claude/eco1s2-splash-dormant` | `080608a62` | 2026-11-30 | head of merged PR #882 (merge 25790664c) |
| `claude/eco1s2c-credit-order` | `b7179d500` | 2026-11-30 | head of merged PR #893 (merge 9c5190e3e) |
| `claude/eco1s2p-splash-perf` | `d1eaeed55` | 2026-11-30 | head of merged PR #889 (merge 67a3c946a) |
| `claude/eco1s2v-splash-burst` | `5caec220f` | 2026-11-30 | head of merged PR #888 (merge caedf14e5) |
| `claude/eco2a-facet-value` | `6c304ad6a` | 2026-12-01 | head of merged PR #916 (merge 18b5feb95) |
| `claude/exit-unload-plan` | `2297a70a1` | 2026-11-29 | head of merged PR #809 (merge 82d4f18b5) |
| `claude/fx-plan` | `d48421591` | 2026-11-29 | head of merged PR #796 (merge 35fb83c86) |
| `claude/gate-native-ratios` | `97d046140` | 2026-10-21 | head of merged PR #158 (merge 80c400697) |
| `claude/life-budget-order` | `a12683782` | 2026-11-28 | head of merged PR #738 (merge 8597ea2b1) |
| `claude/m2-menu-music` | `20e404dbb` | 2026-11-30 | head of merged PR #814 (merge b1c8e7c19) |
| `claude/m3-match-music` | `e3e60ad33` | 2026-11-30 | head of merged PR #835 (merge 375ce69e1) |
| `claude/m4-music-picker` | `4192366a9` | 2026-11-29 | head of merged PR #794 (merge 61393205d) |
| `claude/mapgen-ore-after-decor` | `44db55ef2` | 2026-11-30 | head of merged PR #896 (merge 7e974a4a5) |
| `claude/mission-card-cover-clock` | `79d39107a` | 2026-12-01 | head of merged PR #980 (merge 9ff6f7763) |
| `claude/nits-4` | `88f66709f` | 2026-11-29 | head of merged PR #785 (merge e1208f45d) |
| `claude/nits-art-tests` | `1f98ffd74` | 2026-11-29 | head of merged PR #768 (merge eed980ef4) |
| `claude/nits-guide` | `021a18308` | 2026-11-29 | head of merged PR #769 (merge 53ac2bdf3) |
| `claude/nits-guide-3` | `972b07d2c` | 2026-11-29 | head of merged PR #783 (merge 5fa72049a) |
| `claude/nits-tests-2` | `e37e14d97` | 2026-11-29 | head of merged PR #784 (merge de2a2026e) |
| `claude/offer-screen-dedupe` | `f66093513` | 2026-12-02 | head of merged PR #1023 (merge c09bae288) |
| `claude/p1-sim-world-v0` | `ce4a6dbd3` | 2026-10-11 | head of merged PR #5 (merge 0ecfbde7c) |
| `claude/p10-touch-input` | `0bf0fabc5` | 2026-10-11 | head of merged PR #15 (merge ac153a4a3) |
| `claude/p100b-exit-leak-shard1` | `e0650fb38` | 2026-11-27 | head of merged PR #717 (merge 87f69a2b0) |
| `claude/p100c-leak-paths-in-ci` | `304af44b6` | 2026-11-28 | head of merged PR #723 (merge e362a1fbc) |
| `claude/p101-fossil-units` | `03c9b636f` | 2026-10-27 | head of merged PR #231 (merge 08843c4c8) |
| `claude/p102-renew-units` | `54c6136ab` | 2026-10-27 | head of merged PR #233 (merge 280d18953) |
| `claude/p103-fossil-buildings` | `184f4670b` | 2026-10-27 | head of merged PR #230 (merge 7c94f5139) |
| `claude/p104-renew-buildings` | `0d79cda64` | 2026-10-27 | head of merged PR #232 (merge 32e71bd63) |
| `claude/p105-ground-art` | `46f343754` | 2026-10-27 | head of merged PR #220 (merge 982711767) |
| `claude/p105b-ground-rim-gas` | `51209ddcf` | 2026-10-27 | head of merged PR #239 (merge 155c12136) |
| `claude/p106-factions` | `e4cf928b2` | 2026-10-26 | head of merged PR #202 (merge b15c91e4c) |
| `claude/p107-derrick-data` | `55aac8a64` | 2026-10-27 | head of merged PR #212 (merge e7d3a5113) |
| `claude/p108-lumen-data` | `4d986dce9` | 2026-10-27 | head of merged PR #213 (merge 6427876b2) |
| `claude/p109-strike-world` | `55276cfd5` | 2026-10-27 | head of merged PR #214 (merge 1d7b2cb66) |
| `claude/p11-main-camera-switch` | `3df5a458e` | 2026-10-11 | head of merged PR #16 (merge c11bd80a8) |
| `claude/p110-rupture` | `c681fd0c4` | 2026-10-27 | head of merged PR #215 (merge 0078f932b) |
| `claude/p110d-strike-data` | `40caf2690` | 2026-10-27 | head of merged PR #223 (merge fd91aeb60) |
| `claude/p111-blackout` | `3608e45a2` | 2026-10-27 | head of merged PR #216 (merge 52f80377c) |
| `claude/p112-strike-ui` | `1bc601a50` | 2026-10-27 | head of merged PR #237 (merge 07168c7f2) |
| `claude/p112b-strike-effects` | `0fdd0bbf0` | 2026-10-27 | head of merged PR #244 (merge 02947bb10) |
| `claude/p112c-strike-64dp` | `6ab3bcc0c` | 2026-10-27 | head of merged PR #243 (merge e93fa1b33) |
| `claude/p112d-dev-strike-route` | `c334eceb5` | 2026-10-30 | head of merged PR #247 (merge 81c9b616b) |
| `claude/p113-iso-atlas` | `91ddf09e5` | 2026-10-27 | head of merged PR #222 (merge 629e70513) |
| `claude/p114-units-in-sort` | `c0ee9b544` | 2026-10-27 | head of merged PR #226 (merge 27783cad9) |
| `claude/p114b-rings-picks-pool` | `7a369c44d` | 2026-10-27 | head of merged PR #236 (merge 796e0718d) |
| `claude/p115-buildings-in-sort` | `ba63b1a74` | 2026-10-27 | head of merged PR #228 (merge 7296e7f63) |
| `claude/p115b-building-picking` | `66f6abfdc` | 2026-10-27 | head of merged PR #234 (merge 3616a36b7) |
| `claude/p115c-ghosts` | `8ce143750` | 2026-10-27 | head of merged PR #235 (merge 5bac795ad) |
| `claude/p116-iso-ground` | `3542e4613` | 2026-10-27 | head of merged PR #229 (merge f8d05b925) |
| `claude/p117-iso-projection` | `e251be649` | 2026-10-27 | head of merged PR #209 (merge 9ef932096) |
| `claude/p117b-iso-overlays` | `98eff796e` | 2026-10-27 | head of merged PR #210 (merge 98180cefa) |
| `claude/p117c-muzzle-lifts` | `2a45cc141` | 2026-10-27 | head of merged PR #224 (merge 35bf854e1) |
| `claude/p117d-faction-weapon-effects` | `d386d467c` | 2026-10-27 | head of merged PR #242 (merge ff5ef16cc) |
| `claude/p118-fonts-theme` | `f123e50cb` | 2026-11-02 | head of merged PR #261 (merge c1c4336e3) |
| `claude/p118g-hud-glyphs` | `eee866980` | 2026-11-02 | head of merged PR #264 (merge 7ff1483ef) |
| `claude/p119-hud-state-corners-pill` | `f3eaf9eb1` | 2026-11-02 | head of merged PR #268 (merge c0d717c49) |
| `claude/p119b-pill-flashes-card` | `f2e3e4e72` | 2026-11-03 | head of merged PR #276 (merge cd01f6c3e) |
| `claude/p119c-hud-state-input-keys` | `d05001fdf` | 2026-11-02 | head of merged PR #271 (merge 6696bf17a) |
| `claude/p12-feedback-markers-gallery` | `c9fc70eab` | 2026-10-11 | head of merged PR #17 (merge e457eb2b9) |
| `claude/p120-build-drawer` | `a3b17891d` | 2026-11-03 | head of merged PR #285 (merge 7500e5561) |
| `claude/p120b-queue-row` | `607cb49e8` | 2026-11-04 | head of merged PR #320 (merge 2afbb7799) |
| `claude/p120c-build-stalled` | `25c8bdc53` | 2026-11-03 | head of merged PR #295 (merge 03530731d) |
| `claude/p120d-drawer-economy` | `f87ca0a6c` | 2026-11-03 | head of merged PR #293 (merge 9d7a6af3b) |
| `claude/p120e-sheet-polish` | `f23ddd5fb` | 2026-11-05 | head of merged PR #329 (merge 1f7444b7b) |
| `claude/p120f-build-accent` | `f9ef2cdcf` | 2026-11-05 | head of merged PR #331 (merge 10f0b73cd) |
| `claude/p120g-portrait-corners` | `ff5dde35d` | 2026-11-05 | head of merged PR #335 (merge 1c5cdea22) |
| `claude/p120h-no-drawer-return` | `185d80922` | 2026-11-05 | head of merged PR #333 (merge 521af4708) |
| `claude/p120i-sheet-to-edge` | `d00035a27` | 2026-11-05 | head of merged PR #343 (merge 6cc13a677) |
| `claude/p120j-inline-lock` | `9cd475fa5` | 2026-11-06 | head of merged PR #346 (merge 98f0a3a69) |
| `claude/p120k-short-names` | `462804df3` | 2026-11-06 | head of merged PR #350 (merge da172c4c7) |
| `claude/p121-radar-scope` | `73cb136b0` | 2026-11-03 | head of merged PR #278 (merge ced2dc858) |
| `claude/p122-command-bar` | `3fb16c9a7` | 2026-11-04 | head of merged PR #321 (merge f40e2a4ed) |
| `claude/p122b-group-column` | `cac15a505` | 2026-11-03 | head of merged PR #296 (merge 1a6209c2e) |
| `claude/p122c-chip-fit` | `003d083e4` | 2026-11-05 | head of merged PR #326 (merge 4a55399c1) |
| `claude/p123-attack-cues` | `7ed32f326` | 2026-11-03 | head of merged PR #284 (merge 350cb1233) |
| `claude/p124-pause-menu` | `3880f124c` | 2026-11-05 | head of merged PR #325 (merge cb8ad95a8) |
| `claude/p124b-pause-look` | `f364dbbcc` | 2026-11-05 | head of merged PR #328 (merge f29acdb11) |
| `claude/p125-hud-e2e` | `b8483f4fd` | 2026-11-05 | head of merged PR #332 (merge 63524caaa) |
| `claude/p128-place-first-sim` | `85eee82a4` | 2026-11-02 | head of merged PR #262 (merge 4d203dc21) |
| `claude/p128b-cancel-build` | `0b5638b64` | 2026-11-02 | head of merged PR #265 (merge 3c29b1695) |
| `claude/p129-dummy-places-first` | `4958a63b0` | 2026-11-02 | head of closed, unmerged PR #266 |
| `claude/p13-units-on-map` | `5f4e693b9` | 2026-10-11 | head of merged PR #18 (merge 99d1c8fb0) |
| `claude/p133-strike-event` | `a178fa1a6` | 2026-11-02 | head of merged PR #272 (merge 2f6d19c6b) |
| `claude/p134-artgen-frame-axis` | `b637ed3da` | 2026-11-03 | head of merged PR #274 (merge 7cc0fc3ce) |
| `claude/p135-life-fx-atlases` | `0a421cd6b` | 2026-11-02 | head of merged PR #275 (merge a393ab10f) |
| `claude/p136-recoil-life-core` | `daeafed85` | 2026-11-02 | head of merged PR #273 (merge 7359017cb) |
| `claude/p137-atlas-frame-axis` | `034b1ed77` | 2026-11-03 | head of merged PR #277 (merge 2e0c49c33) |
| `claude/p138-dust` | `bd866ebcf` | 2026-11-03 | head of merged PR #281 (merge 26d760ad2) |
| `claude/p139-squad-poses` | `4d1bf930e` | 2026-11-03 | head of merged PR #280 (merge 957daeaf8) |
| `claude/p14-selection-picker` | `a639fb93e` | 2026-10-11 | head of merged PR #20 (merge 84254e66f) |
| `claude/p140-idle-life` | `833e7ce99` | 2026-11-03 | head of merged PR #279 (merge 6aeb9aa79) |
| `claude/p140b-drive-shake` | `4a884cce5` | 2026-11-03 | head of merged PR #286 (merge 79d1b2761) |
| `claude/p141-strike-fx` | `eb4eea2e0` | 2026-11-03 | head of merged PR #289 (merge 64f04022a) |
| `claude/p142-squad-walk` | `76639d29f` | 2026-11-03 | head of merged PR #283 (merge 8ecbf29a5) |
| `claude/p143-building-anim` | `c7dbc7f86` | 2026-11-03 | head of merged PR #287 (merge 4ef9e39aa) |
| `claude/p144-building-anim-view` | `c695e5884` | 2026-11-03 | head of merged PR #288 (merge 1519c8417) |
| `claude/p145-air-fx` | `b944a918a` | 2026-11-03 | head of merged PR #292 (merge 80fac6711) |
| `claude/p146-life-budget` | `d09df1393` | 2026-11-04 | head of merged PR #318 (merge 568267b78) |
| `claude/p148-damage-fx` | `6e19e7c51` | 2026-11-04 | head of merged PR #309 (merge 48e7415d6) |
| `claude/p148b-crater-sources` | `7cb834d0d` | 2026-11-04 | head of merged PR #310 (merge 3c3e3b774) |
| `claude/p149-muzzle-exhaust` | `1ee672351` | 2026-11-04 | head of merged PR #323 (merge 89d735f1a) |
| `claude/p15-player-controller` | `d66604075` | 2026-10-11 | head of merged PR #21 (merge 5f4ba8892) |
| `claude/p150-site-sparks` | `0f440729c` | 2026-11-05 | head of merged PR #324 (merge 330eab45c) |
| `claude/p156-generator-damage` | `7a11a1447` | 2026-11-03 | head of merged PR #294 (merge 732cb6ca9) |
| `claude/p157-neutral-sheet` | `38da5d020` | 2026-11-03 | head of merged PR #299 (merge 321092e8c) |
| `claude/p157b-damage-scale` | `1c2a0314f` | 2026-11-03 | head of merged PR #300 (merge 78481c7b4) |
| `claude/p157c-ruin-part` | `236d3f94e` | 2026-11-04 | head of closed, unmerged PR #302 |
| `claude/p158a-fossil-damage` | `3b570107e` | 2026-11-04 | head of merged PR #312 (merge 39e605752) |
| `claude/p158b-renew-damage` | `cd4179f49` | 2026-11-04 | head of merged PR #313 (merge 01803f895) |
| `claude/p159-building-stages` | `e56e2066c` | 2026-11-04 | head of merged PR #304 (merge 8005c3ad9) |
| `claude/p16-feedback` | `2b6aa28d0` | 2026-10-11 | head of merged PR #22 (merge 2b85329c2) |
| `claude/p160-damage-overlays` | `e23f315da` | 2026-11-04 | head of merged PR #305 (merge a55f619fa) |
| `claude/p161-vehicle-overlays` | `8e7464840` | 2026-11-04 | head of merged PR #308 (merge e1fed4dbd) |
| `claude/p162-damage-budget` | `6a259d44a` | 2026-11-04 | head of merged PR #319 (merge 491c42782) |
| `claude/p163-generator-v5a` | `c2d7fc4c2` | 2026-11-04 | head of merged PR #306 (merge 756ebd6a2) |
| `claude/p163b-generator-v5b` | `ca7865b31` | 2026-11-04 | head of merged PR #307 (merge d11e3b9ae) |
| `claude/p165-collapse` | `7b4590ea1` | 2026-11-04 | head of merged PR #315 (merge 8bcfb567a) |
| `claude/p165b-collapse-fx` | `b81196d14` | 2026-11-04 | head of merged PR #316 (merge 6eab1e629) |
| `claude/p166-hit-fx` | `3109f5e0d` | 2026-11-04 | head of merged PR #314 (merge 665861ba3) |
| `claude/p167-life-frames` | `10b1ee4b2` | 2026-11-04 | head of merged PR #303 (merge ac3383503) |
| `claude/p16b-selection-feedback` | `04c4fbd86` | 2026-10-11 | head of merged PR #23 (merge c1bba447f) |
| `claude/p17-hud-army-groups` | `bad674ac9` | 2026-10-11 | head of merged PR #24 (merge 2bd598613) |
| `claude/p171-frozen-defs` | `91e995819` | 2026-11-06 | head of merged PR #349 (merge 1588f89dd) |
| `claude/p171b-frozen-worlds` | `b3545b024` | 2026-11-06 | head of merged PR #354 (merge 9c168153e) |
| `claude/p172-playerview-v2` | `7277e00f6` | 2026-11-06 | head of merged PR #347 (merge d16e22fbb) |
| `claude/p173-income-percent` | `d8278bdeb` | 2026-11-10 | head of merged PR #394 (merge 184984fbf) |
| `claude/p174-perf-ai-scenarios` | `3297944d7` | 2026-11-06 | head of merged PR #352 (merge f651d2345) |
| `claude/p175-opponent-ai-core` | `42cb02fc3` | 2026-11-06 | head of merged PR #353 (merge b3a546d38) |
| `claude/p176-ai-economy` | `521549993` | 2026-11-06 | head of merged PR #355 (merge 28cba6d77) |
| `claude/p177-ai-intel` | `c7b5223ee` | 2026-11-06 | head of merged PR #358 (merge 1bf2bc709) |
| `claude/p177b-scouting` | `8ce51e841` | 2026-11-07 | head of merged PR #359 (merge fd4eb1532) |
| `claude/p178-ai-production` | `495c5e2d6` | 2026-11-07 | head of merged PR #362 (merge f331e2c30) |
| `claude/p179-ai-army` | `c7636ebc0` | 2026-11-07 | head of merged PR #363 (merge 078190153) |
| `claude/p179b-ai-unseen-hit` | `c2b686723` | 2026-11-07 | head of merged PR #365 (merge 50ff21fd4) |
| `claude/p18-android-debug-apk` | `8f2168917` | 2026-10-11 | head of merged PR #9 (merge b5ff93054) |
| `claude/p180-ai-army-2` | `a308f6911` | 2026-11-07 | head of merged PR #366 (merge f3e80f852) |
| `claude/p180b-ai-hard-control` | `9b07c8b9f` | 2026-11-07 | head of merged PR #370 (merge 085bccc68) |
| `claude/p181-ai-strikes` | `2064d71f9` | 2026-11-07 | head of merged PR #369 (merge 922dcb30d) |
| `claude/p181b-strike-staging-blocker` | `80b39cc86` | 2026-11-09 | head of merged PR #372 (merge 74caf2e52) |
| `claude/p182-core-ai-factory` | `05b6ffc52` | 2026-11-06 | head of merged PR #356 (merge 22bf8328b) |
| `claude/p183-ui-level-choice` | `dfe66c721` | 2026-11-07 | head of merged PR #368 (merge cc37b60f7) |
| `claude/p184-perfhud-split` | `8b5375760` | 2026-11-06 | head of merged PR #348 (merge ac8397395) |
| `claude/p185-perf-ai-route` | `827b57e3d` | 2026-11-09 | head of merged PR #375 (merge 37cf9b3b6) |
| `claude/p186-smoke-v2` | `b76fa620d` | 2026-11-06 | head of merged PR #360 (merge 995482c1d) |
| `claude/p187-balance-summary` | `07bb4f501` | 2026-11-07 | head of merged PR #361 (merge 6e8889c14) |
| `claude/p188-ai-determinism` | `d61b19256` | 2026-11-09 | head of merged PR #373 (merge 59bb2dbb7) |
| `claude/p189-ai-perf` | `1c2f501a1` | 2026-11-09 | head of merged PR #374 (merge 2bd14f45e) |
| `claude/p189b-frozen-ai-defs` | `bb2d368ec` | 2026-11-09 | head of merged PR #383 (merge d718361e1) |
| `claude/p19-android-dev-latest` | `788cc7f43` | 2026-10-11 | head of merged PR #19 (merge 51c5cc484) |
| `claude/p190-balance-ci` | `da1e0569d` | 2026-11-09 | head of merged PR #376 (merge c131581e5) |
| `claude/p190b-ci-log-lines` | `790a7f62e` | 2026-11-09 | head of merged PR #380 (merge 96aabdadb) |
| `claude/p191-balance-report-1` | `37775f48b` | 2026-11-09 | head of merged PR #384 (merge f7f387105) |
| `claude/p192a-renew-rifle-hp` | `a8706f234` | 2026-11-10 | head of merged PR #395 (merge ccb78516c) |
| `claude/p192b-normal-no-strike` | `45f18d021` | 2026-11-10 | head of merged PR #396 (merge 547c4bb1d) |
| `claude/p193-phase4-e2e` | `21c026448` | 2026-11-10 | head of merged PR #400 (merge 4a4d4d9e1) |
| `claude/p194-flow-cache-12` | `3955e7cab` | 2026-11-09 | head of merged PR #382 (merge 387dd1c56) |
| `claude/p195b-ai-refinery-by-ore` | `2bc41ae85` | 2026-11-09 | head of merged PR #391 (merge 01a57e9b6) |
| `claude/p195c1-docks-face-centre` | `02cdf91f3` | 2026-11-09 | head of closed, unmerged PR #389 |
| `claude/p195c3-no-explored-rule` | `4ac5151be` | 2026-11-09 | head of closed, unmerged PR #390 |
| `claude/p195d2-equivariant-rules` | `1080a20fc` | 2026-11-10 | head of merged PR #392 (merge d43b4bd95) |
| `claude/p198-ai-think-time` | `ef088241f` | 2026-11-10 | head of merged PR #401 (merge a27803bdd) |
| `claude/p198c-shared-type-tables` | `e00b5c1f4` | 2026-11-11 | head of closed, unmerged PR #403 |
| `claude/p2-fixedmath-formation` | `4d3e69c84` | 2026-10-11 | head of merged PR #7 (merge 18e1a4188) |
| `claude/p20-controls-e2e` | `19bf4fe95` | 2026-10-11 | head of merged PR #31 (merge d0dce1dcd) |
| `claude/p200b-polish-docs` | `2df42db74` | 2026-11-13 | head of merged PR #427 (merge 5c61b5caa) |
| `claude/p201-skadet-intact` | `d5d80bf1e` | 2026-11-13 | head of merged PR #437 (merge 72c9307ab) |
| `claude/p202-no-dmg1` | `aecffdb66` | 2026-11-13 | head of merged PR #436 (merge 71d6252ff) |
| `claude/p203-shadow-pads` | `1fb1072e8` | 2026-11-13 | head of merged PR #441 (merge 455bbd225) |
| `claude/p21-selection-panel` | `4b5ba5fa6` | 2026-10-11 | head of merged PR #26 (merge a1e7bc376) |
| `claude/p230-phase4b-acceptance` | `6debffb97` | 2026-11-09 | head of merged PR #388 (merge 65d4dbefa) |
| `claude/p231-defs` | `ed5b22882` | 2026-11-11 | head of merged PR #406 (merge e38d78334) |
| `claude/p232-world-v6` | `beace349d` | 2026-11-12 | head of merged PR #416 (merge 7d4afdb23) |
| `claude/p232c-world-rows` | `2ed8b6ce1` | 2026-11-12 | head of merged PR #418 (merge ecb90f525) |
| `claude/p233-reveal` | `a2055ea99` | 2026-11-12 | head of merged PR #419 (merge 1c30223c3) |
| `claude/p234-space-centre-data` | `546b8cc27` | 2026-11-12 | head of merged PR #422 (merge 8da937421) |
| `claude/p235-reveal-hud` | `3b51440a9` | 2026-11-13 | head of merged PR #425 (merge 3b1cd2d33) |
| `claude/p236-space-centre-art` | `0f32ef7c5` | 2026-11-12 | head of merged PR #415 (merge 6809b4fd0) |
| `claude/p237-atlas-page2` | `99ca5e5f3` | 2026-11-12 | head of merged PR #409 (merge 08f240b7e) |
| `claude/p238-target-layers` | `3659bc0d1` | 2026-11-12 | head of merged PR #420 (merge f20080eb2) |
| `claude/p239-anti-air-data` | `24f15d7fe` | 2026-11-13 | head of merged PR #431 (merge b3665c50b) |
| `claude/p239b-anti-air-art` | `7f325144c` | 2026-11-15 | head of merged PR #468 (merge 36f28977f) |
| `claude/p240-air-movement` | `5f43da569` | 2026-11-13 | head of merged PR #424 (merge dbb12b600) |
| `claude/p241-airfield-rules` | `e50e17f11` | 2026-11-13 | head of merged PR #430 (merge 63443de2c) |
| `claude/p241b-airfield-repair` | `bd35a6083` | 2026-11-13 | head of merged PR #434 (merge af02f2fbc) |
| `claude/p242-air-data` | `2d595dc8d` | 2026-11-13 | head of merged PR #445 (merge e7ce605b0) |
| `claude/p243-air-layer` | `3b9300b3e` | 2026-11-14 | head of merged PR #453 (merge 0548aa099) |
| `claude/p243b-air-bob-fall` | `65ab7e27c` | 2026-11-14 | head of merged PR #454 (merge c9bec907b) |
| `claude/p244-air-picking` | `f1231fbaf` | 2026-11-14 | head of merged PR #462 (merge 4c7892ca7) |
| `claude/p245-aircraft-art` | `649efafab` | 2026-11-15 | head of merged PR #486 (merge 06caee266) |
| `claude/p245b-airfield-art` | `1a3291f5d` | 2026-11-15 | head of merged PR #485 (merge 585b55e20) |
| `claude/p246-upgrades-sim` | `6f2d8fecc` | 2026-11-13 | head of merged PR #439 (merge dcfc0982d) |
| `claude/p246a-world-split` | `97e829c97` | 2026-11-13 | head of merged PR #433 (merge 302e6613f) |
| `claude/p247-tech-data` | `35cfb0182` | 2026-11-14 | head of merged PR #446 (merge 7b8df97af) |
| `claude/p248-research-tab` | `c8247cf79` | 2026-11-15 | head of merged PR #487 (merge e892af122) |
| `claude/p249-engineering-centre-art` | `245fd62a5` | 2026-11-17 | head of merged PR #536 (merge c86076bf5) |
| `claude/p250-ai-air-tech` | `4ce7b023e` | 2026-11-18 | head of merged PR #545 (merge 01bbe4414) |
| `claude/p250b-ai-tech-gate` | `283b94123` | 2026-11-18 | head of merged PR #546 (merge b6d814f5c) |
| `claude/p250c-ai-close-out` | `90e238552` | 2026-11-18 | head of merged PR #552 (merge 97036dc29) |
| `claude/p250d-ai-army-split` | `46dae4636` | 2026-11-18 | head of merged PR #553 (merge 23f0c13d0) |
| `claude/p253-perf-air` | `f290b7c15` | 2026-11-14 | head of merged PR #461 (merge 4ae210f96) |
| `claude/p253b-air-card` | `b9ae9bc80` | 2026-11-15 | head of merged PR #465 (merge b9f93b336) |
| `claude/p254-harness-air-tech` | `fe6c35628` | 2026-11-17 | head of merged PR #537 (merge 974a28ce6) |
| `claude/p262-world-v7` | `8be6e8d17` | 2026-11-13 | head of merged PR #423 (merge cb458f7b1) |
| `claude/p263-carry-load` | `b6d9d6e95` | 2026-11-13 | head of merged PR #428 (merge b2c03a910) |
| `claude/p263b-carry-unload` | `d6b9835eb` | 2026-11-13 | head of merged PR #435 (merge 99ebfed63) |
| `claude/p264-carrier-data` | `d9f352e59` | 2026-11-14 | head of merged PR #447 (merge 7427e87a9) |
| `claude/p265-board-unload-i` | `22c6bd74d` | 2026-11-15 | head of merged PR #469 (merge c62e7c6a8) |
| `claude/p265a-carry-glyphs` | `cbbf59a9f` | 2026-11-14 | head of merged PR #452 (merge c2fa07147) |
| `claude/p265b-carry-view-i` | `2fb5e19a6` | 2026-11-15 | head of merged PR #470 (merge 85072cd71) |
| `claude/p26aa-docs-followups` | `239d85d0c` | 2026-10-20 | head of merged PR #123 (merge 92506ab09) |
| `claude/p26ab-docs-followups` | `f9effa522` | 2026-10-20 | head of merged PR #128 (merge 087ec97e1) |
| `claude/p26ac-docs-followups` | `24c2da9ec` | 2026-10-21 | head of merged PR #133 (merge 40ce190f9) |
| `claude/p26ad-docs-followups` | `c6c890814` | 2026-10-21 | head of merged PR #139 (merge b35725b0a) |
| `claude/p26ae-docs-followups` | `96ff315a9` | 2026-10-21 | head of merged PR #147 (merge a61bb7443) |
| `claude/p26af-docs-followups` | `bbdc0b334` | 2026-10-21 | head of merged PR #155 (merge 140cf463c) |
| `claude/p26ag-docs-gate` | `a29c06dc2` | 2026-10-22 | head of merged PR #162 (merge 68b1b837c) |
| `claude/p26ah-sim-skill-phase3` | `656884876` | 2026-10-22 | head of merged PR #182 (merge 9b690b0d7) |
| `claude/p26ai-lead-docs` | `b33d52e77` | 2026-10-26 | head of merged PR #207 (merge a3958ef0e) |
| `claude/p26aj-asked-lines` | `72e45f9c8` | 2026-10-26 | head of merged PR #208 (merge 96dc0258a) |
| `claude/p26ak-docs` | `de1089f17` | 2026-10-27 | head of merged PR #238 (merge 058e7da2b) |
| `claude/p26al-skills` | `205ee820d` | 2026-10-27 | head of merged PR #240 (merge a1cd8196c) |
| `claude/p26am-docs` | `5a08bca25` | 2026-10-30 | head of merged PR #245 (merge 7b030c9f0) |
| `claude/p26an-docs` | `48354df4e` | 2026-10-31 | head of merged PR #250 (merge 45a7cc7d5) |
| `claude/p26b-adr-0013-0014` | `06a9e54f5` | 2026-10-12 | head of merged PR #50 (merge 5b1c85aa1) |
| `claude/p26bd-phase4-wave1-docs` | `b032dd1ce` | 2026-11-06 | head of merged PR #351 (merge 6152426f6) |
| `claude/p26be-phase4-wave3-docs` | `f4767a99f` | 2026-11-06 | head of merged PR #357 (merge 82e2a7343) |
| `claude/p26bf-phase4-wave4-docs` | `2dc28c821` | 2026-11-07 | head of merged PR #364 (merge cac2e6e30) |
| `claude/p26bg-phase4-wave5-docs` | `25aa3584a` | 2026-11-07 | head of merged PR #367 (merge 08129f270) |
| `claude/p26bh-phase4-wave6-docs` | `60bf68442` | 2026-11-07 | head of merged PR #371 (merge f3a63d8ca) |
| `claude/p26bi-phase4-wave7-docs` | `8107856f9` | 2026-11-09 | head of merged PR #377 (merge b6bfe95c6) |
| `claude/p26bj-docs` | `d6e537096` | 2026-11-09 | head of merged PR #385 (merge 1ada64262) |
| `claude/p26bk-p195d2-docs` | `a24a88746` | 2026-11-10 | head of merged PR #393 (merge 071dff29b) |
| `claude/p26bl-balance-decisions` | `312957765` | 2026-11-10 | head of merged PR #397 (merge 688ef3243) |
| `claude/p26bm-phase4-gate` | `37b3b303b` | 2026-11-10 | head of merged PR #399 (merge f0a0ff7b8) |
| `claude/p26bn-ai-watch` | `3aed11287` | 2026-11-10 | head of merged PR #402 (merge d35f1b406) |
| `claude/p26bp-p198-closeout` | `47e4b9248` | 2026-11-11 | head of merged PR #404 (merge aa23a470e) |
| `claude/p26bq-wave1-notes` | `3a1fefbdd` | 2026-11-11 | head of merged PR #405 (merge 6de811b51) |
| `claude/p26br-wave2-notes` | `fe15fc381` | 2026-11-12 | head of merged PR #411 (merge 438a675e0) |
| `claude/p26bs-answers` | `db0da1432` | 2026-11-12 | head of merged PR #417 (merge 0c4f375c8) |
| `claude/p26bt-docs` | `50ec55ae0` | 2026-11-12 | head of merged PR #421 (merge 8cc44e73e) |
| `claude/p26bu-wave4-notes` | `e6df6d61c` | 2026-11-13 | head of merged PR #426 (merge c0bc5ba2b) |
| `claude/p26bv-perf-trigger-notes` | `9ed673d56` | 2026-11-13 | head of merged PR #432 (merge 2bb274efa) |
| `claude/p26bw-levers` | `628d82c59` | 2026-11-13 | head of merged PR #448 (merge f5fa613ad) |
| `claude/p26bx-wave10-docs` | `0ef8e1736` | 2026-11-14 | head of merged PR #463 (merge a2204d2f7) |
| `claude/p26by-wave11-docs` | `eae0bb175` | 2026-11-15 | head of merged PR #471 (merge 3ae69bfc2) |
| `claude/p26bz-wave12-notes` | `eef816369` | 2026-11-15 | head of merged PR #488 (merge e7065a5eb) |
| `claude/p26c-plan-followups` | `f3efec0f6` | 2026-10-12 | head of merged PR #42 (merge a5fb31337) |
| `claude/p26ca-asset-licence` | `57e88a96f` | 2026-11-15 | head of merged PR #489 (merge 0c032eaa0) |
| `claude/p26cb-gradle-cache` | `1c69a6374` | 2026-11-21 | head of merged PR #609 (merge 6633e1f39) |
| `claude/p26d-view-contract-followups` | `01663cdd8` | 2026-10-12 | head of merged PR #47 (merge e85bee3cc) |
| `claude/p26f-review-line` | `346f4f73f` | 2026-10-12 | head of merged PR #51 (merge 6f794c72d) |
| `claude/p26g-calibration-record` | `8feb4e611` | 2026-10-13 | head of merged PR #56 (merge 005bf7431) |
| `claude/p26h-contract-followups` | `aa78f6ddb` | 2026-10-13 | head of merged PR #57 (merge de7cd4b33) |
| `claude/p26i-docs-followups` | `2251c2992` | 2026-10-13 | head of merged PR #61 (merge a29a9fec3) |
| `claude/p26j-docs-followups` | `ab6734781` | 2026-10-13 | head of merged PR #66 (merge bbb609e6a) |
| `claude/p26k-docs-followups` | `c6f9b7bef` | 2026-10-13 | head of merged PR #72 (merge f819273cf) |
| `claude/p26l-docs-followups` | `bb56b1f5a` | 2026-10-13 | head of merged PR #76 (merge d7c8d6f1a) |
| `claude/p26l-libcxx-notice` | `0eb4d89ab` | 2026-10-12 | head of merged PR #55 (merge 64a5f18a9) |
| `claude/p26m-docs-followups` | `2b0d964d9` | 2026-10-14 | head of merged PR #79 (merge 04e8b0fe5) |
| `claude/p26n-cpp-spike` | `db02f7f69` | 2026-10-12 | head of closed, unmerged PR #41 |
| `claude/p26n-docs-pr-rule` | `27bb1618a` | 2026-10-14 | head of merged PR #80 (merge a93e98bfb) |
| `claude/p26o-docs-followups` | `2543fffc2` | 2026-10-14 | head of merged PR #84 (merge d5f4ea345) |
| `claude/p26p-docs-followups` | `81b89c65e` | 2026-10-14 | head of merged PR #87 (merge 6dc4f3085) |
| `claude/p26q-docs-followups` | `818ba7bba` | 2026-10-14 | head of merged PR #90 (merge 844b0bc79) |
| `claude/p26r-docs-followups` | `9845f96db` | 2026-10-14 | head of merged PR #93 (merge c59d596aa) |
| `claude/p26s-docs-followups` | `c3ea7964e` | 2026-10-14 | head of merged PR #97 (merge 81aa797ad) |
| `claude/p26s-perf-probe` | `de38955fb` | 2026-10-12 | head of closed, unmerged PR #35 |
| `claude/p26t-docs-reskin` | `8ea9736d3` | 2026-10-15 | head of merged PR #100 (merge 32bfb8940) |
| `claude/p26u-docs-followups` | `feea716b1` | 2026-10-19 | head of merged PR #103 (merge 65ca8e5b1) |
| `claude/p26v-portrait-adr` | `9f945625a` | 2026-10-19 | head of merged PR #105 (merge c309e6742) |
| `claude/p26x-docs-followups` | `948770505` | 2026-10-19 | head of merged PR #110 (merge 7e5439dd4) |
| `claude/p26y-docs-followups` | `749d1c642` | 2026-10-20 | head of merged PR #115 (merge f213636c7) |
| `claude/p26z-docs-followups` | `e4244d499` | 2026-10-20 | head of merged PR #119 (merge 5e88673b2) |
| `claude/p271-sell-mend` | `6501506c7` | 2026-11-11 | head of merged PR #408 (merge 3549a8530) |
| `claude/p271b-rules-data` | `f568f657d` | 2026-11-12 | head of merged PR #410 (merge 4e06bfc2d) |
| `claude/p272-building-orders` | `f8e69d21f` | 2026-11-12 | head of merged PR #414 (merge e3d77055a) |
| `claude/p272b-sale-view` | `d585152ba` | 2026-11-12 | head of merged PR #412 (merge 58e53e19e) |
| `claude/p273-glyphs` | `4cddacbf0` | 2026-11-12 | head of merged PR #407 (merge 34f41ad47) |
| `claude/p274-ai-mend` | `8266f1a86` | 2026-11-12 | head of merged PR #413 (merge a22f495ae) |
| `claude/p276-repair-buildings` | `538893aff` | 2026-11-13 | head of merged PR #440 (merge eb60d537a) |
| `claude/p277-ground-repair` | `65659b646` | 2026-11-13 | head of merged PR #444 (merge d842967df) |
| `claude/p278-r1-restore` | `80688ba40` | 2026-11-17 | head of merged PR #538 (merge afb239d21) |
| `claude/p278-repair-data` | `a1fd64193` | 2026-11-17 | head of merged PR #532 (merge 4ddab2541) |
| `claude/p279-repair-building-art` | `1e85100b3` | 2026-11-18 | head of merged PR #554 (merge f9d663f4b) |
| `claude/p27a-sim-defs` | `9739c34ae` | 2026-10-12 | head of merged PR #33 (merge 21a4b94ae) |
| `claude/p27b-sim-data` | `b870401c1` | 2026-10-12 | head of merged PR #36 (merge b1a28f34c) |
| `claude/p27c-perf-arena-data` | `d446a251d` | 2026-10-12 | head of merged PR #39 (merge c8f33fffd) |
| `claude/p27q-sim-purity-v2` | `5cf7d909a` | 2026-10-12 | head of merged PR #37 (merge f5a68fc00) |
| `claude/p28-det-random` | `b78053fe5` | 2026-10-12 | head of merged PR #34 (merge d47adb3c1) |
| `claude/p280-medics-art` | `5d50be8d9` | 2026-11-19 | head of merged PR #564 (merge 36e9ef872) |
| `claude/p282-repair-button` | `35fe8c44c` | 2026-11-17 | head of merged PR #533 (merge 88a64213f) |
| `claude/p282b-repair-dim` | `743a023c8` | 2026-11-18 | head of merged PR #544 (merge 4547553cd) |
| `claude/p283-ai-repair` | `557482971` | 2026-11-17 | head of merged PR #534 (merge f332b7c88) |
| `claude/p285-mine-defs` | `5c7a8d611` | 2026-11-13 | head of merged PR #429 (merge 9aa4ccb8e) |
| `claude/p286-mine-layout` | `29a1c477d` | 2026-11-13 | head of merged PR #442 (merge 99e1c6bdf) |
| `claude/p287-mines` | `943ded8bf` | 2026-11-14 | head of merged PR #449 (merge 7bf696593) |
| `claude/p287a-world-split` | `ddd3d7024` | 2026-11-13 | head of merged PR #443 (merge 7ad8d4ccc) |
| `claude/p288-mine-memory` | `8d72da1cd` | 2026-11-14 | head of merged PR #459 (merge 90bba6f6e) |
| `claude/p289-carry-eject` | `84c791dcb` | 2026-11-13 | head of merged PR #438 (merge c674b335f) |
| `claude/p290-ground-data` | `77ea1d35e` | 2026-11-15 | head of merged PR #484 (merge de7644585) |
| `claude/p291-carrier-art` | `5cc22dfe9` | 2026-11-18 | head of merged PR #543 (merge b34e9817a) |
| `claude/p292-minelayer-art` | `8c375d142` | 2026-11-18 | head of merged PR #550 (merge d4d5a13de) |
| `claude/p293-mine-layer-view` | `bd910990d` | 2026-11-18 | head of merged PR #551 (merge e66665c12) |
| `claude/p294-mine-button` | `ad4ad7a26` | 2026-11-19 | head of merged PR #565 (merge c7c3f7b8c) |
| `claude/p295-ai-mines` | `d89ba5122` | 2026-11-18 | head of merged PR #563 (merge f2eebd484) |
| `claude/p298-hold` | `84d4923b8` | 2026-11-14 | head of merged PR #450 (merge f5e4fdd6d) |
| `claude/p29a-world-v1-part1` | `b1e825679` | 2026-10-12 | head of merged PR #40 (merge 5311132dc) |
| `claude/p29a2-world-v1-part2` | `4fa60b34a` | 2026-10-12 | head of merged PR #43 (merge 02a0efb96) |
| `claude/p29b-world-v1-map-grid` | `6d2021192` | 2026-10-12 | head of merged PR #48 (merge 00dc34a67) |
| `claude/p29c-world-v1-from-scenario` | `aa48d8e21` | 2026-10-12 | head of merged PR #49 (merge 081471cd0) |
| `claude/p3-command-sim-step` | `1eb68d25f` | 2026-10-11 | head of merged PR #12 (merge 9e1ac12f7) |
| `claude/p300-ai-artillery-hold` | `9682a56da` | 2026-11-18 | head of merged PR #547 (merge 446693f97) |
| `claude/p301-ai-t1` | `0088839bd` | 2026-11-14 | head of merged PR #455 (merge d21b3abc7) |
| `claude/p302-view-copies` | `645f99b71` | 2026-11-14 | head of merged PR #457 (merge 2fdc88696) |
| `claude/p303-ai-thread` | `84a393228` | 2026-11-14 | head of merged PR #458 (merge 129fadf23) |
| `claude/p304-perf-ai-4b` | `bc038139f` | 2026-11-15 | head of merged PR #466 (merge 07c0e082f) |
| `claude/p304b-perf-ai-4b-ground` | `683e5dac9` | 2026-11-17 | head of merged PR #535 (merge c9a3ade0d) |
| `claude/p305-tight-boxes` | `6ec8aa406` | 2026-11-14 | head of merged PR #451 (merge 3485a85db) |
| `claude/p306-atlas-trim` | `a51a79bb0` | 2026-11-14 | head of merged PR #460 (merge 5884a62f1) |
| `claude/p307-unit-layer-split` | `2d3c01364` | 2026-11-14 | head of merged PR #456 (merge 197694f55) |
| `claude/p308-gallery-split` | `1fe2d198d` | 2026-11-15 | head of merged PR #467 (merge d2ffa7d2a) |
| `claude/p309-ci-perf-air` | `fb03868b3` | 2026-11-15 | head of merged PR #464 (merge 1c7a9bc39) |
| `claude/p30a-flow-field` | `0ff807be8` | 2026-10-12 | head of merged PR #52 (merge 21598fadb) |
| `claude/p30b-flow-cache` | `5c6584c33` | 2026-10-13 | head of merged PR #58 (merge 99fa848bb) |
| `claude/p30n-flow-kernel` | `4e1a1a44e` | 2026-10-13 | head of merged PR #74 (merge 08dd543cf) |
| `claude/p30n2-flow-cache-kernel` | `3fb406210` | 2026-10-14 | head of merged PR #75 (merge c01c04bd1) |
| `claude/p310-building-tap` | `bec27ecb3` | 2026-11-18 | head of merged PR #573 (merge ed9f0252d) |
| `claude/p31a-world-helpers` | `aa8eb394b` | 2026-10-13 | head of merged PR #62 (merge 27fa9d1d8) |
| `claude/p31b-state-hash` | `4a2b15217` | 2026-10-13 | head of merged PR #65 (merge b0196fb4a) |
| `claude/p32-spatial-grid` | `2561cc6b1` | 2026-10-12 | head of merged PR #53 (merge 3e28dcc64) |
| `claude/p32f-fog-grid` | `4377972a0` | 2026-10-12 | head of merged PR #54 (merge 4603fed59) |
| `claude/p33-command-pipeline` | `bb5f24c1f` | 2026-10-14 | head of merged PR #77 (merge 67401d447) |
| `claude/p34-art-squads-combat` | `ca22588b3` | 2026-10-12 | head of merged PR #44 (merge 447bcedd1) |
| `claude/p34b-art-ring-atlas-specs` | `56675d533` | 2026-10-12 | head of merged PR #45 (merge 038392dca) |
| `claude/p34c-art-terrain-fog` | `04aa07517` | 2026-10-12 | head of merged PR #46 (merge 35e6a625e) |
| `claude/p35a-command-encoding-replay` | `8f840e99f` | 2026-10-14 | head of merged PR #81 (merge ef28d5064) |
| `claude/p35b-match-loop-determinism` | `0ce8a8a8e` | 2026-10-14 | head of merged PR #82 (merge c36c6f1c6) |
| `claude/p36-map-view` | `c0c46ede7` | 2026-10-13 | head of merged PR #71 (merge 8f81fa13c) |
| `claude/p36b-scene-swap` | `2a0a07ca4` | 2026-10-13 | head of merged PR #73 (merge badfe53cf) |
| `claude/p37a-movement-v2-part1` | `8b9f6d7fa` | 2026-10-14 | head of merged PR #86 (merge f17bcc87b) |
| `claude/p37a2-movement-v2` | `3862ab498` | 2026-10-14 | head of merged PR #94 (merge 499ff4ec1) |
| `claude/p37b-movement-fields` | `91b141af2` | 2026-10-15 | head of merged PR #101 (merge d49d0d19c) |
| `claude/p37n-integrate-kernel` | `48170cfaf` | 2026-10-19 | head of merged PR #108 (merge 5403e09ef) |
| `claude/p37n3-integrate-lockstep` | `95bf452e4` | 2026-10-19 | head of merged PR #109 (merge 737a28f15) |
| `claude/p38-match-runner-v1` | `69f087380` | 2026-10-14 | head of merged PR #85 (merge a498ff133) |
| `claude/p38j-tick-job` | `3b440e08b` | 2026-10-14 | head of merged PR #91 (merge e84096f0d) |
| `claude/p38p-perf-harness` | `8c709b6a7` | 2026-10-14 | head of merged PR #92 (merge 23540381e) |
| `claude/p38pn-native-perf-line` | `99ad2cbcc` | 2026-10-20 | head of merged PR #120 (merge 9a6587a3e) |
| `claude/p38s-match-snapshot` | `3ea2ffdc7` | 2026-10-14 | head of merged PR #88 (merge cd0618c1e) |
| `claude/p38t-timing-probe` | `04d207223` | 2026-10-14 | head of merged PR #89 (merge 6ff3fe6d0) |
| `claude/p38w-worker-tick` | `20ccca02d` | 2026-10-20 | head of merged PR #130 (merge 117345901) |
| `claude/p38w1b-guarded-access` | `95f0a98cb` | 2026-10-20 | head of merged PR #131 (merge 6cf0eb87d) |
| `claude/p38w2-worker-clock` | `4b7b0cb31` | 2026-10-21 | head of merged PR #135 (merge 24c00d319) |
| `claude/p39-separation-module` | `bf8ea2fa1` | 2026-10-19 | head of merged PR #106 (merge 7c33a2e88) |
| `claude/p39b-separation-tick` | `a41edfaed` | 2026-10-19 | head of merged PR #111 (merge 9ee24f3bf) |
| `claude/p39n-separation-kernel` | `f653f5ec1` | 2026-10-20 | head of merged PR #113 (merge 578dde06b) |
| `claude/p39n2-separation-lockstep` | `2531e2875` | 2026-10-20 | head of merged PR #118 (merge 92431545e) |
| `claude/p4-command-queue-match-runner` | `247464618` | 2026-10-11 | head of merged PR #14 (merge aacf7314a) |
| `claude/p40-unitlayer-v2` | `13e3adbf0` | 2026-10-14 | head of merged PR #95 (merge 7c2543f84) |
| `claude/p400-phase6-plan` | `8100e659e` | 2026-11-15 | head of merged PR #472 (merge d13805a4b) |
| `claude/p400b-phase6-notes` | `271040f92` | 2026-11-15 | head of merged PR #474 (merge 8e0b2b728) |
| `claude/p400c-policy-texts` | `2f42d6cad` | 2026-11-17 | head of merged PR #522 (merge 19642b494) |
| `claude/p400d-adr0039-notes` | `8937c0e04` | 2026-11-17 | head of merged PR #520 (merge 67f1c2507) |
| `claude/p400e-p400c-yes-notes` | `7ac1dbc64` | 2026-11-17 | head of merged PR #521 (merge c328b142c) |
| `claude/p400g-p405c-notes` | `c83d85c0e` | 2026-11-17 | head of merged PR #540 (merge 9a5cb721f) |
| `claude/p400h-park-real-ads` | `8c6780762` | 2026-11-19 | head of merged PR #586 (merge bbe8d270a) |
| `claude/p400i-roadmap-maps` | `04c3f0489` | 2026-11-20 | head of merged PR #600 (merge 3c046bb44) |
| `claude/p401-adservice-stub` | `3aeb53a24` | 2026-11-15 | head of merged PR #477 (merge a6cbc61d2) |
| `claude/p402-ads-settings-caps` | `6f215b103` | 2026-11-15 | head of merged PR #491 (merge 1057824c4) |
| `claude/p403-fake-ad-mode` | `0483b9c91` | 2026-11-15 | head of merged PR #492 (merge 1dece062f) |
| `claude/p404-consent-gate` | `a352c91ef` | 2026-11-16 | head of merged PR #498 (merge 180a06ed6) |
| `claude/p405-admob-backends` | `780fcd8c9` | 2026-11-16 | head of merged PR #516 (merge 37eaa445a) |
| `claude/p405b-ump-backend` | `b546f0e10` | 2026-11-17 | head of merged PR #517 (merge c58b9fd56) |
| `claude/p405c-native-banner` | `0a620b140` | 2026-11-17 | head of merged PR #523 (merge 995cb077c) |
| `claude/p406-purchases-fake` | `19a5ece6e` | 2026-11-16 | head of merged PR #499 (merge 2b8706f51) |
| `claude/p406c-fake-purchase-sheet` | `2e5083353` | 2026-11-16 | head of merged PR #500 (merge a07762101) |
| `claude/p407-ads-save-section` | `4af6f2d61` | 2026-11-16 | head of merged PR #504 (merge f6c733b53) |
| `claude/p408-ads-interaction-fixes` | `3df26f4ee` | 2026-11-16 | head of merged PR #502 (merge 21a59c82d) |
| `claude/p409-settle-fullscreen` | `62b7e42f5` | 2026-11-19 | head of merged PR #562 (merge 43e4ad999) |
| `claude/p41-targeting` | `98df6ab6e` | 2026-10-20 | head of merged PR #112 (merge 13c9841b1) |
| `claude/p410-admob-plugin-aab` | `9d3a4aec1` | 2026-11-15 | head of merged PR #479 (merge 6ca28eab8) |
| `claude/p410b-aab-preset` | `feead1429` | 2026-11-15 | head of merged PR #480 (merge 4b8f26c81) |
| `claude/p410c-aab-export` | `49cca7abc` | 2026-11-15 | head of merged PR #481 (merge 525046b80) |
| `claude/p410d-aab-text-guard` | `ba5f9c68c` | 2026-11-17 | head of merged PR #519 (merge 9748a1fa0) |
| `claude/p41b-engagement` | `9fe0d7a6e` | 2026-10-20 | head of merged PR #114 (merge 8650dd03c) |
| `claude/p41n-targeting-kernel` | `f4c678d08` | 2026-10-20 | head of merged PR #132 (merge f1494a535) |
| `claude/p41n2-targeting-lockstep` | `c5fd8b3ae` | 2026-10-21 | head of merged PR #138 (merge 15c748e43) |
| `claude/p420-ad-id-guard` | `a7b0e40eb` | 2026-11-15 | head of merged PR #478 (merge 4ffe22fcf) |
| `claude/p421-ads-end-to-end` | `b29a40f8c` | 2026-11-19 | head of merged PR #590 (merge 00ff93957) |
| `claude/p421b-privacy-options-timeout` | `1869c8a47` | 2026-11-20 | head of merged PR #594 (merge 0e3cd12dc) |
| `claude/p421c-intro-consent-tap` | `f30593850` | 2026-11-19 | head of merged PR #591 (merge 553091af4) |
| `claude/p42a-weapons` | `ba9bb18d5` | 2026-10-20 | head of merged PR #117 (merge 7b380b92e) |
| `claude/p42b-projectiles` | `5760029ac` | 2026-10-20 | head of merged PR #122 (merge a25676cf7) |
| `claude/p430-ad-banner-band` | `d6311f794` | 2026-11-16 | head of merged PR #501 (merge badbf4da6) |
| `claude/p430b-band-visibility` | `a15a7756e` | 2026-11-16 | head of merged PR #515 (merge 259a255d6) |
| `claude/p431-rewarded-offer` | `3cb9d35c7` | 2026-11-16 | head of merged PR #503 (merge cb45a0317) |
| `claude/p432-double-xp-offer` | `858f2d057` | 2026-11-18 | head of merged PR #549 (merge a7d7af134) |
| `claude/p433-start-credits-offer` | `8af7c31c0` | 2026-11-19 | head of merged PR #580 (merge 70e359363) |
| `claude/p434-remove-ads-rows` | `e3b1dc24f` | 2026-11-19 | head of merged PR #579 (merge fa919ba36) |
| `claude/p435-pause-foot-banner` | `e0eb8fcf3` | 2026-11-17 | head of merged PR #518 (merge e4be19311) |
| `claude/p43a-selection-deaths` | `d60c6a622` | 2026-10-14 | head of merged PR #98 (merge 1d3d05a53) |
| `claude/p43b-tap-enemy-attack` | `aedb314bd` | 2026-10-15 | head of merged PR #99 (merge 01a633382) |
| `claude/p43c-ground-tap-moves` | `078de2e1b` | 2026-10-20 | head of merged PR #127 (merge 53f857c24) |
| `claude/p440-store-docs` | `10cdac5bd` | 2026-11-15 | head of merged PR #473 (merge 4456e53be) |
| `claude/p442-restart-starting` | `b23f22eac` | 2026-11-20 | head of merged PR #596 (merge 1f8f56bdf) |
| `claude/p443-result-width-pin` | `cee3ff0c8` | 2026-11-20 | head of merged PR #598 (merge f5ecdfbaa) |
| `claude/p443b-result-pin-followups` | `ab586316d` | 2026-11-20 | head of merged PR #604 (merge 741df7ef0) |
| `claude/p443c-result-pin-polish` | `eb4d00b85` | 2026-11-21 | head of merged PR #605 (merge bcd3a833f) |
| `claude/p444-result-strings-tr` | `20101d9f8` | 2026-11-20 | head of merged PR #599 (merge a1500fb62) |
| `claude/p445-store-row-space` | `1f9642a5c` | 2026-11-20 | head of merged PR #597 (merge 6e3a99b56) |
| `claude/p446-hud-leak` | `482573f27` | 2026-11-20 | head of merged PR #595 (merge 08c1b5463) |
| `claude/p446b-hud-leak-followups` | `f5311eccc` | 2026-11-21 | head of merged PR #611 (merge 405ea4f25) |
| `claude/p447-ccby-licence-check` | `59ee5a642` | 2026-11-20 | head of merged PR #606 (merge a8bb9501c) |
| `claude/p448-lesson-back-tutorial` | `e25253716` | 2026-11-21 | head of merged PR #608 (merge 973227b9e) |
| `claude/p448b-lesson-back-followups` | `7b23d0417` | 2026-11-23 | head of merged PR #610 (merge f5d8e1a1e) |
| `claude/p449-volume-mute-consistency` | `0ec180260` | 2026-11-21 | head of merged PR #614 (merge fee7eaa83) |
| `claude/p44a-projectile-layer` | `60019c247` | 2026-10-20 | head of merged PR #125 (merge cd65bc79f) |
| `claude/p44b-effects-layer` | `fc25b89b2` | 2026-10-20 | head of merged PR #124 (merge 8f7644253) |
| `claude/p45-health-bars` | `f35b7d713` | 2026-10-20 | head of merged PR #121 (merge c2fed2a04) |
| `claude/p450-first-launch-progress` | `30a2bab3c` | 2026-11-23 | head of merged PR #625 (merge b84f971da) |
| `claude/p451-menu-routes-export` | `7892f39ae` | 2026-11-24 | head of merged PR #626 (merge f0801b0f5) |
| `claude/p451b-web-load-guard` | `8e212ec8b` | 2026-11-24 | head of merged PR #629 (merge 2cd5cfbd3) |
| `claude/p46-fog-updates` | `ff145b989` | 2026-10-20 | head of merged PR #129 (merge a5de3aea8) |
| `claude/p46b-fog-rules` | `f1c128058` | 2026-10-21 | head of merged PR #144 (merge 9c6680899) |
| `claude/p46n-fog-kernel` | `5765f81cb` | 2026-10-21 | head of merged PR #134 (merge 0e9f87a1d) |
| `claude/p46n2-fog-lockstep` | `b9f6c5336` | 2026-10-21 | head of merged PR #141 (merge c7bb1dff1) |
| `claude/p47-fog-layer` | `50e0fdaa2` | 2026-10-21 | head of merged PR #136 (merge f710a97c2) |
| `claude/p47p-hidden-not-pickable` | `59a52fdd8` | 2026-10-21 | head of merged PR #137 (merge 59848809c) |
| `claude/p48-arena-terrain` | `da4ba7258` | 2026-10-20 | head of merged PR #126 (merge 1e3f1a24a) |
| `claude/p49a-perf-bounds` | `2ec317192` | 2026-10-21 | head of merged PR #143 (merge 0a32ccfd0) |
| `claude/p49b-perf-budget` | `a8fd439ce` | 2026-10-21 | head of merged PR #150 (merge 45479ae7a) |
| `claude/p5-ui-scale` | `ccf02ba1d` | 2026-10-11 | head of merged PR #6 (merge e77a8a0ff) |
| `claude/p500-phase5-plan` | `c30c5992a` | 2026-11-15 | head of merged PR #475 (merge 2cd565f19) |
| `claude/p500c-phase5-docs` | `1dabecf65` | 2026-11-15 | head of merged PR #490 (merge b41de14ff) |
| `claude/p500d-plan-notes` | `69faac678` | 2026-11-16 | head of merged PR #507 (merge 4440548e9) |
| `claude/p501-audio-service` | `01b145794` | 2026-11-15 | head of merged PR #482 (merge 03340c9b8) |
| `claude/p501b-music-deck` | `591a5b730` | 2026-11-15 | head of merged PR #494 (merge 8afe5c6a3) |
| `claude/p502-battle-sounds` | `00a7f9f6c` | 2026-11-16 | head of merged PR #509 (merge 59e2d91e2) |
| `claude/p503-ui-sounds` | `57fe42332` | 2026-11-16 | head of merged PR #510 (merge 843dfcb27) |
| `claude/p504-combat-sfx` | `55574803a` | 2026-11-18 | head of merged PR #568 (merge 6fd5dc8db) |
| `claude/p504b-strike-cues` | `ac998fba9` | 2026-11-19 | head of merged PR #574 (merge 96710d4e2) |
| `claude/p504c-freesound-sfx` | `b43321eb2` | 2026-11-19 | head of merged PR #569 (merge 37645e09a) |
| `claude/p505a-game-sfx` | `58aaa8878` | 2026-11-21 | head of closed, unmerged PR #616 |
| `claude/p505b-ui-sfx` | `fa0f7d118` | 2026-11-23 | head of merged PR #618 (merge ab80b03e8) |
| `claude/p506-music` | `59aef96de` | 2026-11-23 | head of merged PR #621 (merge 12b00ee5f) |
| `claude/p507-sfxgen` | `92c030118` | 2026-11-15 | head of merged PR #483 (merge d98a0b654) |
| `claude/p508-audio-scan` | `a19bc1b79` | 2026-11-18 | head of merged PR #567 (merge 42c680d69) |
| `claude/p509-balance-paths` | `715d4ff32` | 2026-11-15 | head of merged PR #476 (merge 274719aa1) |
| `claude/p50a-perfhud-samples` | `68c5642e0` | 2026-10-21 | head of merged PR #142 (merge 8040098ab) |
| `claude/p50a2-perfhud-card` | `eb780a405` | 2026-10-21 | head of merged PR #151 (merge aa4a7503d) |
| `claude/p50a3-perfhud-copy` | `f15f47cc4` | 2026-10-21 | head of merged PR #152 (merge a0649c75f) |
| `claude/p50b-perf-arena` | `12d97a361` | 2026-10-21 | head of merged PR #154 (merge 2a0ffe021) |
| `claude/p50c-arena-camera` | `1a3ea954b` | 2026-10-22 | head of merged PR #159 (merge 326c4f4b0) |
| `claude/p50w-worker-scenes` | `50cd76199` | 2026-10-21 | head of merged PR #140 (merge 6ba5094ad) |
| `claude/p51-ci-perf-summary` | `7a7e93fc3` | 2026-10-21 | head of merged PR #148 (merge 64f9e15f7) |
| `claude/p510-save-service` | `7f81b3a68` | 2026-11-15 | head of merged PR #495 (merge 6120fbcd8) |
| `claude/p510b-hudprefs-save` | `fb4579242` | 2026-11-16 | head of merged PR #496 (merge c7a35404f) |
| `claude/p511-progression` | `44d223da2` | 2026-11-16 | head of merged PR #497 (merge 373f95712) |
| `claude/p512-bonus-credits` | `663e7c2a9` | 2026-11-17 | head of merged PR #524 (merge b977335b5) |
| `claude/p513-match-setup` | `e1bdf3ef1` | 2026-11-16 | head of merged PR #505 (merge fd137f003) |
| `claude/p514-resume-store` | `62d5efc89` | 2026-11-18 | head of merged PR #559 (merge a0d2e1acf) |
| `claude/p515-restorer` | `33c53d7b8` | 2026-11-19 | head of merged PR #570 (merge d6ec4c118) |
| `claude/p516-resume-proofs` | `fbd14c1da` | 2026-11-19 | head of merged PR #577 (merge 350b8abd0) |
| `claude/p516b-restore-perf` | `c9701172e` | 2026-11-19 | head of merged PR #578 (merge b217b3271) |
| `claude/p519-menu-theme` | `2c1d98341` | 2026-11-17 | head of merged PR #526 (merge ac51d5d24) |
| `claude/p51b-ci-arm64-determinism` | `62ed74c42` | 2026-10-21 | head of merged PR #149 (merge bee7eec26) |
| `claude/p51r-ci-perf-apk` | `6807528cd` | 2026-10-21 | head of merged PR #153 (merge 70649340c) |
| `claude/p52-phase2-e2e` | `0e36c9f24` | 2026-10-21 | head of merged PR #156 (merge 651ab6ff3) |
| `claude/p520-intro-art` | `a21e0ce36` | 2026-11-16 | head of merged PR #506 (merge 62052deee) |
| `claude/p520a-brand-assets` | `1cf51b6c7` | 2026-11-15 | head of merged PR #493 (merge eaa2ac376) |
| `claude/p521-intro-player` | `c909687ce` | 2026-11-16 | head of merged PR #511 (merge fe984b9db) |
| `claude/p522-menu-frame` | `c3754246d` | 2026-11-16 | head of merged PR #508 (merge fbd45ad34) |
| `claude/p523-menu-flow` | `6009658c2` | 2026-11-16 | head of merged PR #513 (merge acc0f5c1e) |
| `claude/p524-main-menu` | `11b130b62` | 2026-11-16 | head of merged PR #512 (merge 2102164d3) |
| `claude/p524b-menu-wiring` | `e9385999a` | 2026-11-17 | head of merged PR #527 (merge 51de42ddd) |
| `claude/p524c-intro-test-hygiene` | `d8d031bf3` | 2026-11-20 | head of merged PR #601 (merge 8907635ef) |
| `claude/p525-map-select` | `9d9b52ae9` | 2026-11-17 | head of merged PR #541 (merge 969d45c6e) |
| `claude/p526-settings` | `9247e33c3` | 2026-11-18 | head of merged PR #542 (merge 8d9a1d495) |
| `claude/p526b-settings-applied` | `1a73ca6a0` | 2026-11-18 | head of merged PR #556 (merge f37c654c5) |
| `claude/p527-how-to-play` | `8656e0683` | 2026-11-17 | head of merged PR #514 (merge 40ad008d5) |
| `claude/p528-help-copy` | `82e1daf7e` | 2026-11-19 | head of merged PR #581 (merge 85877a08a) |
| `claude/p529-licences` | `5d5b15684` | 2026-11-17 | head of merged PR #530 (merge 58e05994f) |
| `claude/p53-native-build` | `6842aa669` | 2026-10-13 | head of merged PR #59 (merge a3522e0a0) |
| `claude/p530-how-to-play-ids` | `b0195e8dc` | 2026-11-18 | head of merged PR #558 (merge 0bd084d71) |
| `claude/p531-pause-menu` | `448197895` | 2026-11-17 | head of merged PR #528 (merge ff2a97d76) |
| `claude/p531b-pause-quit-cleanup` | `8c35baa8f` | 2026-11-18 | head of merged PR #548 (merge a9b64bc5e) |
| `claude/p531c-pause-audio-ads` | `b0e8afe4c` | 2026-11-18 | head of merged PR #557 (merge eb47dc18c) |
| `claude/p532-result-screen` | `4d9b96ef5` | 2026-11-17 | head of merged PR #529 (merge 0c9fdc807) |
| `claude/p533-boot-switch` | `b23b93897` | 2026-11-17 | head of merged PR #531 (merge a89f7695f) |
| `claude/p533b-perf-apk-features` | `0b292e6a2` | 2026-11-17 | head of merged PR #539 (merge 7a8c929d2) |
| `claude/p533c-perf-feature-key` | `060b72b4c` | 2026-11-18 | head of merged PR #555 (merge 27807f35f) |
| `claude/p534-menu-six-sizes` | `9ec993a39` | 2026-11-18 | head of merged PR #571 (merge 160b067b1) |
| `claude/p535-sound-wiring` | `849fc838f` | 2026-11-17 | head of merged PR #525 (merge a5e801e86) |
| `claude/p536-deploy-card` | `d310ba7dc` | 2026-11-19 | head of merged PR #572 (merge f078baa86) |
| `claude/p53b-native-build-checks` | `87dfbd960` | 2026-10-13 | head of merged PR #60 (merge ebb3b91eb) |
| `claude/p54-kernel-boundary` | `4f5c7c42f` | 2026-10-13 | head of merged PR #70 (merge d68458e04) |
| `claude/p540-tutorial-ai` | `c6a7fd337` | 2026-11-18 | head of merged PR #560 (merge b33b33864) |
| `claude/p541-tutorial-director` | `c8f9609aa` | 2026-11-18 | head of merged PR #566 (merge d5726f217) |
| `claude/p542-coach-mark` | `99cbc02c4` | 2026-11-19 | head of merged PR #576 (merge 586f7323b) |
| `claude/p543-lessons` | `6b17635a9` | 2026-11-19 | head of merged PR #584 (merge e98d6218c) |
| `claude/p543b-tutorial-fixes` | `7a0e41efc` | 2026-11-20 | head of merged PR #593 (merge 3270c847f) |
| `claude/p543c-wave-trigger` | `2472c7532` | 2026-11-21 | head of merged PR #603 (merge 2330ded3c) |
| `claude/p543d-drill-beats` | `3d117f938` | 2026-11-21 | head of merged PR #607 (merge da204836a) |
| `claude/p543e-dead-step` | `c4db8c6db` | 2026-11-23 | head of merged PR #612 (merge 9ef303021) |
| `claude/p543f-basics-move-beat` | `361ac04ea` | 2026-11-23 | head of merged PR #619 (merge ac8d544c7) |
| `claude/p543g-card-placement` | `c3482884b` | 2026-11-23 | head of merged PR #620 (merge 56694ad12) |
| `claude/p544-tutorial-screen` | `78149d20a` | 2026-11-21 | head of merged PR #602 (merge eb17ba948) |
| `claude/p545-tutorial-coverage` | `e15df3f12` | 2026-11-19 | head of merged PR #592 (merge e2aef8d99) |
| `claude/p54r-native-kernels` | `5a5d7f3c9` | 2026-10-20 | head of merged PR #116 (merge de1ac9faa) |
| `claude/p55-native-ci` | `5eaf4fc7c` | 2026-10-13 | head of merged PR #63 (merge 0d7557576) |
| `claude/p550-map-river-valley` | `0685905f6` | 2026-11-18 | head of merged PR #561 (merge 394d8f8af) |
| `claude/p551-map2-ground` | `420689f6b` | 2026-11-19 | head of merged PR #585 (merge 02bb869b7) |
| `claude/p552-map-3` | `4e4f21194` | 2026-11-19 | head of merged PR #575 (merge d3d57be17) |
| `claude/p553-map3-ground` | `1dcd3a5c9` | 2026-11-19 | head of merged PR #587 (merge 0a5227378) |
| `claude/p554-harness-maps` | `9552bc30f` | 2026-11-19 | head of merged PR #582 (merge 5f851aa3e) |
| `claude/p555-ai-maps` | `036b87b60` | 2026-11-19 | head of merged PR #583 (merge 224bd33b1) |
| `claude/p555b-ai-stall` | `5d1321e3f` | 2026-11-19 | head of merged PR #588 (merge d7b57aaa5) |
| `claude/p555c-ai-scout` | `002679724` | 2026-11-19 | head of merged PR #589 (merge ea4ccd67a) |
| `claude/p556-doc` | `fe5934767` | 2026-11-23 | head of merged PR #623 (merge b2def03d8) |
| `claude/p55a-ndk-android-build` | `3b149cd36` | 2026-10-13 | head of merged PR #67 (merge b4dbc86be) |
| `claude/p55a2-export-checks` | `8e7aa3195` | 2026-10-13 | head of merged PR #68 (merge cb0787eb7) |
| `claude/p55b-cloud-install-android` | `54ec8eaf6` | 2026-10-13 | head of merged PR #69 (merge 7ee6cb626) |
| `claude/p56-native-purity` | `ff0a3070b` | 2026-10-13 | head of merged PR #64 (merge 38dcc5343) |
| `claude/p562-tutorial-six-sizes` | `3e5b3f259` | 2026-11-23 | head of merged PR #615 (merge 3be112312) |
| `claude/p56b-purity-template-views` | `8a08409c0` | 2026-10-14 | head of merged PR #78 (merge 06a50c300) |
| `claude/p56c-suite-order-inner-class` | `0c89f5065` | 2026-10-14 | head of merged PR #83 (merge 12c66db16) |
| `claude/p56d-qa-followups` | `abe62fcc9` | 2026-10-15 | head of merged PR #102 (merge aec316070) |
| `claude/p57-sanitizer-job` | `91ba568ef` | 2026-10-14 | head of merged PR #96 (merge 65428aa38) |
| `claude/p571-strike-counters` | `b6819650c` | 2026-11-23 | head of merged PR #624 (merge 47d3f7c50) |
| `claude/p572-overload` | `59807af67` | 2026-11-24 | head of merged PR #630 (merge 8cc092e8f) |
| `claude/p573-vision-cut` | `a52374ab5` | 2026-11-24 | head of merged PR #633 (merge 53fabb242) |
| `claude/p574-radar-dark` | `32623cb0a` | 2026-11-24 | head of merged PR #628 (merge 0115d7d08) |
| `claude/p575-radar-scope` | `9fb851b90` | 2026-11-24 | head of merged PR #631 (merge ea0c50139) |
| `claude/p575b-overload-sparks` | `7c96d2055` | 2026-11-24 | head of merged PR #632 (merge 5ce5796d0) |
| `claude/p576-ai-radar-tiebreak` | `e93928607` | 2026-11-24 | head of merged PR #635 (merge fb587e8ee) |
| `claude/p576b-radar-bonus` | `05637d558` | 2026-11-24 | head of merged PR #644 (merge 044aef833) |
| `claude/p577-dusk-report` | `8f09b393f` | 2026-11-24 | head of merged PR #638 (merge 52b2649ee) |
| `claude/p577c-radar-diagnosis` | `e69af4f88` | 2026-11-25 | head of merged PR #654 (merge 8ee3eeeab) |
| `claude/p578-dusk-closeout` | `3eba6753c` | 2026-11-25 | head of merged PR #655 (merge 36caf61f7) |
| `claude/p57b-sanitizer-filter` | `9d13af56f` | 2026-10-19 | head of merged PR #104 (merge 3f5d3e2ab) |
| `claude/p57x-dusk-overload-plan` | `46264763e` | 2026-11-23 | head of merged PR #622 (merge a9906e19f) |
| `claude/p58-ui-theme` | `25bf27308` | 2026-10-19 | head of merged PR #107 (merge 26c72aab9) |
| `claude/p580-ai-dropped-orders` | `cd3f9fd7d` | 2026-11-24 | head of merged PR #636 (merge 9ea421fcc) |
| `claude/p581-command-bar-stack` | `13dc25d60` | 2026-11-24 | head of merged PR #639 (merge b9a2816c7) |
| `claude/p584-guide-dock` | `88ca72f1d` | 2026-11-24 | head of merged PR #648 (merge 6315ab06d) |
| `claude/p585-guide-settings-blink` | `dc54df968` | 2026-11-24 | head of merged PR #641 (merge fa892a13e) |
| `claude/p586-lead-in-model` | `f737273f1` | 2026-11-24 | head of merged PR #637 (merge 6b724a051) |
| `claude/p587-guide-hands` | `3fc53ac59` | 2026-11-24 | head of merged PR #640 (merge 833b26319) |
| `claude/p588-docked-card` | `e8a235e96` | 2026-11-25 | head of merged PR #657 (merge 859fdb572) |
| `claude/p589-guide-tab` | `9ab923f43` | 2026-11-25 | head of merged PR #661 (merge 5a428d7e6) |
| `claude/p589b-button-text` | `2343db8a2` | 2026-11-25 | head of merged PR #663 (merge d7467b73e) |
| `claude/p58x-guide-v2-plan` | `cc91a784b` | 2026-11-24 | head of merged PR #634 (merge bf94b6e51) |
| `claude/p59-portrait-base-size` | `567986151` | 2026-10-22 | head of merged PR #164 (merge fdc250348) |
| `claude/p590-gesture-hint` | `f8dd971ee` | 2026-11-25 | head of merged PR #649 (merge 80ba626bf) |
| `claude/p591-ring-chain` | `dc650b92e` | 2026-11-25 | head of merged PR #667 (merge 1fb5c7e7d) |
| `claude/p591b-midplay-beats` | `5afa4230a` | 2026-11-26 | head of merged PR #669 (merge 7ac1b2133) |
| `claude/p592-hints-wired` | `a2924e490` | 2026-11-26 | head of merged PR #671 (merge 658b22844) |
| `claude/p593-lesson-chains` | `811c870d6` | 2026-11-26 | head of merged PR #672 (merge 59efa29b7) |
| `claude/p593b-adr` | `3d909e6b3` | 2026-11-26 | head of merged PR #677 (merge 8659347a5) |
| `claude/p593b0-coachmark-extract` | `e2d5d5597` | 2026-11-26 | head of merged PR #678 (merge 19816875d) |
| `claude/p593b1-unit-anchor` | `a04652166` | 2026-11-26 | head of merged PR #680 (merge 99d0a5b50) |
| `claude/p593b1b-unit-hand` | `562578aec` | 2026-11-26 | head of merged PR #683 (merge 33312bbcf) |
| `claude/p593b2-unit-beats` | `974f7081a` | 2026-11-27 | head of merged PR #690 (merge c9694b2fd) |
| `claude/p593b3-card-buttons` | `c199b7127` | 2026-11-27 | head of merged PR #694 (merge 36a492db2) |
| `claude/p593b4-drag-start` | `615de2372` | 2026-11-27 | head of merged PR #696 (merge 555f6b58f) |
| `claude/p593b5-ring-clear` | `eccda4dfb` | 2026-11-27 | head of merged PR #704 (merge 8693766ff) |
| `claude/p593c-prompt-copy` | `6cd56062e` | 2026-11-26 | head of merged PR #676 (merge 2b0b86557) |
| `claude/p594-beat-gestures` | `d77c71545` | 2026-11-26 | head of merged PR #674 (merge 230517b11) |
| `claude/p595-guide-proof` | `62b115ba6` | 2026-11-27 | head of merged PR #695 (merge d10e66bf1) |
| `claude/p596-guide-closeout` | `10edbf4be` | 2026-11-27 | head of merged PR #702 (merge 395f2ecc1) |
| `claude/p596b-touch-ui-rules-guide` | `1d9dfe133` | 2026-11-27 | head of merged PR #711 (merge bdd92cc21) |
| `claude/p5zz-phase5-audit` | `bf5e3721f` | 2026-11-21 | head of merged PR #613 (merge f6fcc909c) |
| `claude/p5zz-sound-tick` | `d93b989ba` | 2026-11-24 | head of merged PR #627 (merge d44be7df3) |
| `claude/p5zz-tutorial-tick` | `d9767b917` | 2026-11-23 | head of merged PR #617 (merge 0598415a1) |
| `claude/p6-input-settings-probe` | `5e3177d2f` | 2026-10-11 | head of merged PR #8 (merge 33819f777) |
| `claude/p60-screen-sizes` | `b76209e86` | 2026-10-22 | head of merged PR #165 (merge 7f1380d16) |
| `claude/p600-treadline-plan` | `8bb7e1b1a` | 2026-11-24 | head of merged PR #642 (merge 653383c57) |
| `claude/p602-figma-readout` | `01e5d86e8` | 2026-11-24 | head of merged PR #647 (merge 2ffcb3f01) |
| `claude/p604-tokens-v3` | `fbef709a1` | 2026-11-25 | head of merged PR #656 (merge 96c40482e) |
| `claude/p605-treadline-type` | `4f35157d9` | 2026-11-25 | head of merged PR #660 (merge e33dfcc5b) |
| `claude/p605b-power-k` | `0e6e97315` | 2026-11-25 | head of merged PR #664 (merge e78e825ec) |
| `claude/p607-faction-rename` | `320d4f037` | 2026-11-25 | head of merged PR #653 (merge 21ed94416) |
| `claude/p61-portrait-hud` | `21d9bc817` | 2026-10-22 | head of merged PR #167 (merge a5c97e810) |
| `claude/p62-camera-rotation` | `0dcdf1816` | 2026-10-22 | head of merged PR #168 (merge 9f0b4bd4b) |
| `claude/p621b-adr0050-accept` | `287a12da1` | 2026-11-24 | head of merged PR #645 (merge 3b5131b2e) |
| `claude/p621c-team-panels` | `a4c35e65b` | 2026-11-27 | head of merged PR #685 (merge 7648d9878) |
| `claude/p622-figma-ai` | `8bab26e2c` | 2026-11-24 | head of merged PR #643 (merge deb1cc551) |
| `claude/p623-ai-licence-exclusion` | `ae9f3eecf` | 2026-11-24 | head of merged PR #651 (merge 4f8e8ad99) |
| `claude/p629-same-scene` | `b97696fe6` | 2026-11-24 | head of merged PR #650 (merge ebf2f5ca4) |
| `claude/p62b-view-suites-six-sizes` | `7ad72dcca` | 2026-10-22 | head of merged PR #174 (merge 858ccf222) |
| `claude/p63-devmenu-probe-portrait` | `84297310e` | 2026-10-22 | head of merged PR #169 (merge aafbde2cd) |
| `claude/p630-generator-features` | `cd62e236e` | 2026-11-24 | head of merged PR #646 (merge fa1b2c77d) |
| `claude/p630c-facet-shapes` | `bafb4aa08` | 2026-11-25 | head of merged PR #652 (merge 30bfce918) |
| `claude/p631-detail-renderer` | `19c4533f4` | 2026-11-25 | head of merged PR #658 (merge 51ebbdd9b) |
| `claude/p632-faction-colours` | `ab8feb262` | 2026-11-25 | head of merged PR #659 (merge fcf062ff1) |
| `claude/p638-fossil-vehicles` | `101b2aefe` | 2026-11-25 | head of merged PR #665 (merge 6d4a435a2) |
| `claude/p639-renew-vehicles` | `dd8033be1` | 2026-11-25 | head of merged PR #668 (merge 85ecf4880) |
| `claude/p639b-detail-cards` | `cdc1be272` | 2026-11-26 | head of merged PR #670 (merge d76baaf35) |
| `claude/p63b-perf-arena-landscape` | `9c2cfa2fb` | 2026-10-22 | head of merged PR #170 (merge 4fb742ecc) |
| `claude/p63c-arena-first-run` | `3f65d0fa7` | 2026-10-22 | head of merged PR #175 (merge c15d3ad1e) |
| `claude/p64-orientation-flip` | `e87d89f24` | 2026-10-22 | head of merged PR #176 (merge b4cf886b5) |
| `claude/p640-fossil-squads` | `7cb32e1e4` | 2026-11-26 | head of merged PR #673 (merge 2f0c40b31) |
| `claude/p641-renew-squads` | `e09abae40` | 2026-11-26 | head of merged PR #679 (merge fa4fdc1cd) |
| `claude/p642-fossil-support-air` | `b2b93fe53` | 2026-11-26 | head of merged PR #681 (merge 08dde748c) |
| `claude/p643-renew-support-air` | `d641cab65` | 2026-11-27 | head of merged PR #700 (merge fa83c8aaa) |
| `claude/p643b-renew-gunmetal` | `667093c79` | 2026-11-28 | head of merged PR #725 (merge d71cb1867) |
| `claude/p644a-recolour` | `49db191e0` | 2026-11-29 | head of merged PR #764 (merge 5824b3a45) |
| `claude/p644a2-png-atlas` | `9862b0d2f` | 2026-11-30 | head of merged PR #813 (merge 328791e5a) |
| `claude/p644b-ironward-3x3` | `4e817ed5e` | 2026-11-29 | head of merged PR #774 (merge 8a8247447) |
| `claude/p644c-ironward-3x3-part2` | `6214f262b` | 2026-11-29 | head of merged PR #789 (merge 044869113) |
| `claude/p644d-ironward-cards` | `4da249217` | 2026-11-30 | head of merged PR #830 (merge 164e0e84d) |
| `claude/p65-fog-visible-unhashed` | `2b12ab97d` | 2026-10-22 | head of merged PR #163 (merge 757b5f9e2) |
| `claude/p651-ring-fits-unit` | `67b4de4e7` | 2026-11-25 | head of merged PR #666 (merge f40fca473) |
| `claude/p652-team-panels` | `3c85cc9ca` | 2026-11-27 | head of merged PR #693 (merge e698cb84c) |
| `claude/p654-prerender-adr` | `0f29c5c5a` | 2026-11-27 | head of merged PR #687 (merge e40acf0af) |
| `claude/p654c-claude-md-prerender` | `38ea6603e` | 2026-11-27 | head of merged PR #686 (merge 9ffb5c30a) |
| `claude/p656a-bake-core` | `d44913539` | 2026-11-27 | head of merged PR #692 (merge ea75a377c) |
| `claude/p656b-post-manifest` | `d771c1f74` | 2026-11-27 | head of merged PR #699 (merge 9fcda0e0e) |
| `claude/p656c-terrain-kit` | `fa754ca1f` | 2026-11-28 | head of merged PR #724 (merge e76001f43) |
| `claude/p656c2a-heron` | `9836b2019` | 2026-11-30 | head of merged PR #837 (merge 984b2f14e) |
| `claude/p656c2b-ridge` | `1d3a4e993` | 2026-12-01 | head of merged PR #910 (merge f9a687958) |
| `claude/p656c2b-shadow` | `2ad0bfdb7` | 2026-12-01 | head of merged PR #941 (merge 503c50570) |
| `claude/p656c2s-blocked` | `6cf4e795f` | 2026-11-30 | head of merged PR #878 (merge ea4393c1a) |
| `claude/p656d-plan` | `19c18c3f5` | 2026-11-28 | head of merged PR #729 (merge 863a350c9) |
| `claude/p656d1-ground-wiring` | `cb50a76bc` | 2026-11-28 | head of merged PR #733 (merge 7c33895dd) |
| `claude/p656d2-walls` | `56ea22ebd` | 2026-11-28 | head of merged PR #730 (merge 654861c02) |
| `claude/p656d3-silhouettes` | `063c677ef` | 2026-11-28 | head of merged PR #736 (merge f87835978) |
| `claude/p656d4-wall-rebake` | `ae4e5429a` | 2026-11-28 | head of merged PR #731 (merge 6dd6cf1a0) |
| `claude/p656d4b-boulder` | `8b69fbcc8` | 2026-11-28 | head of merged PR #734 (merge ac62a2380) |
| `claude/p656d5-air-shadows` | `2b3c415fd` | 2026-11-28 | head of merged PR #732 (merge 05c900a4d) |
| `claude/p656e-same-scene-ground` | `4740815bb` | 2026-11-29 | head of merged PR #770 (merge 2cc9fce03) |
| `claude/p656f-roads` | `f224d33e5` | 2026-11-29 | head of merged PR #772 (merge ec29688c7) |
| `claude/p656f2-wide-roads` | `e1bccd97c` | 2026-11-29 | head of merged PR #805 (merge 41db56f7b) |
| `claude/p656g-edges` | `40f9a1066` | 2026-11-30 | head of merged PR #798 (merge 85dcd3d48) |
| `claude/p656h-edges-standalone` | `576acd297` | 2026-12-01 | head of merged PR #902 (merge cd6df7e2b) |
| `claude/p657-ironward` | `feef4931f` | 2026-11-27 | head of merged PR #688 (merge c05a7a0f2) |
| `claude/p658-unit-gunmetal` | `ec514e9b0` | 2026-11-27 | head of merged PR #698 (merge cb0af97eb) |
| `claude/p65q-hash-bytes-watch` | `650150b32` | 2026-10-22 | head of merged PR #161 (merge 7185a91f0) |
| `claude/p660-adr0052-menu-look` | `df255312c` | 2026-11-26 | head of merged PR #682 (merge c09c91be4) |
| `claude/p661-menu-backdrops` | `fcd179d63` | 2026-11-27 | head of merged PR #689 (merge 821a3abd3) |
| `claude/p662-menu-tokens-v2` | `e74e45c0e` | 2026-11-27 | head of merged PR #684 (merge 279d0fc42) |
| `claude/p663-menu-backdrop` | `3797c6769` | 2026-11-27 | head of merged PR #691 (merge ac44827bc) |
| `claude/p664-main-menu-layout` | `dab961d69` | 2026-11-27 | head of merged PR #705 (merge 0dc6a154e) |
| `claude/p666-skirmish-figma` | `1225f8c16` | 2026-11-28 | head of merged PR #714 (merge 5c5fc677e) |
| `claude/p666b-map-preview` | `2ea747e75` | 2026-11-28 | head of merged PR #727 (merge 5f72c57d0) |
| `claude/p668-loading-look` | `4739271e7` | 2026-11-27 | head of merged PR #697 (merge 41427e248) |
| `claude/p672a-menu-back` | `8b801c202` | 2026-11-27 | head of merged PR #707 (merge 34d3a46ef) |
| `claude/p672b-menu-touch-scroll` | `f1e7104fc` | 2026-11-27 | head of merged PR #708 (merge 108661af3) |
| `claude/p673-rank-trophies-plan` | `5fe000a49` | 2026-11-27 | head of merged PR #712 (merge c451252c6) |
| `claude/p673a-trophy-data` | `a260ab0ac` | 2026-11-27 | head of merged PR #718 (merge ad6f1f4f0) |
| `claude/p673b-summary-facts` | `50412d38a` | 2026-11-27 | head of merged PR #719 (merge f044c63d6) |
| `claude/p673c-career-trophies` | `283ed70b0` | 2026-11-27 | head of merged PR #721 (merge 29e076434) |
| `claude/p673d-rank-trophies` | `d9847bb3b` | 2026-11-28 | head of merged PR #726 (merge 72ff1bf67) |
| `claude/p673e-rank-progress` | `b003b5a04` | 2026-11-28 | head of merged PR #728 (merge 2ca153a4c) |
| `claude/p673g-trophy-glyphs` | `0c3310f9f` | 2026-11-27 | head of merged PR #720 (merge dcf44933d) |
| `claude/p673g2-glyphs-pending` | `457daf383` | 2026-11-27 | head of merged PR #722 (merge a2ae792eb) |
| `claude/p674-lesson-xp` | `dcfadd21b` | 2026-11-27 | head of merged PR #709 (merge 5f203f18a) |
| `claude/p674b-lesson-xp-tag` | `15e4a2e57` | 2026-11-27 | head of merged PR #713 (merge 650035606) |
| `claude/p680-highland-plan` | `095d79b48` | 2026-11-28 | head of merged PR #735 (merge 6e6f54371) |
| `claude/p680b-ramp-shapes` | `6c30878fa` | 2026-11-29 | head of merged PR #741 (merge d515909f6) |
| `claude/p681-relief-data` | `6fc72a913` | 2026-11-28 | head of merged PR #737 (merge bd0ebabdc) |
| `claude/p681b-ramp-rules` | `454113943` | 2026-11-29 | head of merged PR #746 (merge 131bc0169) |
| `claude/p682-sight-rule` | `c02d1fad2` | 2026-11-29 | head of merged PR #745 (merge c921ce3ed) |
| `claude/p683-ai-relief` | `bb569ed38` | 2026-11-29 | head of merged PR #749 (merge c3d2d79f0) |
| `claude/p683b-ai-climb-scout` | `16c60b0b3` | 2026-11-29 | head of merged PR #759 (merge 397f96f94) |
| `claude/p684-ai-transpose` | `ad1e4bf8d` | 2026-11-29 | head of merged PR #744 (merge 027651b42) |
| `claude/p685-view-relief` | `8a433977a` | 2026-11-29 | head of merged PR #739 (merge 1601b9ef3) |
| `claude/p685b-corner-lift` | `e31c3cd7d` | 2026-11-29 | head of merged PR #748 (merge 8fab5b48a) |
| `claude/p686-relief-draw` | `50613704f` | 2026-11-29 | head of merged PR #747 (merge e882ac36b) |
| `claude/p686b-ramp-draw` | `5abfa4de9` | 2026-11-29 | head of merged PR #760 (merge 83d6df10a) |
| `claude/p687-lifted-objects` | `0e4e14f01` | 2026-11-29 | head of merged PR #754 (merge 4448848f2) |
| `claude/p687b-lifted-effects` | `d219742b8` | 2026-11-29 | head of merged PR #767 (merge 312b01f14) |
| `claude/p687c-sorted-ring-shadow` | `f7727e2bb` | 2026-11-29 | head of merged PR #765 (merge f6cddd8da) |
| `claude/p688-relief-kit` | `eb62f77ff` | 2026-11-29 | head of merged PR #742 (merge 3df41f179) |
| `claude/p688c-corner-ramps` | `b4e64e0b6` | 2026-11-30 | head of merged PR #868 (merge 5934bfa7c) |
| `claude/p688d-back-crest` | `7f4371e1e` | 2026-11-30 | head of merged PR #891 (merge dddd78146) |
| `claude/p689a-props` | `a6282c818` | 2026-11-29 | head of merged PR #761 (merge 32b2da645) |
| `claude/p689b-props` | `1566d49cd` | 2026-11-29 | head of merged PR #779 (merge 0754784fd) |
| `claude/p68c-phase3-amendments` | `3ead54960` | 2026-10-22 | head of merged PR #173 (merge 83aed8bc4) |
| `claude/p69-defs-v3` | `2439f6a33` | 2026-10-22 | head of merged PR #171 (merge 8ef69c86e) |
| `claude/p690-minimap-relief` | `93f4289b2` | 2026-11-29 | head of merged PR #743 (merge eca44fdf7) |
| `claude/p691-showcase-map` | `75fcc3175` | 2026-12-01 | head of merged PR #959 (merge 8e4d7bef9) |
| `claude/p693a-mapgen-core` | `dbf3632f3` | 2026-11-29 | head of merged PR #740 (merge cf2e998b7) |
| `claude/p693b-landforms` | `c03184a10` | 2026-11-29 | head of merged PR #750 (merge 6f5d8c340) |
| `claude/p693c-ramp-mix` | `6347d171d` | 2026-11-29 | head of merged PR #758 (merge 2d207d9e9) |
| `claude/p694-features` | `0632db16e` | 2026-11-29 | head of merged PR #778 (merge 390f37b8d) |
| `claude/p694c-outlines` | `e288f2786` | 2026-11-29 | head of merged PR #799 (merge c0cb64e8d) |
| `claude/p694c-outlines-plan` | `24f284753` | 2026-11-29 | head of merged PR #786 (merge f0b816d1d) |
| `claude/p695-generated-skirmish` | `10d533ed0` | 2026-11-29 | head of merged PR #788 (merge e6b2c8b96) |
| `claude/p695b-setup-catalog` | `7aeded14a` | 2026-11-29 | head of merged PR #792 (merge 23ad621b5) |
| `claude/p7-gestures-one-finger` | `4bbed52de` | 2026-10-11 | head of merged PR #10 (merge c10fbd7a3) |
| `claude/p70-world-v2` | `ae8f3d470` | 2026-10-22 | head of merged PR #179 (merge 1e588c162) |
| `claude/p700-missions-plan` | `4eaf594eb` | 2026-11-29 | head of merged PR #755 (merge bb18ec185) |
| `claude/p701-mission-data` | `9a166a2da` | 2026-11-30 | head of merged PR #824 (merge a1b0ac094) |
| `claude/p701b-mission-rules` | `7b5b604ee` | 2026-11-30 | head of merged PR #828 (merge 046bd8bcc) |
| `claude/p701c-mission-load` | `a8fb9aaca` | 2026-11-30 | head of merged PR #832 (merge 843e6df79) |
| `claude/p702-mission-objectives` | `65e1a0b0c` | 2026-11-30 | head of merged PR #849 (merge ece77936e) |
| `claude/p703-mission-triggers` | `430125412` | 2026-11-30 | head of merged PR #885 (merge 28750f28b) |
| `claude/p704-build-limits` | `6aa415b86` | 2026-11-30 | head of merged PR #829 (merge 018eae4ed) |
| `claude/p705-mission-snapshot` | `e33fe61ba` | 2026-11-30 | head of merged PR #892 (merge ff00beac3) |
| `claude/p706-mission-ai` | `32abf55ae` | 2026-12-01 | head of merged PR #903 (merge d1440b05d) |
| `claude/p706b-holding-guard` | `746b737f3` | 2026-12-01 | head of merged PR #926 (merge 0bfce5fbd) |
| `claude/p707-mission-meta` | `b4211ce0b` | 2026-11-29 | head of merged PR #773 (merge 6279fc524) |
| `claude/p708-missions-screen` | `b28c6388b` | 2026-11-29 | head of merged PR #781 (merge 0a3232665) |
| `claude/p709a-mission-briefing` | `70f5886fa` | 2026-12-01 | head of merged PR #981 (merge ef30cd64d) |
| `claude/p709b-briefing-map` | `275fd493d` | 2026-12-01 | head of merged PR #985 (merge a50054f14) |
| `claude/p70b-command-v2` | `2543c8b72` | 2026-10-22 | head of merged PR #180 (merge 218c47d90) |
| `claude/p70c-world-split` | `4b6d1e0d8` | 2026-10-22 | head of merged PR #181 (merge 570b8cc15) |
| `claude/p71-buildings` | `0d13308f7` | 2026-10-26 | head of merged PR #184 (merge e536f8715) |
| `claude/p710a-mission-card` | `b78ff2641` | 2026-12-01 | head of merged PR #960 (merge ebbccaa3f) |
| `claude/p710b-mission-pause` | `c9da8e60e` | 2026-12-01 | head of merged PR #977 (merge 1e51e92ea) |
| `claude/p711a-locked-card` | `3bda4e347` | 2026-11-30 | head of merged PR #914 (merge efbb3ee78) |
| `claude/p711b-mission-markers` | `67bfeeac1` | 2026-12-01 | head of merged PR #920 (merge 3a50dfee5) |
| `claude/p712-mission-result` | `3b1dece77` | 2026-12-01 | head of merged PR #982 (merge e0b5a6aad) |
| `claude/p713-authoring-kit` | `455eea869` | 2026-12-01 | head of merged PR #901 (merge c24ac7a1a) |
| `claude/p713b-captive-item-checks` | `025904533` | 2026-12-01 | head of merged PR #919 (merge 5cb99774e) |
| `claude/p714-cold-start-night-crew` | `106604768` | 2026-12-02 | head of merged PR #995 (merge b39ab562e) |
| `claude/p715-ridge-watch-ford-run` | `50ab25e05` | 2026-12-02 | head of merged PR #1002 (merge 9de1db82a) |
| `claude/p716-black-box-treadline` | `24955c095` | 2026-12-02 | head of merged PR #1009 (merge 4ed81dab8) |
| `claude/p716w-map-decals` | `e183070cb` | 2026-12-02 | head of merged PR #1003 (merge f2ad061fa) |
| `claude/p717-mission-proof` | `3589dab04` | 2026-12-02 | head of merged PR #1017 (merge d20ced9c2) |
| `claude/p718-mission-bot-runs` | `24e123053` | 2026-12-02 | head of merged PR #1014 (merge 6f235011b) |
| `claude/p71b-approach-point` | `e679f2e47` | 2026-10-26 | head of merged PR #185 (merge 7d306b3a8) |
| `claude/p72-roster` | `e42294985` | 2026-10-22 | head of merged PR #177 (merge 2beb964c9) |
| `claude/p720-captives` | `0648b79c1` | 2026-11-30 | head of merged PR #898 (merge 8fa0565c3) |
| `claude/p721-extraction` | `d2aa1a78a` | 2026-11-30 | head of merged PR #909 (merge 574489092) |
| `claude/p722-items` | `d54dddd94` | 2026-11-30 | head of merged PR #899 (merge 2a3b900dd) |
| `claude/p723-visit-plant-unseen` | `7a0528e35` | 2026-12-01 | head of merged PR #929 (merge 3b145f437) |
| `claude/p723b-visit-markers` | `046ea289d` | 2026-12-01 | head of merged PR #932 (merge 6cb48df82) |
| `claude/p724-claim` | `b588b56be` | 2026-12-01 | head of merged PR #934 (merge 8233fe8b0) |
| `claude/p724b-claimed-alive` | `0de7a9120` | 2026-12-01 | head of merged PR #953 (merge b7c66cf70) |
| `claude/p724c-claimed-event` | `f0602dbdc` | 2026-12-01 | head of merged PR #954 (merge 053a1ed3c) |
| `claude/p725-convoy` | `9ae7937d0` | 2026-12-01 | head of merged PR #957 (merge db2762578) |
| `claude/p726-mission-snapshot` | `78939ca36` | 2026-12-01 | head of merged PR #947 (merge 27c8b48cf) |
| `claude/p727a-mission-markers` | `404ad55d9` | 2026-12-01 | head of merged PR #964 (merge 08de977a9) |
| `claude/p727b-mission-effects` | `8aec76904` | 2026-12-01 | head of merged PR #967 (merge 92fe352f4) |
| `claude/p728-captives` | `42365aa6b` | 2026-11-30 | head of merged PR #818 (merge 8a1914125) |
| `claude/p729-mission-objects` | `4678c2ef1` | 2026-11-29 | head of merged PR #777 (merge 9deb98649) |
| `claude/p73-production` | `2e9d749ab` | 2026-10-26 | head of merged PR #188 (merge 904d105f4) |
| `claude/p730-facet-flat` | `fe62cddd8` | 2026-12-02 | head of merged PR #1020 (merge 85a1ad517) |
| `claude/p733-mission-retry` | `a422f5e49` | 2026-12-02 | head of merged PR #1016 (merge 8dc6f1e14) |
| `claude/p73b-place` | `bedd0a152` | 2026-10-26 | head of merged PR #191 (merge e7894f182) |
| `claude/p74-power` | `71d38a032` | 2026-10-26 | head of merged PR #195 (merge 3d9e133ae) |
| `claude/p741-relief-canvas-items` | `a618632af` | 2026-11-30 | head of merged PR #816 (merge bdb0c8444) |
| `claude/p742-lit-band-v2` | `a1e45bb39` | 2026-11-30 | head of merged PR #831 (merge 8dfa9e6ff) |
| `claude/p743-page-classes` | `648884f63` | 2026-11-30 | head of merged PR #841 (merge 633141cf1) |
| `claude/p744-one-layout` | `e479461df` | 2026-12-01 | head of merged PR #975 (merge e032ea0d6) |
| `claude/p75-harvest` | `f04e43a40` | 2026-10-26 | head of merged PR #189 (merge 007a477e6) |
| `claude/p751-fxring-frames` | `5d26bb55e` | 2026-11-29 | head of merged PR #801 (merge d44c07cac) |
| `claude/p752-fx-match-time` | `cace8317c` | 2026-11-30 | head of merged PR #802 (merge 7e9afeba8) |
| `claude/p754-burn-points` | `9fee09406` | 2026-11-30 | head of merged PR #808 (merge 1f6f3eb6b) |
| `claude/p75b-harvest-orders` | `46f18eeed` | 2026-10-26 | head of merged PR #192 (merge 2e894cd53) |
| `claude/p76-outcome` | `de5076bcc` | 2026-10-26 | head of merged PR #197 (merge 9a39a5867) |
| `claude/p760-fx-bake` | `f5b719485` | 2026-12-01 | head of merged PR #819 (merge 912b44ff7) |
| `claude/p761-crater-scorch` | `694630c6c` | 2026-12-01 | head of merged PR #936 (merge 6f384d231) |
| `claude/p762-explosion-smoke` | `016beb8e7` | 2026-12-01 | head of merged PR #918 (merge 04f8e55bf) |
| `claude/p762-smoke-soot-dust-b` | `fd10994b8` | 2026-12-01 | head of merged PR #937 (merge 07b65c65f) |
| `claude/p763-fx-page` | `b639d15be` | 2026-12-01 | head of merged PR #939 (merge 698b1e367) |
| `claude/p764-life-rings` | `b43121b64` | 2026-12-01 | head of merged PR #956 (merge 04460f094) |
| `claude/p765-combat-smoke` | `eb4a52671` | 2026-12-01 | head of merged PR #944 (merge eea621bbf) |
| `claude/p766-craters` | `2b8d2beff` | 2026-12-01 | head of merged PR #950 (merge 9abd2971b) |
| `claude/p769-render-all` | `8add605b5` | 2026-11-29 | head of merged PR #800 (merge f1b052329) |
| `claude/p77-last-seen` | `b94bce4d8` | 2026-10-26 | head of merged PR #203 (merge bb277ed49) |
| `claude/p770-fx-shader` | `d0123f81a` | 2026-11-29 | head of merged PR #804 (merge 1d2e5b1c0) |
| `claude/p771-flames` | `631e4d26a` | 2026-12-01 | head of merged PR #978 (merge 320b6eb3e) |
| `claude/p77b-lastseen-any-cell` | `2216087c2` | 2026-10-27 | head of merged PR #241 (merge 0c2f7b12f) |
| `claude/p78-player-view` | `47cf9a70f` | 2026-10-26 | head of merged PR #196 (merge 191951c4e) |
| `claude/p78q-ai-scan` | `6e2662bd9` | 2026-10-26 | head of merged PR #201 (merge 09370c8b7) |
| `claude/p79-kestrel-flats` | `ff2246d0d` | 2026-10-27 | head of merged PR #219 (merge b897d22be) |
| `claude/p791-exit-state` | `f0b7e6b63` | 2026-11-30 | head of merged PR #817 (merge 5423db4c6) |
| `claude/p792-exit-spawn` | `a9e7e3c69` | 2026-11-30 | head of merged PR #826 (merge fd5b1b67e) |
| `claude/p793-exit-integrate` | `c71e47704` | 2026-11-30 | head of merged PR #822 (merge 7bc243987) |
| `claude/p794-exit-targeting` | `d5a5ec6e7` | 2026-11-30 | head of merged PR #825 (merge 8aa9417de) |
| `claude/p795-placement-exit-dock-clear` | `6ff5f5491` | 2026-11-30 | head of merged PR #812 (merge 2a3f5028e) |
| `claude/p796-drive-out-on` | `d9060edc0` | 2026-11-30 | head of merged PR #834 (merge a2443c9db) |
| `claude/p797-building-doors` | `eaf6f8910` | 2026-11-30 | head of merged PR #821 (merge 521640eac) |
| `claude/p798-motor-hall-gate-v2` | `b995c27fd` | 2026-12-01 | head of merged PR #945 (merge 680b811b5) |
| `claude/p799a-artgen-door` | `1fe1cf798` | 2026-11-30 | head of merged PR #845 (merge f385d6d66) |
| `claude/p799b-heavy-yard-bake` | `2a0dbbd10` | 2026-12-01 | head of merged PR #952 (merge 73b0be45b) |
| `claude/p8-gestures-two-fingers` | `9d5fb9a3c` | 2026-10-11 | head of merged PR #13 (merge 2d85ecaa6) |
| `claude/p80-base-arena` | `e1919f640` | 2026-10-27 | head of merged PR #227 (merge 76c609126) |
| `claude/p800-dock` | `6546a07b3` | 2026-11-30 | head of merged PR #840 (merge ad0a21bd5) |
| `claude/p801-door-arm` | `fe19e603b` | 2026-12-01 | head of merged PR #946 (merge 568b27a94) |
| `claude/p801b-arm-redock` | `f383a51fc` | 2026-12-01 | head of merged PR #958 (merge fe7604809) |
| `claude/p805-oil-works-arm` | `16db2afd4` | 2026-12-02 | head of merged PR #998 (merge 2138b4aa5) |
| `claude/p809a-heavy-yard-east` | `fac422d44` | 2026-12-01 | head of merged PR #987 (merge cb7c2deff) |
| `claude/p809b-motor-hall-east` | `706994934` | 2026-12-01 | head of merged PR #994 (merge 028c52f88) |
| `claude/p809s-door-depth-e` | `a57a5251c` | 2026-12-01 | head of merged PR #970 (merge 0021c9992) |
| `claude/p81-snapshot-v2` | `d68b382d2` | 2026-10-26 | head of merged PR #187 (merge 948f37c65) |
| `claude/p811-ore-kinds` | `d1abbfcfa` | 2026-11-30 | head of merged PR #810 (merge 0e3c599e6) |
| `claude/p812-harvest-kinds` | `b6f369f8f` | 2026-12-01 | head of merged PR #865 (merge aa64503e2) |
| `claude/p814-ai-orient-kind` | `cd1d9c98d` | 2026-12-01 | head of merged PR #864 (merge 8b8b331ae) |
| `claude/p814b-orient-fallback` | `40d21b093` | 2026-12-01 | head of merged PR #943 (merge 3db8408f9) |
| `claude/p815-mapgen-fairness` | `1181a0386` | 2026-11-30 | head of merged PR #870 (merge 7e7d02b62) |
| `claude/p817-fields-per-cell` | `ba4fc9d71` | 2026-11-30 | head of merged PR #877 (merge a2dd9a19e) |
| `claude/p818-salt-hall` | `219b2ff67` | 2026-12-01 | head of merged PR #963 (merge 1f9792c30) |
| `claude/p819-brine-runner` | `8e4369ad6` | 2026-11-30 | head of merged PR #815 (merge 4faa83868) |
| `claude/p82-ai-driver` | `f9a61fe77` | 2026-10-26 | head of merged PR #205 (merge 4b189a47e) |
| `claude/p820-salt-hall-names` | `b56d004e5` | 2026-12-01 | head of merged PR #948 (merge 0c26795bb) |
| `claude/p822-rerun-c-cross` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-c-fm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-c-rm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-h-fm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-h-rm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-k-fm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p822-rerun-k-rm` | `25794461c` | 2026-12-02 | tip is an ancestor of main |
| `claude/p825-followups` | `c4213241f` | 2026-12-02 | head of merged PR #1007 (merge 25794461c) |
| `claude/p825-whole-fields` | `40e965615` | 2026-12-02 | head of merged PR #997 (merge dc736fdb4) |
| `claude/p826-mapgen-seats` | `522adfd35` | 2026-12-02 | head of merged PR #1004 (merge ec32f5f98) |
| `claude/p827-ai-own-fields` | `73deec5e5` | 2026-12-02 | head of merged PR #1005 (merge f2faa3583) |
| `claude/p828-field-texts` | `b418b8465` | 2026-12-02 | head of merged PR #1006 (merge 9fa0a560a) |
| `claude/p83-dummy-ai` | `c98bdde93` | 2026-10-26 | head of merged PR #204 (merge fe9a3231a) |
| `claude/p830-pumpjack` | `49190765d` | 2026-11-30 | head of merged PR #844 (merge 07115a4d4) |
| `claude/p83b-dummy-defends` | `47bd30e6c` | 2026-10-26 | head of merged PR #206 (merge c776910f1) |
| `claude/p83d-dummy-per-faction` | `dd74b45e8` | 2026-10-27 | head of merged PR #221 (merge cf39d7680) |
| `claude/p841-radar-state` | `0d872cb31` | 2026-11-30 | head of merged PR #842 (merge 1f4ea70ee) |
| `claude/p842-radar-faces` | `a08bc755b` | 2026-11-30 | head of merged PR #872 (merge 70a333b9f) |
| `claude/p843-basics-mast` | `fe68e2bfd` | 2026-11-30 | head of merged PR #846 (merge 900cdc0df) |
| `claude/p844-no-radar-glyph` | `5ba5de421` | 2026-11-30 | head of merged PR #843 (merge 838bf64d1) |
| `claude/p845-satellite-lock` | `b84dd9992` | 2026-11-30 | head of merged PR #853 (merge 5520d4452) |
| `claude/p847-research-icons` | `894b30d60` | 2026-11-30 | head of merged PR #862 (merge 6725d84e1) |
| `claude/p84b-tanker-cargo` | `162f3cd32` | 2026-11-05 | head of merged PR #337 (merge c5f8513d7) |
| `claude/p84e-cargo-bar-z` | `98e49548b` | 2026-11-05 | head of merged PR #342 (merge 90b34db96) |
| `claude/p85-sidebar` | `047e930ea` | 2026-10-26 | head of merged PR #193 (merge 75a298f17) |
| `claude/p852-deploy-state` | `4b56c0303` | 2026-11-30 | head of merged PR #861 (merge 091ff0889) |
| `claude/p853-deploy-placement` | `00d0e210a` | 2026-11-30 | head of merged PR #880 (merge 661970fab) |
| `claude/p854-deploy` | `2d9e0c237` | 2026-12-01 | head of merged PR #908 (merge be9562ee5) |
| `claude/p855-deploy-swap` | `1f4b44f2b` | 2026-12-01 | head of merged PR #924 (merge b5a7ebc74) |
| `claude/p855b-deploy-cap` | `b63424219` | 2026-12-01 | head of merged PR #933 (merge 3f32b169c) |
| `claude/p856-deployer-victory` | `e263b04c9` | 2026-11-30 | head of merged PR #884 (merge 9cf54dab4) |
| `claude/p857-spudder` | `7a8a17e06` | 2026-12-01 | head of merged PR #890 (merge d04a0f2cb) |
| `claude/p858-hubcar` | `064f12a83` | 2026-11-30 | head of merged PR #874 (merge e05a76c8d) |
| `claude/p859-hq-vehicles` | `e799f0637` | 2026-12-01 | head of merged PR #942 (merge db62147e3) |
| `claude/p85b-sidebar-items` | `488daa99c` | 2026-10-26 | head of merged PR #198 (merge d821b6167) |
| `claude/p85c-sidebar-power` | `e49ddeda0` | 2026-10-26 | head of merged PR #194 (merge 522625710) |
| `claude/p85d-floating-panels` | `4e36df780` | 2026-10-27 | head of merged PR #211 (merge 0b7aa3cc2) |
| `claude/p85e-item-cards` | `40fa090ba` | 2026-10-31 | head of merged PR #252 (merge 62f76bbfa) |
| `claude/p85f-collapsible-build-menu` | `0f3ef7424` | 2026-11-01 | head of merged PR #258 (merge 5203ce031) |
| `claude/p85g-pin-and-build-glyphs` | `244133a16` | 2026-10-31 | head of merged PR #256 (merge a42e71e0b) |
| `claude/p86-placement-mode` | `4de40dfd2` | 2026-10-30 | head of merged PR #246 (merge 8790d2b5f) |
| `claude/p860-deploy-button` | `8fe82ad37` | 2026-11-30 | head of merged PR #883 (merge f4682b8e6) |
| `claude/p861-deploy-aim` | `a54ebc4a1` | 2026-12-01 | head of merged PR #923 (merge d4444bc4d) |
| `claude/p861b-deploy-aim-known` | `b86cb9ae2` | 2026-12-01 | head of merged PR #938 (merge 87a56393a) |
| `claude/p862-deploy-marker` | `be77f363a` | 2026-12-01 | head of merged PR #949 (merge 56a601a71) |
| `claude/p863-deploy-view` | `a2d69e34b` | 2026-12-01 | head of merged PR #951 (merge c8727cb69) |
| `claude/p864-brace-frames` | `f5d3c1c9c` | 2026-12-01 | head of merged PR #966 (merge 813661630) |
| `claude/p866-ai-copes` | `09ae26f78` | 2026-12-01 | head of merged PR #897 (merge 1a7f7cd1f) |
| `claude/p86b-pending-blocked-edge-pan` | `a19cee551` | 2026-10-31 | head of merged PR #253 (merge 6e845b549) |
| `claude/p86c-controls-at-the-ghost` | `d44fecf32` | 2026-10-31 | head of merged PR #257 (merge 89ad2ef7f) |
| `claude/p87-building-selection-orders` | `cea820cf0` | 2026-11-02 | head of merged PR #263 (merge fc42dd8c1) |
| `claude/p88-minimap` | `4f352041c` | 2026-10-31 | head of merged PR #254 (merge 610e513e2) |
| `claude/p880-shot-capture` | `a5071aa2e` | 2026-12-01 | head of merged PR #988 (merge 3bbffda88) |
| `claude/p881-proj-frames` | `21cdc949c` | 2026-12-02 | head of merged PR #1001 (merge 03da091e3) |
| `claude/p882-proj-frames` | `93ece5019` | 2026-12-02 | head of merged PR #1010 (merge 74d0bf735) |
| `claude/p883-exhaust` | `a9e4cd542` | 2026-12-02 | head of merged PR #1011 (merge b143f08e0) |
| `claude/p885a-proj-snapshot` | `3e4719826` | 2026-12-01 | head of merged PR #993 (merge 3a69f9e61) |
| `claude/p885b-arc` | `7f86c8992` | 2026-12-02 | head of merged PR #1021 (merge a6c1f98e2) |
| `claude/p887-bomb-body` | `0e8cab51a` | 2026-12-02 | head of merged PR #1019 (merge b0c1a2f17) |
| `claude/p88b-minimap-long-press-move` | `6447800f4` | 2026-11-02 | head of merged PR #260 (merge 95b9e604d) |
| `claude/p89-low-power-cues` | `e53c51f94` | 2026-11-03 | head of merged PR #282 (merge dba84f258) |
| `claude/p9-rts-camera` | `9297e082c` | 2026-10-11 | head of merged PR #11 (merge a08135d26) |
| `claude/p90-result-surrender-routes` | `f73b0148c` | 2026-11-02 | head of merged PR #267 (merge d3ef2d6c2) |
| `claude/p91-building-art` | `830baded5` | 2026-10-22 | head of merged PR #172 (merge 8dcaf720c) |
| `claude/p91-pages-build-cancel` | `47e2cb1d9` | 2026-11-27 | head of merged PR #715 (merge d9a95df6b) |
| `claude/p91b-buildings-oblique` | `d70db17cf` | 2026-10-26 | head of merged PR #190 (merge d23a4233f) |
| `claude/p92-unit-icon-art` | `44b05917e` | 2026-10-22 | head of merged PR #178 (merge 36b9ec9c8) |
| `claude/p93-base-arena-pins` | `203e962a1` | 2026-10-30 | head of merged PR #248 (merge f1798b2f5) |
| `claude/p93b-bases-budget` | `24dab27d5` | 2026-11-05 | head of merged PR #336 (merge 71de3a04f) |
| `claude/p93c-perf-bases-route` | `89c106b33` | 2026-11-05 | head of merged PR #338 (merge 1cede4988) |
| `claude/p94-phase3-end-to-end` | `eef632ca2` | 2026-11-02 | head of merged PR #270 (merge cf990621f) |
| `claude/p95-smoke-dummies` | `b66f6ba37` | 2026-10-27 | head of merged PR #225 (merge e27f3d4c1) |
| `claude/p96-perf-bases-summary` | `694eb29da` | 2026-10-31 | head of merged PR #251 (merge e8053ac10) |
| `claude/p99-artgen` | `b801d868a` | 2026-10-27 | head of merged PR #217 (merge c97229219) |
| `claude/p99b-artgen-v2` | `069d63079` | 2026-10-27 | head of merged PR #218 (merge 80f81ac04) |
| `claude/p99c-wedge-slope` | `1c879fc4d` | 2026-10-30 | head of merged PR #249 (merge 7e27bd951) |
| `claude/parallel-lanes` | `19a4ecf9a` | 2026-10-21 | head of merged PR #146 (merge ee5557859) |
| `claude/perf1a-frame-cap` | `d1b53c131` | 2026-11-30 | head of merged PR #860 (merge f0ad2afa2) |
| `claude/phase-3-plan` | `cebd9c715` | 2026-10-22 | head of merged PR #166 (merge c58228f6c) |
| `claude/phase-4-plan` | `cbe63758b` | 2026-11-06 | head of merged PR #345 (merge cd8fb3f9b) |
| `claude/plan-hq-vehicle` | `7a3ea99a0` | 2026-11-30 | head of merged PR #838 (merge 8d57494d3) |
| `claude/plan-radar-satellite` | `6fe2c799b` | 2026-11-30 | head of merged PR #839 (merge 662408756) |
| `claude/plan-visual-polish` | `8613c3691` | 2026-11-09 | head of merged PR #387 (merge 62d9aac47) |
| `claude/projectile-look-plan` | `b4a2df06f` | 2026-12-01 | head of merged PR #992 (merge f4875ead1) |
| `claude/r1-music-gate` | `6c3dd672c` | 2026-11-30 | head of merged PR #848 (merge d50955518) |
| `claude/rock-pockets` | `c99a4c7fc` | 2026-11-29 | head of merged PR #807 (merge cd0ef9b75) |
| `claude/rules-figma-art` | `30c1d0c1a` | 2026-11-09 | head of merged PR #379 (merge b4676bd6c) |
| `claude/rv0-review-rows` | `cfa722f6f` | 2026-11-30 | head of merged PR #851 (merge 2e9dd6a81) |
| `claude/s17-intro-video-plan` | `82a41c301` | 2026-11-30 | head of merged PR #847 (merge 9e47a2d1a) |
| `claude/seat1-think-phase` | `60a1c9eed` | 2026-11-30 | head of merged PR #906 (merge 2d7044c36) |
| `claude/seat2-4-exact-stale` | `a3fe54cd0` | 2026-12-01 | head of merged PR #965 (merge 4e7e50244) |
| `claude/seat2-accepted-comments` | `8ffc10ed1` | 2026-12-01 | head of merged PR #940 (merge 51bc9bb27) |
| `claude/seat2-docs` | `828177bca` | 2026-12-01 | head of merged PR #925 (merge 9d0e9eded) |
| `claude/seat2-hash-neutral` | `ddee14caa` | 2026-12-01 | head of merged PR #928 (merge 96f45b618) |
| `claude/seat2-slot-view` | `e9451465a` | 2026-12-01 | head of merged PR #931 (merge c9518fb9b) |
| `claude/separate-fields-plan` | `0dd21deb6` | 2026-12-01 | head of merged PR #991 (merge 10f6e75d2) |
| `claude/sp1-keyart` | `f64d989cb` | 2026-11-29 | head of merged PR #811 (merge daea6784f) |
| `claude/sp2a-splash-art` | `9bd630910` | 2026-11-30 | head of merged PR #833 (merge a1bfe57c3) |
| `claude/sp2b-intro-player` | `b4f5a8ba8` | 2026-11-30 | head of merged PR #852 (merge 59266a6a2) |
| `claude/sp3-splash-finish` | `82518c3f2` | 2026-12-01 | head of merged PR #873 (merge c9d318a31) |
| `claude/store-art-v1` | `9ccffa32a` | 2026-11-09 | head of merged PR #381 (merge 570dac8d4) |
| `claude/t108-transpose-fairness` | `d6603d0ce` | 2026-11-29 | head of merged PR #766 (merge 20f9c2858) |
| `claude/token-budget-rules` | `b7f7271b4` | 2026-10-21 | head of merged PR #145 (merge 6cae39b6b) |
| `claude/tut1-carry` | `6f5b3aaa7` | 2026-11-30 | head of merged PR #895 (merge 04ca5c1cb) |
| `claude/tut1-coach` | `1b8fe5620` | 2026-11-30 | head of merged PR #887 (merge 0067256c5) |
| `claude/tut1-flow` | `74de0d13e` | 2026-12-01 | head of merged PR #894 (merge b172ffe3b) |
| `claude/tut1-text` | `1281148b3` | 2026-11-30 | head of merged PR #886 (merge c55a8ce16) |
| `claude/uf1-selected-status` | `53b5caf96` | 2026-11-29 | head of merged PR #791 (merge 61f40c07f) |
| `claude/uf2-unit-marker` | `a7bcba94f` | 2026-11-29 | head of merged PR #780 (merge 896c16468) |
| `claude/unit-life-plan` | `9a0b76030` | 2026-11-02 | head of merged PR #269 (merge 124eb8e9d) |
| `claude/unitlayer-rig-split` | `9a07d4152` | 2026-12-01 | head of merged PR #962 (merge 3763ae914) |
| `claude/uv1a-annoyed-taps` | `7612d65ee` | 2026-12-01 | head of merged PR #927 (merge 492b49be4) |
| `claude/uv1b-voicegen-annoyed` | `e53506e21` | 2026-12-01 | head of merged PR #922 (merge 3117df688) |
| `claude/v1-demo-scripts` | `b95f542a7` | 2026-11-30 | head of merged PR #875 (merge abab941dc) |
| `claude/v1-unit-voices` | `55d664c6e` | 2026-11-29 | head of merged PR #776 (merge 8d2131d31) |
| `claude/v2a-voicegen-tool` | `169150968` | 2026-11-29 | head of merged PR #782 (merge 29fe87d36) |
| `claude/v2a2-voicegen-process` | `ce815d209` | 2026-11-29 | head of merged PR #793 (merge bb5a458f9) |
| `claude/v2b-unit-voice-lines` | `6ae2da4e4` | 2026-11-29 | head of merged PR #797 (merge 7eb9f9adf) |
| `claude/v3-licences-voice-line` | `52ac62d69` | 2026-11-29 | head of merged PR #795 (merge 645271b96) |
| `fix-cloud-setup-unzip` | `2e1f1d5bd` | 2026-10-10 | head of merged PR #3 (merge dbb9ed50b) |
| `phase-0` | `64ea4971d` | 2026-10-10 | head of merged PR #1 (merge a2ffe88ab) |

## (b) PROOF: proof-shot branches whose row's PR has merged (82)

| Branch | Tip | Date | Why |
|---|---|---|---|
| `claude/b14-shots` | `f54aaac52` | 2026-12-01 | proof shots; the row's PR #955 merged (e056fa542) |
| `claude/b21-proof` | `ec169e3ee` | 2026-12-01 | proof shots; the row's PR #983 merged (f5e932bff) |
| `claude/b24-proof` | `07e0ecb2f` | 2026-12-01 | proof shots; the row's PR #999 merged (ed59b1d40) |
| `claude/b26-proof` | `1dcae4973` | 2026-12-01 | proof shots; the row's PR #986 merged (579113d5a) |
| `claude/b28-proof` | `ed80cb7fd` | 2026-12-01 | proof shots; the row's PR #973 merged (5585f7e3a) |
| `claude/b33-proof` | `cf9ede0be` | 2026-12-02 | proof shots; the row's PR #1013 merged (25bd76f37) |
| `claude/b34-proof` | `787263f6f` | 2026-12-02 | proof shots; the row's PR #1015 merged (61319241d) |
| `claude/b35-proof` | `eb9324e9e` | 2026-12-02 | proof shots; the row's PR #1018 merged (1cc93c7a2) |
| `claude/eco1s2v-proof` | `341cef68c` | 2026-11-30 | proof shots; the row's PR #888 merged (caedf14e5) |
| `claude/m4-proof` | `df4b48bfe` | 2026-11-29 | proof shots; the row's PR #794 merged (61393205d) |
| `claude/p595-shots` | `35ea730dc` | 2026-11-27 | proof shots; the row's PR #695 merged (d10e66bf1) |
| `claude/p643b-shots` | `740d2460d` | 2026-11-28 | proof shots; the row's PR #725 merged (d71cb1867) |
| `claude/p644b-shots` | `b5db2c1cd` | 2026-11-29 | proof shots; the row's PR #774 merged (8a8247447) |
| `claude/p644c-shots` | `e54e77959` | 2026-11-29 | proof shots; the row's PR #789 merged (044869113) |
| `claude/p644d-shots` | `dfede652b` | 2026-11-29 | proof shots; the row's PR #830 merged (164e0e84d) |
| `claude/p656c-shots` | `0474120d7` | 2026-11-27 | proof shots; the row's PR #941 merged (503c50570) |
| `claude/p656c2a-proof` | `df16da388` | 2026-11-30 | proof shots; the row's PR #837 merged (984b2f14e) |
| `claude/p656c2b-proof` | `93c94657d` | 2026-11-30 | proof shots; the row's PR #941 merged (503c50570) |
| `claude/p656c2b-r2-proof` | `bc7bdb0e5` | 2026-11-30 | proof shots; the row's PR #941 merged (503c50570) |
| `claude/p656c2b-ridge-proof` | `825db1657` | 2026-11-30 | proof shots; the row's PR #910 merged (f9a687958) |
| `claude/p656c2b-shadow-proof` | `74d06ec9c` | 2026-12-01 | proof shots; the row's PR #941 merged (503c50570) |
| `claude/p656c2s-proof` | `09ba192ee` | 2026-11-30 | proof shots; the row's PR #878 merged (ea4393c1a) |
| `claude/p656d4-shots` | `025d45580` | 2026-11-28 | proof shots; the row's PR #734 merged (ac62a2380) |
| `claude/p656e-shots` | `085bfd99a` | 2026-11-29 | proof shots; the row's PR #770 merged (2cc9fce03) |
| `claude/p656h-proof` | `3771edd66` | 2026-11-30 | proof shots; the row's PR #902 merged (cd6df7e2b) |
| `claude/p686-shots` | `85f7d6e92` | 2026-11-29 | proof shots; the row's PR #760 merged (83d6df10a) |
| `claude/p686b-shots` | `f6fdbc842` | 2026-11-29 | proof shots; the row's PR #760 merged (83d6df10a) |
| `claude/p688-shots` | `0c651b29a` | 2026-11-28 | proof shots; the row's PR #891 merged (dddd78146) |
| `claude/p688c-proof` | `10c612fa3` | 2026-11-30 | proof shots; the row's PR #868 merged (5934bfa7c) |
| `claude/p688c-shots` | `81e5c1495` | 2026-11-29 | proof shots; the row's PR #868 merged (5934bfa7c) |
| `claude/p688d-proof` | `4fe04f6c9` | 2026-11-30 | proof shots; the row's PR #891 merged (dddd78146) |
| `claude/p689a-shots` | `25ceeaec0` | 2026-11-29 | proof shots; the row's PR #761 merged (32b2da645) |
| `claude/p691-proof` | `1cc79df84` | 2026-12-01 | proof shots; the row's PR #959 merged (8e4d7bef9) |
| `claude/p708-proof` | `1e27c49b0` | 2026-11-29 | proof shots; the row's PR #781 merged (0a3232665) |
| `claude/p710-proof` | `1025a72f4` | 2026-12-01 | proof shots; the row's PR #977 merged (1e51e92ea) |
| `claude/p711a-proof` | `6c04b008d` | 2026-11-30 | proof shots; the row's PR #914 merged (efbb3ee78) |
| `claude/p711b-proof` | `298cbcf4a` | 2026-11-30 | proof shots; the row's PR #920 merged (3a50dfee5) |
| `claude/p716-proof` | `896100144` | 2026-12-02 | proof shots; the row's PR #1009 merged (4ed81dab8) |
| `claude/p728-p729-proof` | `b77989bc3` | 2026-11-29 | proof shots; the row's PR #818 merged (8a1914125) |
| `claude/p730-proof` | `8de48f98c` | 2026-12-02 | proof shots; the row's PR #1020 merged (85a1ad517) |
| `claude/p733-proof` | `7fe11deb6` | 2026-12-02 | proof shots; the row's PR #1016 merged (8dc6f1e14) |
| `claude/p754-burn-proof` | `35f103200` | 2026-11-29 | proof shots; the row's PR #808 merged (1f6f3eb6b) |
| `claude/p761-proof` | `b13c335b9` | 2026-12-01 | proof shots; the row's PR #936 merged (6f384d231) |
| `claude/p762-proof` | `1efb0a3f6` | 2026-11-30 | proof shots; the row's PR #937 merged (07b65c65f) |
| `claude/p764-proof` | `0aa667878` | 2026-12-01 | proof shots; the row's PR #956 merged (04460f094) |
| `claude/p765-proof` | `0b2aeb8d5` | 2026-12-01 | proof shots; the row's PR #944 merged (eea621bbf) |
| `claude/p766-craters-proof` | `200e111db` | 2026-12-01 | proof shots; the row's PR #950 merged (9abd2971b) |
| `claude/p771-proof` | `a0032e31c` | 2026-12-01 | proof shots; the row's PR #978 merged (320b6eb3e) |
| `claude/p798-slats-proof` | `f90191bcc` | 2026-11-30 | proof shots; the row's PR #945 merged (680b811b5) |
| `claude/p799-shutter-proof` | `4a7e265fc` | 2026-11-30 | proof shots; the row's PR #952 merged (73b0be45b) |
| `claude/p799b-shots` | `dc544e707` | 2026-12-01 | proof shots; the row's PR #952 merged (73b0be45b) |
| `claude/p800-dock-proof` | `deaebe46d` | 2026-11-30 | proof shots; the row's PR #840 merged (ad0a21bd5) |
| `claude/p801-proof` | `a48b6c592` | 2026-12-01 | proof shots; the row's PR #958 merged (fe7604809) |
| `claude/p805-proof` | `50c67dac8` | 2026-12-01 | proof shots; the row's PR #998 merged (2138b4aa5) |
| `claude/p809a-proof` | `573c68cfb` | 2026-12-01 | proof shots; the row's PR #987 merged (cb7c2deff) |
| `claude/p809b-proof` | `2cae7929b` | 2026-12-01 | proof shots; the row's PR #994 merged (028c52f88) |
| `claude/p818-salt-hall-proof` | `02ad9b9b3` | 2026-12-01 | proof shots; the row's PR #963 merged (1f9792c30) |
| `claude/p819-proof` | `4bd881037` | 2026-11-30 | proof shots; the row's PR #815 merged (4faa83868) |
| `claude/p825-proof` | `9e016093c` | 2026-12-02 | proof shots; the row's PR #1007 merged (25794461c) |
| `claude/p830-pumpjack-proof` | `865825578` | 2026-11-30 | proof shots; the row's PR #844 merged (07115a4d4) |
| `claude/p842-proof` | `d3e17d092` | 2026-11-30 | proof shots; the row's PR #872 merged (70a333b9f) |
| `claude/p844-proof` | `bdd8c7a90` | 2026-11-30 | proof shots; the row's PR #843 merged (838bf64d1) |
| `claude/p847-proof` | `d73e82136` | 2026-11-30 | proof shots; the row's PR #862 merged (6725d84e1) |
| `claude/p857-proof` | `5a5403fbf` | 2026-11-30 | proof shots; the row's PR #890 merged (d04a0f2cb) |
| `claude/p858-hubcar-proof` | `7684163ff` | 2026-11-30 | proof shots; the row's PR #874 merged (e05a76c8d) |
| `claude/p860-proof` | `51310581a` | 2026-11-30 | proof shots; the row's PR #883 merged (f4682b8e6) |
| `claude/p862-p863-proof` | `32ded17fb` | 2026-12-01 | proof shots; the row's PR #949 merged (56a601a71) |
| `claude/p864-proof` | `714e9d39b` | 2026-12-01 | proof shots; the row's PR #966 merged (813661630) |
| `claude/p881-proof` | `8ecc65ab7` | 2026-12-01 | proof shots; the row's PR #1001 merged (03da091e3) |
| `claude/p882-proof` | `ed35b3146` | 2026-12-02 | proof shots; the row's PR #1010 merged (74d0bf735) |
| `claude/p882-proof-v2` | `596e00f8f` | 2026-12-02 | proof shots; the row's PR #1010 merged (74d0bf735) |
| `claude/p883-proof` | `ef8e775cc` | 2026-12-02 | proof shots; the row's PR #1011 merged (b143f08e0) |
| `claude/p885b-proof` | `30eea5276` | 2026-12-02 | proof shots; the row's PR #1021 merged (a6c1f98e2) |
| `claude/p887-proof` | `7f59fdee4` | 2026-12-02 | proof shots; the row's PR #1019 merged (b0c1a2f17) |
| `claude/projectile-look-proof` | `584eef17c` | 2026-12-01 | proof shots; the row's PR #992 merged (f4875ead1) |
| `claude/rock-pockets-proof` | `adff3ebf6` | 2026-11-29 | proof shots; the row's PR #807 merged (cd0ef9b75) |
| `claude/s17-intro-proof` | `65d29f57b` | 2026-11-30 | proof shots; the row's PR #847 merged (9e47a2d1a) |
| `claude/tut1-coach-proof` | `0dd62ba2e` | 2026-11-30 | proof shots; the row's PR #895 merged (04ca5c1cb) |
| `claude/tut1-flow-proof` | `5c082b369` | 2026-11-30 | proof shots; the row's PR #895 merged (04ca5c1cb) |
| `claude/tut1-text-proof` | `3d57a6f47` | 2026-11-30 | proof shots; the row's PR #895 merged (04ca5c1cb) |
| `claude/uf1-proof` | `81757d3c5` | 2026-11-29 | proof shots; the row's PR #791 merged (61f40c07f) |
| `claude/uf2-proof` | `c2188f80a` | 2026-11-29 | proof shots; the row's PR #780 merged (896c16468) |

## (c) DIAGNOSTIC: probes, experiments and balance runs with no PR (124)

| Branch | Tip | Date | Why |
|---|---|---|---|
| `calib/p49b-1` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `calib/p49b-2` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `calib/p49b-3` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `calib/p49b-4` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `calib/p49b-5` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `calib/p49b-6` | `6cae39b6b` | 2026-10-21 | probe or experiment, no PR |
| `claude/ai1-combined` | `811de179e` | 2026-11-30 | probe or experiment, no PR |
| `claude/ai2a-collapse30` | `e12259b2d` | 2026-12-01 | probe or experiment, no PR |
| `claude/fx1-spike` | `bce073bed` | 2026-11-29 | probe or experiment, no PR |
| `claude/p192-exp-a` | `dbd03308a` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-b` | `9a0f3393f` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-c` | `9e7b34839` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-d` | `91582083a` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-e` | `ac01ef7c9` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-f` | `ac7cdd646` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-g` | `51d9791d1` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-h` | `ec74596e1` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-i` | `c27da7117` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-j` | `29f4f68b5` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-k` | `dc51a1204` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-l` | `7c520e357` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192-exp-z` | `91582083a` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-combined` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-cross` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-easy` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-fmirror` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-hard` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192ab-rmirror` | `61c9f6384` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-a` | `90f480827` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-b` | `e8e6fb366` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-c` | `62f1d7d44` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-d` | `b0c3d4d48` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-e` | `6ab9485ad` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-f` | `68b4423cf` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-final-cross` | `6e6ed742b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-final-easy` | `6e6ed742b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-final-fmirror` | `6e6ed742b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-final-hard` | `6e6ed742b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p192t-final-rmirror` | `6e6ed742b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p195-combined` | `cea281c9e` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-combined-r2` | `cea281c9e` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-combined-r3` | `cea281c9e` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-a` | `25904d0c3` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-b` | `c882a90d2` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-c` | `b9f1d7096` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-d` | `c973e1478` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-e` | `e30c878a0` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-f` | `1d0ea38cb` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-g` | `99ab617ef` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-h` | `b655cee7e` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-i` | `b1072cb5f` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-j` | `808a82e3c` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-k` | `88c7e04b7` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-l` | `daf32f652` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-m` | `ed810ffe2` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-m2` | `ed810ffe2` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-n` | `5a4693b0d` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-o` | `10991cf68` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-p` | `d1962c959` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-exp-q` | `1dd0a1074` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195-seat-bias` | `e4425ff78` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195b-run2` | `0d700b7e8` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-a` | `935d561dd` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-b` | `920e28248` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-c` | `e290adc89` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-d` | `7f2e7fd63` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-e` | `42d40c1e8` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-f` | `021c43a98` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-g` | `bf4961412` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-h` | `3d835e693` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-i` | `d61173343` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-j` | `398aa7aca` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-k` | `2453bb43b` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-ka` | `0a942990e` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-kb` | `890f02f43` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-kb-cross` | `890f02f43` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-kb-f41` | `890f02f43` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-kb-renew` | `890f02f43` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-exp-kd` | `4c530145d` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-flow-r4` | `c1b207de7` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-flow-r5` | `9f33c1ed0` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d-probe` | `45fdf3b58` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc-cross` | `bd7bc2ef3` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc-dswap` | `e9af4baea` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc-f1` | `bd7bc2ef3` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc-f41` | `bd7bc2ef3` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc-renew` | `bd7bc2ef3` | 2026-11-09 | probe or experiment, no PR |
| `claude/p195d2-acc2-cross` | `1994a20b4` | 2026-11-10 | probe or experiment, no PR |
| `claude/p195d2-acc2-f1` | `1994a20b4` | 2026-11-10 | probe or experiment, no PR |
| `claude/p195d2-acc2-renew` | `1994a20b4` | 2026-11-10 | probe or experiment, no PR |
| `claude/p196-exp-a` | `a06d28856` | 2026-11-10 | probe or experiment, no PR |
| `claude/p196-exp-b` | `a84b20dd7` | 2026-11-10 | probe or experiment, no PR |
| `claude/p196-exp-c` | `9228b5389` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-a` | `bcebe00c5` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-b` | `647122571` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-bm1` | `a121b3cd9` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-bm2` | `a121b3cd9` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-c` | `fad770398` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-d` | `9a67dbcfc` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-e` | `3104a422d` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-f` | `4c549531c` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-g` | `8edc0fe1b` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-h` | `961b136e7` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-i` | `37c2460e9` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-j` | `941dba75d` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-k` | `5423591b1` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-m1` | `4145abb60` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-m2` | `4145abb60` | 2026-11-10 | probe or experiment, no PR |
| `claude/p197-exp-m3` | `4145abb60` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198-exp-a` | `bac294447` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198-exp-b` | `972d0cfb6` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198-exp-c` | `b51bc64ee` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198-exp-d` | `00b4bdfb3` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198-exp-m` | `688ef3243` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198b-exp-1` | `7de1679be` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198c-exp-1` | `02763d1f0` | 2026-11-10 | probe or experiment, no PR |
| `claude/p198c-exp-2` | `af8886113` | 2026-11-11 | probe or experiment, no PR |
| `claude/p198c-exp-3` | `9af7acbe3` | 2026-11-11 | probe or experiment, no PR |
| `claude/p655-detailed-tank` | `9c6dcd71a` | 2026-11-27 | probe or experiment, no PR |
| `claude/p822-proof-post` | `173c48be4` | 2026-12-02 | its tip says DIAGNOSTIC ONLY (never merge), no PR |
| `claude/p822-proof-pre` | `63f400eff` | 2026-12-02 | its tip says DIAGNOSTIC ONLY (never merge), no PR |
| `claude/trace-p825-post` | `7c7b2bc15` | 2026-12-02 | its tip says DIAGNOSTIC ONLY (never merge), no PR |
| `claude/trace-p825-pre` | `99b8f3bc4` | 2026-12-02 | its tip says DIAGNOSTIC ONLY (never merge), no PR |
| `claude/v2b-voice-previews` | `ebec07d86` | 2026-11-29 | probe or experiment, no PR |

## (d) KEEP: open PRs, lanes at work, kept on purpose, or unsure (130)

| Branch | Tip | Date | Why |
|---|---|---|---|
| `claude/ai1c-difficulty-order` | `2879a80e7` | 2026-12-01 | no PR and not in main: unsure (last commit: Merge claude/seat2-4-exact-stale into AI1c) |
| `claude/ai1d-easy-mix` | `1534a69ae` | 2026-12-01 | no PR and not in main: unsure (last commit: AI1d lever 1: Easy's mix, fewer rockets, more rifles and tan) |
| `claude/ai1d-normal-press` | `f2c5f9b0d` | 2026-12-01 | no PR and not in main: unsure (last commit: AI1d: Normal presses a defended base) |
| `claude/ai2a-wave-pace` | `f4338ecdb` | 2026-11-30 | no PR and not in main: unsure (last commit: AI2a: the frozen ai_4b levels set wave_pace_percent and wave) |
| `claude/ai2c-hard-army` | `76ce82646` | 2026-12-01 | no PR and not in main: unsure (last commit: Merge origin/main (AI2a) into AI2c; re-pin Hard's smoke drop) |
| `claude/ai3-counter` | `829d0b5f0` | 2026-12-02 | no PR and not in main: unsure (last commit: AI3b: the counter fires on the enemy wave's retreat or colla) |
| `claude/architect-memory` | `7df664215` | 2026-11-30 | no PR and not in main: unsure (last commit: Architect memory: ADR 0061 block-chequer decision notes (par) |
| `claude/b18-collapse-drift` | `cb6093389` | 2026-11-30 | no PR and not in main: unsure (last commit: B18: test_intro_player_perf_boot leaves no music crossfade r) |
| `claude/b36-neutral-grey` | `51368abe9` | 2026-12-02 | head of open PR #1022 |
| `claude/b36-proof` | `b0d0962f8` | 2026-12-02 | s7 B36 (lane working) |
| `claude/branch-cleanup-list` | `(this list)` | 2026-12-02 | the hand-off branch of this list (lead's request); no PR, never merges |
| `claude/comb-p192ab` | `a121b3cd9` | 2026-11-10 | no PR and not in main: unsure (last commit: Merge remote-tracking branch 'origin/claude/p192b-normal-no-) |
| `claude/design-air-and-tech` | `75a0dc5ba` | 2026-11-09 | no PR and not in main: unsure (last commit: P230 docs: Michael's answers to ADR 0036's questions (A, A, ) |
| `claude/design-ground-support` | `2da6f3c2f` | 2026-11-09 | no PR and not in main: unsure (last commit: P270 docs: ADR 0037 fix 1 (docs lens) and Michael's answers) |
| `claude/fx1-spike-proof` | `382630c0c` | 2026-11-29 | proof shots, but no merged PR found for its row: unsure |
| `claude/p112-base` | `d57e29c17` | 2026-10-27 | no PR and not in main; row P112 merged as #237 from another branch, so likely superseded: unsure (last commit: Merge commit '40caf26' into claude/p112-base) |
| `claude/p192c-hard-no-strike` | `66c309653` | 2026-11-10 | no PR and not in main: unsure (last commit: Merge claude/p192b-normal-no-strike into claude/p192c-hard-n) |
| `claude/p192t-base` | `26ecfaa41` | 2026-11-10 | no PR and not in main: unsure (last commit: Merge remote-tracking branches 'origin/claude/p192a-renew-ri) |
| `claude/p195d-flow-r2` | `8e2941dfb` | 2026-11-09 | no PR and not in main; row P195D merged as #392 from another branch, so likely superseded: unsure (last commit: P195d-1: kernel reads goal_cell (INTEGRATE list), fix lockst) |
| `claude/p195d-flow-r3` | `8e2941dfb` | 2026-11-09 | no PR and not in main; row P195D merged as #392 from another branch, so likely superseded: unsure (last commit: P195d-1: kernel reads goal_cell (INTEGRATE list), fix lockst) |
| `claude/p195d-flow-tiebreak` | `8e2941dfb` | 2026-11-09 | no PR and not in main; row P195D merged as #392 from another branch, so likely superseded: unsure (last commit: P195d-1: kernel reads goal_cell (INTEGRATE list), fix lockst) |
| `claude/p195e-A-h-fm` | `0fb70f07f` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-A-h-rm` | `0fb70f07f` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-B-h-fm` | `e46dcf7e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-B-h-rm` | `e46dcf7e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-plan` | `1ec05c0d6` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-swap-h-fm` | `40bdd9265` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-swap-h-rm` | `40bdd9265` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e-swap-k-rm` | `40bdd9265` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-cmd-h-rm` | `ae39a2549` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-fog-h-rm` | `c3e463905` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-grid-h-fm` | `10576bcab` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-grid-h-rm` | `10576bcab` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-int-h-fm` | `81e6912e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-int-h-rm` | `81e6912e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-B-h-fm` | `e46dcf7e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-B-h-rm` | `e46dcf7e9` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-main-h-fm` | `4ed81dab8` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-main-h-rm` | `4ed81dab8` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-swap-h-fm` | `40bdd9265` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-more-swap-h-rm` | `40bdd9265` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-ord-move-h-rm` | `4e884a790` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-ord-place-h-rm` | `e29cdc2b8` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-ord-queue-h-rm` | `c17a38d4d` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-ord-rest-h-rm` | `b32b7ef61` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-rows-hq-h-fm` | `6181bc0cd` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-rows-hq-h-rm` | `6181bc0cd` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-rows-rifles-h-fm` | `8d2568bec` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-rows-rifles-h-rm` | `8d2568bec` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-scout-h-fm` | `a00dc4456` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-scout-h-rm` | `a00dc4456` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-tgt-h-fm` | `c4d3f3337` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-tgt-h-rm` | `c4d3f3337` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p195e1-ver-h-rm` | `8a4dc4f1a` | 2026-12-02 | s9 P195g lane's probe from today: delete only after s9 says it is done |
| `claude/p197-ai-finishes` | `4145abb60` | 2026-11-10 | no PR and not in main: unsure (last commit: Revert P197 siege-through-foes and batch 50/40) |
| `claude/p198-bal1-a` | `23f4a308b` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198: columns() doc says the arrays are shared by reference) |
| `claude/p198-bal1-b` | `23f4a308b` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198: columns() doc says the arrays are shared by reference) |
| `claude/p198-bal1-c` | `23f4a308b` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198: columns() doc says the arrays are shared by reference) |
| `claude/p198-bal1-d` | `23f4a308b` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198: columns() doc says the arrays are shared by reference) |
| `claude/p198-bal2-a` | `7121634a0` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198 step 4: _value_in counts its tests in a local; the view) |
| `claude/p198-bal2-b` | `7121634a0` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198 step 4: _value_in counts its tests in a local; the view) |
| `claude/p198-bal2-c` | `7121634a0` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198 step 4: _value_in counts its tests in a local; the view) |
| `claude/p198-bal2-d` | `7121634a0` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198 step 4: _value_in counts its tests in a local; the view) |
| `claude/p198-base-2` | `688ef3243` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P26bl docs: balance decisions of 2026-11-10 (gate criterion ) |
| `claude/p198-base-b` | `688ef3243` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P26bl docs: balance decisions of 2026-11-10 (gate criterion ) |
| `claude/p198-base-c` | `688ef3243` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P26bl docs: balance decisions of 2026-11-10 (gate criterion ) |
| `claude/p198-fin-2` | `7121634a0` | 2026-11-10 | no PR and not in main; row P198 merged as #401 from another branch, so likely superseded: unsure (last commit: P198 step 4: _value_in counts its tests in a local; the view) |
| `claude/p198b-bal-1` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-10` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-11` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-12` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-13` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-14` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-15` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-16` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-17` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-18` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-19` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-2` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-20` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-21` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-22` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-3` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-4` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-5` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-6` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-7` | `7de1679be` | 2026-11-10 | no PR and not in main: unsure (last commit: P198b: five think slots on period 3 for the opponent AI) |
| `claude/p198b-bal-8` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-bal-9` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-exp-2` | `0b6084dee` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-exp-3` | `fad02dad6` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-exp-4` | `e4cbe5b62` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p198b-five-slots` | `29457471d` | 2026-11-11 | holds the P198b reference commit 68ae485 (no branch has it as its tip): ask which one is the reference |
| `claude/p250d-ai-wave-cohesion` | `971d79c59` | 2026-11-18 | no PR and not in main; row P250D merged as #553 from another branch, so likely superseded: unsure (last commit: P250d ai: a wave on the march halts at its centre when it st) |
| `claude/p250e-ai-allin-groups` | `024d75fa5` | 2026-11-18 | no PR and not in main: unsure (last commit: P250e ai: the wave suite owns the all-in join (group fields ) |
| `claude/p250e-grouped-waves` | `b75019df2` | 2026-11-23 | no PR and not in main: unsure (last commit: P250e tests: re-pin the three smoke seeds for the spend marg) |
| `claude/p265-board-unload` | `58a4daeb2` | 2026-11-14 | no PR and not in main; row P265 merged as #469 from another branch, so likely superseded: unsure (last commit: P265 review round 1: own-only Board and Unload taps, enemy a) |
| `claude/p265b-carry-view` | `c970576c0` | 2026-11-14 | no PR and not in main; row P265B merged as #470 from another branch, so likely superseded: unsure (last commit: P265b: restore the clearing redraw and its counter) |
| `claude/p26b-adr-0013-0014-wip` | `a8ceeba29` | 2026-10-12 | no PR and not in main; row P26B merged as #488 from another branch, so likely superseded: unsure (last commit: WIP backup: ADR 0013/0014 draft (not for review)) |
| `claude/p556-match-length` | `7682046e4` | 2026-11-23 | no PR and not in main; row P556 merged as #623 from another branch, so likely superseded: unsure (last commit: P556 tests: re-pin the level numbers and the three smoke see) |
| `claude/p601-style-proto` | `6be630038` | 2026-11-24 | no PR and not in main: unsure (last commit: P637 scene comparison: artgen SVG vs Figma vector vs Figma A) |
| `claude/p64-base` | `d37852aef` | 2026-10-22 | no PR and not in main; row P64 merged as #176 from another branch, so likely superseded: unsure (last commit: Merge commit '3f65d0fa75bf8e18a693cb96b8d6b53e05b9d0fb' into) |
| `claude/p653-prerender-prototype` | `5d2fa55d8` | 2026-11-26 | no PR and not in main: unsure (last commit: P653: pre-rendered 3D prototype (tank, 3x3 building, terrain) |
| `claude/p656c2b-curlew` | `63f61d88b` | 2026-11-30 | no PR and not in main; row P656C merged as #941 from another branch, so likely superseded: unsure (last commit: Merge branch 'claude/p656c2s-blocked' into claude/p656c2b-cu) |
| `claude/p656c2b-r2` | `4e59e0486` | 2026-11-30 | no PR and not in main; row P656C merged as #941 from another branch, so likely superseded: unsure (last commit: P656c2b round 4b: small outcrops on one-cell rock lines; doc) |
| `claude/p656h-edge-variants` | `f0418121c` | 2026-11-30 | no PR and not in main; row P656H merged as #902 from another branch, so likely superseded: unsure (last commit: P656h: Curlew Crags' side variants (after merging P656c2b)) |
| `claude/p688c-away-r3b` | `9f9ee95aa` | 2026-11-29 | no PR and not in main; row P688C merged as #868 from another branch, so likely superseded: unsure (last commit: P688c round 3b: no stub cheeks on the ramps that climb towar) |
| `claude/p709-mission-briefing` | `55ba1d31b` | 2026-12-01 | no PR and not in main: unsure (last commit: Merge remote-tracking branch 'origin/main' into claude/p709-) |
| `claude/p728-captives-v2` | `4a582c5f0` | 2026-11-29 | no PR and not in main; row P728 merged as #818 from another branch, so likely superseded: unsure (last commit: P728: captives v2 - both hands up, soft caps, a light band o) |
| `claude/p731-facet-2` | `c913c2638` | 2026-12-02 | head of open PR #1025 |
| `claude/p731-proof` | `9194b4b18` | 2026-12-02 | s12 P731 (lane working) |
| `claude/p742-lit-band` | `445595bfe` | 2026-11-29 | no PR and not in main; row P742 merged as #831 from another branch, so likely superseded: unsure (last commit: P742: lit-only relief band, dim state as a per-command colou) |
| `claude/p762-smoke-soot-dust` | `e5a3a1869` | 2026-12-01 | no PR and not in main; row P762 merged as #937 from another branch, so likely superseded: unsure (last commit: STYLE.md: P762's change log entry is v1.92 (v1.91 is P761's)) |
| `claude/p762b-proof` | `3d0520e51` | 2026-12-01 | proof shots, but no merged PR found for its row: unsure |
| `claude/p799-heavy-yard-shutter` | `cbb6fb1d8` | 2026-11-30 | no PR and not in main: unsure (last commit: P799 after main: door depth from the data once above 0, STYL) |
| `claude/p800-dock-view` | `915e72dcf` | 2026-11-30 | no PR and not in main; row P800 merged as #840 from another branch, so likely superseded: unsure (last commit: Merge remote-tracking branch 'origin/main' into claude/p800-) |
| `claude/p813-input-by-kind` | `b45301409` | 2026-11-30 | PR #863 is merged, but the branch moved after it (tip b45301409, PR head 26895753d): unsure |
| `claude/p813-input-by-kind-s11` | `3b29d99a5` | 2026-11-30 | no PR and not in main; row P813 merged as #863 from another branch, so likely superseded: unsure (last commit: P813: the harvest tap counts only the selected tankers' kind) |
| `claude/p816-brine-art` | `5548f3acc` | 2026-11-30 | no PR and not in main: unsure (last commit: P816: STYLE.md changelog v1.72 (after P754's v1.71)) |
| `claude/p816-brine-proof` | `40c75e0ab` | 2026-11-30 | proof shots, but no merged PR found for its row: unsure |
| `claude/p84-base` | `d0aa52413` | 2026-10-26 | no PR and not in main: unsure (last commit: P84 base: main 007a477 + ADR 0022 (#186) + P91b (#190)) |
| `claude/p84-buildings-view` | `817c90c23` | 2026-10-26 | no PR and not in main: unsure (last commit: P84 view: buildings on the map (oblique layers, atlas, fog a) |
| `claude/p888-flashes` | `879257ac9` | 2026-12-02 | head of open PR #1024 |
| `claude/p888-proof` | `ad122e86a` | 2026-12-02 | s11 P888 (lane working) |
| `claude/t125a-ridge-experiment` | `e56c71d43` | 2026-11-30 | kept on purpose (t125a ridge experiment) |
| `claude/unit-marker-shots` | `f518bf794` | 2026-11-29 | proof shots, but no merged PR found for its row: unsure |
| `claude/v2b-voice-design` | `ed19c4dee` | 2026-11-29 | no PR and not in main: unsure (last commit: V2b: wire the 16 lines into V1's line sets) |
| `claude/v2b-voice-lines` | `cc2354d3d` | 2026-11-29 | no PR and not in main: unsure (last commit: V2b: wire the 16 lines into V1's line sets) |
| `gh-pages` | `807803a2a` | 2026-12-02 | the web preview's publish branch |
| `main` | `c09bae288` | 2026-12-02 | the default branch |

## How to delete a group

On GitHub: Code, then Branches, then the bin icon on each row. Or, from a clone with a token that may delete branches:

```bash
# One branch:
git push origin --delete claude/example-branch
# A whole group, from its list:
xargs -n 20 git push origin --delete < docs/ops/branch-cleanup/safe.txt
```

Never delete `main`, `gh-pages` (the web preview) or anything in KEEP.
