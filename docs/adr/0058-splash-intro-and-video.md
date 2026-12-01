# ADR 0058: Splash, intro and video (AI video and a narrator from ElevenLabs)

**In short, for Michael:**
- **The splash** becomes a full-size picture made with Figma's AI, with both sides and the
  Treadline between them. It drifts slowly while a normal loading bar fills, with no tank. The same
  picture is the main menu's backdrop, so the splash flows straight into the menu.
- **The intro** is a short film of about 35 s on the first launch. Its shots are made by ElevenLabs
  Image & Video from start pictures that Figma's AI makes (none of our own game art is uploaded). It
  has no speaker: music (made with ElevenLabs Music) and short on-screen text carry it, and the game
  draws the title at the end. The narrator is only in the 45 s store video. You can skip it, and watch it again from
  Settings.
- **The store video** is mostly real gameplay, with a few short cinematic AI shots.
- **Every AI clip and every narrator line** is checked against other games and films, gets its own
  row in `assets/CREDITS.md` marked AI-made, and is heard or seen by you before it is kept.
- **Rules from Google** (quoted in §8): at least 80 % of the store video is real gameplay, and the
  gameplay starts within its first 10 s. AI clips are always marked AI-made.
- **How the clips are made:**
  - ElevenLabs' video API needs the Pro plan. You stay on Creator and make the clips yourself in
    the web app, where the cost shows before you generate.

Status: **accepted, 2026-11-29**. Michael's decisions (relayed by the lead at about 19:10Z, 19:20Z
and 19:30Z) are below. §8 lists the checks before the first AI generation; checks 1 to 4 are closed, and check 5 (the EEA/UK terms) is open. Written
by lane s17 on branch `claude/s17-intro-video-plan` (base `main` at 8a824744). Plan:
`docs/plans/2026-11-29-intro-and-video.md` (rows C0, SP1-SP3, C1, I1-I5, V1-V5).

Amends by dated notes (the accepted texts stay):
- **ADR 0057 §1 (scope: unit acknowledgements only).** ElevenLabs may also make (i) a narrator voice
  for the intro and (ii) Image & Video output for the intro and the promo videos, under §4 to §6
  here.
- **ADR 0043 §1 and §2 (the splash and the intro).** The boot splash becomes the key art under the
  Cover stretch. IntroPlayer shows the same picture with a drift, a flare flicker and a plain bar,
  and the icon-layer tank intro retires (§2 here). **§4 (back):** a row for the intro film (back
  skips it).
- **ADR 0052 §3 (the menu backdrop).** The splash key art becomes the menu backdrop (§2 here).
- **ADR 0051 (Figma AI art)** is the pattern and is not changed. The key art is made under it.
- **ADR 0056 §15 (missions: text only)** is not changed. The narrator is not a commander.
- **CLAUDE.md, Legal:** a new sentence (this PR).

## Michael's decisions (2026-11-29)
1. **Splash: C, the hybrid, with a normal loading bar and no tank.** "C: Hybrid, men loading bare
   skal være en normal loading bar, ingen tank" (C, hybrid, but the loading bar must be a normal
   loading bar, no tank).
2. **Splash picture:** a new Figma AI key art, with three variants to pick from; Michael picked
   **dawn** (ka3, 20:15Z), then at 20:45Z **B: ka3b-dawn-centred** (Figma node 24:2), the dawn mood
   with the camps toward the centre, under **Cover**. The title moves up into the sky band. The same
   picture
   becomes the main menu backdrop.
