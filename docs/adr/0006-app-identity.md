# ADR 0006: App identity (store title and application ids)

Status: accepted, 2026-10-10 (Michael)

Status note (2026-10-26, P26ai docs; ADR 0023 accepted 2026-10-26): the Phase 7 trademark search
of "Consequences" also covers the names ADR 0023 brings: the factions (Derrick League, Lumen
Accord) and the building, unit and superweapon names of its §6, §7 and §10. ADR 0023 §13 screens
them against existing games and real military names, from the architect's knowledge; it is no
trademark search (plan revision 5, "Risks"). The title
stays "Treadline". No accepted text changed.

Status note (2026-11-24, P603 docs; ADR 0049 accepted 2026-11-24): the factions are renamed
Nordværn (`fossil`) and Facet (`renew`). The Phase 7 trademark search covers both names in place
of Derrick League and Lumen Accord. Michael also runs the free EUIPO/TMview and USPTO searches for
"Treadline", "Nordværn" and "Facet" himself (ADR 0049, answer 8). The title, the store
title and `dk.appcode.rts` do not change. No accepted text changed.

Status note (2026-12-22, row 272): a third id, **`dk.appcode.rts.perf`** (launcher label "Treadline
perf"), for the release-template perf APK of the gate (ADR 0012 section 4), which used the dev id
until now. Each perf APK is signed with a key generated for its run, so under the dev id a player had
to uninstall the dev build, and lose its progress, to measure. Now it installs beside the dev and
Play builds, with its own save; only an older "Treadline perf" must be uninstalled first. Godot names
the manifest's provider authorities after the package, so the installed builds share none. The id is
never uploaded to a store. The two ids below do not change.

## Context
Google Play locks the applicationId at the first upload of an app, including an upload to
internal testing. That upload happens in Phase 6, before the Phase 7 naming step in the
roadmap. The store title, on the other hand, can be changed at any time. ADR 0005 needs a
package id for the Phase 1 debug APK now.

## Decision
- Store title: **"Treadline: Offline RTS"** (22 of the 30 characters Play allows). "RTS" and
  "Offline" are search terms the title carries for free. The game is playable offline; ads
  simply do not show without a network.
- Release applicationId: **`dk.appcode.rts`**. It is neutral, so a later rename of the game
  never conflicts with the locked id.
- Dev builds (the Phase 1 debug APK, ADR 0005): **`dk.appcode.rts.dev`**, launcher label
  "Treadline dev", so the dev build and the Play build can be installed side by side.
- The codename `rts-mobile` stays for the repository, scripts and file names.

## Consequences
- Phase 6 uses `dk.appcode.rts` for the first Play upload; from then on it cannot change.
- The trademark search for "Treadline" stays in Phase 7, before the public launch. If it
  finds a conflict, only the title and the logo change, not the applicationId.
- `assets/`, menus and store texts may use the name "Treadline" from now on. Nothing in the
  name, logo or store texts may borrow from an existing game (CLAUDE.md, Legal).
