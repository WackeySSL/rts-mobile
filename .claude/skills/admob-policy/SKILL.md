---
name: admob-policy
description: Ad placement, consent and ad-ID rules for rts-mobile (AdMob through the Poing Studios plugin) - where each ad format may appear, frequency caps, the rewarded flow, UMP consent, the Remove ads purchase and release-only ad IDs. Use whenever touching ads, consent, purchases, rewards, progression or menus, even for small UI changes on menu screens.
paths:
  - "game/ads/**"
  - "game/meta/**"
  - "game/ui/menus/**"
  - "game/ui/PauseMenu.gd"
---

# AdMob policy for rts-mobile

The game is free and funded by ads. Ads must never cost the player a battle or cost us the
AdMob account.

## Placement matrix
| Screen | Banner | Interstitial | Rewarded |
| --- | --- | --- | --- |
| Battle screen, but the open pause menu | Never | Never | Never |
| Pause menu (Michael, 2026-11-05) | Adaptive banner at its foot where the foot is free (upright), never within 16 dp of a control; shown only while the menu is open; none sideways, none where it does not fit under the content, and none during a tutorial lesson, where the coach card needs the menu's free room (ADR 0039 §6; Michael, 2026-11-17; ADR 0066 §8, Michael, 2026-12-07; Michael, 2026-12-08, row 113) | Never | Never |
| Match result | Never | After the player taps Continue, capped | Offer "Double XP" |
| Main menu, map select, settings | Adaptive banner at the bottom, at least 16 dp from any button. The main menu (start page) is the only menu that hosts one, with 16 dp of air (`start_banner_gap_dp`, 48 -> 16 in row NS10, which checks for accidental clicks on a real phone; ADR 0066 §8, Michael, 2026-12-07) | Never | Offer "+500 starting credits next match" |
| App start and loading | Never | Never | Never |

AdMob's own guidance rejects banners on gameplay screens where players tap continuously
(https://support.google.com/admob/answer/6275345). This game goes further: no ad on the battle
screen but this one banner. The pause menu is a menu the player opened, over a paused match: its
banner sits below the last control, never beside, between or over controls, goes when the menu
closes, and the Remove ads purchase removes it.

## Frequency caps (in `data/ads_settings.tres`)
- Interstitial: at most one per 4 minutes of play, none in a new player's first 2 matches,
  and at most one per completed match.
- Rewarded: whenever the player chooses, but at most one offer per screen.

## Rewarded flow
1. Show the offer with the exact reward.
2. Preload the ad. If it is not ready, hide the offer; never block the player with a spinner.
3. Grant the reward only in the SDK's reward callback.
4. Save the grant before resuming the game.

## Consent (EEA and UK)
- Show Google's UMP consent form at first launch; request ads only after consent info is updated.
  At app start it opens once the loading bar is full, never over a running bar (row 275).
- Settings shows "Privacy options" when UMP says it is required.
- The game is not child-directed. Set the maximum ad content rating in AdMob to match the
  game's age rating.

## IDs and test mode
- Debug builds, the editor, tests and the web preview use `AdService` fake mode or Google's
  official test ad units (see https://developers.google.com/admob/android/test-ads and the iOS
  equivalent). Never real IDs.
- Real IDs are only in the private release folder on Michael's Mac (ADR 0040). `build-play.sh` writes them into a temporary worktree and removes it. Never read that folder, never ask for its values, never commit an ID.
- An internal build has the real App ID and Google's test units. A release build has the real App ID and the real units (Michael, 2026-12-25).
- Never tap live ads on your own devices; register test devices.

## Remove ads purchase
- One non-consumable product that removes banners and interstitials. Rewarded offers stay,
  because the player chooses them.
- Settings has "Restore purchases" (required on iOS).

## Store setup
- `app-ads.txt` on the developer website listed in the stores must include this app's
  publisher ID.
- Start with AdMob alone and measure before adding mediation.