3. **Intro: A, an animated sequence**, made with ElevenLabs Image & Video ("Ja, prøv
   ElevenLabs-video", yes, try ElevenLabs video). Figma AI is the fallback. It plays on the first
   launch only, with Skip, and can be replayed.
4. **A narrator voice**, with captions.
5. **Promo:** one 45 s promo and three vertical shorts. "Reklamevideo må godt være en blanding af
   spillet og noget mere virkeligt" (the promo video may mix the game with something more real).
   Mostly real gameplay, clearly cinematic AI shots, nothing misrepresented. Our own music and the
   wordmark unmodified. Michael uploads them to YouTube himself.
6. **Where the AI video is made (19:40Z):** in ElevenLabs' web app on the Creator plan, by Michael,
   who reads the cost before each generation. No Pro plan and no API video calls.
7. **Uploads (19:40Z):** "ElevenLabs Image & Video inputs are AI-made images only (Figma AI); no ©
   AppCode art is uploaded." Michael accepts Terms §4(d) for AI-made inputs only. Narrator text stays
   allowed as input, under the same terms as the voices. Veo stayed "do not use" for anything that
   ships until Google's texts were quoted (§8, closed the same evening). His
   web test only checks quality and price.
8. **No narrator in the game (20:45Z).** Michael does not want a speaker over the intro. The narrator
   belongs only in the 45 s promo video. The in-game intro gets music plus short on-screen text, with
   no voice. The 5 approved lines become the promo's voice-over, and the intro's on-screen text where
   they fit. The voice pick (v1, v2 or v3) waits until the promo is made, and no voice is saved yet.
9. **Music from ElevenLabs Music (20:45Z):** one driving track that plays under the intro and flows
   seamlessly into the main menu. It replaces `menu.ogg` in a later row, through MusicDeck. See §9.
10. **No AI video in the game (2026-11-29, after his web test clip):** "det er fint, men jeg syntes
    det fylder for meget" (it is fine, but I think it takes up too much), meaning the size in the
    app and the credits.
    - The intro becomes still pictures with pan and zoom (Ken Burns) under v1 (§3).
    - The pictures are the ones we have where they fit, plus Figma AI pictures. There are no new
      ElevenLabs Image & Video generations.
    - AI video stays **only as an option for the store promo** (at most 9 s of the 45 s, §6), and
      any spend on it waits for Michael's go on the credits.

## Context
- ADR 0043 gives the boot: Godot's static boot splash (one PNG), then IntroPlayer, which animates
  while the menu loads (at least 0.6 s, at most 3 s) and opens out into the menu. On Android 12+,
  the system splash (the launcher icon) comes first.
- Godot 4.7.2's `application/boot_splash/stretch_mode` offers "Disabled, Keep, Keep Width, Keep
  Height, Cover, Ignore", and the image must be `*.png`. Both were read from the engine's project
  settings on 2026-11-29.
- ADR 0057 allows ElevenLabs only for unit acknowledgements, with a paid plan, premade or Voice
  Design voices, original screened lines, AI-made CREDITS rows, and Michael's ear on every line. The
  key lives only in the environment's network secrets.
- **The account** (checked 2026-11-29 through `GET /v1/user/subscription`; the key was never read
  or printed): tier `creator`, status `active`.
- **ElevenLabs' API for Image & Video** (`https://api.elevenlabs.io/openapi.json`, 2026-11-29):
  - `POST /v1/flows/video`, "Start a video generation with the selected model". Its `model_id` is
    one of `veo-3.1-generate-001`, `veo-3.1-fast-generate-001`, the `bytedance-seedance-v2*` models
    and `creatify-aurora*`. There is no Kling model.
  - A Veo request takes `prompt`, `negative_prompt`, `seed`, `duration_secs` (4, 6 or 8),
    `aspect_ratio` (16:9 or 9:16), `resolution` (720p, 1080p or 4K), `generate_audio` and
    `start_frame` (an image as the first frame, inline base64 up to 25 MB, or an uploaded asset).
  - The result comes back by polling `GET /v1/flows/video/{generation_id}`; a completed generation
    gives a signed `content_url` that expires "about an hour" later.
  - On this account, `GET /v1/flows/video` answers **HTTP 402**: "This endpoint requires a Pro plan
    or above." ElevenLabs' pricing FAQ says the same: "API use needs Pro or above."
  - The API has no cost estimate. The pricing FAQ: "Cost varies by model, resolution, and length
    and is shown before you generate", which is in the web app.

## ElevenLabs' terms, quoted (fetched 2026-11-29)
From https://elevenlabs.io/terms-of-use ("ElevenLabs Terms of Service (Non-EEA)", last updated
09 October 2026):
- §1(c): "if you access or use our Services through a paid subscription plan (such a user, a “Paid
  User”), you may use the Services for commercial purposes", "but in either case, your access and
  use of the Services and any Output must still comply with the Prohibited Use Policy."
- §4(c)(ii): "Except as expressly set forth herein, as between you and ElevenLabs, you retain all
  rights in and to your Output."
- §4(d): "You hereby grant to ElevenLabs a license to use, reproduce, modify, adapt, publish,
  translate, create derivative works from," ... "to improve the Services, and to develop new
  services and products." The licence is "perpetual and irrevocable (which means this license
  cannot be withdrawn)," and "sub-licensable, through multiple tiers".
