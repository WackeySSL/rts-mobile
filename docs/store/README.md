# Store listing assets

Google Play listing files (ROADMAP Phase 7, "English store texts and screenshots in `docs/store/`").
This folder holds a `.gdignore`, so Godot never imports or exports these files.

| File | Size | Use | Source |
| --- | --- | --- | --- |
| `play_icon_512.png` | 512 x 512 | Play icon (Michael's choice A, 2026-11-09): the approved app icon `assets/art/svg/icon/app_icon.svg` | Figma "Treadline — store art and polish proposals", page "Play icon", frame A |
| `feature_graphic_1024x500.png` | 1024 x 500 | Play feature graphic (Michael's choice V1, 2026-11-09): the two bases face off, "Treadline", "Build. Harvest. Command." | Same Figma file, page "Feature graphic", frame V1 |

`privacy-policy.md` is the page for appcode.dk and the text the game shows (Settings, Account, Privacy policy).
Change it here, then copy it to `assets/legal/privacy-policy.md`; `tests/ui/menu/test_privacy_policy.gd` fails until
the two are equal. `scripts/ci/check-ad-release.sh` stops a Play release while the text holds a blank or does not name
Google Play Billing. The Remove ads purchase is not in the policy: add it in the PR that puts Play Billing in the build.

Credits: `assets/CREDITS.md`. Play's rules for these files: the icon is a full square with no rounded corners or
shadow baked in; the feature graphic has no device frames and no price, rank or "free" claims, with the title inside
the centre.
