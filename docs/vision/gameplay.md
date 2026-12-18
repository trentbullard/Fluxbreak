# Core Gameplay Loop / Vision

The [release roadmap](../plans/next_gameplay_milestones.md) sets priorities. The five pilots, animated Hangar and Fire Control editor are playable now. Pilot introductions, reactive dialogue, an interactive tutorial and Endless are not current-run features. See the implementation and tutorial sections below for the distinction.

## Intended experience

- Pilot First: Begin with the chosen pilot and loadout. Campaign wave milestones unlock pilots. Each has a home ship and intended build direction; the selected pilot should also determine the future narrative perspective and dialogue pool.
- Ship Identity with Flexibility: Each pilot has a default ship that reflects their intended combat style, but unlocked ships may later be paired with different pilots to create alternate synergies, unusual builds, and high-risk combinations outside the intended archetype.
- Run Entry Framing: After selecting a pilot, the player launches into the run through a stylized intro sequence: brief glimpses of station life, crew interaction, humor, maintenance work, and ordinary routines transition into the attack, breach, capture, and emergency departure. The selected pilot becomes the emotional center of that transition.
- Narrative During Combat: During live gameplay, the selected pilot and the surviving station crewmate exchange intermittent radio dialogue. These lines are emotional, reactive, and relationship-driven, reflecting shared history, urgency, frustration, grief, humor, or determination depending on who is flying and who remains behind.
- Faction-Driven Runs: Runs are anchored by a primary hostile faction or hostile force identity. That identity should materially shape pressure patterns, target priority, counterplay, and how the run escalates.
- Faction Identity Matters: A strong build against one hostile identity may underperform against another. Weapon choices, defensive investments, movement decisions, and upgrade priorities should interact meaningfully with enemy traits rather than scaling universally.
- System / Battlefield Identity: Runs should also be shaped by the battlefield context. This may come from star systems, map conditions, environmental rules, hazards, visibility changes, economy modifiers, or other run-level modifiers that influence decision-making without obscuring readability.
- Escalation Structure: Runs should build through recognizable escalation beats rather than feeling like an endless flat ramp. This may include phase shifts, sector transitions, boss gates, new battlefield rules, or other major state changes that recontextualize the run as it progresses.
- Story Run Seed: The initial story-mode structure should support a short authored run with at least two distinct stages, where stage one resolves through a boss-spawned gateway and stage two can complete the run.
- Wave Survival Structure: The player survives escalating combat pressure where threat grows through overlapping changes in count, durability, speed, composition, tactical friction, and timing. The exact pacing format can evolve, but the run should remain legible and tension should clearly trend upward.
- Nanobot Economy: Destroyed enemies, objectives, and salvage opportunities feed a shared run economy. Nanobots are the primary run currency and should support both immediate survival decisions and longer-term build shaping during the run.
- Synergy Over Raw Power: Survival depends less on isolated upgrades and more on discovering combinations that multiply effectiveness:
  - weapon interaction,
  - status layering,
  - defensive timing,
  - economy acceleration,
  - faction exploitation.
- Major Encounters: Runs should feature one or more major encounter peaks that test the build more explicitly than ordinary waves. These may be bosses, faction champions, siege events, or other climax encounters depending on the final run structure.
- Scaling Philosophy: Enemy scaling must outpace careless or unfocused builds. Strong runs should feel earned through compounding synergy rather than simple stat accumulation.
- Build Experimentation: Every pilot has an intended build path, but the upgrade system should remain open enough that players can intentionally or accidentally discover powerful off-path builds, strange hybrid strategies, and occasionally broken combinations.
- Replay Through Variance: Pilot choice, faction variation, starting system modifiers, upgrade rolls, ship combinations, and dialogue pairings should create strong replay variety. Campaign currently rolls one faction for the run; Practice exposes faction selection. Future narrative interactions should deepen that variety.
- Endless Mode: Endless should exist as a mode where narrative completion falls away and the run is judged by survival quality and duration. Enemy scaling must eventually exceed realistic player scaling no matter how strong the build becomes.
- Endless Design Principle: The best endless builds should feel like temporary victories against inevitability — players squeezing out extra seconds through superior synergy, movement, and decision-making rather than reaching true immortality.

## Flight and automatic targeting

