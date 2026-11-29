# ADR 0046: The game's own art, audio and model data are all rights reserved; the code stays MIT

**In short, for Michael:** the code stays open source under MIT. From 2026-11-15 the pictures,
the 3D models they are drawn from, and the sounds and music made in this repository belong to
AppCode ApS and may not be reused. Anyone can still read them in the public repository. Copies
published before this change reaches `main` stay MIT, because a licence cannot be taken back.

Status: **accepted, 2026-11-15** (Michael answered "Ja" in chat the same day to the lead's
proposal of this scope). Written by the architect on branch `claude/p26ca-asset-licence` (base
`main` at 4456e53b), row P26ca.

Status note, 2026-11-24 (ADR 0051): files made with Figma's AI features, which `assets/CREDITS.md`
marks "AI-made with Figma AI, no copyright claimed by AppCode ApS", are outside item 2's
"all rights reserved"; `assets/LICENSE.md` will name the exclusion (row P623). Everything else
here stands.

Status note, 2026-11-29 (ADR 0057): voice lines made with ElevenLabs, which `assets/CREDITS.md`
marks "AI-made with ElevenLabs (paid plan, commercial licence), no copyright claimed by AppCode
ApS", are outside item 2's "all rights reserved" in the same way; `assets/LICENSE.md` will name
them with the first files (plan `docs/plans/2026-11-29-unit-voices.md`, row V2).

Supersedes:
- README "Licence": "Assets: SVG drawn in this repository is MIT like the code", and the matching
  header line of `assets/CREDITS.md` ("SVG drawn as code in this repository is MIT like the rest
  of the code"). ADR 0001 §5 stands and gains a dated note pointing here.

## Context
ADR 0001 §5 put the code under MIT and reserved only the game's name and logo. The README went
further and said the SVG drawn in this repository is MIT like the code, and every own-work row of
`assets/CREDITS.md` says MIT. So a clone could republish the whole game, art and sound included,
under our own licence. The art is now a large, recognisable body of work (two factions of
generated buildings, vehicles, effects, icons, store art), and audio follows in Phase 5
(`tools/sfxgen/`). Forks of the code are welcome; copies of the game's look are not.

## Decision
1. **Code stays MIT.** Everything outside the scope of item 2 keeps the root `LICENSE`, in
   particular `game/`, `data/` (the balance `.tres`), `native/`, `scripts/`, `tests/` (including
   their small stand-in fixtures) and the generator code in `tools/artgen/` and `tools/sfxgen/`:
   they are tools.
2. **Own assets are reserved.** "Copyright (c) 2026 AppCode ApS. All rights reserved." covers the
   graphics and audio authored in this repository under `assets/` and `docs/store/`:
   - every SVG, hand-drawn or generated: frames, iso sheets, icons, item cards, effects, decals,
     ground and fields (`assets/art/svg/**`, `assets/art/iso/**`);
   - the 3D model data the art generator builds them from (`assets/art/models/**`) and the other
     model, pose and sheet definitions under `assets/`;
   - sounds and music under `assets/audio/**`, including future `tools/sfxgen/` output and its
     parameter files when they live under `assets/`;
   - the store graphics drawn for this game (`docs/store/*.png`), which `assets/CREDITS.md` lists
     as own work.
   The notice and scope are in `assets/LICENSE.md`. The root `LICENSE` stays the unchanged MIT
   text, so GitHub and licence scanners keep reading it as MIT; the scope (code MIT, assets in
   `assets/LICENSE.md`, third parties in CREDITS, name and logo reserved) is in the root
   `NOTICE.md`.
3. **Third-party files keep their own licences.** Every row of `assets/CREDITS.md` whose author is
   not AppCode ApS (the SIL OFL fonts, the Godot logo under CC BY 4.0, any CC0 or CC-BY entry)
   is outside item 2.
4. **Cut-over.** The reservation applies from the commit on `main` that adds
   `assets/LICENSE.md` (decided 2026-11-15). Every copy of these files published before it (in an earlier commit of
   the repository, or in a build made from one) stays available under MIT to whoever received
   it: a licence cannot be revoked for copies already distributed. A file changed after the
   cut-over is reserved in its new version only.
5. **Name and logo** stay reserved as before (ADR 0001 §5, README).
   AppCode ApS's own brand files (wordmark, mark), supplied by Michael, are reserved assets under
   item 2 and also the company's trademark; they are kept unmodified (Michael, 2026-11-15).
6. **Contributions.** Code contributions are accepted under MIT. Contributions to `assets/` are
   accepted only by written agreement with AppCode ApS.
7. **Records.** Own-work rows of `assets/CREDITS.md` say "All rights reserved (AppCode ApS)" in
   the Licence column; new art and audio rows do the same. The exported
   `THIRD_PARTY_LICENSES.txt` of web and Android builds names `assets/LICENSE.md` next to its MIT
   line for the code, and Phase 5's Licences screen shows it (ROADMAP Phase 5).

## Consequences
- **Weak copyright in AI-authored art (caveat 1).** Under EU and Danish law copyright needs a
  human author's own intellectual creation. Art written by Claude Code from Michael's briefs, or
  generated by `tools/artgen/` from models Claude Code placed, may have thin or no protection, so
  "all rights reserved" may not hold for every file. Michael will confirm with an IP lawyer; the
  notice stays in place meanwhile, and the name and logo remain the stronger protection (ADR 0001
  Consequences: trademark, store presence, update pace).
- **Visible, not reusable (caveat 2).** The files stay in the public repository. Anyone may view
  them, clone or fork the repository and build and run the game for their own use, for testing and
  for contributions; nobody may distribute them or a build that contains them, or use them in
  another work, without written permission (`assets/LICENSE.md`). This wording is for Michael's IP
  lawyer to confirm, together with caveat 1.
- **Clones can be reported.** A store listing that ships our post-cut-over art or audio can be
  reported, e.g. by a Google Play copyright complaint, naming `assets/LICENSE.md` and the commit.
- **Forks keep the MIT code.** A fork must bring its own art and audio (or use a pre-cut-over
  MIT copy, item 4).
- **Rows and agents.** New art and audio rows in `assets/CREDITS.md` write "All rights reserved
  (AppCode ApS)". The Phase 5 texts that merged in wave 12 got dated notes
  in this row's merge (ADR 0041 §7's "Allowed", ADR 0043 §7) and amended rows P507, P508 and P529
  in the Phase 5 plan.
- **No per-file headers.** The SVGs and models carry no copyright comment; the notice lives in
  `assets/LICENSE.md`, so generator output and its golden checks do not change.
