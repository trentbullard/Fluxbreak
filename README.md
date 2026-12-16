# Fluxbreak

Fluxbreak is a roguelike space auto-battler built in Godot 4.7.2. You pilot a ship through escalating combat waves, collect nanobots from the wreckage, and dock at stations to shape a run with new weapons and upgrades.

The game is built around auto-combat rather than manual aiming. Your job is to stay alive, hold a readable combat line, and stack synergies that carry deeper into the run. The intended feel is dark futurepunk: sharp silhouettes, neon accents, industrial grime, crunchy combat feedback, and a clean HUD that stays legible when the screen gets busy.

**Development focus:** Prepare Fluxbreak for commercial release through Steam Direct. The [release roadmap](docs/plans/next_gameplay_milestones.md) is the source of truth for priorities, completion status and the deferred backlog.

## Core Pillars

- Auto-combat with hit/miss-driven weapon resolution
- Synergy-first builds over raw stat stacking
- Wave-based pressure with quick battlefield reads
- 3D space combat with retro-leaning readability
- Performance and clarity prioritized over spectacle
- Data-driven content and modular systems

## What You Do In A Run

1. Prepare your pilot, ship, and starting weapon in Hangar, then open Play. Campaign chooses one random faction for its two-stage run; Practice offers a faction selector for short introduction waves and a boss. Each run retains its faction throughout.
2. Fly through a 3D combat space while your turrets auto-acquire and fire on targets in range.
3. Survive enemy waves, destroy hostile ships, and collect nanobots.
4. Dock with points of interest such as the Arms Factory, Shield Array, and Repair Hangar.
5. Spend nanobots on run-defining upgrades or new weapons, then push into the next wave.
6. In Campaign, defeat the first boss and choose the Salvage Corridor or Assault Lane before entering the final sector. Review its threats, opportunities, and conditions, then explicitly confirm entry.
7. In Campaign, chase a higher score, a deeper wave count, unlocks and Flux Anchors for meta upgrades. Practice grants no persistent rewards, stats, score records, progression or unlocks.

## Current Content Snapshot

- **Bay 07:** The main-menu Hangar shows individual pilot models with idle and step animations. The selected parked ship changes on a rotating lift. Disable **Animate hangar** in Settings for still selections. Play shows the loadout and offers **Change Loadout**.
- **Crew and fleet:** Start with Laura. Campaign unlocks Trey, Roman, Cami and The Captain. The five hulls are Fighter Mk1, Heavy Bruiser, Drone Carrier, Shrike and Meridian. The [pilot and unlock table](docs/vision/pilots.md) covers starter weapons, shared hulls and legacy progress.
- **Flight and combat:** All five hulls support assisted lateral strafing, reactive Reaction Control System (RCS) plumes and separate Bluewake main exhaust. Build around pulse guns, lasers, particle beams or drones.
- **Encounters:** [Machines, Mercs, Bugs and Greys](docs/vision/factions.md) have faction-specific wave decks, bosses and Practice encounters. Boss arrival leaves survivors in play. Learn the [sector tradeoffs and salvage rules](docs/vision/gameplay.md#current-campaign-sector-choices) before committing to a route.
- **Upgrades:** Improve hull, shields, targeting, systems, salvage and thrusters. [Logistics](docs/vision/upgrade_system.md#current-logistics--november-2-2026) grants up to three Refresh Stock uses and one Blacklist per run. Stations retain stock between visits and keep weapon offers separate.
- **Information and settings:** Inspect discovered enemies and eligible ships and weapons in rotating previews. Pilot entries here still use unlock markers, separate from the Hangar models. Settings includes master volume, fullscreen and controls. Adjust the [flight camera](docs/plans/camera_settings.md) here or in Pause, where stage hints, stats, modifiers and purchased upgrades remain available.

## Controls

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Pitch / yaw | Mouse | Left stick |
| Thrust / reverse | `W` / `S` | Right / left trigger |
| Strafe left / right | `A` / `D` | Right stick horizontally |
| Roll left / right | `Q` / `E` | Left / right shoulder |
| Boost | `Shift` | South face button |
| Hull repair | `R` | East face button |
| Pause | `Esc` | Start/Menu |

Strafe while turning, rolling or thrusting. Release strafe and flight assist brakes sideways drift. The reticle guides steering; targeting and firing are automatic. [Flight and targeting details](docs/vision/gameplay.md#flight-and-automatic-targeting)

**Pause → [Fire Control](docs/plans/fire_control_design.md#pause-and-hud):** click the lower-right button or go up from Resume. Select a group, then use left/right to change its distribution, priority or a weapon's assignment. Edits are immediate; Back returns to Pause. HUD letters identify groups. A padlock means the drone bay still attacks autonomously.

Group A is free and supports every rule. Spend Flux Anchors between runs to unlock B–J or Drone Command Link. Unlocks persist; each run starts with all controllable weapons in A on Spread / Default.

## Tech

- Engine: Godot 4.7.2
- Language: typed GDScript
- Project version: `0.5.10.1`

## Running The Project

This repo expects a local Godot executable exposed through the `GODOT_EXE` environment variable.

### Open The Project

```powershell
& $env:GODOT_EXE --path .
```

### Validate Imports

```powershell
& $env:GODOT_EXE --headless --path . --import --quit
```

### Windows Debug Export

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release\export_windows.ps1 -GodotExe $env:GODOT_EXE -BuildType debug
```

## Project Direction

Fluxbreak is aiming for readable chaos. The guiding rubric for new work is simple:

- strengthen auto-battler synergies
- preserve readability with large enemy counts and multiple turrets
- stay inside the dark futurepunk tone
- prefer data-driven content over hard-coded behavior
- keep the game fast on mid-tier hardware

## Release path

1. **Store presence and Coming Soon:** playtest [Fire Control](docs/plans/fire_control_implementation.md#1c--pause-page-and-hud), refresh enemy models and prepare representative store materials.
2. **Onboarding and demo readiness:** teach the game through play, introduce each pilot, add gameplay music and test an unassisted first run. Public demo distribution is undecided.
3. **Commercial release candidate:** implement Endless, validate long runs, persistence and exported builds, then complete Steam review and launch preparation.

See the [roadmap](docs/plans/next_gameplay_milestones.md) for decisions and acceptance criteria, the [production checklist](docs/release/PRODUCTION_CHECKLIST.md) for release validation and the [vision](docs/vision/vision.md) for design direction. A Windows build is not a Steam release.

## License

Fluxbreak is proprietary and `LICENSE.txt` is authoritative. All rights are reserved unless explicit written permission is granted by the copyright holder.
