# Conserve Ammo (converseammo)

An Avorion mod for conserving torpedoes.

## Features

1. **Per-shaft toggle** — Interacting with one of your ships opens a **Conserve Ammo**
   window with a checkbox per torpedo shaft. Ticking a shaft "conserves" it: its
   torpedoes are moved safely into torpedo storage and the tube is kept empty, so that
   shaft never fires. Untick to restore its torpedoes.
2. **Two orders (separate ship-wide flag)** — **Disable Torpedoes** / **Enable
   Torpedoes** flip a ship-wide flag that holds/resumes *all* torpedo fire, independent
   of the per-shaft toggles. The orders are available both in the Conserve Ammo window
   and on the tactical galaxy-map command bar (for captained ships).

Applies to player- and alliance-owned ships only.

## How it works

Avorion exposes no per-shaft "disable firing" flag, so conservation is done the reliable
way: a lightweight server tick keeps conserved shafts empty (torpedoes are stashed in
storage via `TorpedoLauncher:moveTorpedoToShaft`) and restores the stashed count when a
shaft is re-enabled. An empty tube can't fire — no ammo is wasted or destroyed.

## Files

- `modinfo.lua`
- `data/scripts/entity/converseammo.lua` — main ship script (server logic + interaction UI)
- `data/scripts/entity/transfercrewgoods.lua` — merge: attaches the controller to every
  ship (new *and* existing) via `transfercrewgoods.initialize`, which re-runs on load
- `data/scripts/player/map/mapcommands.lua` — merge: adds the two map command-bar orders

The two `transfercrewgoods.lua` / `mapcommands.lua` files are **merge files**: they share
vanilla's file scope and wrap/extend it, so keep them in sync with the game version.

## Accessing it

- **Conserve Ammo window / per-shaft toggles:** interact with one of your ships (the same
  interaction that shows "Crew & Cargo") — including the ship you're piloting. A torpedo
  launcher is required, or the entry is hidden.
- **Map command-bar orders:** in the tactical galaxy map, select a captained owned ship;
  the Disable/Enable Torpedoes buttons appear alongside Patrol/Attack/etc.
