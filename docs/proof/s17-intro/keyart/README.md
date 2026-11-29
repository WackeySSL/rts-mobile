# SP1 key-art variants (proof only; Michael picks one)

Splash and menu backdrop key art, decision 2 of ADR 0058. Made with Figma AI (ADR 0051) on
2026-11-29 in the Figma file "Treadline — store art and polish proposals"
(https://www.figma.com/design/QyyrwPHx9QtBFSNW5j0S3l). Model `gpt-image-2.5-flare`. A 2048x2048
square was requested; the model returned 1024x1024. No hand edits; each file is the frame's 1:1
export.

| File | Frame | Mood | Prompt (short) |
| --- | --- | --- | --- |
| `ka1-dusk.png` | node 22:2 | dusk: orange sky on the oil side, teal on the wind side | worn grassy highland at dusk, a gravel track across the middle; left: pumpjacks, gas tanks, flare stacks, small olive tracked vehicles with orange panels; right: white wind turbines, solar panels, small white and blue-grey tracked vehicles; both small, in the central third; large calm sky, dark foreground; no text, logos, flags, insignia or people |
| `ka2-night.png` | node 22:3 | night with light snow, a thin turquoise horizon (close to today's menu backdrop) | the same two outposts at the two ends of a long ridge, warm orange against cold cyan, dark sky and snowy foreground |
| `ka3-dawn.png` | node 22:4 | dawn with valley mist, mountains behind | the same two camps on a plateau with a pale dirt road, warm light left, cool light right, mist and dark rocks in front |

**Screening** (lane s17, 2026-11-29): generic pumpjacks, flare stacks, gas tanks, wind turbines,
solar fields and plain tracked vehicles. No insignia, flags, text, crystals, Tesla coils,
helicopters or any shape known from Command & Conquer, Red Alert or another game. The art-director
screens again in SP1 before anything is committed to `assets/`.

**Crop check** (rendered by `scenes/dev/splash_mockups.gd` with the plain bar of decision 1):
- `*-splash-wide.png`: landscape 1280x720 under Cover. Both sides are visible in all three.
- `*-splash-tall-cover.png`: portrait 720x1280 under Cover. **Both sides are cut off** in all
  three: the model spread the camps to the edges instead of the central third.
- `*-splash-tall-keepwidth.png`: portrait with the boot splash's **Keep Width** (stretch mode 2).
  Keep Width crops like Cover in landscape. In portrait it shows the whole width, with the splash
  colour above and below and the art's edges faded into it. Both sides stay visible. The night
  variant blends best.
- `contact-cover.png` and `contact-keepwidth.png` show all of them side by side.

Next step after Michael's pick: either Keep Width (no new generation), or one regeneration of the
chosen mood with the camps pulled into the centre for Cover. The title also moves up into the sky
band in SP2, so it no longer sits on the camps.
