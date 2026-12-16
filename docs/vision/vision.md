# Vision Guardrails

These vision files describe the intended finished game and are meant to guide design and implementation choices.
They are not strict feature checklists or promises about current build completeness.

When using them to make changes:
- preserve the direction, tone, and system shape
- do not treat every listed example as mandatory literal content
- prefer flexible implementations that can grow toward the target state without deep rewrites

- **Core Loop:** Auto-combat (no aiming, just hit/miss calculations), synergies > raw stats, wave-based pressure, quick reads.
- **Aesthetic:** Dark futurepunk — high-contrast UI, neon accents, industrial grime, minimal bloom, readable silhouettes.
- **Feel:** 3D space, retro-leaning readability (16-bit sensibility in 3D), crunchy SFX, clean HUD.
- **Scope Priorities:** Performance > clarity > spectacle. Modularity and data-driven defs.
- **Camera & UX:** Clarity under chaos; enemy telegraphing; legible projectiles; screen-safe color palette.

## Design Rubric (use before merging features)

- Does it strengthen **auto-battler synergies**?
- Does it preserve **readability at scale** (50+ enemies, 6-8 turrets)?
- Does it fit **dark futurepunk** (materials, palette, SFX tone)?
- Is it **data-driven** (defs/resources), not hard-coded?
- Can it run on **mid-tier GPUs** without choking?

## Release direction

Finish and polish the existing game for Steam Direct. The [release roadmap](../plans/next_gameplay_milestones.md) is authoritative: representative Coming Soon presence first, onboarding and external testing second, then Endless and a commercial candidate. Keep a public demo, Steam Playtest and broader expansion separate from those outcomes.

The refreshed fleet, assisted strafe, reactive RCS, five playable pilots and animated Bay 07 give the game its current visual identity. Carry that standard into the existing enemies without losing distinct silhouettes, attack cues or frame time. Validate the look from the flight camera, not only in model previews.

## Music and character direction

Preserve the October 27 creative goals without turning every production idea into a release requirement:

- **Music:** Menu music and its shutdown handling exist. No in-run music playback was found in the checked-out game. Add at least two additional gameplay tracks for M2, matching the established tone. For the adaptive direction, explore compatible 3–4 minute loops at different BPMs/intensities, phrase boundaries or fades in both directions. Test sustained pressure rather than enemy count alone; avoid rapid changes and protect alarms and dialogue. Boss treatment and adaptive scope are open.
- **Characters:** Trey, Laura, Roman, The Captain and Cami are playable, with individual models and Hangar animations. Aggy remains the supporting AI. The eventual pilot/crewmate exchanges should convey existing relationships without repetition or competing with combat cues. Their production scope is unresolved; Ghost remains optional.
- **Introductions:** The five run vignettes are separate from selection animations. Establish station life, the capture and each pilot's reason to launch using the [narrative foundation](lore.md). Test the emotional effect and transition into flight with one pilot before reusing the approach across all five.

Prefer small self-authored prototypes. Shared scenes, existing models, limited animation, text and sound can carry the story. Commissions, licensed assets and voice acting are options, not requirements.

## Supporting Design Files

- [gameplay.md](./gameplay.md) — run structure and progression
- [pilots.md](./pilots.md) — pilot identities and intended builds
- [factions.md](./factions.md) — enemy philosophies and combat roles
- [lore.md](./lore.md) — narrative foundation
- [systems.md](systems.md) — progression economy and mechanics
- [upgrade_system.md](./upgrade_system.md) — implemented Logistics and build diversity ideas
- [wave_system.md](./wave_system.md) — current pressure model and Endless design direction
- [Production checklist](../release/PRODUCTION_CHECKLIST.md) — build, distribution and external QA checks
