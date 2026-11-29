# Intro test clip: the start frame and the recipe (proof only)

**Rule (Michael, 2026-11-29; ADR 0058):** ElevenLabs Image & Video inputs are AI-made images only
(Figma AI). No © AppCode ApS art is uploaded: no game stills, and no artgen or prerender output.
The game-render start frames that were here before (`v-start-*`) were removed for that reason.

## Start frame
- `intro-start-01-figma-1920.png`: **upload this one.** 1920x1080, a Lanczos upscale of the source
  (the only edit).
- `intro-start-01-figma-1536.png`: the source, 1536x864, exported 1:1.
- Made with Figma AI, model `gpt-image-2.5-flare`, on 2026-11-29. Figma file "Treadline — store art
  and polish proposals" (https://www.figma.com/design/QyyrwPHx9QtBFSNW5j0S3l), node 23:2.
- Prompt: "Wide 16:9 cinematic establishing shot at early dawn, seen from a high hillside: a broad
  worn highland plateau with a long pale dirt road running across it. On the left, a small oil and
  gas camp: pumpjacks, flare stacks with small orange flames, round white gas tanks, a few small
  olive armoured tracked vehicles with orange side panels parked by the road. On the right, a wind
  park: white wind turbines standing still, rows of solar panels with cool blue reflections, a few
  small white and blue-grey tracked vehicles. An empty stretch of plateau between the two camps. Low
  mist in the valleys, soft warm light on the left, cool light on the right, calm sky. Muted,
  painterly but realistic, high detail, steady composition with room for camera movement. No text,
  no logos, no flags, no insignia, no people."
- Screened (lane s17, 2026-11-29): generic pumpjacks, flare stacks, gas tanks, wind turbines, solar
  rows and plain tracked carriers. No insignia, flags, text or any shape known from Command &
  Conquer, Red Alert or another game.

## Michael's 2-minute recipe (ElevenLabs web app; a quality and price test, ships nothing)
1. elevenlabs.io: Image & Video, then Video.
2. Model **Veo 3.1** (not Fast). Duration **8 s**, aspect **16:9**, resolution **1080p**, sound
   **off**.
3. Start frame (first frame): upload `intro-start-01-figma-1920.png`.
4. Prompt: "Slow, steady cinematic camera push-in across the plateau at dawn. The flare flames
   flicker, thin smoke drifts, the wind turbines begin to turn slowly, mist moves through the valleys,
   and two small tracked vehicles roll along the dirt road toward each other. Keep the composition,
   colours, lighting and style of the image. No cuts."
5. Negative prompt: "text, letters, logos, flags, people, faces, explosions, fast camera, shaking,
   new buildings".
6. Note the credit cost shown before Generate, then generate, download the MP4, and send it with the
   cost to the lead. It goes in this folder as `intro-test-01.mp4`, with its provenance.

Veo stays "do not use" for anything that ships until Google's Veo output terms and Google Play's
preview-video policy are quoted in ADR 0058 (§8).
