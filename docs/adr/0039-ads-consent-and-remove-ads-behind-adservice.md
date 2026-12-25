# ADR 0039: Ads, consent and the Remove ads purchase behind `AdService`

**In short, for Michael:** every ad, the privacy form and the Remove ads purchase go through one
service, `AdService`. The game never waits for an ad: with no network, no consent or no ad to show,
it simply goes on. In tests, in the editor, in the web preview and in the dev APK the service fakes
the ads, so nothing real is ever requested there. Banners show only in the menus and at the foot of
the open pause menu (upright only). After a match, at most one full-screen ad, never in a new
player's first two matches and at most one per 4 minutes of play. You can watch an ad by choice for
double XP or for +500 credits in the next match. Remove ads removes banners and full-screen ads;
the by-choice offers stay.

Status: **accepted, 2026-11-15** (Michael: 1-7, 10, 11 A; "Ja, planen er godkendt"; accepted in
docs row P400b of `docs/plans/2026-11-15-phase-6.md`, together with ADR 0040). Proposed 2026-11-15
(architect, row P400, branch `claude/p400-phase6-plan`, base `main` at a2204d2). Fix 1 the same
day: the lead's docs lens and the Phase 5 session's acceptance of the interfaces (the plan's
"Interfaces with Phase 5", with `fake_auto_close`). **Answered by Michael on 2026-11-15** (in chat,
through the Phase 6 lead): all A, so the plan's questions 1-7, 10 and 11 are decided as written
below.

