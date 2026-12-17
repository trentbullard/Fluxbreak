# Fluxbreak · Builds that change how you fly

**Design proposal · 17 December 2026 · not implemented.** Based on the working tree at `84ed51c` plus local changes. Current values below are an audit of data and code, not measured win rates. All new values are starting points for playtesting. The [release roadmap](../../plans/next_gameplay_milestones.md) still sets scope; this is not a new Steam milestone.

**Keep the power fantasy. Make the player earn a particular kind of power.** By the first boss, a player should be able to finish three sentences: “My ship is absurd when ___. I'm in trouble when ___. I'd spend my next 2,000 nanobots on ___ instead of another gun because ___.” A generalist can still win by flying well. A specialist should be able to do something a richer generalist cannot.

**The short version:** give a fresh pilot two useful things they can afford at the same dock. Keep small upgrades, but buy each only once. Let each station type power **one** rule-changing circuit. Nanobots can buy a gun, keep a repair in reserve or replace a circuit when the enemy exposes a weakness. Pilot and hull perks suggest different ways to make the same three circuits sing. Prove that with one gun before touching the rest of the economy.

[Diagnosis](#what-the-current-game-rewards) · [Run rules](#the-run) · [Upgrades](#the-fifteen-families) · [Pilots and hulls](#who-is-flying-what) · [Nanobots and POIs](#what-nanobots-buy) · [Meta](#between-runs) · [Opposition](#the-enemy-gets-a-vote) · [Example runs](#five-builds-to-try-to-break) · [Build and test order](#build-and-test-order)

## Start with the same gun

Laura, Fighter Mk1, one Pulse Gun, no Flux Anchors. Put the **same two offers** in front of the player on two runs:

| Arms Factory · choose one | Flight decision | What goes wrong |
| --- | --- | --- |
| **Burn Pass** · 1,800 NB | Brake, line up a pass, then accelerate through the pack. For two seconds all your fire hits 70% harder. | Outside the pass you deal 10% less. Miss the window and you are deep in the pack with a cold gun. |
| **Rivet** · 1,800 NB | Hold a firing solution on one hostile for two seconds. Deal 35% more to it while contact holds. | Deal 15% less to everything else and during acquisition. Escorts, range breaks and bad priority choices waste the setup. |

One player wants strafe, fast acceleration and a clean exit. The other wants effective range, a defensible orbit and Focus. They should disagree about the **next** station, which salvage is worth chasing and, eventually, which gateway to take. Both work with group A alone. Neither requires a manual target, a new button or a new weapon.

**First experiment:** run that comparison, plus the current game as control, before building out the roster below. If pilots fly the same way and take the same next purchase, change the two rules. Don't author thirty more cards.

## What the current game rewards

The early skill check and the late snowball can both be real. The first asks a pilot to survive, collect decaying drops, reach a station and find something useful. Later, the same purchased modifier can improve every compatible mount, including ones not yet bought. More kills buy more of the same solution.

### A card can be a dud or a whole build

- The [station scene](../../../scenes/hud/upgrade_menu.tscn) loads **24 cards in 15 families**: 14 effective tier I, 10 tier II. Five families per station, 7/8/9 cards at Arms/Shield/Hangar. The [world](../../../scenes/world/world.tscn) supplies all four weapons. One purchase consumes that POI; leaving without buying preserves its stock and base prices. This existing opportunity cost is worth keeping.
- [Offer selection](../../../systems/upgrades/upgrade_offer_service.gd) checks tags, IDs, exclusions and purchase history, not whether the fitted weapons use the effects. Tiers are weights, not prerequisites. Both ranks can occupy one screen. Tier weighting reaches its endpoint at progression wave 11, well before the first local wave-30 boss. The per-POI-type family memory limits the weight of previous families when alternatives exist; it doesn't limit installed power.
- **Precision Targeting Suite I** adds **2.0** to 0–1 base accuracy; one copy caps it. Range falloff and evasion still apply. **Targeting Link Array I** adds **120 m of assignment reach**; the description says 120%, which the [card](../../../scripts/hud/foundry_card.gd) formats as +20%. **Emergency Shield Relays I** gives +70 shield, +3 regen and 4% less incoming damage for 920, versus +40 and +0.8 for 840 on **Adaptive Shield Matrix I**. At +80 NB the former is almost always the answer if both are affordable.
- **Overcharged Capacitors I** exists on disk but not in the station list. II can appear without it. **Drone Exciter Stabilization II** relies on its ID suffix for tier. Don't silently add I or reinterpret old IDs. **Maintenance Swarm Calibration** advertises stronger repairs; the [manual repair path](../../../scripts/ship/ship.gd) passes a flat amount, with no consumer of `HULL_REPAIR_MULT` found. Verify these in isolation before attributing a balance change to design.

**How often does the starter actually get three choices?** Exact enumeration of the ordered, weighted three-card draws for progression wave 1, no history, exclusions or discounts, Pulse only. “Live” means *any* applicable component now, not good value. Even Drone Exciter and Coherence Relay count as live for their range. The separate weapon is excluded.

| Station | At least one dead row | Fewer than two live rows at ≤1,000 NB | All three dead regardless of wallet |
| --- | ---: | ---: | ---: |
| Arms Factory | 71.6% | 25.0% | 0% |
| Shield Array | 90.3% | 45.4% | 2.6% |
| Repair Hangar | 58.1% | 21.0% | 0% |

Reproduce with weight 1.85 for I and 0.70 × 0.55 for unowned II. Multiply each draw's weight divided by remaining total, removing only that ID; sum over matching triples. Treat Flux Cascade, Phase Lock Stabilizer, Drone Redundancy Matrix and Drone Command Mesh as dead on Pulse. All **Pulse-applicable** I fit 1,000 even at +5%; no II fits at −5%. Drone Redundancy I can roll as high as 1,029, but is already excluded as dead here. These are conditional odds at a particular station, **not** how often a player docks on wave 1.

**Why another Capacitor can beat a new weapon.** [Capacitors II](../../../content/data/upgrades/upgrade_overcharged_capacitors_2.tres) adds 6/8 to min/max rolls, multiplies the shot interval by 0.8 and adds three crit points. [Beam ticks also consume shot interval modifiers](../../../scripts/weapons/weapon_stat_resolver.gd). Compare mean roll divided by interval, ignoring aim, crit, graze, travel, quantization, overkill, beam acquisition and ramp:

| One mount | Stock | One II | Relative rate | Two IIs if offered |
| --- | ---: | ---: | ---: | ---: |
| Pulse | 9 / 0.25 = 36 | 16 / 0.20 = 80 | 2.22× | 143.75 |
| Laser Bolt | 18 / 1 = 18 | 25 / 0.80 = 31.25 | 1.74× | 50 |
| Particle Beam, zero stacks | 2.5 / 0.50 = 5 | 9.5 / 0.40 = 23.75 | 4.75× | 51.56 |

One 1,800 NB purchase can exceed the raw rate of **two** stock Pulse guns (72), before the 5,000 NB second gun. On a beam, the bigger roll then feeds its ramp. These are mechanical comparisons, not achieved DPS. Bays have a different snowball: a +1 drone modifier is consumed **per bay**; +1 flat damage on a 1-damage drone is huge. [Drone shots](../../../scripts/weapons/drone_controller.gd) apply damage directly, not via the gun crit roll. Don't balance “on crit” around a fictional drone crit.

### Approaches

| Approach | Benefit | Tradeoff |
| --- | --- | --- |
| More pilot trees and permanent unlocks | Strong pre-launch fantasy | Solves too much before the random faction is known. Makes fresh runs wait for the fun. |
| A fixed rack for every part | Hard power ceiling and frequent replacements | Makes even modest handling upgrades compete for space; heavy inventory churn across two 30-wave sectors. |
| **Keep ordinary purchases; make the powerful rules compete at the three existing stations** | First choice is simple; specialists and hybrids remain possible. Reuse Foundry, POIs, Logistics and Fire Control. | Needs clear replacement previews, bounded ordinary gains and something worth buying after the first boss. Recommended. |

## The run

**A kit improves a number. A circuit changes a rule. A weapon conversion changes a job.** These are labels on existing purchase rows, not three new menus.

| When | What the player decides | Constraint |
| --- | --- | --- |
| Launch | Pilot, unlocked hull and starter as today. See their two passives and the first job each suggests. | No class lock, paid prerequisite or forced build selection. Campaign reveals its one rolled faction on launch. |
| Waves 1–4 | Keep enough NB to repair, or take an affordable **kit** that changes the first fight. | One small opening concession to test below. No sector-wide difficulty cut. |
| After two station purchases **or** progression wave 5, whichever first | Newly rolled stations offer **circuits**. Commit, take a cheaper kit, buy the weapon, or walk away. | **One active circuit per station type**: Arms, Shield, Hangar. Never more than three. |
| Mid-sector to boss 1 | Buy complementary kits and mounts. Set targeting to suit the plan. Change a circuit if the matchup exposes a hole. | Eight mounts as today. More mounts add coverage, not extra copies of a ship-wide trigger. |
| Gateway | Compare actual losses as well as gains. Choose which weakness to live with; carry NB through. | Don't add a second blocking dialog or a free stat reward. |
| Sector 2 | Specialize **one** weapon family, budget for the finale, or change course through a refit. | Conversion is an optional later slice. No endless ranks or mandatory second-sector damage tax. |

**Installation rules**

1. Each kit is buy-once per family per run. Keep it across sectors. Treat the whole available kit set as one power budget; assume a good scavenger eventually buys all of it. No escalating piles of unconditional reductions, yield or flat damage.
2. Repurpose the old II price band as named circuits instead of a stronger copy. No prerequisite I, no hidden grant of I. A kit and circuit of the same family can coexist. Replacing a circuit removes the old benefit **and** cost, not the kit. Pay the quoted cost; no resale, stash or free toggle. Freeze purchases while confirming. Show exactly what's lost.
3. Ship-wide rules count once across projectiles, ticks and drone hits. “Hostile damage” includes direct guns, beam ticks and deployed drones unless narrowed on the card, never damage to neutrals. Drones keep autonomous targeting without Command Link. Extra groups are convenience, never proc requirements.
4. Keep ordinary stats in their current layers. Sum new conditional percentage bonuses and penalties against the same resolved hit, not against each other. Start with a +100% ceiling on this **new conditional damage bucket** and a 0.5× floor. Existing crit, ramp, cadence and hit rules remain separate. Log how often the guard is touched; show wasted overlap before purchase. No recursive triggers, money from bonus hits, free health on a max-stat increase, or cooldown reset by pausing, group edits or swapping.

### The first two circuits, precisely

- **Burn Pass:** below 35% of the hull's stock forward speed for 0.5 s arms it. Cross 65% in actual flight speed to start the 2 s burst; 6 s minimum between starts, rearm required. Count strafe and reverse in actual speed; don't read the boost key. Use stock speed so an upgrade never raises the bar. A mistimed pass spends the window even if nothing is in range. Show `ARMED → HOT 2.0 → COLD`.
- **Rivet:** first positive primary hit claims one hostile. Hits on it refresh a 1.5 s contact timeout; other hits don't steal it. At 2 s from first hit, only that target gets the hot rate. Death, invalidation or timeout releases it; start over on the next hit. Never force targeting, retain a beam lock or refund a shot. Show `PIN 1.3 / 2.0 → SET` and identify the pinned target without a new field effect.
- Sample at damage resolution; the claiming hit is cold. On an ideal two-second attack pass, Burn is 1.70× versus Rivet's 0.85×. Across twelve seconds of uniform continuous fire, two perfect passes average 1.17× versus 1.27× for unbroken Rivet. The advantage should **reverse**. Verify real movement, misses, ramp resets and enemy density rather than tuning from those ideal bounds alone.
- **Check the geometry.** A Fighter crosses the speed threshold at 260 m/s. A straight pass through a stationary target's 180 m opening Pulse radius gives at most 360 / 260 ≈ 1.38 s inside range at constant threshold speed. A curved pass, a well-timed acceleration or more reach can extract more of the window. If new players trigger entirely on empty space, try arming on speed and spending on first hostile contact within 3 s instead.

### Make three rows mean three different things

- **Opening:** guarantee two distinct live kits costing at most 1,000 NB each before discounts when the pool allows. Reserve these spots from kits whose full price range fits the ceiling. Roll a third different live family. If the station is short, borrow a compatible handling or protection kit before showing fewer. Don't invent a passive for an unsupported weapon. No dead speculative rows; the separate weapon already offers a pivot.
- **First circuit decision of each type:** prefer two compatible competing circuits plus an affordable kit. Subsequently prefer one build fit, one alternative and one utility/counterplay choice. Rank by current equipment, active rules and revealed conditions, not just past spending. Use existing tier and memory weights *within* these pools. Bias, don't guarantee a named combo. Offer a real alternative even with no Logistics.
- **Fallback:** relax role, then station preference, never compatibility, family exclusion, already-owned kit, already-active circuit or distinct-family rules. When exhausted offer a relevant single-use service if available, otherwise fewer rows. Show a weapon separately, with occupied/free mounts and the next price. Don't require a new POI to rescue a stranded build.
- **Cached stock:** keep choices and rolled base prices on exit, even across unlock thresholds. If another purchase makes a cached row illegal, replace **only** that row once on revisit; compare live previews again at confirmation. No fishing by changing groups. Refresh Stock and Blacklist keep their current uses, fresh-choice and retained-price rules. Blacklist excludes both kinds of a family across stations and sectors without uninstalling anything. No filtering based on affordability that rerolls when NB changes.

Example after a previous commitment, before discounts:

```text
ARMS FACTORY                   2,300 NB       2/8 mounts
RIVET · replaces BURN PASS     1,800 NB   →     500 NB   1 repair
Pulse + Laser: hold one hostile 2 s for +35%; otherwise −15%.
Lose: Burn Pass burst and its cold penalty. Keeps both kits.
Alternative: Precision kit        880 NB   →   1,420 NB
Utility: Vectoring kit            850 NB   →   1,450 NB
───────────────────────────────────────────────────────────
Drone Bay · adds a mount        7,500 NB   short 5,200 NB
```

Show live destinations, current → new and any cap; distinguish **base range**, **assignment reach**, **bay radio**, and **drone laser**. In Pause, show active rules, triggers and their last payoff separately from the purchase log. Keep the cockpit to one small text/timer cue per active window, no extra prompts or color-only meanings.

## The fifteen families

The [current resources](../../../content/data/upgrades/) are a good vocabulary. Keep the names, art, station associations, starting price ranges and useful handling upgrades. **Do not replace all of this at once.** The right column is a proposed pool of competing rules, not fifteen new passives to stack. A dash means no new row needed. New circuits in families that only have I today are explicitly additional designs.

Use one shared event where it helps: **Break** = first time a hostile loses its last shield point, or first crossing of half hull if it spawned shieldless. Once per enemy life, including a lethal crossing. Never retrigger by letting shields grow back. This makes Bugs a different timing problem rather than immune to a whole build. A **fresh pickup** is a real swarm collected within 30 active seconds. No new status bar or damage-type matrix.

| Family · current base NB (I / II) | Kit direction · one purchase | Circuit option · mutually exclusive within station |
| --- | --- | --- |
| **Arms · Overcharged Capacitors** · — / 1,800 | Leave the unused 900 NB I out of the first pass. | **Burn Pass**, above. Replace the flat damage + cadence + crit package. |
| Precision Targeting Suite · 880 / — | Test +0.06 base accuracy instead of +2.0; make the intended unit explicit. | **Scatterglass:** a Break throws 25% of the triggering hit's actual damage to each of up to two nearby *other* hostiles. −10% direct damage. Great in packs, bad alone. |
| Targeting Link Array · 930 / — | Keep reach as a distinct choice: e.g. +80 m assignment only, still subject to falloff. | **Rivet**, above. |
| Drone Exciter Stabilization · 860 / 1,580 | Retain a small drone cadence improvement and player range; state both. No flat +2 on a 1-damage laser. | **Crossfeed:** drone damage paints one target for 2 s. A gun or beam hitting it adds 35% to that hit and recharges a returning bay; −15% drone damage. Requires both sources. |
| Flux Cascade · 950 / 1,850 | Beam only. Raise the stack ceiling *or* ramp slope, not both. | **Deep Burn:** double stack gain after 2 s locked, but misses lose twice as many stacks. Reassignment still resets. |
| **Shield · Adaptive Shield Matrix** · 840 / — | Keep the recognizable extra capacity; remove the need for a second shield kit that beats it at everything. | **Flywheel:** after 3 s without damage double regen until hit, but halve it under fire. Repositioning beats tanking. |
| Emergency Shield Relays · 920 / — | Smaller pool; emphasize regen only, e.g. +1.5/s instead of the current three benefits. | **Last Light:** when shields fail, restore 20% shield over 3 s. −15% maximum shield; 15 s cooldown, no overflow heal. |
| Reinforced Bulkheads · 820 / 1,240 | +35 hull, no blanket mitigation. Capacity is not healing. | **Dry Dock:** paid hull repair gives 4 s of 35% damage reduction; −25% shield regen. Can't trigger on full hull. |
| Drone Redundancy Matrix · 980 / 1,860 | Charge capacity only; no repeating per-bay count multiplier. | **Reserve Wing:** one extra drone per bay, but all discharge 30% faster. Show the total across fitted bays before purchase. |
| Phase Lock Stabilizer · 900 / 1,750 | Shorter beam acquisition; preserve loss on bad rolls. | **Damped Optics:** no stack loss on a graze and one less on miss, but −25% maximum stacks. No sticky targeting. |
| **Hangar · Salvage Magnet** · 780 / 1,380 | Keep pickup radius. Separate reach from yield and score. | **Hot Salvage:** +25% of fresh base pickup value, capped at 600 extra NB per ordinary wave. −15% pickup radius. Risk a close collection route. |
| Systems Optimization · 860 / — | Replace the simultaneous hull, shield and damage multipliers with repair efficiency, e.g. +8 hull per paid repair. | **Escrow:** lock 1,000 NB from the wallet for +20% shield regen and +10% base range. Give the principal back only when replaced. It cannot fund repairs while locked. |
| Vectoring Thrusters · 850 / 1,560 | Keep forward/reverse acceleration; don't add top speed and boost every time. | **Slingshot:** +30% acceleration above half shield, −15% below. Helps passes; makes retreat under pressure harder. |
| Drone Command Mesh · 900 / 1,620 | Keep +35 m radio. Make charge time and weapon reach separate choices. | **Long Leash:** +100 m command reach; lose 50% more charge beyond normal radio. A deliberate alternative to sustained uptime. |
| Coherence Relay · 920 / 1,800 | Keep a small player base-range benefit. Separate it from faster beam ticks and extra assignment reach. | **Strobe:** first two locked ticks 40% faster; later ticks 15% slower. Useful against targets that won't survive a full ramp. |

**Interaction limits.** Scatterglass uses a 120 m radius and one 1 s ship cooldown. Crossfeed consumes its paint, restores 2 charge to the lowest-charge grounded drone if any, and has a 1 s ship cooldown. Neither secondary hits nor summons generate Break rewards; spawned children remain real threats and legal damage targets. Extra hits resolve once, never trigger another hit, and kills retain exactly the target's normal reward eligibility. Apply opposing ramp changes to base values before rounding discrete stacks, once. Don't sell redundant loss reduction at zero.

### Sector 2: give an extra gun a job

If the three circuit choices hold up but the second sector becomes shopping for copies, test **one live conversion across the whole ship**. Fit to one mounted family, affecting every instance of that family. Don't raise the eight-mount cap or demand an empty mount. Offer one eligible pattern in the third row of fresh sector-two stations, retaining at least one normal alternative. Replacing one costs the advertised price, removes the old effect and lists affected mounts. Price a first trial around **3,000 NB**. All examples are optional, not prerequisites for the first experiment.

| Family | Conversion | Reason to mix or specialize |
| --- | --- | --- |
| Pulse | **Primer:** −20% damage. Three damaging shots on one hostile within 2 s prime its next non-Pulse hit for +60%, expiring after 3 s. | Short-range Pulse sets up a Laser, beam or drone; only offer with a consumer. One primer per target, consumed once. |
| Laser Bolt | **Salvo:** fire twice at 75% each, then wait 1.7× the normal interval. | Front-loads a pass. Long fights suffer; two shots can overkill the same scout. |
| Particle Beam | **Flash cut:** halve acquisition and cap stacks at half normal. | Spread becomes a viable cleanup choice without making it better at bosses than sustained Focus. |
| Drone Bay | **Tenders:** commit one drone slot per bay to service. Each completed return of a fighting drone restores 6 shield, at most once per 3 s ship-wide. | Spend clear speed on staying power. Requires at least one combat drone left per bay. No recall button or manual assignment required. |

These are sidegrades. Never guarantee a complete recipe. A bad roll should invite a different plan, not leave half of an unusable recipe installed.

## Who is flying what

### Pilots: habits, not weapon restrictions

Keep the [authored P/C/I and G profiles](../../../content/data/pilots/) and [character intent](../../vision/pilots.md). G tolerance already affects forward motion during hard turns. Perception, Charisma and Ingenuity are aggregated and displayed, but I found no corresponding gameplay payoff today. Give each a small, visible use and each pilot **one** memorable innate rule. Don't add a second attribute allocation screen.

- **Perception:** +0.5% weapon base range per point, including the bay's player-side reach, not a second multiplier on the minion laser. At 8, a 200 m Pulse becomes 208 m before sector effects.
- **Charisma:** −1.5% docking time per point, including revisits, multiplicative with the docking coprocessor. At 7, a 3 s first dock takes 2.685 s before meta. No general shop discount.
- **Ingenuity:** +1 hull per point per successful manual repair. Use `50 × repair multiplier + Ingenuity + flat kit bonus`, then cap to missing hull. Show actual healing, not just potential. Do not spend at full hull.

| Pilot · P/C/I · G tolerance/limit | Proposed innate | Temptation and counterpick |
| --- | --- | --- |
| **Laura** · 8/7/3 · 6/10 | **Second Wind:** after taking hull damage, the next real swarm within 10 s restores 15 shield. 12 s cooldown. | Teaches recovery on her first flight. With Meridian, bank a nearby swarm instead of chasing the far one. No money creation. |
| **Trey** · 5/4/8 · 7/12 | **Brace:** after shields break, halve subsequent hull damage for 2 s. Rearms only above half shield and after 12 s. | Hold a dangerous orbit or escape. Works on a fast shield-cycling Shrike as well as Bruiser. Doesn't cancel the breaking hit. |
| **Cami** · 8/8/3 · 6/10 | **First Blood:** first damaging contact with a fresh hostile at ≥60% stock speed adds 40% to that hit. One trigger per 2 s, ship-wide. | Pick off escorts with Laser, or use a heavy ship's long deliberate approach. Little value circling a lone boss. |
| **Roman** · 6/2/8 · 4/8 | **Scrambler:** Break also suppresses that survivor's regen and reduces its thrust 20% for 3 s. No effect on a committed movement or warning. | Bay control without requiring Command Link; try sustained Pulse on fast Bugs. No instant kill reward. |
| **The Captain** · 8/5/5 · 6/10 | **Covering Fire:** damage two distinct hostiles within 2 s to cut incoming damage 20% for 3 s. 8 s cooldown. | Spread is a defense. One weapon can trigger on successive enemies; isolating a boss gives it up. |

A named perk should matter more than a few attribute points. On the same ship, Cami already matches or exceeds Laura's three scores and G thresholds; their incentives must differ in play. Use one shared incoming mitigation floor (start at **40% damage still taken** after all reductions), never immunity. Test Trey + Dry Dock explicitly.

### Hulls: keep the physical differences

These are [base stats](../../../content/data/ships/) including [ShipDef defaults](../../../content/defs/ship_def.gd), not post-meta or sector values. Keep starter counts, handling, current unlocks and cross-pilot selection. Add one passive **instead of** another active input. Test against the current hull before moving its numbers.

| Ship · home loadout | Hull / shield / regen per s | Forward / lateral m/s | Proposed chassis rule and weakness |
| --- | ---: | ---: | --- |
| **Fighter Mk1** · 1 Pulse | 100 / 100 / 5 | 400 / 100 | **Lead Socket:** mount 1 alone deals +20% hostile damage, including its own drones if a bay. Helps the single-gun opening, not an eight-gun multiplier. Later mounts add breadth. |
| **Heavy Bruiser** · 2 Pulse | 140 / 70 / 3 | 320 / 65 | **Baffles:** below 35% stock speed, shave up to 12 damage from one hull hit every 5 s. Doesn't erase the rest of a spore cloud. Slow recovery is still a liability. |
| **Shrike** · 2 Laser | 90 / 90 / 5 | 410 / 135 | **Slipstream:** reverse from one signed lateral velocity above half its limit to the opposite half within 3 s for 12 shield, 6 s cooldown. No reward for tapping keys at rest. |
| **Drone Carrier** · 2 bays | 60 / 150 / 8 | 300 / 55 | **Recovery Deck:** collecting a fresh swarm restores 2 charge to one grounded drone, or 8 shield when none qualifies, every 6 s. Test *instead of*, not on top of, its current ×1.2 yield. Retain 60 m pickup radius. Fragile once stripped. |
| **Meridian** · 2 beams | 150 / 140 / 5 | 280 / 45 | **Stable Platform:** above 60% shield, +10% base range including bay reach. Losing the envelope forces a dangerously slow reposition. |

Preserve the [pilot unlock paths](../../vision/pilots.md) and last selections. Show why a pairing works, not a “recommended” power score. Compare pilots on one hull and hulls with one pilot, then test deliberately odd pairs. Do not balance only the five defaults.

## What nanobots buy

There are **two prices** for a purchase: NB and the consumed docking opportunity. In the [current world](../../../scenes/world/world.tscn) the spawner starts after 0.5 s and schedules another POI every 30–50 s. Travel, 3 s first docking, 5 s revisits, incoming fire and swarm decay are real costs. If players are already limited by docking time, increasing every price won't fix the snowball. Measure wallets **and** stations passed.

### Follow the money before changing drops

- [Reward rules](../../../scripts/autoload/run_state.gd): 100 NB per bounty scrap × (1 + 0.20 × combat intensity), ±15% for enemies. Basic Drone, Corvette, Sporeling and Probe each start at two scrap. Combat intensity can carry to the next sector; late payout factors reach 2.2× and 3.4× while more enemies also mean more swarms. No bounty for summoned children. Small Asteroid / Medium Wreck give 1,000 / 3,000 before decay and collection effects.
- Keep separate swarms and the [120 active-second decay](../../../scripts/drops/nanobot_swarm.gd). A 200 drop collected immediately on Approach is about **250** with Salvage Tide; at 30 s about **188**, and at 60 s **125**, ignoring variance. Four quick collections can buy a kit, or two normal repairs, not both. Don't force everyone to mine a 500-hull rock first.
- Current [repair](../../../scripts/ship/ship.gd): **500 NB → 50 hull, 5 s cooldown**. A max-hull upgrade doesn't refill missing hull. Keep the input and cost as the control; don't quietly allow station discounts on in-flight repairs.
- Kit and circuit quotes start from authored costs with ±5% cached variance. Current extra mounts cost **5,000 → 7,500 → 11,250 → 16,875 …** before discounts; keep the ×1.5 curve first. No free reset via a refit. Buying another gun should solve coverage or enable a link, not universally beat a kit or vice versa.

**Multipliers matter more than sticker prices.** [Meta levels](../../../systems/stats/stat_aggregator.gd) add percentage points within an upgrade, while separately installed multipliers can compound. With equal collection and identical stations, ignoring rounding:

| Current combination | Station buying power per unit of raw salvage |
| --- | ---: |
| Fresh neutral hull/sector | 1.00× |
| Max X-Ray Amplifier and Galactic Trade Certificates | 1.30 / 0.60 = **2.17×** |
| Add both Salvage Magnets | 1.30 × 1.20 × 1.35 / 0.60 = **3.51×** |
| Add Drone Carrier and Salvage Tide | 3.51 × 1.20 × 1.25 = **5.27×** |

That's a possible combination, **not** the average player. The number omits pickup reach, extra kills and easier docking. It does not apply to the repair cost. Magnet I's +20% alone recovers a 780 NB price after 3,900 NB of otherwise collected income, before counting its reach. That's why an unconditional early economy pick can crowd out strategy.

### A gentler first decision, not a gentler whole run

Test **better offers alone first**. If deaths still precede the first meaningful decision, try **Aggy's patch**: once in Campaign through progression wave 4, subtract up to **400 NB** from the first kit **or** manual repair, whichever the pilot buys first. Take it off the final discounted quote, minimum 1 NB. Never add funds to the wallet. Show which action will consume it, even in the repair HUD. No use on a failed action, full hull, reroll, weapon or circuit. Expires entering wave 5, no sector refill, no sale or permanent unlock. Practice retains its authored economy unless separately teaching this rule.

At 750 NB with no other bonuses, a list-price 880 kit leaves **270**; an emergency patch costs **100**, leaves **650** and the kit is full price again. Compare survival *after* either decision. If early repair always leads to a death spiral, make the concession repair-only rather than increasing all drops. If players have money but miss stations, improve the first station's approach cue or placement instead. If deaths happen before even one pickup, check starter reach and pressure, not shop prices.

### Spend under pressure

- **Reserve:** always show money left in units of *current* repairs. A fresh 3,000 NB wreck on Salvage at full value is 3,750. A 3,000 conversion leaves one repair and 250 NB; saving it leaves the player 1,250 short of the first extra weapon. That is a real route decision.
- **Hot Salvage** pays its capped bonus on remaining raw swarm NB, before other gains; never multiply the bonus. **Escrow** requires price plus principal available at confirmation. Reserve is shown separately; release returns exactly principal, not a pickup or reward. Clear at run end. No services, rewards or interest for holding a boss gateway open.
- **Late money:** try a preparation service only if wallets accumulate and meaningful purchases dry up. Example: **Field Cache**, 750 NB for the next two manual repairs to cost zero. One cache, consumes the POI, no stacking, no passive heal, normal cooldown, no kit credit or paid-repair triggers. Wasted if you never need repairs. Don't turn maintenance into mandatory wave-by-wave rent.

### New POIs, in priority order

Start as variants of existing station types and docking logic. **Show the stakes before travel**, reuse one cached offer per location, cap appearances and never displace the opening stations. No new currency. Ship one at a time only if the corresponding problem appears.

| POI | Offer and risk | Why it exists / guardrail |
| --- | --- | --- |
| **Refit Gantry** · first | After the first boss, show which installed circuit can be traded for one of two named eligible alternatives in that channel for **900 NB**. No extra installation. | Rescue a build that chose the wrong route. Once per sector 2; honor exclusions, no refund, preserve kits, no cycling the same deal. Test as a Hangar service before adding a map marker. |
| **Salvage Beacon** | Hold within 200 m for 8 cumulative seconds during a normal wave. A disclosed escort pack arrives at activation. Release a **1,500 NB** swarm to collect, not instant credit. | Turn positioning into income. One use; no bounty/score/Anchor credit on added escorts, no repeat spawn on exit, no boss or gateway activation. |
| **Bounty Relay** | Stake **500 NB** on destroying a displayed ordinary heavy within the next combat wave. Success earns a named circuit offer for **500 more**, not an extra channel; failure loses the stake. | Pay to pursue a known missing piece. Choose an authored, reachable target in the next formation, not a manually aimed weak spot. Refund the stake if no valid target spawns; never duplicate kill rewards. |

## Between runs

**Flux Anchors buy options and a little forgiveness; NB buys this run's power.** Preserve the [current catalog](../../../content/data/meta_upgrades/meta_upgrade_catalog.tres), staged Apply/Reset and full refund flow while testing the first slice. Current rewards use time, waves, eligible kills, bosses, stages and completion, capped at 225 before yield and softened for short runs. NB balance and score are not conversion inputs. Keep it that way. Never pay for idle salvage loops, restarts or Practice.

| Existing investment | Recommended treatment if the baseline tests justify changes |
| --- | --- |
| Distributed Fire Control, Drone Command Link, Refresh Stock, Blacklist | Keep free A, paid B–J, optional link, up to three refreshes and one blacklist per run. Never sell baseline compatible choices, a fourth circuit, or an extra conversion slot. |
| X-Ray Amplifier, Galactic Trade Certificates, Trawl Field, Docking Coprocessor | Keep comfort valuable. Trial +4% collection per X-Ray rank and −3% price per Trade rank: **1.12 / 0.85 = 1.32×** at max instead of 2.17×. Rename “drop rate” to “pickup value.” Test with unchanged radius/docking first; cheap travel also accelerates purchases. |
| Hull, shields, regen, mitigation, Combat AI, targeting, range, engines, G tolerance, repair | Test raw-power compression only after the new choices work. First comparison: half per-rank incremental bonuses on offense, pools, regen, reach and mitigation, same rank counts. Keep movement and handling as controls. Verify repair actually applies before repricing it. Check whether stacked defense can stand still through a boss pattern. |
| Auxiliary Bay Compartment | Trial a ship-wide pool of up to three extra drones assigned round-robin by mounted bay, rather than up to three per bay. Preview actual distribution; no count when no bay. |
| Flux Condenser | Keep Anchor yield separate. Compare Anchors per active minute by faction, death wave, route and investment. If buying yield first dominates, fold part into base earnings before considering a new reward rule. No restart penalty. |
| New horizontal unlocks, later | **Survey package** (trial 50 Anchors): see the separate weapon at the nearest POI before docking. **Service directory** (75): preview the next Gantry's options. Sell information, not exclusive combat solutions. Trial only when applicable POIs exist. |

A full profile should make more plans practical, not turn every run into the same shopping list. Preserve saved IDs, tiers, unlocks, selections, records and currency. If a tier's effect changes, disclose old → new and allow the existing full refund; if removing a tier, version the migration and credit its original cost once. Verify loading twice, Apply/Reset and an old save copy in isolation. No migration is needed for an experiment on disposable profiles.

## The enemy gets a vote

**Three things must be distinguishable.** Native faction behavior is always present. A **map condition** is a temporary sector rule. A **faction order** is a proposed enemy strength with an exploitable weakness. Today the [faction resolver](../../../scripts/enemy/enemy_stat_resolver.gd) returns an empty list and [Pause](../../../scripts/hud/run_modifiers_panel.gd) says so. Do not relabel existing faction stats as new buffs.

### Show the change at the gateway

The [Approach template](../../../content/data/stages/stage_perimeter_breach.tres) currently guarantees Salvage Tide and draws one each from single-entry bonus and penalty pools. That means all three apply. The [Campaign factory](../../../scripts/world/practice_run_factory.gd) **replaces** them with a fixed pair on each route; Solar Flare Front (−15% shield regen) is authored but isn't an extra hidden rule on those routes.

| Current sector | Actual effects | Decision to surface |
| --- | --- | --- |
| Approach | +25% pickup value, +15% forward/reverse top speed, −10% player weapon base range. | A stock 200 m Pulse starts at 180 m base, not 200. If starter deaths persist after offer fixes, separately test removing only opening Sensor Static. Don't buff all weapons globally. |
| Salvage Corridor | +25% pickups, −10% base range, more wrecks/utility opportunities, tighter escort batches. | **Keep** current yield and range penalty, **lose** the speed bonus. Stay for refit money, packs or fresh-pickup effects; decide whether you can handle the lost escape speed. |
| Assault Lane | +15% forward/reverse speed and +15% enemy max hull, more heavy formations and Arms/Shield opportunities. | Keep the speed, recover range, **lose** the pickup bonus. Better for uninterrupted contact. Hull pressure is not equivalent across Bugs and shield-heavy Greys. |

Show the projected ship's actual range, speed and pickup multiplier beside each alternative, not just percentages relative to a neutral map. Keep the current single random faction, both bosses, confirm/cancel and cached comparison. Route effects, conditions and any offer preview must never reroll by opening a briefing. Keep Practice's short faction lessons separate.

### One paired faction order, initially sector 2 only

Reveal the **same** order for both gateways before commitment. No launch trap or extra random penalty while players learn the opening. Start with one fixed pair per faction, initially regular enemies only; explicitly list any affected summons. Exclude bosses, preserve authored attacks, warnings, phases, reward rules and escape windows. Show the two lines in Pause and a short combat hint, not a permanent cloud of icons.

| Native pressure | Proposed order: enemy advantage → opening | Responses without a required item |
| --- | --- | --- |
| **Machines** · sustained accurate pressure | **Closed Loop:** +20% shield regen; −4 percentage points evasion while shields are down, floor zero. | Focus to stay ahead of regen and press the opening, or close range and clear easier drones before working on a Warden. Rivet likes the long contact; Burn Pass can skip the regen race. |
| **Mercs** · Frigate support, corridors and broadsides | **Underwritten:** escort Frigate shield pulses restore 25% more, still capped; Frigates have 15% less hull. | Position to bring support closest or weakest, or burst one recipient through the capped repair. Watch the committed lane rather than tunnelling on a healer. |
| **Bugs** · hull, clouds and persistent broods | **Open Carapace:** released Sporelings approach 10% faster; regular Broodmothers and Hive Queens take 25% more damage for 4 s after release. | Spread and kite through the pack or bring a mother into sustained fire during recovery. Break uses half hull. No payout for children, no clearing them on source death. |
| **Greys** · shields, forecasts, tethers | **Afterimage:** +15% shield regen outside recovery; no regen during their existing exposed recovery. | Reverse strafe after a forecast, close after the warning, or maintain pressure with bays while dodging. No invisible targets, longer slows or shorter tells. |

Never require selecting a specific unit by hand. Use [real Fire Control priorities](../../plans/fire_control_design.md): Strongest can select a wreck; Boss First and Neutral First are preferences, not filters; Spread needs multiple mounts to split simultaneous fire. Keep Group A usable and beam reacquisition honest. Validate each order × both routes under a fresh profile first. If the stacked disadvantage leaves no practical response, remove the order for that combination before adding a hard counter item.

## Five builds to try to break

These are testable hypotheses, not classes. Each row gives up a benefit another row wants.

| Run | Sequence and how to fly | NB / route decision and failure case |
| --- | --- | --- |
| **Knife pass** · Laura / Fighter / Pulse | Vectoring → Burn Pass → Flywheel. Enter hot, cross the pack, exit to reset regen; pick up a swarm on the way out. Add Laser for the approach. | Save for gun two over a third comfort kit. Assault keeps speed. Miss a pass against Greys and they regenerate while you turn. |
| **The rivet gun** · same Laura / Fighter / Pulse | Reach → Rivet → Dry Dock. Focus / Closest, orbit instead of leaving, switch to Boss First for the long contact. Add beam or a second Pulse. | Keep 500 NB liquid. Assault favors the long hold; a Bug escort pack can force a costly disengagement. The exact same starter now declines Vectoring for reach. |
| **Salvage escort** · Captain / Shrike / Lasers | Spread / Weakest, Scatterglass → Last Light → Hot Salvage. Make lateral reversals, stagger Breaks and collect fresh swarms. Optional second group handles neutrals. | Salvage for wrecks and packs. A lone boss turns off splash and Covering Fire. Sacrifice Hot Salvage for Slingshot or trade Scatterglass for Rivet before the finale. |
| **Signal theft** · Roman / Carrier / bays | Command Mesh → Reserve Wing. Bank for one gun before Crossfeed; without it, stay autonomous and try Rivet on durable contacts. Linked bays can Focus alongside the gun. | Salvage funds the gun but shortens base reach; extended sorties drain the reserve wing. Try Tenders only if losing shield is ending the run. Don't buy Crossfeed if mixed hits rarely land together. |
| **Siege battery** · Trey / Meridian / beams | Adaptive Matrix → Deep Burn → Damped Optics; maintain shields for range, hold Focus / Boss First, change position before a Merc salvo. | Escrow can keep reach online, but locks two repairs. If interrupted constantly, spend on Flash Cut and replace Deep Burn rather than keep pushing a ramp you never reach. |

## Build and test order

**Scope for a solo developer:** the first two steps below are useful even if the rest is cut. Keep this proposal in the roadmap's deferred build scope. Use M2/2E for evidence about fairness, onboarding and performance; don't make the deck, extra POIs or a new meta economy requirements for M1, M2 or Steam. No new weapons, damage-type grid, elite framework, input actions or Endless rules required.

| Step | Smallest deliverable | Decision before expanding |
| --- | --- | --- |
| **0 · Measure the current game** | Save isolated fresh, mid and invested profiles. Record offers and damage/collection at the checkpoints below. Verify the accuracy, range text, Capacitor catalog, repair and drone-scope discrepancies individually. | Distinguish a bad offer from inadequate cash, navigation or an overtuned fight. Preserve a control build and the original prices/drop curve. |
| **1 · Fix the opening choice** | Live-component preview, distinct-family offers and two real starter kit choices. Compare unchanged income against this change alone. Then test the one-time patch only if needed. | Players see a decision before dying without needing purchased Logistics. Don't simultaneously change wave budgets, repair cost, pilot bonuses and starting reach. |
| **2 · Prove one fork** | Test one Arms channel, Burn Pass versus Rivet. Substitute the new choice for Capacitors II in a test pool, not on top of it. No other circuit requirements. Provide the same test dock, funds and two options in both cases. | Players fly differently, disagree on purchase two and see the advantage reverse by encounter. If neither reaches a satisfying peak, increase conditional output before restoring general multipliers. |
| **3 · Prove a build** | Add Flywheel vs Dry Dock, Hot Salvage vs Slingshot, one cross-weapon option and the Break rule. Apply kit limits and rebudget the affected families in small groups. Test an ordinary Campaign through both bosses. | A coherent three-choice loop beats equal-cost random spending in its specialty. It must still fear a different situation. Check that the latter half has spending decisions. |
| **4 · Separate pilot from chassis** | Laura/Trey on Fighter/Bruiser first, with a single starter for controlled tests. Add other pilots and hulls one at a time; repeat with their real starter counts. | Another pilot changes a purchase on the same hull. Another hull changes the flight plan with the same pilot. Don't spend a perk to fix a defective starter. |
| **5 · Make the gateway matter** | Show route deltas. Trial Machines' paired order first on both routes; then the other factions. Add Refit only if good builds can't pivot. | No faction forces a weapon or makes restarting better than adapting. Both doors have advocates for reasons beyond payout. |
| **6 · Adjust the long game** | Compare full/zero meta, then trial the economy adjustment alone, then combat compression if justified. Fill in remaining circuits, conversions, services or POIs **only for observed gaps**. | Save compatibility, late pressure, build variety, new-player comprehension and frame-time checks pass. Keep or drop each experiment independently. |

### Keep the comparison honest

| Experiment | Exactly what stays in its pool |
| --- | --- |
| Control and step 1 | Control is the current 24-card catalog, unchanged. The offer-only comparison keeps those effects and repeat rules, reserving two live tier-I rows at opening. No kit caps, meta cuts or passive buffs yet. |
| Step 2 fixture | One matched 1,800 NB purchase: stock Capacitors II **or** Burn Pass **or** Rivet. No other II. Present the same follow-up kit choices after the timed fight. Test the decision separately from the current card's extraordinary raw output. If work stops here, keep this a fixture, not a partial Campaign replacement. |
| Step 3 full Campaign experiment | The 14 current I entries become single-purchase kits, using the stated family changes and otherwise their original values. Bench **all ten** original II effects. Enable only Burn Pass, Rivet, Scatterglass, Crossfeed, Flywheel, Dry Dock, Hot Salvage and Slingshot, initially 1,800 NB base apiece. No hidden legacy stacks. Reintroduce other families' II rows only as competing circuits. No conversions yet. |

**Protect the playtested difficulty curve.** At [combat intensities](../../../scripts/components/enemy_combat_scaling_director.gd) 6 and 12 the [current tuning](../../../content/data/scaling/enemy_combat_scaling_default.tres) gives enemies 5.2× / 9.4× base hull and 4.9× / 8.8× shields before route effects. Removing late stacking without replacing its *useful* power could make even a perfect build stall. Record a satisfying current run's clear times, repair pressure and boss times per starter. In the new pool aim to get within 15% of those times **in the specialist's favored encounter** at matched spend, while falling behind outside it. If every new plan stalls, first move power into successful windows, per-family effects or attainable mounts. If gaps are global, retest baseline weapon output separately. Don't simultaneously buff enemies, cut income and remove stacks. A failed comparison is a reason to keep the control.

### Where implementation belongs

- Extend [Upgrade](../../../content/defs/upgrade_def.gd) explicitly with kind, channel, compatibility and a typed optional rule definition; use stable family IDs, not substrings. Reference pilot and hull passives in [PilotDef](../../../content/defs/pilot_def.gd) and [ShipDef](../../../content/defs/ship_def.gd). Propose only the fields needed for the current slice. Avoid a generic scripting language, new autoload or hand-coded pilot × weapon matrix.
- [RunState](../../../scripts/autoload/run_state.gd) should distinguish **installed effects** from purchase history, which currently records IDs/text. Store active kit, channel and conversion IDs, limited uses and eligibility by run generation. Keep one ship wallet. [UpgradeOfferService](../../../systems/upgrades/upgrade_offer_service.gd) owns roll constraints; [PoiInstance](../../../scripts/poi/poi_instance.gd) owns cached stock. Use explicit seeded offer draws in tests: the current service uses global randomness, so seeding the run factory alone doesn't fix stock.
- Replace the [menu's](../../../scripts/hud/upgrade_menu.gd) ID-substring dispatch for new effects with one validated purchase operation. Recheck current stock, money, slots, family, target and preview at confirmation. Commit spend, removal, installation, history and POI consumption exactly once or none. Use the same live projection for previews and combat. Don't treat the historical list as active on a refit.
- Keep [StatAggregator](../../../systems/stats/stat_aggregator.gd) for durable numbers. Give each installed source a stable key. Rebuild the affected projection as one batch from immutable data, including pilot, ship, meta and kits, with sector effects projected once. A temporary smaller cap during replacement must not eat health. Never heal, refill drones or reset a beam as a side effect of previewing.
- Resolve conditional effects on actual hostiles through [enemy damage](../../../scripts/enemy/enemy.gd), with source mount/bay identity from projectile, beam or drone. Distinguish primary and secondary damage; use absorbed shield + actual hull removed, not overkill. Sample flight once per ship, timestamp contact events and reuse target candidates. No per-shot full-scene search, per-frame stat rebuild or per-drone HUD stream. Pause freezes timers. Sector change keeps installed choices, charges due and wallet, clears old contacts and pending hits. Death, restart and abandonment clear all run-only state.
- Cache one faction order with the [run and route setup](../../../scripts/world/practice_run_factory.gd). Apply static stats through the enemy faction layer after card modifiers; let existing Frigate, brood and recovery behaviors consume only relevant timing hooks. Preserve boss patterns and separate map/faction display. Update [vision](../../vision/upgrade_system.md) and roadmap status only after behavior is verified.

### What would convince us?

Use paired seeds and matched offers in a controlled combat fixture, then check natural Campaign runs where flight and kill speed change later waves. Keep a separate no-input/straight-line stress test. Compare **current**, **cheapest compatible**, **random compatible** and **deliberately synergistic** at equal spend, mount count, pilot, hull and meta. Don't give the random buyer deliberately useless cards. In full runs also compare equal *time*, since a build that earns more is buying a real advantage.

| Question | Record | Initial playtest target, not a claim |
| --- | --- | --- |
| Does the first decision arrive in time? | Time/wave to first pickup, 500/1,000 NB, first seen/reached/affordable POI, first buy/repair, deaths before each, unused credit. | Aim for ≥80% of fresh starts to reach a dock by end of wave 3 with **two different applicable families each affordable right then**, counting discounts and unused patch. A wallet of 850 against 820 and 920 fails. Count early deaths as failures. Track the ≤1,000 stock guarantee separately. |
| Did the build change play? | Hot uptime, damage in window, contact duration, shield breaks, time at speed, closest approach, group rules, next purchase and declined offer. | Without prompting, 4 of 5 early testers can explain their trigger, weakness and next buy. Ask “What would you skip even if you could afford it?” |
| Can money still solve every fight? | Actual hostile damage, time to remove a heavy, pack clear time, hull lost, repair spend and boss time. Check waves 3, 10, 20, both local 30s and immediately after transfer. | Seek a ≥20% advantage in one relevant measure for a coherent spend over random, **and an advantage reversal** on another test. No blanket DPS gate; recovery can win on hull saved. |
| Is the economy self-reinforcing? | NB spawned → decayed → collected → bonus → spent by use → held/free at death. POIs ignored, full-wallet passes, mount count, opportunity costs, Anchor/min and early exits per faction. | Flag a kit taken on >70% of affordable appearances across unlike builds, or a specialist routinely buying every desirable upgrade with >2 weapons' worth idle. Separate travel bottlenecks from excess income. |
| Is a route, faction or unlock compulsory? | Four factions × both routes, comparing fresh and invested saves; later add mid-investment. Record order, boss, seed, flight style and why the player restarted or chose a gate. | At least two different viable plans per faction with free A. Investigate a door picked >75% in comparable cases, not a forced 50/50 split. Report counts; small samples guide design, not balance sign-off. |

**Minimum useful first batch:** three matched scenarios (scout pack, durable isolated target, escorted heavy) × current / Burn / Rivet × two seeds = **18 short trials** with the same Laura/Fighter/Pulse. Alternate order and record one sentence about the next purchase. Use one closed-loop test with actual fatigue, dodging, downtime, swarms and docking before accepting a spreadsheet win. The first full matrix is 4 factions × 2 routes × 2 investment states = 16 cells, not a requirement to hand-play all pilot/ship combinations first.

**Regression gates for implementation:** Godot 4.7.2 import plus isolated [Logistics](../../../scripts/tests/logistics_checks.gd), [Pause](../../../scripts/tests/pause_modifiers_checks.gd), [Fire Control](../../../scripts/tests/fire_control_combat_checks.gd), [sector transfer](../../../scripts/tests/sector_route_checks.gd), [stage modifiers](../../../scripts/tests/stage_modifier_checks.gd), [swarm decay](../../../scripts/tests/nanobot_swarm_checks.gd) and [Practice isolation](../../../scripts/tests/practice_progression_checks.gd). Add trigger-boundary, cap, same-frame kill, lost target, stale quote, failed install, repeated swap and save/refund tests. Check 1/2/8 mounts, all bays with and without Command Link, shieldless Bugs, dense 100–200 contact fights, keyboard/controller, 960×540 and 1080p. Compare frame times against the same scene without new rules. No test should touch a real player save.

**Cut line:** if the opening and a single fork make the same gun fun twice, keep that win. New POIs, the second-sector conversions, additional meta purchases and the larger order deck can wait.
