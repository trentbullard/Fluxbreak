# Fire Control — implementation and verification

Follow [M1 tasks 1A–1C](next_gameplay_milestones.md#milestone-1--steam-store-presence-and-coming-soon) in order. The [design](fire_control_design.md) defines player behavior; this plan maps it to the v0.5.9 baseline and subsequent changes. Record completion and revision evidence on the roadmap, not in a second progress tracker.

## Baseline and risks

- In v0.5.9 the [ship](../../scenes/ship/ship.tscn) used `assign_mode = 2`, a global rotating cursor and a beam retention exception. With two weapons and three contacts, the old rotation could yield XY → ZX → YZ at 0.10 s intervals. Removing only the exception would interrupt [Particle Beam Mk I](../../content/data/weapons/particle_beam_mk1.tres) before its 0.5 s acquisition and 0.5 s first damage interval.
- An isolated Godot 4.7.2 probe reproduced two baseline typed-array errors. `FOCUS_ONE` passed an untyped aggregate to a typed helper. `FOCUS_PER_TEAM` read an untyped registration bucket as `Array[PlayerTurret]`. Both now use typed member arrays and the same assignment code as the live ship.
- [Drone bays](../../scripts/weapons/drone_bay_weapon_runtime.gd) can use the detector independently. Counting an autonomous bay or stowed assembly in a group would distort coverage and take a Spread choice away from a controllable weapon.

## 1A — purchases and run state

### Permanent capabilities

1. Two [MetaUpgradeDef](../../content/defs/meta_upgrade_def.gd) resources in the existing [catalog](../../content/data/meta_upgrades/meta_upgrade_catalog.tres) use stable IDs: `fire_group_capacity` (0–9 purchased tiers) and `drone_command_link` (0–1). Neither modifies stats. Prices are authored in the resources for playtesting.
2. Reuse the [Upgrades panel](../../scripts/main_menu/upgrades_panel.gd) and [GameFlow](../../scripts/autoload/game_flow.gd) transaction, wallet and `meta_upgrades` save section. Show the resulting available group count, not “uses per run.” Do not repurpose Quantum Targeting Computer (crit chance), alter Logistics, introduce a station upgrade or change offer weighting.
3. At run start, read purchased levels, clamp to the supported bounds and add the free A to capacity. Missing keys on an existing profile mean A only and autonomous bays. No save reset. Keep purchases separate from run history and transient selector values.

### One owner for each piece of state

| Owner | Responsibility |
| --- | --- |
| [RunState](../../scripts/autoload/run_state.gd) | Snapshot capacity and bay access, initialize a distribution/priority pair per unlocked letter. Keep rules independent of occupancy. No persistent target references. |
| [TurretHardpointManager](../../scripts/ship/turret_hardpoint_manager.gd) | Own membership on the run's cloned mounts. Map `team_id` 1–10 to A–J. Address duplicate weapons by mount, not by weapon ID. Mirror to [assembly](../../scripts/weapons/turret_assembly.gd), [turret](../../scripts/weapons/player_turret.gd) and controller registration. |
| [TurretController](../../scripts/ship/turret_controller.gd) | Own detection, ranking and transient assignments. Derive active membership from equipped, controllable mounts only. The pause page and HUD display state; neither stores another authoritative copy. |

Initialize against the actual launch in [world bootstrap](../../scripts/world/world_bootstrap.gd) / `GameFlow.start_new_run`. [Ship](../../scripts/ship/ship.gd) also calls `RunState.start_run` during setup, and menu selection can rebuild the loadout before launch. Make initialization repeatable; never reset group rules on `stage_changed`, HUD rebuild, pause or purchase.

Keep `push_weapon` / `_default_team_for_new_mount` as the inheritance path. Read slot 01 before insertion, validate it against available groups and use A if unusable. A future mid-run bay unlock would use this same decision before activating membership; no such purchase path is needed now. Removing or realigning mounts must keep surviving assignments attached to the correct weapons.

Use a membership-only edit: unregister the old group, update the run mount and mirrors, register once, notify views and invalidate affected assignments. Do **not** call `apply_weapon`, `swap_weapon` or `_realign_and_apply_current` merely to change a letter. Re-equipping can reset runtime state. Apply Reset Defaults as one coherent change; do not mutate shared loadout resources.

**Integration:** [FireControlState](../../systems/mounts/fire_control_state.gd) is owned by `RunState.fire_control`. Use `set_group_rules` for policy, `get_fire_group` / `set_fire_group` on the manager for zero-based mounts, and `reset_defaults` on the state for rules and membership together. Group zero is reserved for unused or autonomous mounts. Observe `fire_control.changed` for edits and the existing `EventBus.weapons_changed` for loadout changes.

**Regression:** run [run_fire_control_checks.ps1](../../scripts/tests/run_fire_control_checks.ps1) with `GODOT_EXE` set. [The first two phases](../../scripts/tests/fire_control_checks.gd) run in separate processes against a shared isolated profile. They exercise real purchase rows, save/reload, group limits, both Campaign routes and Practice. With identical weapons in slots 01 and 02 assigned to C and B, a third must join C even with A empty. With an autonomous bay first, a controllable purchase joins A. The editor phase repeats these cases using the assignment arrows.

## 1B — assignment and weapon behavior

- **Ownership.** The [ship scene](../../scenes/ship/ship.tscn) uses `FIRE_GROUPS` (3). [TurretController](../../scripts/ship/turret_controller.gd) tracks contacts by instance ID, registers groups in mount order and publishes only final per-mount assignments. Detector exit, death, tree exit and sector change clear stale references. Locked bays and stowed mounts do not participate.
- **One snapshot per pass.** [FireGroupAssignment](../../systems/mounts/fire_group_assignment.gd) uses current nonnegative hull plus shield, ship distance squared, category and instance ID. Each priority shares a ranking across groups. A single-member group can use the top candidate without sorting a whole wave. [Focus and Spread](fire_control_design.md#how-groups-choose-targets) apply mount reach independently; no group reserves a target for itself. Default Focus uses base coverage, then total coverage. Explicit priorities never use that score.
- **Timing.** Normal updates run about every 0.10 s. Edits invalidate the result, not the equipped runtimes. The first controller or weapon update after resume resolves the final configuration once. Check detection, visibility and current reach at use, even between passes. [Projectiles](../../scripts/weapons/projectile_weapon_runtime.gd) use the result for the next shot only. [Beams](../../scripts/weapons/beam_weapon_runtime.gd) reacquire on a changed target, never merely on a changed rule.
- **Bays.** A locked bay queries its own [authored preference](../../content/defs/drone_bay_weapon_def.gd) on demand. Drone Command Link substitutes the bay's single group choice for launches and lost targets. Validity is independent of preference: a deployed drone can keep a different target. If the bay loses its current choice between passes, a partially discharged drone waits for reassignment while another contact is in reach, rather than redocking early. Radio reach is measured from the bay, not the muzzle. Extended-range discharge, idle launches and recharge still apply.

### Deterministic combat checks

The third phase of [run_fire_control_checks.ps1](../../scripts/tests/run_fire_control_checks.ps1) runs the [combat scene](../../scripts/tests/fire_control_combat_checks.gd). It steps equipped weapons on the ship against controlled contacts, then lets Godot drive the detector and both beam runtimes with a Machine boss and a neutral wreck. The pause check uses the run-state API, not the future menu.

| Setup | Expected result |
| --- | --- |
| Two equal-range mounts, two ordinary targets at different distances | Focus / Closest gives both the nearer target. Spread / Closest gives one each. Farthest reverses first choice. |
| Both mounts reach X in base range. Only one reaches Y, a boss in extended range. | Focus / Default gives both X. Focus / Boss First gives the longer-range mount Y and the other X. Remove X: the shorter-range mount gets no assignment. |
| One, then zero reachable targets; re-entry and destruction | Both can share one. Out-of-range mounts get a valid fallback or null. No stale shot, beam tick or invalid reference; reacquire on return. |
| [Cross-group health reversal](fire_control_design.md#when-another-group-changes-the-ranking) | Reproduce both rows, including shields. Reverse group processing order: identical results. Equal HP uses distance then stable identity. Simultaneous groups may share Y. |
| Boss, ordinary ship and tougher neutral wreck | Strongest can pick the wreck. Boss First and Neutral First pick their category, then fall back when unavailable. Weakest can pick a damaged neutral. No new spawn, lifetime or drop rules. |
| Two beams, three stationary targets, then switch rank during acquisition and again after ramping | Unchanged rankings allow damage. A changed assignment interrupts either state, resets stacks and reacquires. Same-target edits preserve progress. Repeat with a mixed group, single-member group and no extra capacity. |
| Roman's starting bays before and after the meta purchase | Autonomous bays take no group turns. Enabled bays consume one each. A newly launched drone follows the bay; an engaged drone keeps its valid target until loss or normal return. Test radio-only reach, loss, recharge and reacquisition. |

### Dense field comparison

December 16, 2026, Godot 4.7.2 headless, 1A vs. 1B working trees based on `55d5e04`. The same ship mounted eight Particle Beam Mk I weapons against 200 stationary contacts. Ten letters were unlocked. Each sample covered 360 fixed 60 Hz physics frames, stepping the controller every sixth frame (60 measured passes after five warm-ups). Times are **microseconds, p50 / p95**; each figure is the median of three runs with alternating test order. Frame time is elapsed wall time between physics frames in the headless fixture, **not** rendered gameplay time.

| Configuration | Assignment, 1A | Assignment, 1B | Frame, 1A | Frame, 1B |
| --- | ---: | ---: | ---: | ---: |
| A only, Spread / Default | 852 / 1,000 | 718 / 787 | 41 / 997 | 43 / 808 |
| A–H, Spread / Default | 855 / 898 | 484 / 543 | 41 / 939 | 44 / 573 |
| A–H, both distributions and all seven priorities | 844 / 1,156 | 1,059 / 1,471 | 40 / 973 | 44 / 1,235 |

The 1A controller ignored group rules. Distinct priorities cost more than the old global selection; shared Default was faster in both layouts. All cases held lock for 2,640 of 2,880 weapon-frames (91.7%, including acquisition) and delivered **80/80** damage ticks at forced full accuracy. No timer-driven interruptions. The separate reversal and beam cases deliberately change rankings. Recheck moving encounters and rendered frame pacing during playtesting.

## 1C — pause page and HUD

- **Entry and return.** The [Pause scene](../../scenes/hud/pause_menu.tscn) reserves a fixed footer below the right-hand modifiers. [PauseMenu](../../scripts/hud/pause_menu.gd) shows occupied versus unlocked groups. Up from Resume reaches it directly. Back, Escape, controller cancel or Pause closes the [modal](../../scenes/hud/fire_control_panel.tscn) and restores focus to the button. [PauseManager](../../scripts/autoload/pause_manager.gd) keeps flight paused; when a subsequent cancel resumes flight, holding that button cannot also initiate repair.
- **Live edits.** The [editor](../../scripts/hud/fire_control_panel.gd) keeps selection separate from focus. [Arrow selectors](../../scripts/hud/fire_control_selector.gd) change the run's rules or mount membership immediately, without a second loadout or Save step. Only unlocked groups can be selected. With A alone, assignment letters are read-only but both rules remain editable. Autonomous bays show `AUTO · WEAKEST`. Reset Defaults restores A · Spread / Default without touching unlocks.
- **Flight display.** [ShipHUD](../../scripts/hud/ship_hud.gd) updates existing [weapon chips](../../scripts/hud/weapon_chip.gd) on group changes. The [shared badge](../../scripts/hud/fire_group_badge.gd) uses a letter plus an accent, or a flat padlock for autonomous bays. The stack wraps to the available width, keeping names, `LOCK`/`STACK` and drone charges clear of flight instruments.

The [editor checks](../../scripts/tests/fire_control_editor_checks.gd) drive the real Pause page and HUD through mouse, keyboard and simulated controller events. They cover the [wireframe](fire_control_design.md#pause-and-hud), one-step edits, wraparound, reset, tab containment, inheritance, all-autonomous and A-only loadouts, locked versus empty groups, eight weapons and ten letters. In a live encounter after resume, both A guns focus the stronger wreck while the B beam attacks the nearer one.

## Evidence for M1

Run the [save-isolated Fire Control suite](../../scripts/tests/run_fire_control_checks.ps1) from the project root. It runs the [Godot import check](../../README.md#validate-imports), purchases, reload, combat and the editor. Omit `-OutputDirectory` for headless checks only. With it, Godot renders the editor and flight HUD offscreen, including small windows and grayscale comparisons.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\tests\run_fire_control_checks.ps1 -GodotExe $env:GODOT_EXE -OutputDirectory "$env:TEMP\fluxbreak-fire-control-views"
```

Repeat the [regressions](../../scripts/tests/) for Logistics, pause modifiers, camera settings, Practice progression and gateway transitions. Before store capture, playtest the button placement and focus return with a physical controller, switch devices mid-edit and check that letters, counts, selection and padlocks read without relying on color. Simulated inputs and grayscale captures do not replace those checks.

Repeat the [dense field comparison](#dense-field-comparison) in a rendered encounter with moving targets. Record assignment cost, frame times, beam damage uptime and any missed attacks. Distinguish genuine ranking changes from idle cursor churn. Record observed results, build and remaining issues against 1A–1C before store capture. Recheck [onboarding](../vision/gameplay.md#interactive-tutorial-plan) with a fresh profile; no purchase should be required to learn the page.
