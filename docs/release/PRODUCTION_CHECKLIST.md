# Fluxbreak production checklist

Use the [release roadmap](../plans/next_gameplay_milestones.md) for scope and progress. This checklist is for a specific page or build. Record **version / revision, build ID, date, hardware, input, expected vs. observed result, issue and retest** with the evidence for each pass. An unchecked item is not a defect report. Prior Windows installers are not proof of a Steam install.

**Planning only.** Valve's public documentation was checked December 16, 2026. No partner account status, action or approval is inferred. The owner should recheck the live app checklists, permissions and timing before any payment, submission or publication. Keep account, banking and tax details out of the repo.

## Store presence

### M1 · Valve requirements

- [ ] **Onboard and create the app.** Confirm the publishing entity, distribution rights, NDA, distribution agreement, identity, matching bank details and tax verification. Check for an existing app/credit before paying. The Steam Direct fee is USD 100 or equivalent per product, non-refundable but recoupable after USD 1,000 in qualifying adjusted gross revenue. Activate the credit, confirm the base game's App ID and verify permissions to publish changes and manage pricing/discounts. [Onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding) · [Fee](https://partner.steamgames.com/doc/gettingstarted/appfee) · [Release permissions](https://partner.steamgames.com/doc/store/releasing)
- [ ] **Complete Store Presence.** Check name, developer, publisher, support contact, [short and long descriptions](https://partner.steamgames.com/doc/store/page/description), genre/categories, supported features, interface languages and minimum requirements per platform. Complete the controller wizard accurately. Use the [Tag Wizard](https://partner.steamgames.com/doc/store/tags); at least five tags are required by launch. Set an internal intended [release date](https://partner.steamgames.com/doc/store/release_dates); the public display can remain Coming Soon.
- [ ] **Provide artwork and screenshots.** Follow the current [asset templates](https://partner.steamgames.com/doc/store/assets) and [artwork rules](https://partner.steamgames.com/doc/store/assets/rules). Prepare header, small, main and vertical store capsules; library capsule, header, hero and logo; shortcut and app icons. Keep base capsules to game art, title and any official subtitle. Supply at least five distinct gameplay shots, tagged as such, 16:9 and at least 1920 × 1080. Check age-suitability flags. [Review criteria](https://partner.steamgames.com/doc/store/review_process)
- [ ] **Complete the [Content Survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey)** before review: general content/ratings, mature content and generative AI. Inspect player-facing shipped work, not just tooling. Document applicable pre-generated content and any live generation and safeguards. Verify regional availability and applicable third-party account, DRM, anti-cheat and EULA disclosures. Reconcile answers if the build changes.
- [ ] **Submit the store page first.** Finish the app's Store Presence checklist, mark it ready for review, resolve findings and confirm approval. Approval alone does not publish. The owner posts it as [Coming Soon](https://partner.steamgames.com/doc/store/coming_soon); verify public visibility while signed out, then check media playback and the wishlist option. Record the URL and first public date.

**Two release clocks, not a launch date.** For a partner's first few titles [Steam Direct](https://partner.steamgames.com/steamdirect) currently lists **21 days from app fee payment** to game release. New products must also be [publicly Coming Soon for at least two weeks](https://partner.steamgames.com/doc/store/coming_soon) before game release. Check both independently against Steamworks. Neither is a requirement to wait that long before posting the page. Allow time for onboarding and review changes; Valve recommends submitting the page at least seven business days before desired visibility, not a guaranteed turnaround.

### M1 · Fluxbreak capture and rights checks

- [ ] Compare the [store draft](STORE_DESCRIPTION.md) with a representative Windows export. Measure minimum hardware rather than extrapolating from editor FPS. Do not advertise unverified platforms, controller coverage, integrations or planned modes.
- [ ] Capture after [Fire Control and its HUD](../plans/fire_control_implementation.md#evidence-for-m1) and enemy art stabilize. Include steering under pressure, auto-fire, identifiable enemy roles, salvage, docking and a gateway choice. Use Bay 07 as context, not a substitute for gameplay. Check legibility at store thumbnail size and watch the trailer muted.
- [ ] Prepare a [gameplay trailer](https://partner.steamgames.com/doc/store/trailer) for M1. This timing is a Fluxbreak goal; Valve lists a processed, visible trailer marked as gameplay under [Game Build review](https://partner.steamgames.com/doc/store/review_process), not simply as optional marketing.
- [ ] Reconcile [attributions](ATTRIBUTIONS.md), [third-party notices](THIRD_PARTY_NOTICES.txt), [license](../../LICENSE.txt) and [EULA](EULA.txt) with what ships and appears in marketing. Verify authorship, commercial use, modification, redistribution, credit wording and required license texts for models, images, fonts, audio, music, engine and dependencies. Keep supporting evidence for any commissioned or licensed work.

**Known gaps:** The earlier register-fill and EULA ownership checks were marked complete. They do not certify the current package. [Perimeter Breach](../../content/data/stages/stage_perimeter_breach.tres) and [Reactor Graveyard](../../content/data/stages/stage_reactor_graveyard.tres) reference seven distinct spheremaps. The notices name only Plain Starfield, and both the notices and root license omit its `spheremaps/` subdirectory. Reconcile the actual set and font notices before distribution. The register mentions AI assistance; that alone does not answer which player-facing content, if any, needs disclosure. Owner verification is needed.

## External testing

### M2 · Fluxbreak first-session test

- [ ] Decide included content, run endpoint, save separation or carryover, packaging, known limitations and feedback channel. Use a fresh profile and the real export. Repeat independently with unfamiliar keyboard/mouse and controller players. Use an unlocked test profile separately to exercise alternate selections.
- [ ] **Observe, don't coach.** From first launch, watch each player select the available pilot, hull and starter, enter flight, steer/roll, strafe, boost, release to brake and identify automatic fire. Can they find Fire Control in Pause, change A's priority and explain the result on resume without buying another group? Follow [tutorial checkpoints](../vision/gameplay.md#interactive-tutorial-plan).
- [ ] Observe a warning response, salvage pickup, dock and purchase, a meaningful run ending and an independent second launch into play. Record the first stall, wrong input, unreadable prompt or request for help. A coached completion is not a pass; fix and retest.
- [ ] **Ask after play:** What did the HUD tell you? Why did the run end? What changed for next time? Record correct explanations separately from opinions on fairness, camera comfort, sound, character motivation, threat recognition and interest in another run.
- [ ] Compare opening difficulty, upgrades, deaths and rewards for fresh and invested profiles across factions. Investigate restart farming without presuming a penalty. Profile the busy cases in candidate validation. Prioritize comprehension failures, input dead ends and instability over extra content.

### Optional distribution choices

External testing does not require a public demo or Early Access. If selected, test the chosen package separately from the paid build.

- [ ] **[Steam demo](https://partner.steamgames.com/doc/store/application/demos):** use a linked demo App ID, its depots, build, store presence and release checklists. A separate demo page is optional. Test content limits, save behavior, install, exit and return to the base game's page.
- [ ] **[Steam Playtest](https://partner.steamgames.com/doc/features/playtest):** a separate testing app with simplified review and controlled access, not the demo or commercial build. Verify access, feedback collection and end of testing if used.

## Candidate validation

### M3 · Version and export

- [ ] For an authorized version change only, use [bump_version.ps1](../../scripts/release/bump_version.ps1) with exactly one of `-Major`, `-Minor`, `-Revision` or `-Hotfix`. Check `project.godot` name/description/version, Windows company/copyright and four-part file/product versions, installer version and both READMEs. Confirm [player instructions](README.txt), support, credits, known issues and EULA match the distribution channel.
- [ ] Match `GODOT_EXE` and export templates to Godot 4.7.2. Run the [import check](../../README.md#validate-imports) and relevant save-isolated [regression checks](../../scripts/tests/), then export a release build from the repo root:

```powershell
& .\scripts\release\export_windows.ps1 -GodotExe $env:GODOT_EXE -BuildType release
```

- [ ] Verify `build/windows/Fluxbreak.exe` and its actual runtime dependencies outside the editor. [Windows Desktop](../../export_presets.cfg) targets x86-64 and embeds the PCK; do not assume a separate PCK. Inspect the export and depot manifest for unintended resources or test content. The [Linux helper](../../scripts/release/export_linux.ps1) expects a Linux/BSD preset not present here; do not claim Linux support from the script.
- [ ] **Standalone only:** if distributing the [Inno installer](../../installer/windows/Fluxbreak.iss), verify metadata and `ISCC.exe` on PATH, append `-BuildInstaller` to the export command and check `build/installer/Fluxbreak-Setup-<version>.exe`. Test Start Menu, notices and uninstall/shortcut cleanup. Steam needs the playable files and notices, not this installer.

### M3 · Fluxbreak regression matrix

| Check | Pass condition on the actual candidate |
| --- | --- |
| [ ] Install and display | Clean Windows machine without editor/dev tools launches, exits and relaunches. Each supported resolution works windowed/fullscreen; HUD, text, settings and buttons fit. Record hardware, display modes and frame-time budget. |
| [ ] Persistence | On isolated fresh and existing profiles, restart the process. `user://highscore.cfg` retains earned currency, scores, stats, unlocks, Logistics and saved loadouts, including legacy pilot keys. `menu_settings.cfg` and `camera_settings.cfg` restore volume, fullscreen, Hangar motion and camera preferences. Check missing/invalid files safely on copies; test migration if paths/formats change. |
| [ ] Input and selection | Repeat Home → Hangar → Play → flight → docking → pause → results/menu → another run with keyboard/mouse and with a physical controller alone. Check device changes, prompt accuracy, current bindings and shared Back/repair input. For all five pilots verify home and alternate hulls, starter counts, locked choices, rapid changes, reduced motion, intros and tutorial skip/revisit. Preview, summary and spawned loadout agree. |
| [ ] Campaign | Exercise all four factions and both routes. Random faction stays fixed; first boss arrives with survivors, briefing cancels/reopens/confirms, build carries over, route modifiers apply once, final boss triggers victory. Verify real death, rewards, Information discoveries and saved progression. |
| [ ] Practice | Faction selection, short lessons, boss, death and victory work. Compare before/after persistent rewards, scores, stats, discoveries and unlocks: no progression earned. |
| [ ] Fire Control | Repeat the [assignment cases](../plans/fire_control_implementation.md#deterministic-combat-checks) and check Pause edits against HUD letters and drone padlocks. Purchased capacity and bay access persist; group rules and assignments survive sector changes but reset on a new run. |
| [ ] Lifecycle | Pause freezes action; resume, camera changes and modifier history work. Restart and menu abandon the run cleanly; re-enter without stale state. Verify death/victory feedback, quit from both menus, window close, audio shutdown and next launch. |
| [ ] Load and Endless | Log CPU/GPU frame times, memory, actors and drops through dense late Campaign encounters (roughly 100–200 enemies where reachable), overlapping Grey attacks, Bug poison and repeated summons. Compare equivalent periods early/late in repeated Endless runs against agreed limits. Verify continuing threat, upgrade availability, termination, results, reward policy and cleanup. Component probes alone do not pass this test. |
| [ ] Defects | Incorporate relevant external feedback. Retest fixes on the proposed build. Record known non-blockers and confirm no unresolved crashes, data loss, progression blockers, unusable supported controls or out-of-budget sustained load. |

## Commercial release

### M3 · Valve build and release requirements

- [ ] Verify platforms and all advertised features against the full build. Submit [package pricing](https://partner.steamgames.com/doc/store/pricing) for review and publish approved pricing. Confirm the gameplay trailer, survey, disclosures and store assets are current.
- [ ] Configure [SteamPipe](https://partner.steamgames.com/doc/sdk/uploading): install directory, executable launch options, required redistributables, platform/language settings and at least one depot. Match store and Developer Comp package depots. Include required runtime files, licenses and notices. Publish pending configuration and put the near-final **full game** on the default branch.
- [ ] Install via Steam on a clean machine. Launch from the Library and play for at least five minutes; verify the current playtime check (past seven days, or since the last build if older). Repeat essential flows from candidate QA. Direct EXE launch is insufficient. [Build review criteria](https://partner.steamgames.com/doc/store/review_process)
- [ ] After store submission, complete the Game Build checklist, submit for review, provide access instructions for hard-to-reach content, fix findings and confirm approval. Recheck changed builds. Both store and build approvals are needed before launch. [Release process](https://partner.steamgames.com/doc/store/releasing)

**Optional integrations:** [Steamworks API integration](https://partner.steamgames.com/doc/sdk/api) is not required to ship. Achievements, Cloud saves, leaderboards, trading cards and Steam Input API support are not assumed. Configure and test only selected features; remove unsupported claims. Gamepad bindings alone do not establish Steam Input API integration.

### Final go/no-go and launch

- [ ] **Fluxbreak:** record the tested revision and Steam build ID, validated credits/notices, resolved blockers, approved price, both approvals, applicable waiting periods and owner go/no-go. Confirm the staged build and page still match.
- [ ] **Recommended commercial practice:** prepare accurate launch communications, support contact, issue triage and a known-good recovery build. Discounts, events and additional marketing are optional.
- [ ] **At authorized launch only:** the owner manually releases through the [Steamworks release controls](https://partner.steamgames.com/doc/store/releasing). Approval and a date do not launch the game. Verify public availability, price, install, launch and support links, then monitor reports. Record launch separately from candidate readiness.
