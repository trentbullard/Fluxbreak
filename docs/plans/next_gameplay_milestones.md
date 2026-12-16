# Fluxbreak release roadmap

**Objective: Steam Direct publication and commercial release.** Start with **M1 — a representative Coming Soon page**. Fluxbreak is a solo Godot space roguelike/auto-battler built on nights and weekends. Finish the existing game: make combat choices legible, complete onboarding and content, then prove that a second run and a long run both work. Favor one independently testable change at a time.

[M1 · Store](#milestone-1--steam-store-presence-and-coming-soon) · [M2 · Onboarding](#milestone-2--public-demo-and-player-onboarding) · [M3 · Candidate](#milestone-3--commercial-release-candidate) · [Implemented](#implementation-baseline) · [Risks](#risks-and-open-scope) · [Deferred](#optional-and-post-release-backlog)

This is the **authoritative scope and status record**. The [production checklist](../release/PRODUCTION_CHECKLIST.md) covers Valve requirements, candidate tests and launch procedures. The [vision](../vision/vision.md) guides design, not release scope. This supersedes October 27's Steam Playtest-first plan. External testing matters; Steam Playtest, a public demo, Early Access and a launch date are not commitments.

**Baseline: December 16, 2026 · `v0.5.9` (`55d5e04`).** Owner confirmation, source, scenes, data and Git history agree on the completed flight, roster, fleet and Hangar work. This is not a new runtime test or evidence of Steam approval. Account, fee, App ID, review and publication status need owner verification.

## How to track work

- [x] Complete means implemented with supporting evidence, not automatically release-tested.
- [ ] Planned unless labeled **Needs design decision**, **Needs verification**, **In progress** or **Blocked**. Record new issues and dependencies beside the affected item. On completion add the revision and verification result; keep candidate-specific results with the production checklist.
- **P0** starts the milestone or removes a dependency; **P1** finishes it. Both count unless explicitly optional. **Deferred** ideas are outside release scope. Sizes are relative: **S** localized, **M** several touchpoints, **L** cross-system or repeated content, **XL** open-ended integration and soak testing. They are not schedules.

## Milestone 1 — Steam Store Presence and Coming Soon

**Outcome:** Show the game people can actually play and give them a place to wishlist it. **1D** is next: review one enemy formation at flight distance before reworking the full roster. Owner-led Steam preparation can proceed independently.

**Fire Control:** 1A–1C are implemented. In Pause, select a group to edit distribution and priority, or move individual weapons between unlocked groups. The HUD shows a letter or an autonomous bay's padlock. Targeting stays automatic. See [player rules and menu layout](fire_control_design.md) and [implementation and verification](fire_control_implementation.md).

| ID · priority · size | Work / status | Dependencies and acceptance evidence |
| --- | --- | --- |
| 1A · P0 · M | [x] Fire group unlocks and run state | [Purchases and state](fire_control_implementation.md#1a--purchases-and-run-state), `v0.5.10`, Dec 16. Godot 4.7.2: [72 isolated checks](../../scripts/tests/run_fire_control_checks.ps1) passed across two processes, covering purchases/refunds, A–J, bay access, membership, both routes, reset and Practice isolation. Verified the upgrade screen at 720p. |
| 1B · P0 · L | [x] Group distribution and priority | [Assignments and weapon behavior](fire_control_implementation.md#1b--assignment-and-weapon-behavior), `v0.5.10`, Dec 16. Godot 4.7.2: [95 combat checks](../../scripts/tests/fire_control_combat_checks.gd) passed, including cross-group damage, mixed reach, live boss/wreck detection, beam interruptions and both bay states. [200-contact comparison](fire_control_implementation.md#dense-field-comparison): all 80 expected beam ticks in every stable case. |
| 1C · P0 · L | [x] Pause → Fire Control and weapon badges | [Editor and HUD](fire_control_implementation.md#1c--pause-page-and-hud), `v0.5.10`, Dec 16. Godot 4.7.2: [203 editor checks](../../scripts/tests/fire_control_editor_checks.gd) passed with rendering, including 15 captures. Verified immediate edits, focus return, reset, locked vs. empty groups, both bay states and different targets after resume. Eight-weapon HUD checked at 540p, 720p, 900p and 1080p. Physical controller playtest pending. |
| 1D · P0 · L | [ ] Rework existing enemy models | Use [faction roles](../vision/factions.md), [enemy definitions](../../content/data/enemies/) and the refreshed player fleet. Compare one formation first, then cover all four factions and bosses. Review silhouettes, scale, VFX, telegraphs and nameplates at normal flight distances. Cross-check Information previews. Preserve combat behavior; compare dense-wave frame times before/after. |
| 1E · P0 · M | [ ] **Needs verification:** Steamworks, app setup and rights | Owner confirms existing status first. Follow [M1 platform steps](../release/PRODUCTION_CHECKLIST.md#store-presence). Record that the correct app is available, rights are documented and disclosures prepared. Resolve notice gaps before distribution. |
| 1F · P1 · L | [ ] Prepare store materials | Refine the [draft copy and selling points](../release/STORE_DESCRIPTION.md). After 1C/1D, capture real gameplay screenshots and trailer; finish capsules, library art and icons. Verify minimum specs, tags, categories, languages and supported features against a representative export. Check all media against 1E. |
| 1G · P1 · M | [ ] Store review and publication | After 1E/1F, owner completes survey and store checklist, submits, resolves review feedback and posts the approved Coming Soon page. Record the public URL and when it went live. |

**Objective exit:** Keyboard/mouse and controller players can edit a fire group in Pause and observe the expected automatic behavior on resume. The [combat checks](fire_control_implementation.md#deterministic-combat-checks) pass, the four-faction capture review is recorded, and the public page shows working media and a wishlist option. No wishlist-count target.

**Playtest judgment:** Show a mixed encounter at flight distance. Ask viewers to point out the support or summoning ship, distinguish it from its escorts and explain what the pilot controls versus what fires automatically. Record specific misreads and revise the presentation, not the underlying combat rules by default.

## Milestone 2 — Public Demo and Player Onboarding

**Outcome:** A first session that works without the developer. Deliver a demo-ready external test build; decide separately whether to publish a demo.

| ID · priority · size | Work / status | Dependencies and acceptance evidence |
| --- | --- | --- |
| 2A · P0 · L | [ ] Rework onboarding into an interactive tutorial | Build on Practice, Settings and stage hints. Use [the HUD teaching sequence](../vision/gameplay.md#interactive-tutorial-plan) and 1C. Highlight one element at a time; advance on the relevant player action. Both input paths complete, skip and revisit it without losing control or granting unintended progression. |
| 2B · P0 · L | [ ] **Needs design decision:** five run introductions | Confirm missing pairings and when intros play using [lore](../vision/lore.md) and [pilots](../vision/pilots.md). Prototype one reusable selection-to-flight sequence, then author all five perspectives. Each communicates identity and motive, honors the chosen hull/starter and permits skipping a seen intro. Watch and skip both enter the correct run once, with no input or timer leakage. |
| 2C · P0 · L | [ ] Add at least two additional gameplay music tracks | Check for work outside the repo first. Follow [music direction](../vision/vision.md#music-and-character-direction). Hear both in play; test repetition and transitions through quiet and dense waves, bosses, sector transfer, pause, death and menu return. Check levels against alarms, impacts and any dialogue; no stuck or doubled playback. |
| 2D · P0 · M | [ ] **Needs design decision:** test build and demo scope | Choose modes/loadouts, end point, saves, packaging and feedback route. Practice lessons differ from Campaign pacing: verify the selected slice lets a new player earn enough to dock and buy an upgrade. Check clean install and a second run outside the editor. [Demo or Playtest distribution](../release/PRODUCTION_CHECKLIST.md#external-testing) only if chosen. |
| 2E · P1 · L | [ ] External testing, baseline balance and profiling | After 2A–2D, run the [unassisted session](../release/PRODUCTION_CHECKLIST.md#external-testing). Compare fresh and invested builds across factions. Record HUD/controller failures, CPU/GPU frame times and progression outliers. Fix blockers, repeat failed steps with new players and carry unresolved findings into M3. |

**Objective exit:** Observe an unfamiliar player on each supported control path launch, select a pilot and ship, fly, change group A's priority in Pause, resume, collect nanobots, dock, buy an upgrade, reach a real run ending and start again without coaching. Each must be able to explain the essential HUD cues, the objective, why the run ended and what carried over. Winning a Campaign or publishing a demo is not required.

**Playtest judgment:** Ask what felt confusing or unfair, whether the camera and effects allowed threat recognition, what motivated the pilot, whether the music became repetitive and what they would try next. Separate observed stalls and incorrect explanations from preferences.

## Milestone 3 — Commercial Release Candidate

**Outcome:** A stable, replayable paid build that works from a clean Steam install. Endless is a Fluxbreak goal, not a Steam requirement.

| ID · priority · size | Work / status | Dependencies and acceptance evidence |
| --- | --- | --- |
| 3A · P0 · M | [ ] **Needs design decision:** Endless rules | Use [wave direction](../vision/wave_system.md#endless-mode-scaling) and M2 evidence. Agree on entry, continuing encounters, threat progression, termination, results, scoring, rewards and saves. Define soak duration, hardware, resolutions, frame-time and memory limits before testing. Do not assume Campaign rewards or a growth formula. |
| 3B · P0 · XL | [ ] Implement and soak-test Endless | After 3A, extend [run flow](../../scripts/autoload/game_flow.gd), [wave direction](../../systems/director/wave_director.gd) and results. Compare early and late encounter pressure beyond normal Campaign length. Verify increasing difficulty, continued upgrade behavior and correct endings. Repeat long sessions within agreed limits; compare memory, frame times and actor counts at equivalent loads. Recheck Campaign and Practice isolation. |
| 3C · P0 · L | [ ] Resolve blockers and validate the release build | Triage 2E immediately; after 3B run [candidate QA](../release/PRODUCTION_CHECKLIST.md#candidate-validation) on the final export. Retest relevant feedback, progression, save compatibility, displays, settings, input and every run flow. No open crashes, data loss, progression stops or essential input dead ends. Record remaining non-blockers. |
| 3D · P1 · M | [ ] Distribution, credits and review | After 1G and 3C, reconcile licenses, credits, dependencies, store claims and pricing. Configure SteamPipe depots/packages, launch options and only chosen integrations. Install from Steam, test and submit the default build; resolve findings and record approval against the candidate. |
| 3E · P1 · S | [ ] Commercial go/no-go | After 3D, use the [final checklist](../release/PRODUCTION_CHECKLIST.md#commercial-release) to verify both approvals, timing, price, support, launch communications and owner decision. A ready candidate is not a launched product. |

**Objective exit:** Record a passing candidate/build ID, clean Steam install and relaunch, save and input matrix, successful extended-run evidence, zero unresolved release blockers and completed pre-launch checks.

**Playtest judgment:** Does pressure stay understandable, with viable choices and reasons to replay, even late in a run? Address release-critical balance failures; ongoing refinement belongs below.

## Implementation baseline

### Recent milestones

- [x] `v0.5.7` (`673909f`): Logistics and offer checks. Refresh Stock and Blacklist are the implemented reroll/ban tools.
- [x] `v0.5.8` (`8545d67`, `fac3c4d`): refreshed Fighter Mk1, Heavy Bruiser and Drone Carrier flight models, added Shrike and Meridian hull definitions/layouts, staged Bay 07, added independent assisted A/D and analog right-stick strafing, reactive RCS plumes and Bluewake main exhaust.
- [x] `v0.5.8.1` (`75540d8`, `237fb5e`): menu music shutdown fix and Windows build/installer.
- [x] `v0.5.9` (`4209c50`, `55d5e04`): Laura, Trey, Roman, Cami and The Captain playable with individual models and unlocks, five selectable hulls, legacy progress mapping and animated pilot/ship selection in Bay 07. Windows build and installer recorded in Git, not a Steam release.
- [x] `v0.5.10` (Dec 16): Fire Control 1A–1C, Windows x86-64 release, console launcher and installer. Godot 4.7.2 import and 355 headless Fire Control checks passed after the version bump. Verified the embedded pack includes Fire Control and excludes `scripts/tests/`. The standalone executable loaded the main menu, world and Fire Control scenes, wrote version 0.5.10 to an isolated profile, closed normally and relaunched. Installer compiled; installation and uninstallation not tested.
- [x] `v0.5.10.1` (Dec 16): Bay 07 lighting hotfix. Reviewed all five pilots and ships with the existing menu music. Passed 354 menu assertions, four shutdown cases and 355 Fire Control checks. The standalone Windows build loaded the updated hangar and shaders, closed normally and relaunched. Installer compiled; installation not tested.

See [the roster and loadouts](../vision/pilots.md), [Hangar transitions](../../scripts/main_menu/hangar_preview.gd) and [flight behavior](../vision/gameplay.md#flight-and-automatic-targeting). Regression sources include `main_menu_checks`, `menu_shutdown_checks`, `strafe_checks`, `rcs_checks` and `bluewake_checks` in [scripts/tests](../../scripts/tests/). They do not establish physical-controller usability, visual quality or release performance.

### Earlier gameplay and presentation work

- [x] Main Menu, Hangar and Play navigation and the original Fluxbreak title/logo. The earlier passive Hangar presentation has been replaced by Bay 07.
- [x] Four factions with regular enemies, bosses, wave decks and short Practice encounters: Machines, Mercs, Bugs and Greys.
- [x] Campaign chooses one random faction for its two-stage run. Practice retains its faction selector.
- [x] Practice grants no Flux Anchors and contributes no persistent stats, score records, progression or unlocks.
- [x] First Campaign boss opens distinct Salvage Corridor and Assault Lane gateways with explicit paused briefing/confirmation, cancellation and working temporary route modifiers.
- [x] Boss arrival preserves existing enemies and stationary targets; boss defeat advances gateways/victory immediately. Confirmed sector transfer cleans the previous battlefield.
- [x] Corrected wave purchasing, mixed package accounting and prompt formation delivery; late-wave geometric quantity scaling and faster second-sector growth.
- [x] Lightweight lateral enemy spacing without physical body collision; independent approaches remain in use.
- [x] Faction durability/attack tuning, evasive tier-one flight and minions that survive their source's death without living/lifetime summon caps.
- [x] Shared bounded attack-field presentation for Mercs, Bugs and Greys; no redundant warning meshes or floating 3D warning text. Sporeling contact clouds use static inner sprites at 25% opacity and unchanged 50% boundary opacity, with independent poison ticks.
- [x] Reduced nanobot reward growth; independent swarms decay over 120 active gameplay seconds. Enlarged bright particle swarms and dark particle outlines improve visibility without merging drops.
- [x] Flight Camera settings from the main menu and pause, retaining the original follow-camera movement.
- [x] Pause stats and separate map/faction/purchased-upgrade sections; stage helper text fades from gameplay after about 30 seconds and remains at the top of pause.
- [x] Compact faction/name durability plates with a blue shield upper half, red hull lower half and distance-based shrinking.
- [x] Information panels for enemies, weapons, ships and pilots. Discovered enemies and eligible weapons/ships use reusable rotating previews and details pages; the separate Information pilot icons remain placeholders, not the animated Hangar models.
- [x] Debug HUD processing disabled while retaining its implementation for later use.
- [x] Upgrade Logistics: permanent purchases grant up to three Refresh Stock uses and one Blacklist per run. Shared POI offer rules cache choices/base prices, preserve the separate weapon offer, and apply family exclusions across stations and sectors.

For the wave/salvage work, Phases 1, 2, 4 and 6 are implemented; Phases 3 and 5 were explicitly skipped after playtesting; Phase 7 remains deferred and disabled. See [the implementation record](wave_salvage_enhancements.md). This roadmap does not reactivate the skipped phases.

## Risks and open scope

- **Fire Control — Needs verification:** Mouse, keyboard and simulated gamepad events passed; no physical controller was connected. Check button placement and device switching on hardware. Grayscale captures show letters, counts and padlocks without color; playtest their legibility in combat. Check beam damage uptime against moving targets and tune unlock prices before capture.
- **Existing locomotion check:** [Tier-one locomotion](../../scripts/tests/tier1_locomotion_checks.gd) measured about 66 m/s average lateral speed for the Merc Corvette's natural attack cycle against a >70 m/s expectation on `55d5e04` and 1A–1C. This was the only failing suite of 24 in the 1C regression run (65.9 m/s). Investigate separately during balance validation; Fire Control does not change movement or thresholds.
- **Onboarding:** No standalone interactive tutorial or dedicated death breakdown was found. Victory displays `YOU WON`; destruction leads back to the menu. If testers cannot explain the outcome, improve feedback before signing off 2E. Do not assume a new results system is required.
- **Creative scope:** The October 27 goals for adaptive music, dialogue and emotional introductions still guide [presentation](../vision/vision.md#music-and-character-direction). Five playable pilots are complete. Five vignettes and two additional tracks are in M2; the scope of reactive dialogue and adaptive music still needs owner direction. Prototype before multiplying work.
- **Endless:** [Enums, a loop fallback and a HUD label](../vision/wave_system.md#endless-mode-scaling) exist, not a selectable mode. `GameFlow._run_allows_progression()` excludes Practice, not every future mode. Decide persistence explicitly. Uncapped summons, concurrent attack fields and separate swarms make sustained load a risk even if a short encounter performs well.
- **Distribution:** Windows export history is not clean-machine or Steam evidence. No SteamPipe manifest or Steamworks runtime integration was found in the project source. Minimum specs, input claims, asset provenance, notices and survey answers need [candidate-specific checks](../release/PRODUCTION_CHECKLIST.md). Store/distribution setup is required; API features are optional.

### Baseline balance to recheck in M2

In the October 27 playtest, a fresh Rookie/Fighter run felt challenging through about wave 10, while a meta-invested Ace/Heavy Bruiser delivered a power fantasy. Recheck with Laura/Fighter Mk1 and Trey/Heavy Bruiser today; the historical observation does not establish current balance.

Campaign's random faction can encourage restarting until an easier matchup appears, potentially making progression farming more efficient than accepting varied runs. Compare outcomes and rewards by faction and progression level. Decide whether encounter/reward balance or another policy needs adjustment after measuring the issue; do not assume random selection alone solves it. Practice remains progression-free, and this concern does not authorize restoring Campaign faction selection or adding a restart penalty.

## Optional and post-release backlog

**Deferred.** None of these is a release dependency. Preserve existing behavior unless work is explicitly selected. Baseline fairness, working progression and release-blocking balance fixes belong in 2E/3C; ongoing tuning and added complexity belong here.

| Area | Retained possibilities and boundaries |
| --- | --- |
| Content | Additional bosses and weapons, wider weapon variety, more faction variants, a fifth faction with its own deck, and [Ghost](../vision/pilots.md#ghost--optional-future-concept). No extra roster required. |
| Builds and progression | Deeper ship and pilot customization, more progression depth, cross-weapon upgrades, expanded synergies and continuing balance passes. Show which player, weapon and minion stats each choice affects. |
| Fire Control | [Later options](fire_control_design.md#outside-m1) include saved presets and a beam lock-retention upgrade. M1 has neither sticky beams nor station-based Fire Control unlocks. |
| Combat | Ammo specialization, damage types, resistances and related interactions; elite/special roles with readable indicators; faction-stage modifiers distinct from the active Salvage/Assault route effects. See design notes below. |
| Utility and POIs | More ship-specific or general abilities, an activated or single-use purchasable nanobot magnet (not the existing passive pickup upgrades) and new docking opportunities. Costs, controls and cooldowns undecided. |
| Presentation and settings | In-run audio/performance settings beyond existing camera controls; further ship, weapon, pilot and enemy art beyond 1D. Prefer self-authored work; commissioning or licensing is optional. |
| Save protection | Explore encryption and a dedicated location for `highscore.cfg` outside `%APPDATA%\Godot\app_userdata\Fluxbreak`. Preserve progress, selections, currency and records through migration. Local encryption deters casual edits; it does not establish trusted scores. |

### Retained expansion ideas

#### Additional POIs

- Salvage beacon: remain nearby while it extracts resources and attracts enemies.
- Refit station: exchange an acquired upgrade for a choice from another family.
- Bounty relay: accept an optional dangerous encounter for a known reward.
- Show purpose, cost and reward before commitment; build on the existing docking/economy flow.

#### Special Units and Counterplay

Merc shield support, escort carriers, Bug brood production and Grey coordination already exist. Expand those foundations where useful with repair/shield pulses, announced exploders or protectors with recovery windows. Positioning, range, movement, build choices and readable timing must provide practical responses within automatic combat. Indicators must stay legible in crowded late waves.

#### Ammo and Upgrade Specialization

Shield disruption, damage over time and splash are possible starting interactions. Keep player upgrades, enemy ammo effects and defensive options understandable, then test a small set before broad expansion. Preserve flexible builds rather than requiring one correct counter for each faction.

## Related Records

- [Vision guardrails](../vision/vision.md)
- [Fire Control design](fire_control_design.md) and [implementation plan](fire_control_implementation.md)
- [Pilot identities](../vision/pilots.md) and [narrative foundation](../vision/lore.md)
- [Gameplay](../vision/gameplay.md), [systems](../vision/systems.md), [upgrades](../vision/upgrade_system.md) and [factions](../vision/factions.md)
- [Wave pressure and salvage implementation](wave_salvage_enhancements.md)
- [Faction tuning history](faction_balance_pass.md)
- [Camera settings](camera_settings.md)
- [Production and Steam Direct checklist](../release/PRODUCTION_CHECKLIST.md)
