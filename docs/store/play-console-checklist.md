# Play Console and ad setup checklist (M1-M12)

Steps only Michael can do, in order. Source: `docs/plans/2026-11-15-phase-6.md`. Never put secret values in
the repo or in chat; set them with `gh secret set NAME --env play-internal` (or `--env play-release` for the unit IDs); never as repository secrets.

Decisions (Michael, 2026-11-15): target audience 13 and over (not Families); maximum ad content rating T;
Remove ads costs 29 kr; Play App Signing (Google holds the app key, Michael keeps the upload key and a backup).

- [x] **M1** Play developer account for AppCode ApS. Done (organisation account, Michael 2026-11-15). Check that the
  EU trader declaration is filled in.
- [ ] **M2** Create the app "Treadline: Offline RTS" (English, Game, Free, contains ads). Declarations: privacy policy
  URL (M10), ads, advertising ID use, target audience 13+, content rating questionnaire, Data safety
  (`data-safety.md`; to confirm whether it is needed before a closed or production track, Play exempts apps only on internal testing).
- [ ] **M3** Make the upload key and set secrets in GitHub environment
  `play-internal` (deployment branch `main` only): `ANDROID_UPLOAD_KEYSTORE_BASE64`,
  `ANDROID_UPLOAD_KEYSTORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS` (value `upload`). Keep the keystore and a backup
  outside the repo.
  `keytool -genkeypair -v -keystore treadline-upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000`
  (store and key passwords should match; to confirm in P412).
- [ ] **M4** Play App Signing: accept Google's app signing key at the first release.
- [ ] **M5** First upload by hand: the AAB from the first `main` run, in Internal testing (locks `dk.appcode.rts`).
- [ ] **M6** Google Cloud project with the Google Play Android Developer API, a service account and JSON key ->
  secret `PLAY_SERVICE_ACCOUNT_JSON` (`play-internal`); invite the service account in Play Console with release
  rights to testing tracks.
- [ ] **M7** Internal testers list with Michael's Google account; opt in on the phone.
- [ ] **M8** AdMob: account (AppCode ApS, payments), the Android app (not listed yet); App ID -> secret
  `ADMOB_APP_ID_ANDROID` (`play-internal`; used only after Michael's yes to the P400c text, until then internal builds keep Google's test App ID, Decision 10); unit IDs -> `ADMOB_BANNER_ID_ANDROID`, `ADMOB_INTERSTITIAL_ID_ANDROID`,
  `ADMOB_REWARDED_ID_ANDROID` (environment `play-release`, may be set now); the phone as test device; Privacy &
  messaging: GDPR message (EEA, UK, Switzerland); maximum ad content rating T.
  (Note, 2026-11-17, P400e docs: Michael said yes to the P400c text on 2026-11-17 (row P400c, f3dfd593), so the internal build takes the real App ID
  from `ADMOB_APP_ID_ANDROID` once P414 lands.)
- [ ] **M9** Managed product `remove_ads` at 29 kr, after a build with `BILLING` is uploaded; license testing with
  Michael's account.
- [ ] **M10** First fill in what `privacy-policy.md` still holds in square brackets (the contact email, the date), and
  have its wording on consent, rights, email deletion and age read by someone who knows the law. Ask
  them about 13- and 14-year-olds: a child in Denmark can consent to the use of its data from the age of 15
  (databeskyttelsesloven § 6), so does "13 and over" with the consent form need anything more for them? (Michael knows
  this and chose 13 and over, 2026-12-25.) Then
  host `privacy-policy.md` on appcode.dk (Michael picks the URL, for example
  `https://appcode.dk/treadline/privacy`); put the URL in Play.
- [ ] **M11** Serve `https://appcode.dk/app-ads.txt` with the AdMob line (`app-ads.txt.md`); Play developer website
  `https://appcode.dk`; later link the app in AdMob once listed.
- [ ] **M12** Music release gate (ADR 0058 section 8 check 6). Before Play testing beyond the team, production, a web
  build shared beyond the team or the store promo: the ElevenLabs account is on a plan whose Music Terms cover company
  use (Scale), or ElevenLabs has confirmed in writing that the plan covers it. Then set each file's `music_licence` in
  `tools/elevenmusic/manifest.json` to `company-use` or `written-confirmation` (and the gate text in its
  `assets/CREDITS.md` row). Until then `bash scripts/ci/check-music-licence.sh` exits 1 and every release workflow
  stops before it exports.