- §10: "Two different parties may receive the same or similar Output after submitting their
  respective Inputs."

From https://elevenlabs.io/creative-terms ("ElevenCreative Terms", last updated 09 October 2026):
- §1.3: "Certain ElevenCreative offerings, including Studio and Image & Video, are powered in whole
  or in part by third-party AI model providers".
- §1.3: "Where an AI Model Provider publishes its own terms or policies for its models or the
  resulting Output", "they apply to your use, and you are responsible for reviewing and complying
  with them."
- §1.3: "ElevenLabs’ indemnity for third-party intellectual property infringement does not extend
  to" "any AI Model Provider or its models, to Output generated using them".
- §3: "Rights in Output remain subject to the Underlying ElevenLabs Agreement" and "any applicable
  plan, Exhibit, or component or model terms under that agreement."

From https://elevenlabs.io/pricing and the Image & Video docs:
- "Image & Video is included from Starter upward and uses shared credits."
- "Video generation requires a paid plan."
- "Kling 3.0 is not available in the United States."
- "For API requests, ByteDance models are disabled by default and require explicit approval before
  use."

**Not found** on the pages read: any watermark statement for Image & Video output, and any
provider's own terms (Veo, Kling, Seedance). The EEA/UK version of the terms
(https://elevenlabs.io/terms-of-use-eu), which may apply to a Danish company, was not read.

**What this means:**
- Commercial use is allowed on the paid plan.
- The output is ours as between us and ElevenLabs, with no copyright claimed by AppCode ApS.
- **Each model's provider terms apply on top**, and ElevenLabs does not indemnify provider output.
  So a model is used only once its provider's output terms are quoted here (§8).
- ElevenLabs holds a broad licence to what we upload and generate. Michael accepts it for AI-made
  inputs only (§4).

## Decision
### 1. Scope
ElevenLabs may make, under ADR 0057 and the rules below:
- unit acknowledgements (ADR 0057, unchanged);
- **the promo narrator** (not in the game, decision 8): one Voice Design voice and the 5 lines;
- **the intro and menu music** (decision 9): ElevenLabs Music under §9;
- ~~Image & Video output for the intro~~ (withdrawn by decision 10: the intro uses stills);
- **Image & Video output for the promo and the shorts:** short cinematic shots under §6, only on
  Michael's go for their credits (decision 10).
Nothing else is generated by ElevenLabs: no sound effects, no commander voices, no in-game
narration, no in-match video.

Note, 2026-11-30 (ADR 0057 Amendment 1, Michael's decision of that day): commander event lines
are allowed after all, spoken in each faction's existing unit voice. "No commander voices" above
no longer holds for them; the rest of this list stands (no sound effects, no in-game narration,
no in-match video).

### 2. The splash (amends ADR 0043 §1 and §2, ADR 0052 §3)
- **Key art:**
  - a Figma AI picture (ADR 0051 rules) on a square source, with both sides and the Treadline
    between them, composed so the subject, the title, the bar and the wordmark sit in the centre
    square every phone aspect keeps under Cover;
  - Michael picked B, `ka3b-dawn-centred` (Figma node 24:2), and its CREDITS row names that node;
  - it is the boot splash (`boot_splash.png`, 1,280 px, `stretch_mode` 4 Cover) and the main menu's
    backdrop;
  - the title sits in the sky band, above the camps.
- **IntroPlayer:**
  - It shows the same picture with the same Cover maths, so the first frame equals the boot splash.
  - It adds a drift of about 2 % over the load, a flare flicker, and a **plain loading bar** that
    fills with `progress()`.
  - It ends with the open-out into the menu over the same picture.
  - Timing, skip and `min_ms`/`max_ms` stay as in ADR 0043.
  - With Reduced effects, nothing moves.
- **The icon-layer tank intro retires.** The icon itself stays as the launcher icon.
- **Approved (Michael, 2026-11-30):**
  - The splash look (row SP2a), from `contact-first-frames.png` and `boot_splash_keyart.png` on
    `claude/s17-intro-proof` @ 4a7c14fa.
  - The title, the wordmark and the empty bar track are baked into the PNG, so the engine's splash
    and IntroPlayer v2's first frame are one picture.

### 3. The intro: stills with pan and zoom (decision 10; the AI-film text below is superseded)
- **No AI video in the game** (Michael, 2026-11-29, decision 10). The intro is about five still
  pictures with a slow pan and zoom (Ken Burns), drawn by the engine, under the intro section of
  the menu track (v1, §9), with short on-screen text drawn by the game from the approved lines.
  There is no voice (decision 8).
- **The pictures:**
  - those we have where they fit: the dawn key art (`keyart_dawn.png`) and the splash;
  - new Figma AI pictures (ADR 0051 rules, a CREDITS row each, screened), such as the 16:9 dawn
    plateau already made as `intro-start-01` (node 23:2);
  - no ElevenLabs Image & Video generations.
- **Cost:** about 1 to 2 MB of WebP-imported pictures instead of 7 to 9 MB of Theora, and no
  video decoding.
- **Motion:** each picture holds 5 to 7 s, pans or zooms by a few per cent and cross-fades into the
  next. With Reduced effects the pictures are still and cut.
- **Rules (unchanged):**
  - it plays on the first launch, over the ready main menu, and never before it;
  - Skip and back skip it;
  - the `intro_seen` flag records it;
  - an Intro entry in Settings (and in the Missions header) replays it;
  - no ads.
- **No text in any AI picture:** the title, the on-screen text and the emblems are drawn by the
  game.

### 4. Safeguards for every ElevenLabs Image & Video file and every narrator line
- **A paid plan.** The plan guard checks `tier` and `status` before any generation, as
  `gen-voices` does.
- **Prompts:**
  - original, describing motion and scenery only;
  - **no prompt names another game, studio, film, faction, unit, brand, real person or real
    place**;
  - a negative prompt excludes text, logos and faces.
- **Inputs: AI-made images only.** "ElevenLabs Image & Video inputs are AI-made images only (Figma
  AI); no © AppCode art is uploaded" (Michael, 2026-11-29). So no game stills, no artgen or
  prerender output, no brand files. Each start frame is a Figma AI picture under ADR 0051, with its
  own CREDITS row and screen. Michael accepts Terms §4(d) for such inputs only. Narrator text stays
  allowed as input, under the same terms as the unit voices.
- **Where the clips are made:** in ElevenLabs' web app, by Michael, on his Creator plan. He reads
  the cost there before each generation (Michael, 2026-11-29). There are no API video calls and no
  `tools/videogen/`.
- **Screening:** every clip and every line is screened against other games and films (C&C, Red
  Alert and other RTS games first) before it is kept, by the art-director for pictures and by the
  lead for lines. A clip with a resemblance is discarded, not edited.
- **Michael approves every clip and every narrator line** before it is committed.
- **CREDITS:** one `assets/CREDITS.md` row per file, giving:
  - the service and model (for example "ElevenLabs Image & Video, Veo 3.1");
  - the prompt and negative prompt, the input image path, the seed, the duration and resolution;
  - the date and the credits used;
  - the hand edits (cut, trim, encode);
  - the screening note;
  - the marking **"AI-made with ElevenLabs (paid plan, commercial licence), no copyright claimed by
    AppCode ApS"**.
  Such files are outside ADR 0046's "all rights reserved", as in ADR 0051 and ADR 0057.
- **Promo and shorts files** are not committed; their rows go in `docs/store/video.md`.
- **Transparency:** the Licences screen says the intro's video and narration and the unit voices
  are AI-generated.
- **Secrets:** the key stays in the environment's network secrets; video is made in the web app, so
  no tool of ours calls the video API.

### 5. The narrator (promo video only, decision 8)
- One voice made with ElevenLabs Voice Design from a text description: a neutral English accent
  that places it in no region, calm and measured, not a trailer voice.
- Never a Voice Library voice, a clone, or a sound-alike of an actor, a real person or a game's
  narrator.
- Michael picks from the Voice Design previews.
- Five lines, **approved by Michael on 2026-11-29 (20:15Z) and locked**; any change needs his yes:
  1. "High above the valleys runs the Treadline: a worn strip of highland, and under it, the deep
     fields."
  2. "Ironward came for the oil and the gas. Their old wells are running dry, and the deep fields
     are all they have left."
  3. "Facet came with the wind and the sun. Their turbines turn on every ridge, and the grid lives
     on them."
  4. "Now the turbines stand still, the drills come closer, and neither side will turn back."
  5. "Oil and gas against wind and sun. Choose your side."
  Michael hears each generated line before it is kept.
- The captions are the same text. In the game the lines are on-screen text only, never spoken.

### 6. The promo and the shorts: the Play policy guard (from Google's text, §8)
- **At least 80 % of each video's runtime is real gameplay** captured from the game. Captions and
  titles drawn over gameplay still count as gameplay. Logos, the end card and AI shots together are
  at most 20 %; in the 45 s promo that is at most 9 s.
- **Real gameplay starts within the first 10 s.** The wordmark lasts 1 s, then gameplay. An AI
  shot is never the opening; AI shots only support gameplay between gameplay cuts.
- **No AI shot shows a feature, unit, building or scene that is not in the game.** The AI shots look
  clearly cinematic, never like gameplay.
- **No graphic violence** in any shot.
- **Captions** in every video.
- **YouTube:** ads off, public or unlisted (never private), not age-restricted, embeddable.
- **Provenance:** every AI clip has a provenance row marked AI-made: the Figma AI start frame plus
  the ElevenLabs and Veo motion. Nothing in the listing, the video or its description claims it was
  made by hand (Google's Generative AI Prohibited Use Policy, below).
- **The three vertical shorts** follow the same rules: at least 80 % gameplay, gameplay from the
  first second, at most 2 s of AI per short.

### 7. CLAUDE.md
A new Legal sentence, after the ElevenLabs voice bullet:
"ElevenLabs Image & Video output (intro clips, promo shots) and an ElevenLabs Voice Design narrator
for the intro may ship under ADR 0058:
- the same safeguards as the voice lines (paid plan, AI-made Figma inputs only and never © AppCode
  art, no prompt naming a game,
  studio, film, faction, unit or brand, screening, Michael approves every clip and line, a CREDITS
  row per file marked AI-made with no copyright claimed);
- a model is used only once its provider's output terms are quoted in ADR 0058;
- promo videos stay mostly real gameplay."

### 8. Checks before the first AI generation (1-4 and 6 closed 2026-11-29, 6 with a release gate; 5 open)
1. **Closed (2026-11-29): the Veo output terms.**
   - **Lead's reading, not a quote.** The Gemini API terms (ai.google.dev/gemini-api/terms) bind
     Gemini API customers. We are not one: we use Veo through ElevenLabs. (That page redirects to
     aistudio.google.com, which this network blocks, so it is not read.) What governs our use is:
     - ElevenLabs' Creative Terms §1.3 (quoted above): provider terms "apply to your use", and
       ElevenLabs gives no IP indemnity for provider output;
     - Google's Generative AI Prohibited Use Policy, which is the provider policy published for its
       models' output.
   - **Quoted:** Google, "Generative AI Prohibited Use Policy", last modified December 17, 2024
     (https://policies.google.com/terms/generative-ai/use-policy, fetched by the lead on
     2026-11-29): "Do not engage in misinformation, misrepresentation, or misleading activities.
     This includes: … Misrepresenting the provenance of generated content by claiming it was created
     solely by a human, in order to deceive." It also has the usual categories: no illegal content,
     no IP or privacy violations, no incitement to violence, no sexual content.
   - **Result:** Veo 3.1 may be used under §4 and §6. Every AI clip is marked AI-made and is never
     presented as hand-made.
   - **Other models:** Kling is not in the API and not available in the United States
     (ElevenLabs' docs). Seedance needs ElevenLabs' approval for API use. Neither is used without a
     new note here.
2. **Closed (2026-11-29): Google Play's preview-video and metadata policy.** Fetched by the lead on
   2026-11-29; quoted verbatim.
   - Play Console Help, "Add preview assets to showcase your app"
     (https://support.google.com/googleplay/android-developer/answer/9866151), Preview video.
     Requirements:
     - "Disable ads for your video to be shown on Google Play."
     - "Set your video's privacy setting to public or unlisted. Do not set it to private."
     - "Do not use an age-restricted video."
     - "Make sure that your video is embeddable on Google Play."
   - Same page, "Highly recommended":
     - "Show the actual in-app or in-game experience, focusing on the core features and content as
       early as possible within the first 10 seconds of the video."
     - "Aim for at least 80% of the video to be representative of the user experience."
     - "Limit title screens, logos, cutscenes, or other pre-rendered or promotional content."
     - "When using pre-rendered footage, cutscenes and graphical assets should be accessory to and
       supportive of the actual in-game experience."
     - "Your preview video may autoplay inline with muted audio up to 30 seconds"
     - "Use captions for preview videos"
   - Same page, for screenshots: "Use captured footage of the app or game itself."
   - Play Policy, "Metadata" (https://support.google.com/googleplay/android-developer/answer/9898842):
     - "We don't allow apps with misleading, improperly formatted, non-descriptive, irrelevant,
       excessive, or inappropriate metadata, including but not limited to the app's description,
       developer name, title, icon, screenshots, and promotional images."
     - Key Considerations, Do: "Provide screenshots and videos that reflect your app's actual
       experience."
     - Key Considerations, Don't: "Graphic violence prominently depicted in app icons, promotional
       images, or videos."
   - §6 applies these. The text is stricter than the earlier 70 % guard, so the text wins: 80 %
     gameplay, and gameplay in the first 10 s.
3. ~~The plan question~~ **Decided (Michael, 2026-11-29):** Creator; Michael makes the clips in the
   web app from our stills and prompts, and sees the cost before each one).
4. ~~§4(d) licence~~ **Decided (Michael, 2026-11-29):** accepted for AI-made inputs only (§4); no
   © AppCode art is uploaded.
5. **The EEA/UK version of ElevenLabs' terms** is read, since AppCode ApS is Danish.
6. **Closed for development, with a release gate (2026-11-29):** music plan eligibility (§9,
   point 1).
   - Michael, 20:50Z: "lige nu er spillet kun til individual use så det er okay" (right now the game
     is for individual use only, so it's okay).
   - **Decision: "development use under Creator, Michael 2026-11-29".**
   - **HARD RELEASE GATE.** Before any public or commercial distribution of a build or a video that
     contains ElevenLabs Music output, one of these must be true:
     - the account is on a plan whose Music Terms cover company use (Scale, for "entities or
       organizations with fewer than 10 employees", Exhibit A); or
     - ElevenLabs has confirmed in writing that the current plan covers it.
   - Public or commercial distribution means: Play open or closed testing beyond the team,
     production, the web build shared beyond the team, or the store promo video and shorts.
   - **Indie Game watch:** the use also stays within the Indie Game condition (game revenue under
     $500,000 since first release, studio revenue under $1,000,000 a year). Above it, Enterprise
     within 60 days (§4.7), or the music is replaced.
   - **Enforcement:**
     - every music file's CREDITS row carries the gate (§9);
     - the music manifest carries `music_licence: creator-dev` until the gate is met;
     - row R1 adds the release checklist item, and a release-workflow check refuses a build whose
       manifest still says `creator-dev`.

### 9. Music from ElevenLabs Music (decision 9, 2026-11-29 20:45Z)
**The brief:**
- one driving track with energy: heavy industrial and electronic rock, hard punchy drums, a
  distorted synth bass, a mid-tempo march feel at about 120 to 135 BPM, a menacing military mood;
- an intro section under the intro film that flows seamlessly into a loopable section for the main
  menu (one track with sections, or two tracks with a crossfade);
- it replaces `menu.ogg` in a later row (M2, through MusicDeck).

**Never an imitation.** Michael's reference was another game's music. We do not imitate any
game's, composer's or artist's music. The prompts name no game, studio, composer, track, album,
label or artist, only genre, tempo, instruments and mood. Every result is screened for resemblance
before it is used, and a track that resembles a known piece is discarded.

**ElevenLabs' Music Terms, quoted** (https://elevenlabs.io/music-terms, "Last updated: 09 October
2026", fetched 2026-11-29). Exhibit A, "Music Commercial Rights", columns Free / Starter / Creator /
Pro / Scale / Business / Enterprise Lite / Enterprise:
- **Eligibility:** Free, Starter, Creator and Pro are "For Individual Use Only". Scale is
  "Individuals, or entities or organizations with fewer than 10 employees". Business is "...fewer
  than 50 employees".
- **Media Rights:** on every self-serve tier, "All online and offline commercial use permitted,
  except film, TV, radio, and Studio Games". Only Enterprise has "All online and offline commercial
  use permitted".
- **Attribution:** Free is "Required (denote Eleven Music when distributing)". Every paid tier is
  "No Attribution Required".
- **API Access:** "Yes" on every paid tier.
- **High-Quality Downloads:** "No" up to Creator.
- **Monthly limits:** Creator 62 minutes of generation and 250 minutes of downloads.
- §2.2: "you retain any and all rights in and to your Input and Output".
- §4.1: "You may use Output in accordance with the Media Rights for your plan, as set out in
  Exhibit A".
- §4.8(j), Studio Game: "a video game or other interactive or playable experience made available to
  the public ... commercialized by sale, advertising, or any other form of monetization, but does not
  include an Indie Game".
- §4.8(c), Indie Game: revenue "of less than $500,000 since its first commercial release", where the
  developer's "revenue from all games was less than $1,000,000 in its most recently completed
  financial year".
- §4.7: a game that stops qualifying gets "60 days from that date to obtain a plan that permits use
  of Output in a Studio Game" (Exhibit A: Enterprise only).
- §2.1: "You must not submit as Input, or otherwise prompt the Music Service with: (a) any artist's
  real name or stage name, whether living or deceased". The same list covers songwriter names, song
  titles, album titles, publisher names, record label names and lyrics.
- §3.1: "you are responsible for reviewing Output for clearance before using, publishing, or
  distributing it".
- §4.4: "you are responsible for complying with that platform's policies on the disclosure of
  AI-generated content".
- Pricing FAQ: Eleven Music "uses about 900 per minute, and the exact cost varies by plan and is
  shown before you generate."

**What this means (lane s17's reading, not a quote):**
1. **The plan may not fit the company.** Creator is "For Individual Use Only". AppCode ApS is a
   company, so music for its game needs at least **Scale** (an entity with fewer than 10 employees),
   unless the account is Michael's personal one and he uses it as an individual. That is his
   decision, perhaps with ElevenLabs support.
2. **Treadline is ad-funded, so it is a "Studio Game" unless it is an Indie Game.** At launch it is
   an Indie Game (under $500,000 in revenue, and the developer under $1,000,000 a year). If it
   passes those limits, the music needs an Enterprise plan within 60 days, or it is replaced.
   Row M1 adds this to the CREDITS row, and the ROADMAP's store phase gets a revenue watch.
3. **The promo videos** (YouTube and Play) are "online commercial use", which is allowed. The AI
   disclosure rules of each platform apply (§4.4).
4. **Prompts already follow §2.1.** It also bans artist, song and label names, which matches our
   rule.
5. **Not found:** anything on YouTube Content ID, and what happens to a prompt that breaks §2.1.

**Safeguards (as §4):**
- a paid plan that fits the company (point 1);
- the plan guard before each request;
- prompts without names;
- a resemblance screen;
- Michael picks every track;
- a CREDITS row marked "AI-made with ElevenLabs Music (paid plan, commercial licence), no copyright
  claimed by AppCode ApS", with the model, the prompt or composition plan, the seed, the date, the
  plan tier and the Indie Game note.

**Status:** three development previews exist (proof branch, `docs/proof/s17-intro/music/`). They
are under the release gate of §8 check 6. The CREDITS row of the picked track adds: "Development use
under the Creator plan (Michael, 2026-11-29); not for public or commercial distribution until the
release gate in ADR 0058 §8 is met (plan covering company use, or ElevenLabs' written
confirmation); Indie Game condition watched."

## Consequences
- **Size:**
  - the splash adds about 1 MB (the key-art PNG);
  - the intro adds about 7 to 9 MB at 720p (5 MB at 540p) to the APK and to the web download.
  The intro is the biggest single asset of the game.
- **Rights:**
  - The game ships AI-generated video whose rights rest on ElevenLabs' and the model provider's
    terms.
  - There is no IP indemnity for provider output (Creative Terms §1.3), so screening matters more.
- **Cost:** every generation spends shared credits. The cost is seen in the web app, or measured as
  the credit count before and after when the API is used.
- **Re-runs:** a rule change does not break the AI clips (they are files), but a unit's new look
  makes a clip outdated. The intro's stills come from the capture tool, so new clips can be made from
  new stills.

## Alternatives considered
- **Intro in the engine only** (a director over a live match): no AI, but heavy on the first launch,
  with a match bake. Not chosen (Michael, decision 3).
- **Tap-through story panels:** cheap and robust, but not chosen.
- **Captions only, no narrator:** not chosen (decision 4).
- **A Theora video for the splash:** it cannot follow the real load and costs CPU during loading.
  Rejected in the plan's section 0.

## Open points (for the lead)
- The five checks of §8.
- Whether the web preview ships the intro film, or the still version (row I5 measures).