**Implemented.** The [input map](../../project.godot) and [flight controls](../../README.md#controls) separate pitch/yaw, roll, thrust and lateral translation. [Ship](../../scripts/ship/ship.gd) reads `strafe_left` / `strafe_right` as one signed axis (A/D or analog right-stick X). The ship accelerates along its local sideways axis independently of throttle and rotation. Hulls have their own lateral acceleration and powered speed limits. Boost increases main acceleration, not strafe. Releasing strafe restores assisted braking, not an instant stop. Flight assist is handling behavior, not a player toggle.

The [Reaction Control System visual controller](../../scripts/vfx/rcs_visual_controller.gd) drives jets at hull markers from applied local maneuvering and angular effort. Turn, brake and strafe plumes reflect corrections rather than raw keys or passive drift. They do not add a second physics force. [Bluewake](../../scripts/vfx/bluewake.gd) handles the main exhaust separately.

**Current combat.** The [live ship](../../scenes/ship/ship.tscn) uses [Fire Control](../plans/fire_control_design.md#how-groups-choose-targets) for automatic fire. All controllable weapons start in A with Spread / Default. The [controller](../../scripts/ship/turret_controller.gd) samples the field about every 0.10 seconds. Each group ranks the same contacts independently. Spread distributes them in mount order; Focus shares a target wherever possible. Neutral wrecks and asteroids remain eligible, including in hull-plus-shield comparisons.

A particle beam loses its lock and ramp when its assigned target changes, not on an unchanged update. [Drone bays](../../scripts/weapons/drone_bay_weapon_runtime.gd) choose the weakest eligible target independently until [Drone Command Link](upgrade_system.md#weapons-and-fire-control) lets each bay take one group turn. Deployed drones keep valid targets.

**[Pause → Fire Control](../plans/fire_control_design.md#pause-and-hud).** Select a letter to edit that group's distribution and priority. Use a weapon's arrows to move it between unlocked groups. HUD letters update immediately; a padlock means the bay is autonomous. Back keeps the edits and returns to Pause. The ship uses the new rules on resume, without manual aiming or an in-flight mode switch.

## Interactive tutorial plan

**Current help:** [Settings](../../scenes/main_menu/main_menu.tscn) lists controls. [Practice](../../scripts/world/practice_run_factory.gd) teaches faction encounters. A stage hint fades after about 30 seconds and remains available in Pause. These are the starting points for M2; no separate guided tutorial flow was found. The [world scene](../../scenes/world/world.tscn), [HUD manager](../../scripts/hud/hud_manager.gd) and [ship HUD](../../scripts/hud/ship_hud.gd) define the actual displays.

**Planned teaching sequence:** Highlight one relevant control or readout at a time. Match the active keyboard/mouse or controller, update on device change and accept either path. Check understanding through the next action, not just a dismiss button. Allow skip and replay; restore input focus and pause state without advancing a run underneath instructions.

| Moment | Highlight and explain | Observable checkpoint |
| --- | --- | --- |
| Prepare | Bay 07 pilot, hull and starter, lock indications, Play summary, Campaign vs. Practice. | Choose a valid loadout and recognize it at launch. |
| Move | Steering reticle (not a gun sight), pitch/yaw, roll, thrust/reverse, `V` and `MAX` (forward speed and cap, not total velocity). | Turn, roll, boost under thrust, strafe while steering, release and see drift brake. |
| Read the fight | Run time, score, enemy/target counts, faction, stage and modifiers, wave time vs. intermission and boss label. | Identify the current objective and find the stage hint again in Pause. |
| Engage | Enemy and salvage names, distance, red hull above blue shields, automatic acquisition, range and hit/miss feedback. In Fire Control (lower right), show beam `LOCK`/`STACK` and drone bays. Each bar tracks one drone's charge relative to its upgraded capacity: cyan active, striped amber recharging, a diagonal mark returning and pale full bars docked. | Move into range and observe automatic fire. Distinguish a group letter from an autonomous bay's padlock. Read `5/8` as five active drones out of eight, not charge remaining. |
| Configure fire | Use [Fire Control](../plans/fire_control_design.md#pause-and-hud) to explain priority vs. distribution with group A; no additional purchase required. | With a controllable starter, change A's priority in Pause and observe the new choice on resume. For an all-autonomous build, explain `AUTO · WEAKEST` and defer the firing demonstration until a controllable weapon is present. |
| Survive | Lower left: own `HULL` above `SHLD`, critical warning, repair input, nanobot cost and cooldown. Upper center: the most imminent marked attack temporarily replaces the stage hint. Read the countdown, response and additional-warning count. | Leave a threatened area; recognize when repair is affordable and available. Zero hull ends the run. |
| Salvage and dock | Offscreen indicators, fading swarms, `NB` balance, POI list, distance and docking countdown. Distinguish upgrade offers from a weapon needing a free mount. | Collect before decay, remain in range, make a purchase and find its effect in Pause stats or upgrade history. |
| Finish and retry | Explain the first Campaign boss's gateways, briefing, cancel/confirm and final boss. Contrast a short Practice ending. Separate run purchases from Campaign records, unlocks, Flux Anchors, permanent upgrades and [Logistics](upgrade_system.md#current-logistics--november-2-2026). | Identify victory or destruction, say what persists and launch again. Teach gateways and purchased allowances when relevant, not as prerequisites for finishing Practice. |

[GameFlow](../../scripts/autoload/game_flow.gd) signals a brief victory message. After destruction the game returns to the menu after a delay, without a detailed defeat recap. Test whether players can explain the outcome using the [external session protocol](../release/PRODUCTION_CHECKLIST.md#external-testing).

## Current Campaign Sector Choices

[World bootstrap](../../scripts/world/world_bootstrap.gd) starts both modes through `PracticeRunFactory`. Despite the internal names, the main path builds Campaign (`STORY`) from [story_mode_intro.tres](../../content/data/runs/story_mode_intro.tres), a two-stage template, not a cinematic. The short path builds `PRACTICE` from faction lessons. Use the run mode, not the `practice_` ID prefix, to distinguish them.

Campaign plays two stages against one faction. Its first boss opens two explicit routes into the final sector: the cyan hexagonal Salvage Corridor and amber chevron Assault Lane. Approaching either gateway pauses flight for a briefing. Mouse, keyboard, and controller can confirm entry; Escape, Back, or Not yet dismisses it. A dismissed gateway reopens only after the player leaves its proximity area and returns.

Boss arrival preserves the existing battlefield: enemies, their owned summons and attacks, and stationary salvage targets remain in their current state. Defeating the first boss opens its gateways immediately while survivors continue fighting. The briefing pauses combat; dismissing it resumes the same threats. Confirming a route cleans up the previous sector. Defeating the final boss completes the run immediately, regardless of remaining enemies.

Salvage Corridor offers more wrecks and repair/utility station opportunities with tighter escort batches, +25% nanobots from pickups, and -10% player weapon base range. Assault Lane favors existing heavy formations and weapon/shield stations, with +15% forward/reverse top speed and +15% enemy maximum hull. Both routes preserve the faction, ship, purchased build, nanobots, and intended final boss.

Briefing conditions remain stable while comparing routes. Sector modifiers are temporary and replace the previous sector's layer rather than accumulating as upgrades. Practice remains a short, single-stage introduction followed by a boss.

Practice is for experimentation and grants no persistent progression. Victory, death and other Practice endings award no Flux Anchors, save no pilot/combat/boss statistics or score records, and advance no pilot, ship, weapon or enemy-information unlocks. Its temporary score, nanobots, purchases and combat behavior remain available during the encounter. Campaign retains its normal rewards and progression.

Campaign enemy purchase points retain their early local curve, then multiply by `1.025 ^ max(local_wave - 10, 0)`. The next sector opens at 40% of the previous sector's last ordinary allocation before adaptive adjustments, then adds 1.5 times the first-sector local growth above its opening value. Existing bounded performance adjustments apply once after quantity construction, using the last five active seconds of the preceding ordinary wave rather than metrics decayed during downtime. Boss zero budgets and unspent buying points never define this carryover. These quantity rules preserve authored Practice budgets, combat-stat scaling, purchasing, movement, delivery and downtime durations; subsequent faction movement tuning is recorded separately.

Enemy nanobot payouts use the separate multiplier `1 + combat_intensity * 0.20`, reduced from 0.55 per intensity point after the quantity increase. Opening rewards remain unchanged; late-sector multipliers are 2.2× and 3.4× rather than 4.3× and 7.6×. More kills still mean more drops. Base bounties, random variance, target rewards and collection modifiers remain intact. See [the tuning record](../plans/faction_balance_pass.md#follow-up-attack-pressure-evasive-scouts-and-reward-growth--2026-10-24) for movement, damage and economy details.

Nanobot swarms remain separate salvage decisions. Each loses value linearly over 120 active gameplay seconds from its original payout, keeping 75% at 30 seconds, 50% at 60 and 25% at 90 before expiring without credit at 120. Collection awards the remaining integer value once, with the ship's existing collection bonuses. Decay pauses with gameplay and continues during attraction and outside magnet range. Pickup geometry, magnet range and attraction speed are unchanged.

Their larger cloud retains the original moving 1,000-particle swarm. Brighter blue/cyan specks have thin dark outlines for contrast, with individual point sizes of about 3.2 pixels nearby and 2 pixels at distance. There is no separate central badge. Normal solid geometry occludes the particles; the cloud fades beyond 3,000 metres and disappears by 3,500. Cloud strength and existing edge indicators dim with value. Stationary-target progression changes remain skipped after positive pacing and economy playtests; no new target purchasing or lifetime rules accompany swarm decay.

## Current Camera Settings

The original follow camera remains the only flight view. Open Options → Flight Camera from Home or Pause to adjust field of view, hull-relative distance and height, follow tightness, look ahead and acceleration pullback. Reset defaults preserve its original follow calculation. There are no screen/HUD framing corrections or alternate camera-led controls. Preferences persist across runs and ship selection; paused adjustments preview without advancing gameplay. These settings do not alter flight handling, pilot g-force limits or input sensitivity. See [camera settings](../plans/camera_settings.md).

## Pause Run Modifiers

**[Bridge](../../scripts/hud/pause_menu.gd)** replaces the flight HUD while paused. The header shows the mode, sector, wave, time and score. Sector intel below the controls keeps the stage hint available after it fades from flight. Resume returns to flight. Restart, Main menu and Quit require confirmation; Restart launches a fresh run in the same mode using the normal Campaign roll or Practice selector.

**[Ship, Pilot and Weapons](../../scripts/hud/stat_panel.gd)** show base and current values. Cycle through ship categories or individual numbered mounts. Identical guns keep their own stats and fire groups. Beams have channel and ramp details; bays separate the bay from its drones' weapon. **All stats** compares the ship and pilot, including permanent tiers, or all equipped mounts. Back returns to the same selection without resuming.

**[Run effects](../../scripts/hud/run_modifiers_panel.gd)** separates Upgrades from Modifiers. Each purchase keeps its name and description, newest first, including repeats. History persists across sectors and resets with a new run. Modifiers reports the current map effects and identifies the faction without treating lore as a gameplay modifier. Fire Control stays below the scrolling list. Left and Right from Resume reach the side panels; Accept moves to their tabs. Up and Down move between rows or scroll longer lists.

## Combat Nameplates

Enemies, bosses and passive salvage use **Glass Outline** nameplates. A single line shows the name on the left and ship-relative distance on the right, without a faction tag. Distance stays in meters through `3000m`, then switches to kilometers with one decimal place (3,001 m displays as `3.0km`).

At full size the plate measures 196 × 36 px. Red hull sits directly above icy-blue shields. Both bars fill continuously across five slanted glass cells with divisions every 20%. Empty interiors and gaps are transparent.

Each bar shows only the current points, right-aligned inside its last cell. Positive fractions round up so a surviving target never reads `0`. The fill uses unrounded values and, for enemies, effective combat-scaled maxima. Depleted shields retain their outline and read `0`; shieldless targets use a single hull bar (196 × 27 px plate).

POI and gateway labels retain their existing state colors and docking information. Nameplates reuse visible views, clear all display state when recycled and ignore mouse input.

Combat nameplates shrink with camera distance: full size through 400 m, half size at 800 m and a 20% minimum at 2,000 m and beyond. The entire plate and its vertical offset scale together, and screen-edge placement uses its actual scaled bounds. This reduces distant crowd clutter while preserving the existing visibility range and every enemy's label. POI and gateway navigation labels remain at their normal size. Dense groups inside the full-size radius can still overlap.
