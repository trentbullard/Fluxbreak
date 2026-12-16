# Fire Control — player experience and rules

**M1 design, implemented in v0.5.10.** Track verification and release status on the [Steam release roadmap](next_gameplay_milestones.md#milestone-1--steam-store-presence-and-coming-soon). See [implementation and verification](fire_control_implementation.md) for code references and acceptance tests.

**Fly the ship; configure the weapons while paused.** A fire group is a set of mounted weapons sharing one distribution and one priority. The player never picks a target, aims a turret or cycles modes in flight. A group of one gives a weapon its own rules without a second layer of overrides.

For example, put two pulse guns in **A · Spread / Weakest** to clear damaged ships, a beam in **B · Focus / Boss First** and a laser in **C · Focus / Neutral First** to harvest salvage. When no boss or salvage is in reach, those groups can still fight.

## What the player owns

| Flux Anchor meta-upgrade | Fresh profile | Effect across future runs |
| --- | --- | --- |
| Distributed Fire Control | A available | Each of nine tiers unlocks the next letter, B through J. All distribution and priority choices work with A alone. |
| Drone Command Link | Off | One purchase enables group control for every drone **bay** from the next run onward. Independent of group capacity; useful even with only A. |

Use the permanent upgrade screen between runs, not station offers or consumable Logistics uses. Keep the existing purchase/refund flow there. [Playtest prices](../vision/upgrade_system.md#weapons-and-fire-control) should make B accessible early. Check the value of I and J as spare configuration slots. Ten groups do not increase the eight-mount limit.

| Event | Result |
| --- | --- |
| Start Campaign or Practice, including a restart | Use purchased capacity and drone access. All unlocked groups start at **Spread / Default**. All controllable starting weapons join A. Practice earns no permanent progress. |
| Buy a weapon | Inherit the **first mounted weapon's group**, even when A is empty. Do not use the selected group or the lowest occupied letter. If the first weapon has no usable group (e.g. an autonomous bay), fall back to A. A locked bay stays autonomous. |
| Move the last weapon out of a group | Keep its rules and letter available for the rest of the run. No renumbering. |
| Change sectors | Keep assignments and rules, including empty groups. Forget old targets and evaluate the new battlefield with the new ranges. |
| Reset Defaults | Restore all current-run group rules and move controllable weapons to A. Keep purchases, unlocked capacity, drone access and the equipped build intact. |
| End or abandon a run | Discard assignments and rules. Do not save them with the pilot, ship or starter loadout. |

## Pause and HUD

**Pause → Fire Control** opens a dedicated page. The highlighted button below the right-hand modifier panel stays in place while modifiers scroll. It shows occupied versus unlocked groups, e.g. **2 / 3 active**. Click it or press **Up** from Resume, then confirm. **Right** from Main Menu or Quit also reaches it; **Left** returns to Resume.

Example with A selected, B occupied, C available, D–J locked and Drone Command Link not owned:

```text
FIRE CONTROL                                           3 / 10 UNLOCKED

 [ A 2 ]  B 1    C 0    D #    E #    F #    G #    H #    I #    J #

 GROUP A
 Distribution                  ◀      SPREAD       ▶
 Priority                      ◀      WEAKEST      ▶
 Pick the lowest remaining hull + shields first. Spread across
 different targets where possible.

 WEAPON ASSIGNMENTS
 01   Pulse Gun Mk I                                ◀  A  ▶
 02   Pulse Gun Mk I                                ◀  A  ▶
 03   Particle Beam Mk I                            ◀  B  ▶
 04   Drone Bay Mk I                                AUTO · WEAKEST

 [ RESET DEFAULTS ]                                         [ BACK ]
```

The brackets indicate selection and `#` stands for a **flat padlock icon**, not literal UI text. Use the game's dark panels, thin luminous edges, high-contrast type and restrained accents.

- **All ten letters are buttons.** An occupied button shows the weapon count; an unlocked empty one has an outline and a visible zero and is still editable. Locked buttons are gray, show a padlock instead of a number and cannot be selected. Explain the Flux Anchor unlock without requiring focus on a disabled control.
- **Selection is not focus.** A thick bottom edge marks the group being edited. A separate outline tracks keyboard or controller focus. Selecting a letter changes the editor, not membership. All equipped weapons appear in mount order, including duplicates.
- **Edit in place.** Arrows cycle through choices; group arrows wrap through unlocked letters only. With only A, show A without implying another choice. Update counts, badges, the selected rules and their plain-language explanation immediately. Moving a weapon does not change which group is being edited.
- **Mouse, keyboard and controller:** click or navigate and activate a group; use left/right on a selector and up/down between rows. Keep the focused row visible at eight weapons. Back, Escape or controller cancel returns to Pause with focus on Fire Control. No Save, Apply or rollback on this page. Combat stays frozen; the final configuration governs the first assignment on resume.
- **HUD:** put a high-contrast group letter on each controllable weapon chip. Give A–J distinct accent colors, consistent across the HUD and editor. A locked drone bay gets only the flat padlock in that position. Keep names, beam `LOCK`/`STACK`, drone charge and warnings legible. No background patterns. The letters, counts, selection and locks must all read in grayscale.

## How groups choose targets

**Priority ranks candidates. Distribution decides who gets them.** Reevaluate automatically on each assignment update (currently about 0.10 seconds of gameplay), not per rendered frame or per hit. Every group reads the same snapshot of remaining health and positions, then checks each member's reach. No credit for damage still in flight, no reservations between groups and no dependence on which group runs first.

| Priority | First choice among reachable targets |
| --- | --- |
| Default | Range-aware general targeting. Spread prefers base range before extended range among unused targets. Focus favors a target reachable by the most members in base range, then by the most in total, then nearest. |
| Closest | Shortest distance from the ship. |
| Farthest | Greatest distance from the ship, still within the member's reach. |
| Weakest | Lowest remaining hull plus shields, not a percentage or maximum HP. |
| Strongest | Highest remaining hull plus shields. A durable wreck can win. |
| Boss First | Prefer bosses, then fall back to ordinary eligible targets. |
| Neutral First | Prefer destructible neutral objects, then fall back to ordinary eligible targets. |

Keep neutral asteroids and wrecks in the ordinary pool, including health comparisons. Neither category preference is an exclusive filter. For equal priority, prefer nearer targets, then a stable identity to avoid arbitrary changes on ties. Never assign something outside a member's effective reach. If nothing qualifies, clear the assignment and reacquire automatically when possible.

- **Focus:** pick one preferred target. Members that can reach it share it. A shorter-range member that cannot reach it takes its best reachable alternative rather than firing out of range or idling unnecessarily.
- **Spread:** deal out preferred targets round-robin in mount order within the group. Take distinct reachable targets before reusing one; with one target everyone in range can share it. The first weapon gets first choice, not a guarantee that every weapon attacks the weakest target.

**Spread restarts at the head of the current ranking on every pass.** Only mounts within that pass take turns. An unchanged field produces the same assignments, so a timer alone cannot prevent a beam from acquiring. A changed ranking, membership or range can change the result for **any** weapon. There is no beam exception.

### When another group changes the ranking

Both targets are in range. Group A uses Weakest. Group B uses Closest and damages the nearer target Y between updates.

| Snapshot | X hull + shield | Y hull + shield | A: Focus, two weapons | A: Spread, two weapons |
| --- | ---: | ---: | --- | --- |
| Before B's hit | 20 + 0 | 35 + 10 | X, X | X, Y |
| After B's hit | 20 + 0 | 12 + 0 | Y, Y | Y, X |

Group A changes on the next update, even though X is still valid and B is still attacking Y. Shots already fired are not redirected. No cooldown is refunded.

## Weapon behavior

**Particle beams always obey the group.** No unlock, sticky lock, grace period or automatic preference for an existing target. Reassignment interrupts acquisition or an established lock, clears ramp stacks and starts acquisition on the new target. Losing the target clears lock progress. If the group still chooses the same target, do not restart acquisition or erase stacks simply because rules were edited.

This is an intentional tradeoff. A mixed Weakest group may repeatedly interrupt its beams. Buying another group lets the player choose a more stable policy for the beams, not immunity to retargeting. Watch effective damage and time spent acquiring in playtests, especially with The Captain's starting pair.

**Drone bays are autonomous until upgraded.** The padlock means group control is unavailable, not that the bay cannot launch. Show `AUTO · WEAKEST` **instead of** a disabled selector. The bay chooses the weakest eligible target on acquisition, including neutrals. It occupies no group slot and does not reserve a Spread target.

**With Drone Command Link**, replace the padlock with the group letter and the automatic label with the standard selector. Count each bay once regardless of drone count. The group's current bay target guides launches and reacquisition. Deployed drones keep valid targets and their existing movement, attack, charge, return and redock behavior. A bay changing its preference does not recall or redirect an engaged drone.

There is no in-run unlock in M1. If control is ever granted to a mounted bay mid-run, use the same first-weapon inheritance rule as a new purchase, not a separate default.

## Outside M1

Saved group presets, individual weapon overrides, per-drone controls, in-run or hybrid unlocks, neutral exclusion filters and patterned badges are out of scope. Reserve `LOCK-STICKY` for a future beam retention upgrade, and show it only if the player has acquired that upgrade.