Status note (2026-11-15, P400b docs; acceptance): Michael approved the plan on 2026-11-15 ("Ja,
planen er godkendt") with every question answered A; P400 merged as #472. The dated notes listed
under "Amends" are placed: ADR 0025 §11, §12, §15 and §17, and the hud-v2 plan's withdrawal of
P127. The `admob-policy` and CLAUDE.md texts are now plan row **P400c**, still pending Michael's
yes to the text (he said "wait" on 2026-11-15); where "P400b" below names those texts, read P400c.
Until that yes the internal build keeps Google's test App ID. §9 gains a note on the App ID's
route (P410, Michael 2026-11-15). No decision text changed.

Status note (2026-11-17, P400d docs; P405/P405b/P435 findings): P405 (#516), P405b (#517) and
P435 (#518) merged. Dated notes with what the merged code confirms, and where it no longer matches
this text, are added under §1, §2, §3, §4, §5, §6, §9 and §10. No decision text changed.

Status note (2026-11-17, P400e docs; Michael's yes to the P400c texts): Michael said yes to the five
P400c draft texts on 2026-11-17 ("men ja", in chat, through the Phase 6 lead). The main lead applied
them word for word in row P400c, branch `claude/p400c-policy-texts` (f3dfd593). Where this ADR says
the `admob-policy` or CLAUDE.md texts are pending Michael's yes (the status note above, the "Amends"
list, §9's note), the yes is given: the internal build may carry the real App ID with Google's test
units once P414 sets it. No decision text changed.

Amends (dated notes in P400b, after acceptance; no accepted text is rewritten):
- `docs/plans/2026-11-01-hud-v2.md` row **P127** is absorbed by this plan: the band is row P430,
  the pause menu's foot P435, the menu banners are Phase 5's menus placing the band (§5), the
  "+500 starting credits" offer is P433. P127 itself is withdrawn.
- ADR 0025 §11's note of 2026-11-05 ("sideways ... and on short screens the menu scrolls: there it
  shows no banner until P127's row decides"): decided in §6 below.
- ADR 0025 §17's "no ad node in the battle scene": narrowed to "no ad node in the battle scene but
  the pause menu's `AdBannerBand`, which holds no banner while the menu is closed" (§6), and the
  scene-tree scan (`hud_walk.gd`) exempts the autoload node `/root/AdService` alone, which holds no
  banner child (P401).
- ADR 0025 §12's banner "only when Phase 6's `AdService` exists": it exists from P401 on; the start
  page keeps its 48 dp of air (§5).
- The `admob-policy` skill's pause-menu cell ("none until P127 decides") gets the plan's draft
  text, pending Michael's yes to the text (P400b).
- Michael chose 10 A (the real App ID in the internal-testing build), so CLAUDE.md's Monetization
  line "real IDs are injected only by the release workflow" and `admob-policy`'s "IDs and test
  mode" bullet change to the plan's draft texts, pending Michael's yes to the text (P400b). Until
  then the internal build uses Google's test App ID as well.

## Context
- `game/ads/` is empty; `game/meta/` holds only `HudPrefs.gd`. No ad, consent or billing code
  exists, and no plugin is vendored (`addons/` holds gdUnit4 only).
- A separate Phase 5 session builds the menus, `Progression` (rank, XP), `SaveService`, the boot
  flow, `MenuFlow` and `MatchSetup` (rows P501-P532 of `docs/plans/2026-11-15-phase-5.md`). On
  2026-11-15 the two sessions agreed a contract: Phase 5 calls one facade, `AdService`, places Phase
  6's banner band and hosts Phase 6's widgets in slots. This ADR builds on it; the plan's
  "Interfaces with Phase 5" holds it item by item, with the typed signatures.
- The repository holds no fact about the Poing Studios plugin (version, API names, how the AdMob
  App ID reaches the manifest, banner positions). `mobile-development/references/iap-and-ads.md`
  documents the first-party `GodotGooglePlayBilling` plugin (`BillingClient`, its signals and
  rules: acknowledge within 3 days, never grant `PENDING`). Each fact below that comes from
  neither is marked **to confirm** with the row that confirms it.
- The sim already takes per-player match setup outside Commands: `income_percent` (P173) is a
  setup array, set before tick 0, recorded in the `Replay` and covered by `defs_hash`.

## Decision

### 1. One facade, internal classes behind it
- **`AdService`** is an autoload (`res://game/ads/AdService.gd`, no `class_name`, the name
  CLAUDE.md gives). It is the only thing Phase 5 calls. Signals, methods, their types and the
  property `fake_auto_close` are exactly the contract's (plan, "Interfaces with Phase 5", item 1),
  including `take_start_credits_bonus() -> int`. P401 lands them first as a fake-mode stub, and its
  contract test pins them.
- **Internal** (Phase 6 only; Phase 5 never names them): `AdsSettingsDef` and
  `data/ads_settings.tres`; `AdCaps` (pure rules); `AdLedger` (counters and the pending start
  bonus); `AdBackend` with `FakeAdBackend` and `AdMobBackend`; `ConsentGate` with `FakeUmp` and
  `UmpPluginBackend`; `Purchases` with `FakeBilling` and `PlayBillingBackend`; `AdIds`.
- **Only `AdMobBackend` and `UmpPluginBackend` name Poing classes; only `PlayBillingBackend`
  names `BillingClient`.** A scan test enforces it, and that nothing in `game/sim`, `game/ai` or
  `game/core` names `AdService` or `game/ads`.
- Phase 6's widgets (the banner band, the rewarded offers, the Remove ads rows) may call internal
  methods (`rewarded_ready`, `show_rewarded`, `show_banner`, `hide_banner`, `price_text`). Phase 5
  calls none of them: its menus place the band, which shows its banner on `enter_tree` and hides
  it on `exit_tree`.

Note (2026-11-17, P400d docs; P405/P405b findings): neither backend names a Poing GDScript class.
`AdMobBackend` and `UmpPluginBackend` reach the plugin's native singletons (`PoingGodotAdMob...`,
by name) through an injectable lookup (`Engine.get_singleton` by default, fake objects in tests),
so they import unchanged in every build without the plugin. The plugin's native Android part is not
vendored: the facts in the notes under §2, §3 and §5 come from the vendored v5.1.0 GDScript
wrappers and mocks (`addons/admob`), and the device-only ones are marked.

Note (2026-11-17, P400d docs): the widgets' `price_text` above is `remove_ads_price_text` in code.
Note (2026-11-20, P400i docs, row P445): `remove_ads_price_text` became `remove_ads_store() ->
Dictionary {state, price}` (state UNKNOWN, AVAILABLE or UNAVAILABLE), so Settings can keep the
store rows' room while the store answers; the facade stays at 20 public methods.

### 2. Modes; gameplay never waits for an ad
- **AdMob mode** only when all hold: the OS is Android, not the editor, the plugin's singleton
  exists, and the build is the Play preset (feature tag `play`, ADR 0040 §1). Otherwise **fake
  mode**: editor, tests, web preview, desktop, and the dev and perf APKs (they ship no plugin).
- **Fake mode** is scriptable for tests (ready or not, filled or not, reward or cancel, error,
  never answers, never closes). It draws a placeholder banner of the real size, labelled "Test
  ad", and a full-screen "Test ad" with a Close button, so the flows can be tried on the phone
  preview.
- **`fake_auto_close`** (default true when `DisplayServer.get_name() == "headless"`, else false;
  tests may set it). P401's stub returns from every call at once, and so does fake mode with no
  fill. From P403, with `fake_auto_close` false, the placeholder full-screen ad is awaited until
  its Close, and the fake consent and purchase flows wait for their buttons; with it true they
  close at once, a fake rewarded ad grants or not per a fake setting, and
  `maybe_show_interstitial` and the offer flows return at once (gdUnit4).
- **Nothing waits for an ad that has not shown.** The timeouts cover only the wait before
  something shows: `consent_timeout_ms` the consent info update and the form's load,
  `fullscreen_timeout_ms` a full-screen ad until `ad_opened`. When one passes, the call returns
  false (consent: ads stay unrequested) and nothing shows later for that call. **Once the form or
  an ad has shown, the call waits for its dismissal or close**, with no timeout: the game never
  goes on under an ad. With no network, no consent or no fill the calls return false and show
  nothing. No spinner, ever: an offer whose ad is not loaded is hidden.
- SDK callbacks are handled on the main thread (deferred). Whether the plugin already emits there
  is **to confirm in P405**.

Note (2026-11-17, P400d docs; P405 findings, Poing godot-admob v5.1.0):
- Uids are per singleton (the interstitial and the rewarded singleton both count from 1), so
  `AdMobBackend` keys its state by (kind, uid) and ignores a callback whose uid is not the kind's
  current one.
- Every plugin signal is connected with `CONNECT_DEFERRED`, so the backends' signals fire on the
  main thread (the wrappers defer too). The thread question above is closed.
- The reward arrives only through `on_rewarded_ad_user_earned_reward`. Signals are relayed in
  arrival order, so a reward that arrives after the close is dropped, never granted.
- A shown ad cannot be cancelled: `cancel_show` does nothing; AdService pairs a late open
  (`FullscreenRun`).

### 3. Consent (UMP) before any request
- `ensure_consent() -> bool` updates the consent info, shows Google's form when UMP says it is
  required, waits for its dismissal, and returns UMP's "can request ads" (also emitted as
  `consent_finished`). `MobileAds` is initialised, and any ad is loaded, only when it is true.
  Every load asks the gate again.
- `is_privacy_options_required()` is UMP's answer; `show_privacy_options()` shows UMP's form and
  returns when it closes.
- Note 2026-11-19 (P421b): the plugin has no "shown" callback for the privacy options form. The
  deadline (`consent_timeout_ms`) applies only until the form has shown; the fake backend reports
  it, the real device uses a proxy: the first focus-out or pause after the hand-over (a native form
  covers the Godot activity). With no proxy by the deadline the run is cut, and a cut fails closed:
  nothing is announced, the cached "can request" value does not change, and the next resume or
  `ensure_consent` re-runs the info update and re-reads the status. **To confirm on device (P422).**
- UMP's form is expected to need the real AdMob App ID with a configured GDPR message (Google's
  sample App ID may not show it), which is why the internal build carries the real App ID
  (Michael's answer 10 A): **to confirm in P404/P405**.
- Debug builds set UMP's debug geography to EEA for registered test devices; the device hash
  comes from a local git-ignored file, never from the repository (**to confirm** the plugin's
  call in P404/P405).
- The game is not child-directed: Play's target audience is 13 and over (not the Families
  programme), and the maximum ad content rating in the AdMob console is T (answer 11 A).

Note (2026-11-17, P400d docs; P405/P405b findings):
- The plugin's consent status enum is UNKNOWN 0, NOT_REQUIRED 1, REQUIRED 2, OBTAINED 3, not the
  order of `ConsentBackend.Status`; `UmpPluginBackend` maps it. The plugin has no "can request
  ads" call, so it is derived: true for NOT_REQUIRED or OBTAINED.
- The Mobile Ads request configuration sets max ad content rating T, not child-directed and not
  under the age of consent, and its test device list is empty
  (`set_request_configuration(..., [])`). UMP's info update gets the same under-age answer
  (false), and sends `test_device_hashed_ids` only in a debug build that has
  `res://consent_test_device.cfg`.
- Offline: with no network the info update fails or times out (`consent_timeout_ms`) and no ad is
  requested for that session. There is no fallback to a stored consent (UMP's own pattern would
  use it). Revisit only with a device finding.
- The debug geography cannot be exercised on a device as written here and in P422: it needs a
  debug build (`ConsentFlow` drops it otherwise), `AdService.debug_geography_eea` set (only tests
  set it) and `res://consent_test_device.cfg`, which is debug-only and which no preset exports.
  No AdMob-mode build is a debug build: the only one is the `Android internal` AAB, exported with
  `--export-release`. Registering Michael's phone as an AdMob test device is his manual step M8,
  and it must be done before real units ship in Phase 7.

Note (2026-12-22, row 275): at the start of the app the form's show waits for the loading bar.
`AdService.consent_form_held` (set by `IntroPlayer`) is asked once a frame after the form has loaded,
and the form opens at its first "no", or when nobody holds it (an unset or freed holder). The info
update and the form load run at once and `consent_timeout_ms` covers them as before; the wait for the
bar is outside it. `ensure_consent` still always finishes, and no ad is requested before the answer.
This holds for the real UMP form and the fake alike, because the wait is in `ConsentGate`.

Note (2026-12-25, row 285; Michael: "Betingelser når man åbner appen førstegang er ufærdige, lav den
færdig"): the fake's form is a finished page in the menus' look (`ConsentFormScreen` in the
`FakeConsentForm` layer, a `MenuStack` of its own). It says what the ads pay for, what a yes and a no
mean, where to change the answer, and that it is the test version's form; yes and no have the same
size and look. It needs an answer, so Back closes only the privacy policy opened over it. The UMP path
is untouched: the Play build shows Google's form.

### 4. Caps and placements (`data/ads_settings.tres`)
| Field | Value (answer 2 A for the caps) | Rule |
| --- | --- | --- |
| `interstitial_free_matches` | 2 | none in a player's first 2 completed matches |
| `interstitial_min_play_s` | 240 | at least 4 minutes of play since the last one |
| `interstitial_per_match` | 1 | at most one per completed match |
| `fullscreen_timeout_ms`, `consent_timeout_ms` | 8000, 10000 | the longest wait before an ad or the form shows (§2) |
| `reward_xp_multiplier` | 2 | Double XP |
| `reward_start_credits`, `start_credits_bonus_max` | 500, 500 | one pending bonus, no stacking |
| `rewarded_offers_per_screen` | 1 | one offer per screen |
| `banner_gap_dp` | 16 | the least air between a banner and any control |
| `start_banner_gap_dp` | 48 | the start page's air round its banner (ADR 0025 §12) |
| `banner_reload_min_ms` | 30000 | a turn reloads at most this often |
| `remove_ads_product_id` | `remove_ads` | the Play product |

- **Play time** is the sim time of completed matches: `note_match_completed(play_seconds)` gets
  the finished match's sim ticks / the tick rate (an int) from `MenuFlow`. Pause, menus and
  loading do not count. A completed match is one that ended (win, loss, surrender); an exit
  mid-match is not.
- **An interstitial shows** only for placement `&"post_match"`, without Remove ads, with consent,
  after more than `interstitial_free_matches` completed matches, after `interstitial_min_play_s`
  of play since the last one, not twice for one completed match, and only if one is loaded. A
  shown one resets the play counter and records the match number.
- **Rewarded:** the offer names the exact reward, shows only when the ad is loaded, grants only in
  the SDK's reward callback, and the grant is saved before the close is handled (§7).
- **Banners:** main menu, map select, settings (Phase 5's menus place the band, §5) and the pause
  menu's foot (§6).
  `banner_height_dp()` is the adaptive anchored height whenever a banner may show (consent allows
  it, no Remove ads, a band is in the tree); otherwise 0. It changes, with `banner_changed`, on
  consent, entitlement, show, hide and a turn (the adaptive height follows the width), not on
  fill, so a late fill does not move the layout.

Note (2026-11-17, P400d docs; P405 findings): two points do not match the code. The table's
`banner_reload_min_ms` rule ("a turn reloads at most this often"): a turn remakes the banner
without that gap (§5's note). "Not on fill, so a late fill does not move the layout": the real
banner's height is 0 until it has loaded, and `banner_height_changed` fires on its load and on a
failed load (AdService then emits `banner_changed` when the height changed), so a late fill does
move the layout.

### 5. The banner band
- One scene, `AdBannerBand` (P430), serves every placement: Phase 5's menus and the pause foot
  place it in their bottom band and call nothing. It reserves `banner_height_dp()` plus the gap,
  shows its banner on `enter_tree`, hides it on `exit_tree` and lays out again on
  `banner_changed`.
- A banner sits in that bottom band of the safe rect, the full width, with at least
  `banner_gap_dp` (16) to any control above it, never beside, between or over controls; the start
  page uses `start_banner_gap_dp` (48, ADR 0025 §12). The band shows a small "Advertisement"
  caption above the banner in the theme's text colour, with no frame (answer 4 A).
- After a turn the banner is destroyed and loaded again at the new width (ADR 0015 §5's open
  point), at most once per `banner_reload_min_ms`; until then the band is empty.
- Whether Poing's banner takes a custom position or only screen top/bottom is **to confirm in
  P405**. If only the bottom, the band is at the screen's bottom and the safe-area inset lies
  under the banner, so menus reserve the inset plus the band.

Note (2026-11-17, P400d docs; P405 findings):
- `AdMobBackend` creates an anchored adaptive banner at the plugin's `AdPosition.BOTTOM` with no
  custom position (the plugin takes one; it is not used). Its height is 0 until the native load
  succeeds (`banner_height_changed`), and again after a failed load.
- After a turn a shown banner is destroyed and created again at the new width at once; a hidden
  one is remade at the next `show_banner`. The height is 0 until the new one loads.
  `banner_reload_min_ms` gates only the reload of a failed banner (which keeps its view) and, in
  AdService, rewarded retries, so "at most once per `banner_reload_min_ms`" above does not match
  the code for a turn.
- Remove ads and lost consent destroy the view (`destroy_banner`), not hide it. A full-screen ad
  whose load fails is destroyed natively, so no-fill retries do not leak.
- To confirm on the device (P410b's build or P422): whether a created view is visible before its
  first `show`, the size unit (dp assumed: the adaptive size call takes a width), whether BOTTOM is
  the screen's or the safe area's bottom, and whether the native side reuses a destroyed ad's uid
  (a late callback of the old ad would then match the new one).

Note (2026-11-17, P400g docs; P405c, #523): the native path now follows this section again. One
create gap covers every create, turns included: `AdMobBackend` makes no banner within
`banner_reload_min_ms` (30 s) of its last create. A create that must wait sets one timer for the
rest of the gap, and makes the banner then only if a band still asks for it; meanwhile the band is
empty (height 0). After a turn while a band asks for the banner, the old-width banner is destroyed
at once, so no banner of the wrong width stays up, and the new one comes at the end of the gap.
Callbacks of a destroyed banner's uid are ignored (unless the native side reuses the uid, still to
confirm in P410b). The accepted cost: after a quick menu round trip the band can stay empty for up
to 30 s. The P400d note above ("at most once per `banner_reload_min_ms` ... does not match the code
for a turn") is settled, and so is the first point of the §4 P400d note ("a turn remakes the banner
without that gap"); the §4 note's late-fill point stays true, and the device checks in the §5 P400d
note stay open (P410b, P422).

Note (2026-12-07, NS1; ADR 0066 accepted 2026-12-07, Michael's answer 2; the text above stays as
accepted): the start page's air becomes 16 dp, the same `banner_gap_dp` floor as every other menu.
From row NS10, `start_banner_gap_dp` in `data/ads_settings.tres` is 16, and the table's 48 above
and the "(48, ADR 0025 §12)" in this section read 16. NS10 checks it on a real phone for accidental
clicks (skill `admob-policy`).

### 6. The pause menu's foot (P127 decided)
- Upright, where the foot is free (below the Vibration chip, with 16 dp to it), the foot holds the
  band while the menu is open.
- **Sideways, and whenever the menu scrolls: no banner** (Michael's answer 5 A). Sideways
  the button column reaches the safe bottom, so a banner would sit beside controls.
- The banner is shown when the menu opens and **destroyed** when it closes. No banner object
  exists in battle while the menu is closed: a hidden banner still refreshes and costs network
  and CPU during play.

Note (2026-11-17, P400d docs; P435 findings): `PauseMenu` builds the band hidden (it then holds no
show) and, two frames later when the layout has settled, shows it only if
`AdBannerBand.preview_reserved_px()` fits under the content; otherwise it frees it. The preview
comes from `AdService.banner_height_preview_dp()`, which makes no request. Upright only; while a
confirm dialog is open the band is freed (placed again when the dialog closes); a resize or a turn
checks again. On close the band node is freed, but AdService then only hides the native banner
(`hide_banner`); it destroys it only on Remove ads or lost consent. So a hidden native view can
exist in battle, which "No banner object exists in battle" above does not allow.
In AdMob mode the first fit check is empty: `banner_height_preview_dp()` is 0 until the native
banner has loaded, so the band is shown and the request starts. The real fit check comes only
after the load (the band's `minimum_size_changed`), and it may then drop the band. This is a
finding for the new fix row **P405c**, which also destroys the native banner on the last release
and throttles turn reloads.

Note (2026-11-17, P400g docs; P405c, #523): settled. `AdService` destroys the native banner
(`destroy_banner`) when the last band releases it, at idle (so a band reparented within the frame
keeps it), not only on Remove ads or lost consent. So closing the pause menu leaves no native
banner object in battle, as this section says. `banner_height_preview_dp()` now answers from the
adaptive size before the load, so the pause foot's first fit check is real in AdMob mode too.

Note (2026-12-07, NS1; ADR 0066 accepted 2026-12-07, Michael's answer 6; the text and the notes
above stay as accepted and as dated): no menu scrolls at the floor any more (ADR 0066 §1), so
"whenever the menu scrolls" reads "wherever the band does not fit under the content". The P435 fit
check above is that rule. Sideways there is still no banner (answer 5 A stands). Upright, row NS20
brings the buttons to 48 dp (Resume 56) and puts [Restart | Surrender | Exit] in one row, so the
band fits in a skirmish at 360x640 dp. With a mission's checklist it does not fit on the smallest
phone, and the fit check leaves it out (ADR 0066 §8).

### 7. Rewards enter meta and the match only through Phase 5's paths
- **Where** (Michael's answer 1 A): Double XP on the result screen; "+500 credits next match" on
  map select only; no offer on the main menu or settings. One offer per screen.
- **Double XP:** in the reward callback the widget calls `Progression.apply_bonus(award_id,
  reward_xp_multiplier)`, which applies once per award and persists before it returns.
- **+500 starting credits:** in the reward callback `AdLedger` records one pending bonus (capped
  by `start_credits_bonus_max`) in the `ads` save section; the widget writes no `MatchSetup`, so a
  granted bonus survives an app kill before the match. At match start, Phase 5's setup path calls
  `AdService.take_start_credits_bonus()` (the bonus once, then 0) and writes it into
  `MatchSetup.bonus_starting_credits`. The sim applies it at load as setup data recorded in
  the replay, as `income_percent` is (P173). It is **never a Command** and never written into a
  live World: a "grant credits" Command would let any Command source mint credits, and it would be
  a cheat path for multiplayer. Computer players, the smoke and the harness never get it.

Note (2026-11-29, P700, ADR 0056 §16, Michael's answer 9 C): a new rewarded placement
`mission_retry`, "Retry with +500 credits", only on a lost mission's result and only on the
player's tap. Its grant is one pending `AdLedger` record for that mission (`reward_retry_credits`
500, at most `start_credits_bonus_max`), saved in the reward callback and taken by
`MenuFlow.start_mission` into `MatchSetup.bonus_starting_credits`; that try earns no third
star. Row P733.

### 8. Remove ads
- One non-consumable product (`remove_ads_product_id`) at **29 kr** (Michael's answer 3 A; set in
  Play Console, and the game shows Play's localised price text, never a literal). Purchase: query
  the product, launch, and on `PURCHASED` (never `PENDING`) acknowledge, record the entitlement,
  save, emit `entitlement_changed`. Banners are destroyed and interstitials stop; rewarded offers
  stay.
- `restore_purchases()` (the "Restore purchases" row) queries Play. Play's answer is the truth when
  it answers; offline, the cached entitlement stands; a successful query without the purchase clears
  the cache (a refund).
- The plugin is the first-party `GodotGooglePlayBilling` (API as in the reference above). Its
  release for Godot 4.7 and the Play Billing Library version it wraps against Play's minimum then
  are **to confirm in P411**.

### 9. Ad IDs
- `AdIds` holds Google's published test IDs as constants (to confirm against
  https://developers.google.com/admob/android/test-ads in P405). Real **ad unit** IDs come only
  from a git-ignored `res://ad_ids.cfg` that a workflow writes into the export (ADR 0040 §7); it
  holds unit IDs only. Without it, every build uses test units.
- The **App ID** is not read at run time: the SDK reads it from the manifest, so it must reach the
  manifest at build time (the plugin's export option or a manifest step: **to confirm in
  P410/P410b**; ADR 0040 §5).
- A guard test fails on any `ca-app-pub-` or `pub-` ID with 16 digits in a tracked file other
  than Google's test publisher `3940256099942544` or the placeholder `0000000000000000`.

Note (2026-11-15, P400b docs; P410, Michael 2026-11-15): the App ID's build-time path is the Poing
plugin's project setting `admob/general/android/app_id` (v5.1.0, pinned with two documented local
patches; ADR 0040's status note of 2026-11-15). Its default is Google's test App ID, so every build
without an override carries the test App ID. The plugin is enabled only for P410b's `--aab` run.
P414 sets the real one from `ADMOB_APP_ID_ANDROID` for the `Android internal` export only, never
in a tracked file (the guard above), and only after Michael's yes to the P400c text.

Note (2026-11-17, P400e docs): Michael gave that yes on 2026-11-17 (the status note at the top).

Note (2026-11-17, P400d docs; P405 findings, for P414): `res://ad_ids.cfg` is one `[units]`
section with the keys `banner`, `interstitial` and `rewarded`, unit IDs only; a key that does not
match `ca-app-pub-<16 digits>/<10 digits>` falls back to its test unit. It is git-ignored and read
only by a release build (a debug build always uses the test units). Finding: today no preset packs
it (every `include_filter` is the fonts' OFL path only), so the internal build carries Google's
test units. Packing it, and the `--real-ad-ids` check, belong to Phase 7 (ADR 0040 §4 and §7,
plan answer 10): internal builds carry the real App ID and only Google's test units. What P414
must do is let the real App ID through `scripts/ci/check-aab.sh`, whose App ID check and
other-publisher check both fail on it today. `res://consent_test_device.cfg` (`[consent]`
`test_device_hash`) is also git-ignored, debug-only and not exported (§3's note).

### 10. Save and audio
- Phase 6 keeps its state in Phase 5's `SaveService` section `ads`: `completed_matches`,
  `play_s_since_interstitial`, `last_interstitial_match`, `remove_ads` (the cache),
  `pending_start_credits`. UMP keeps its own storage. Until `SaveService` lands the ledger lives
  in memory (fake mode only).
- `ad_opened` and `ad_closed` wrap every full-screen ad; Phase 5's `AudioService` mutes on them.

Note (2026-11-17, P400d docs): stale in one point. "Until `SaveService` lands the ledger lives in
memory (fake mode only)" no longer holds: since P407 (#504) the ledger is the `ads` section of
`SaveService`, with the five keys above, read in AdService's `_ready` (the autoload follows
`SaveService`); the entitlement, a shown interstitial and a start-credits grant flush at once.
Consent is not saved. The audio line matches the code.

### 11. Proof (headless)
The facade's typed signatures and `fake_auto_close`; the caps table row by row; the reward only in
the callback and saved before close; an offer hidden while not loaded; no load before consent (a spy
backend); every awaitable returning at its timeout under a backend that never answers before
showing, and staying pending under one that shows and never closes; `PENDING` never granted,
acknowledge called, restore and refund; the band at the six sizes of ADR 0015 §6 with the gap,
collapse to 0 and the turn reload; the pause foot upright only and no banner object while closed;
the scans of §1 and §9; the start bonus's replay giving equal hashes (Phase 5's row, this ADR's
acceptance). Not headless: the real SDKs, the UMP form, billing and the Play upload, checked on
Michael's phone (plan P422).

### 12. AdMob alone
No mediation and no other ad network in Phase 6: AdMob alone first, measured with AdMob's
reports, then decided (`admob-policy`, "Store setup"; Michael's answer 7 A).

## Consequences
- Phase 5 codes against a stub from P401 on, so neither session waits for the other's internals.
- The debug and perf APKs never load the AdMob SDK: their numbers do not include its cost. The
  Play build does (plan, Risks).
- `data/ads_settings.tres` sits under `data/**`, which starts `balance.yml`; P412 adds a negation
  for that file.
- Mediation stays out until AdMob alone has been measured (§12).

## Alternatives considered
- **UI calling the plugin directly:** rejected; no fake mode, no caps in one place, untestable.
- **Starting credits by a Command at tick 0:** rejected (§7).
- **A separate `user://ads.cfg`:** rejected by the Phase 5 contract (one versioned save file).
- **A banner sideways under the pause card, or at the end of a scrolling menu:** options 5 B and
  5 C, not chosen (beside controls, or moving under the finger).
- **+500 also on the main menu, or Double XP alone:** options 1 B and 1 C, not chosen.
