# Play Console and ad setup checklist (M1-M12)

Steps only Michael can do, in order. Source: `docs/plans/2026-11-15-phase-6.md`. Never put secret values in
the repo, in GitHub or in chat: the upload key, its password and the AdMob IDs are only on Michael's Mac, in the private
folder that `scripts/release/setup-release-folder.sh` makes and in the Keychain (ADR 0040's note of 2026-12-25).

Decisions (Michael, 2026-11-15): target audience 13 and over (not Families); maximum ad content rating T;
Remove ads costs 29 kr; Play App Signing (Google holds the app key, Michael keeps the upload key and a backup).

- [x] **M1** Play developer account for AppCode ApS. Done (organisation account, Michael 2026-11-15). Check that the
  EU trader declaration is filled in.
- [ ] **M2** Create the app "Treadline: Offline RTS" (English, Game, Free, contains ads). Declarations: privacy policy
  URL (M10), ads, advertising ID use, target audience 13+, content rating questionnaire, Data safety
  (`data-safety.md`; to confirm whether it is needed before a closed or production track, Play exempts apps only on internal testing).
- [ ] **M3** On the Mac, in Terminal, once, after the deny rules are in `.claude/settings.json`:
  `bash scripts/mac/setup.sh`, then `bash scripts/release/setup-release-folder.sh`. It makes the private folder and the
  upload key, puts the key's password in the Keychain and asks for the AdMob IDs (have M8's App ID ready; the units may
  wait). Before M5, copy `upload-key.p12` to a place that is not the Mac, and keep the password in a password manager.
- [ ] **M4** Play App Signing: accept Google's app signing key at the first release.
- [ ] **M5** First upload by hand: `bash scripts/release/build-play.sh --channel internal` on the Mac (choose Allow, never
  Always Allow, when it asks for the key's password), then upload the bundle it names in Internal testing (locks
  `dk.appcode.rts`). Every later build is made and uploaded the same way.
- **M6** Falls away: no service account, because the uploads are by hand (ADR 0040's note of 2026-12-25).
- [ ] **M7** Internal testers list with Michael's Google account; opt in on the phone.
- [ ] **M8** AdMob: account (AppCode ApS, payments), the Android app (not listed yet), and its banner, interstitial and
  rewarded units. The App ID and the three unit IDs are typed into `setup-release-folder.sh` (M3; run it again for units
  that come later). An internal build takes the real App ID and Google's test units, a release build the real units. The
  phone as test device; Privacy & messaging: GDPR message (EEA, UK, Switzerland); maximum ad content rating T.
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
  `assets/CREDITS.md` row). Until then `bash scripts/ci/check-music-licence.sh` exits 1 and
  `build-play.sh --channel release` stops before it builds.
