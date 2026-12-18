extends Node

## Save-isolated checks and optional rendered captures of current-run history.
const WORLD_SCENE: PackedScene = preload("res://scenes/world/world.tscn")
const BULKHEAD: Upgrade = preload("res://content/data/upgrades/upgrade_reinforced_bulkheads_1.tres")
const MAGNET: Upgrade = preload("res://content/data/upgrades/upgrade_salvage_magnet_2.tres")
const MENU_BUTTONS: String = "CenterContainer/MainMenuContainer/ButtonPanel/ButtonMargins/ButtonsContainer/"

const PULSE: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
const BEAM: WeaponDef = preload("res://content/data/weapons/particle_beam_mk1.tres")
const BAY: WeaponDef = preload("res://content/data/weapons/drone_bay_mk1.tres")

var _checks: int = 0
var _failures: int = 0
var _output: String = ""
var _world: Node3D
var _ship: Ship
var _pause: PauseMenu
var _panel: RunModifiersPanel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_checks")

func _run_checks() -> void:
	if str(ProjectSettings.get_setting("application/config/name", "")) != "Fluxbreak Pause Modifiers Validation":
		push_error("Pause modifier checks require the isolated validation wrapper.")
		get_tree().quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
	if not _output.is_empty():
		if DisplayServer.get_name() == "headless":
			push_error("Rendered pause checks require a renderer.")
			get_tree().quit(2)
			return
		DirAccess.make_dir_recursive_absolute(_output)
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().node_added.connect(_mute_audio)
	GameFlow.abandon_run()
	_check_history_contract()
	_world = WORLD_SCENE.instantiate() as Node3D
	get_tree().root.add_child(_world)
	get_tree().current_scene = _world
	await _wait_frames(5)
	_ship = _world.get_node("Ship") as Ship
	_pause = _world.get_node("PauseMenu") as PauseMenu
	_panel = _pause.get_node("ScreenRoot/RunModifiersPanel") as RunModifiersPanel
	_panel.refresh()
	_check(_all_text().has("No upgrades chosen this run."), "Empty upgrade state is honest")
	_panel.select_tab(1)
	_check(_all_text().has("No active map modifiers."), "Empty map state is honest")
	_check(_all_text().has("No active faction modifiers."), "Empty faction state is honest")
	_panel.select_tab(0)
	GameFlow.flux_anchors = 10000
	_check(GameFlow.apply_meta_purchases({"composite_hull_materials": 1, "energy_field_calibration": 1}, {}), "Install permanent hull and shield tiers in the isolated save")
	await _launch_campaign()
	await _check_real_purchase_path()
	await _check_pause_contents()
	await _check_navigation()
	await _check_camera_modal()
	await _check_sector_carry()
	await _check_new_run_reset()
	await _check_bridge()
	await _check_run_actions()
	GameFlow.abandon_run()
	RunState.reset_upgrades_purchased()
	get_tree().paused = false
	PauseManager.is_paused = false
	_world.queue_free()
	get_tree().current_scene = self
	await _wait_frames(5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("PAUSE_MODIFIERS_CHECKS: %s (%d assertions, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_history_contract() -> void:
	RunState.start_run()
	var first: Upgrade = BULKHEAD.duplicate(true) as Upgrade
	RunState.record_upgrade_purchase("  REINFORCED_BULKHEADS_1  ", first)
	RunState.record_upgrade_purchase(MAGNET.id, MAGNET)
	RunState.record_upgrade_purchase(first.id, first)
	RunState.record_upgrade_purchase("  ", first)
	var entries: Array[Dictionary] = RunState.get_purchased_upgrade_entries()
	_check(entries.size() == 3, "Repeated purchases remain separate and empty IDs are rejected")
	_check(entries[0]["id"] == first.id and entries[1]["id"] == MAGNET.id and entries[2]["id"] == first.id, "History is newest first with normalized IDs")
	_check(entries[0]["name"] == first.display_name and entries[0]["description"] == first.descripton, "History captures the selected resource's name and stat description")
	first.display_name = "Changed after purchase"
	first.descripton = "Changed after purchase"
	entries[0]["name"] = "External mutation"
	entries.clear()
	var immutable: Array[Dictionary] = RunState.get_purchased_upgrade_entries()
	_check(immutable[0]["name"] == BULKHEAD.display_name and immutable[0]["description"] == BULKHEAD.descripton, "Resources and returned dictionaries cannot mutate prior purchase snapshots")
	RunState.record_upgrade_purchase("legacy_test_upgrade")
	_check(RunState.get_purchased_upgrade_entries()[0]["name"] == "Legacy Test Upgrade", "Legacy ID-only callers receive a readable fallback")
	RunState.start_run()
	_check(RunState.get_purchased_upgrade_entries().is_empty() and RunState.get_purchased_upgrade_ids().is_empty(), "Starting a run clears history and existing purchase memory together")

func _launch_campaign() -> void:
	var menu: Control = _world.get_node("MainMenuOverlay") as Control
	menu.call("show_page", &"play")
	menu.call("set_practice_faction_id", &"greys")
	(menu.get_node(MENU_BUTTONS + "PracticeContainer/Practice") as Button).pressed.emit()
	await _wait_frames(4)
	_check(not menu.visible and not get_tree().paused, "The actual Campaign button starts the run")
	_check(GameFlow.get_run_faction() != null, "Campaign resolves a faction before the pause panel reads its context")
	_check(menu.call("get_practice_faction_id") == &"greys", "Campaign launch preserves the separate Practice faction preference")
	_ship.freeze = true
	_ship.set_physics_process(false)
	_ship.get_node("MouseFlightController").process_mode = Node.PROCESS_MODE_DISABLED
	_ship.get_node("ControllerFlightController").process_mode = Node.PROCESS_MODE_DISABLED
	_ship._regen_timer.stop()
	_world.get_node("StageRoot/WaveDirector").set_process(false)
	_world.get_node("StageRoot/WaveDirector").set_physics_process(false)

func _check_real_purchase_path() -> void:
	var menu: UpgradeMenu = _world.get_node("UpgradeMenu") as UpgradeMenu
	var original_upgrades: Array[Upgrade] = menu.available_upgrades.duplicate()
	var original_weapons: Array[WeaponDef] = menu.available_weapons.duplicate()
	for upgrade: Upgrade in [BULKHEAD, MAGNET, BULKHEAD]:
		menu.available_upgrades = [upgrade]
		menu.available_weapons = []
		_ship._nanobots = 100000
		RunState.nanobots_updated.emit(_ship.get_nanobots())
		menu.show_for_poi(null)
		await _wait_frames(2)
		var buttons: Array[Button] = menu.get("_buttons")
		_check(not buttons[0].disabled and menu._cards[0].title.text == upgrade.display_name, "A real affordable upgrade offer is present")
		buttons[0].pressed.emit()
		_check(menu._surface.dialog != null and _ship.get_nanobots() == 100000, "Station confirmation previews the purchase before spending")
		if menu._surface.dialog != null:
			for entry: Node in menu._surface.dialog.get_children():
				if entry is Button and (entry as Button).text == "Install":
					(entry as Button).pressed.emit()
					break
		await _wait_frames(2)
		var newest: Dictionary = RunState.get_purchased_upgrade_entries()[0]
		_check(not menu.visible and newest["name"] == upgrade.display_name and newest["description"] == upgrade.descripton, "A successful actual offer button records its exact selected text")
		_check(_ship.get_nanobots() < 100000, "Purchase history corresponds to a paid upgrade")
	var count: int = RunState.get_purchased_upgrade_entries().size()
	_ship._nanobots = 0
	RunState.nanobots_updated.emit(0)
	menu.show_for_poi(null)
	await _wait_frames(2)
	var buttons: Array[Button] = menu.get("_buttons")
	_check(buttons[0].disabled, "An unaffordable real offer is disabled")
	buttons[0].pressed.emit()
	_check(RunState.get_purchased_upgrade_entries().size() == count and menu.visible, "The affordability guard rejects even a direct button signal without recording a purchase")
	menu.btn_close.pressed.emit()
	await _wait_frames(2)
	_check(RunState.get_purchased_upgrade_entries().size() == count and not menu.visible, "Closing an offer without buying adds no history")
	menu.available_upgrades = original_upgrades
	menu.available_weapons = original_weapons

func _check_pause_contents() -> void:
	PauseManager.pause_requested.emit()
	await _wait_frames(4)
	_check(_pause.visible and _panel.is_visible_in_tree() and get_tree().paused, "Pausing exposes the right-hand modifier panel")
	_check(_panel.tabs[0].text == "Upgrades · 3", "Purchases include a count")
	await _click(_panel.tabs[1])
	var texts: Array[String] = _all_text()
	_check(texts.has("MAP MODIFIERS") and texts.has("FACTION MODIFIERS") and not texts.has(BULKHEAD.display_name), "Map, faction, and chosen upgrades have separate sections")
	_check(texts.has(GameFlow.get_run_faction().get_display_name_or_default()) and texts.has("No active faction modifiers."), "Faction context is shown without inventing faction modifier effects")
	for modifier: StageModifierDef in GameFlow.get_active_stage_modifiers():
		_check(texts.has(modifier.get_display_name_or_default()) and texts.has(modifier.description), "An active map modifier shows its authored name and exact stat effect")
	await _click(_panel.tabs[0])
	var rows: Array[Dictionary] = _upgrade_rows()
	_check(rows.size() == 3 and rows[0]["name"] == BULKHEAD.display_name and rows[1]["name"] == MAGNET.display_name and rows[2]["name"] == BULKHEAD.display_name, "Visible upgrade rows preserve purchase order and duplicate choices")
	_check(rows[0]["description"] == BULKHEAD.descripton and rows[1]["description"] == MAGNET.descripton, "Visible chosen upgrades use their stat descriptions")
	await _check_layout()
	await _capture("pause_modifiers_top_720p.png")
	var before_count: int = _panel.entries.get_child_count()
	PauseManager.resume_requested.emit()
	await _wait_frames(2)
	PauseManager.pause_requested.emit()
	await _wait_frames(3)
	_check(_panel.entries.get_child_count() == before_count and _upgrade_rows().size() == 3, "Repeated pause refreshes replace rows without duplicating them")
	for index: int in range(18):
		var item: Upgrade = MAGNET.duplicate(true) as Upgrade
		item.id = "history_scroll_%02d" % index
		item.display_name = "Salvage Magnet II / Extended field calibration %02d" % index
		RunState.record_upgrade_purchase(item.id, item)
	_panel.refresh()
	await _wait_frames(4)
	_check(_upgrade_rows().size() == 21, "Long runs retain every chosen upgrade")
	_check(_panel.get_v_scroll_bar().max_value > _panel.size.y, "Long history scrolls instead of growing outside the screen")
	await _check_layout()

func _check_navigation() -> void:
	_pause.btn_resume.grab_focus()
	await _send_key(KEY_RIGHT)
	_check(get_viewport().gui_get_focus_owner() == _panel, "Keyboard Right enters the new right panel")
	var initial: int = _panel.scroll_vertical
	await _send_key(KEY_DOWN)
	_check(_panel.scroll_vertical > initial and get_viewport().gui_get_focus_owner() == _panel, "Keyboard Down scrolls history without stealing focus")
	await _send_key(KEY_UP)
	_check(_panel.scroll_vertical == initial, "Keyboard Up scrolls back")
	await _send_key(KEY_LEFT)
	_check(get_viewport().gui_get_focus_owner() == _pause.btn_resume, "Keyboard Left returns from the right panel to central actions")
	await _send_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(get_viewport().gui_get_focus_owner() == _panel, "Controller Right enters the new right panel")
	initial = _panel.scroll_vertical
	await _send_joy(JOY_BUTTON_DPAD_DOWN)
	_check(_panel.scroll_vertical > initial, "Controller Down scrolls the chosen upgrades")
	await _send_joy(JOY_BUTTON_DPAD_UP)
	_check(_panel.scroll_vertical == initial, "Controller Up scrolls back")
	_panel.scroll_vertical = int(_panel.get_v_scroll_bar().max_value)
	await _wait_frames(3)
	await _capture("pause_modifiers_bottom_720p.png")
	await _send_joy(JOY_BUTTON_DPAD_LEFT)
	_check(get_viewport().gui_get_focus_owner() == _pause.btn_resume, "Controller Left returns to central actions")
	await _send_key(KEY_LEFT)
	_check(get_viewport().gui_get_focus_owner() == _pause.stat_panel, "The existing left statistics panel remains keyboard reachable")
	await _send_key(KEY_ENTER)
	_check(_pause.stat_panel.tabs[2].has_focus(), "Accept reaches the active Weapons tab from the panel")
	await _send_key(KEY_DOWN)
	_check(_pause.stat_panel.has_focus(), "Single-mount navigation skips the disabled selector")
	await _send_key(KEY_RIGHT)
	_check(get_viewport().gui_get_focus_owner() == _pause.btn_resume, "The left panel returns to central actions")

func _check_camera_modal() -> void:
	_pause.open_camera_settings()
	await _wait_frames(3)
	_check(_pause.camera_settings_panel.visible and get_tree().paused, "The existing camera settings still opens above both side panels")
	await _send_key(KEY_ESCAPE)
	_check(not _pause.camera_settings_panel.visible and _pause.visible and get_tree().paused, "Escape closes camera settings without resuming the run")
	_pause.open_camera_settings()
	await _wait_frames(2)
	await _send_joy(JOY_BUTTON_B)
	_check(not _pause.camera_settings_panel.visible and _pause.visible and get_tree().paused, "Controller B closes only camera settings")

func _check_sector_carry() -> void:
	var history: Array[Dictionary] = RunState.get_purchased_upgrade_entries()
	PauseManager.resume_requested.emit()
	await _wait_frames(2)
	var stage: StageDef = GameFlow.get_current_stage()
	var routes: Array[SectorRouteDef] = stage.get_gateway_routes()
	_check(not routes.is_empty(), "Campaign provides an actual authored sector route")
	if routes.is_empty():
		return
	_check(GameFlow.advance_to_next_stage(routes[0].get_destination_id()), "The gateway's stage-transfer hook enters its offered destination")
	await _wait_frames(4)
	_check(RunState.get_purchased_upgrade_entries() == history, "Sector transfer retains exact chosen upgrade history")
	PauseManager.pause_requested.emit()
	await _wait_frames(3)
	await _click(_panel.tabs[1])
	var texts: Array[String] = _all_text()
	_check(_panel.tabs[1].button_pressed and texts.has("MAP MODIFIERS"), "Destination Modifiers tab opens independently of the purchase list")
	for modifier: StageModifierDef in GameFlow.get_active_stage_modifiers():
		_check(texts.has(modifier.get_display_name_or_default()) and texts.has(modifier.description), "After transfer the panel displays " + modifier.get_display_name_or_default())
	await _capture("bridge_modifiers_720p.png")
	await _click(_panel.tabs[0])
	_check(_upgrade_rows().size() == history.size(), "Destination pause menu retains the run's full purchase history")
	_panel.scroll_vertical = 0
	await _wait_frames(3)
	await _capture("pause_modifiers_destination_720p.png")

func _check_new_run_reset() -> void:
	PauseManager.resume_requested.emit()
	await _wait_frames(2)
	GameFlow.start_new_run(GameFlow.get_active_run_definition())
	await _wait_frames(3)
	PauseManager.pause_requested.emit()
	await _wait_frames(3)
	_check(RunState.get_purchased_upgrade_entries().is_empty() and _upgrade_rows().is_empty(), "A new run removes old choices from state and visible rows")
	_check(_all_text().has("No upgrades chosen this run."), "A new run displays the honest empty history message")
	await _capture("pause_modifiers_empty_720p.png")

func _check_bridge() -> void:
	PauseManager.resume_requested.emit()
	await _wait_frames(2)
	var manager: TurretHardpointManager = _ship.hardpoint_manager
	RunState.fire_control.start_run(1, false)
	manager.set_weapons([PULSE, BEAM, BAY, PULSE] as Array[WeaponDef])
	manager.set_fire_group(1, 2)
	manager.set_fire_group(3, 2)
	await _wait_frames(4)
	var bay: DroneBayWeaponRuntime = manager.get_turret_assemblies()[2].turret.get_runtime() as DroneBayWeaponRuntime
	bay.eff_minion_count = 8
	PauseManager.pause_requested.emit()
	await _wait_frames(5)
	var stats: StatPanel = _pause.stat_panel
	var at_pause: float = GameFlow.get_run_elapsed_seconds()
	_check(stats.get_collected_weapon_stats().size() == 4 and stats.picker.item_count == 4, "Bridge reads every installed turret, including both identical guns")
	_check(stats.picker.text.begins_with("01") and _texts(stats).has("GROUP A"), "The first mount identifies its own firing group")
	_check(_pause.root.ship_name == GameFlow.get_selected_ship().get_display_name_or_default(), "Pause identifies the equipped ship")
	_check(_pause.run_help.text == GameFlow.get_current_stage().combat_hint.replace("\n", " "), "Sector intel retains the active stage's instructions")
	_check(not _world.get_node("HUD/ScreenRoot").is_visible_in_tree(), "Flight telemetry does not double-print through Bridge")
	await _capture("bridge_720p.png")
	await _click(stats.previous)
	_check(stats.picker.text.begins_with("04") and _texts(stats).has("GROUP B"), "Left wraps to the other copy of the gun and its group")
	await _send_key(KEY_ENTER)
	_check(stats.picker.get_popup().visible, "Keyboard opens the mount list")
	await _send_key(KEY_ESCAPE)
	_check(not stats.picker.get_popup().visible and get_tree().paused and stats.picker.has_focus(), "Escape dismisses only the mount list")
	await _send_key(KEY_ENTER)
	await _send_key(KEY_UP)
	await _send_key(KEY_ENTER)
	_check(not stats.picker.get_popup().visible and stats.picker.selected == 2, "Up and Enter pick a mount directly")
	await _send_key(KEY_RIGHT)
	await _send_joy(JOY_BUTTON_A)
	await _send_joy(JOY_BUTTON_B)
	_check(not stats.picker.get_popup().visible and stats.picker.selected == 3 and get_tree().paused, "Controller cancel leaves the current mount and pause state intact")
	await _send_key(KEY_LEFT)
	_check(stats.picker.text.begins_with("03") and _texts(stats).has("BAY · AUTONOMOUS"), "Keyboard steps from the focused mount to the autonomous bay")
	_check(_texts(stats).has("DRONE WEAPON") and _texts(stats).has("Attack Range") and _net(stats, "Drone Count") == "8", "Bay count is live; bay and drone weapon get separate breakdowns")
	await _capture("bridge_bay_720p.png")
	await _send_joy(JOY_BUTTON_DPAD_LEFT)
	_check(stats.picker.text.begins_with("02") and stats.beam_tabs[1].is_visible_in_tree(), "Controller steps to the beam")
	await _click(stats.beam_tabs[1])
	_check(_texts(stats).has("Tick Interval") and _texts(stats).has("Loss On Miss"), "Channel and ramp both remain accessible in the small view")
	_check(not stats.get_v_scroll_bar().visible, "Channel and ramp fit together")
	await _capture("bridge_beam_720p.png")
	await _click(stats.tabs[0])
	_check(stats.picker.text == "Defenses" and _texts(stats).has("Damage Taken"), "Ship tab starts on live defenses")
	_check(_net(stats, "Max Hull") == "%.0f" % _ship.eff_max_hull and _net(stats, "Max Shield") == "%.0f" % _ship.eff_max_shield, "Current defenses match the actual hull and shield caps")
	_check(_texts(stats).has("PERMANENT UPGRADES") and _texts(stats).count("1/5") == 2, "Both installed tiers are visible in the instrument")
	for name_in_category: String in ["Acceleration", "Yaw Accel", "Pickup Range"]:
		await _click(stats.next)
		_check(_texts(stats).has(name_in_category), "Ship category includes " + name_in_category)
	await _click(stats.tabs[1])
	_check(not stats.picker.visible and _count_rows(stats) == 10, "Pilot tab shows all ten stats without a mount selector")
	await _click(stats.tabs[2])
	await _click(stats.all_stats)
	_check(stats.overview.is_visible_in_tree() and not _pause.btn_quit.is_visible_in_tree(), "All stats replaces the dashboard, without exposing its actions")
	_check(_count_rows(stats.overview_scroll) == 30, "All thirty ship and pilot rows are present")
	_check(_texts(stats.overview_scroll).count("1/5") == 2 and _net(stats.overview_scroll, "Pitch Rate") == "%.0f°/s" % rad_to_deg(_ship.eff_max_ang_rate.x), "The overview preserves tiers and converts angular speed to degrees")
	_pause.open_options()
	_pause.open_camera_settings()
	_pause.open_fire_control()
	_check(not (_pause.options.visible or _pause.camera_settings_panel.visible or _pause.fire_control_panel.visible), "Other modals cannot cover All stats")
	await _capture("bridge_stats_720p.png")
	var corner: BevelButton = stats.back as BevelButton
	_check(corner != null and not corner.is_close and not corner.accessibility_name.is_empty(), "All stats uses the labeled cyan Bevel Back arrow")
	await _click(stats.back)
	_check(not stats.overview.visible and stats.all_stats.has_focus() and get_tree().paused, "Clicking the corner arrow returns to Pause and restores All stats focus")
	await _click(stats.all_stats)
	await _send_joy(JOY_BUTTON_DPAD_UP)
	_check(stats.back.has_focus(), "Controller Up reaches the corner arrow")
	await _send_joy(JOY_BUTTON_A)
	_check(not stats.overview.visible and stats.all_stats.has_focus() and get_tree().paused, "Controller Back activation does not resume the run")
	await _click(stats.all_stats)
	await _send_joy(JOY_BUTTON_DPAD_RIGHT)
	await _send_joy(JOY_BUTTON_A)
	_check(_count_rows(stats.overview_scroll) == 41 and _texts(stats.overview_scroll).count(PULSE.display_name) == 2, "Weapon comparison includes 41 rows and both copies of the pulse gun")
	_check(not stats.overview_scroll.get_v_scroll_bar().visible, "Four mixed weapons fit on a single comparison page")
	await _capture("bridge_weapons_720p.png")
	await _send_key(KEY_ESCAPE)
	_check(not stats.overview.visible and get_tree().paused and stats.all_stats.has_focus(), "Escape closes only the comparison and restores focus")
	await _click(stats.beam_tabs[0])
	await _click(_pause.btn_fire_control)
	manager.set_fire_group(1, 1)
	await _send_key(KEY_ESCAPE)
	_check(_texts(stats).has("GROUP A") and stats.picker.selected == 1, "Closing Fire Control updates a changed group without losing the selected beam")
	await _click(_pause.btn_restart)
	_check(_pause.root.dialog != null and (get_viewport().gui_get_focus_owner() as Button).text == "Cancel", "Restart defaults to Cancel")
	await _send_joy(JOY_BUTTON_B)
	_check(_pause.root.dialog == null and _pause.btn_restart.has_focus() and get_tree().paused, "Cancel never restarts or resumes the run")
	await _click(_pause.btn_menu)
	await _send_key(KEY_TAB)
	_check(_pause.root.dialog.is_ancestor_of(get_viewport().gui_get_focus_owner()), "Tab stays inside the exit confirmation")
	await _send_key(KEY_ESCAPE)
	_check(_pause.btn_menu.has_focus() and get_tree().paused, "Main menu cancellation restores the trigger")
	_check(is_equal_approx(at_pause, GameFlow.get_run_elapsed_seconds()), "Browsing stats and prompts does not advance the run")
	await _click(_pause.btn_resume)
	_check(not get_tree().paused and _world.get_node("HUD/ScreenRoot").is_visible_in_tree(), "Resume restores the live flight HUD")
	manager.set_weapons([PULSE, BEAM, BAY, PULSE, BEAM, BEAM, BEAM, BAY] as Array[WeaponDef])
	await _wait_frames(4)
	PauseManager.pause_requested.emit()
	await _wait_frames(4)
	_check(stats.picker.item_count == 8, "Reopening Pause reflects new mounts")
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		get_window().size = size
		await _wait_frames(5)
		await _check_layout()
		await _click(stats.all_stats)
		await _click(stats.overview_tabs[1])
		var arrow: Rect2 = stats.back.get_global_rect()
		_check(get_viewport().get_visible_rect().encloses(arrow) and arrow.end.y <= stats.overview_tabs[0].get_global_rect().position.y, "Back stays inside the All stats header at " + str(size))
		_check(_count_rows(stats.overview_scroll) == 98, "Eight weapons retain every row at " + str(size))
		_check(stats.overview_scroll.get_v_scroll_bar().visible, "An oversized comparison scrolls at " + str(size))
		await _send_key(KEY_DOWN)
		await _send_joy(JOY_BUTTON_DPAD_DOWN)
		_check(stats.overview_scroll.scroll_vertical > 0, "Controller scrolls the comparison at " + str(size))
		stats.overview_scroll.scroll_vertical = int(stats.overview_scroll.get_v_scroll_bar().max_value)
		await _wait_frames(2)
		await _capture("bridge_eight_%dp.png" % size.y)
		await _send_joy(JOY_BUTTON_START)
		_check(not stats.overview.visible and get_tree().paused, "Start closes only All stats")
	get_window().size = Vector2i(1280, 720)
	await _wait_frames(4)

func _check_run_actions() -> void:
	var generation: int = RunState.get_run_generation()
	RunState.record_upgrade_purchase(MAGNET.id, MAGNET)
	_pause.btn_restart.grab_focus()
	await _send_key(KEY_ENTER)
	await _send_key(KEY_RIGHT)
	await _send_key(KEY_ENTER)
	await _wait_frames(10)
	_world = get_tree().current_scene as Node3D
	_pause = _world.get_node("PauseMenu") as PauseMenu
	var run: RunDefinition = GameFlow.get_active_run_definition()
	_check(run != null and run.run_mode == RunDefinition.RunMode.STORY and not get_tree().paused, "Confirmed restart launches Campaign directly, not the hangar")
	_check(RunState.get_run_generation() > generation and RunState.get_purchased_upgrade_entries().is_empty(), "Restart starts clean without carrying a prior run's purchases")
	PauseManager.pause_requested.emit()
	await _wait_frames(3)
	_pause.btn_menu.grab_focus()
	await _send_key(KEY_ENTER)
	await _send_key(KEY_RIGHT)
	await _send_key(KEY_ENTER)
	await _wait_frames(8)
	_world = get_tree().current_scene as Node3D
	_check(GameFlow.get_active_run_definition() == null and _world.get_node("MainMenuOverlay").visible and not PauseManager.is_paused, "Main menu ends the run and returns to Home")

func _texts(root: Control) -> Array[String]:
	var result: Array[String] = []
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree():
			result.append((node as Label).text)
	return result

func _count_rows(parent: Control) -> int:
	var count: int = 0
	for item: Node in parent.find_children("*", "HBoxContainer", true, false):
		if item.get_child_count() == 4 and item.get_child(0) is Label:
			count += 1
	return count

func _net(parent: Control, title: String) -> String:
	for item: Node in parent.find_children("*", "HBoxContainer", true, false):
		if item.get_child_count() == 4 and item.get_child(0) is Label and (item.get_child(0) as Label).text == title:
			return (item.get_child(3) as Label).text
	return ""

func _click(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	# Keep an OS cursor warp on uncapture from landing between synthetic
	# button-down and button-up in the offscreen Vulkan window.
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
	await _wait_frames(5)

func _check_layout() -> void:
	await _wait_frames(3)
	var viewport: Rect2 = get_viewport().get_visible_rect()
	var right: Rect2 = _panel.get_global_rect()
	var left: Rect2 = _pause.stat_panel.get_global_rect()
	var center: Rect2 = (_pause.get_node("ScreenRoot/CenterContainer/VBox") as Control).get_global_rect()
	_check(viewport.encloses(right) and viewport.encloses(left) and viewport.encloses(center), "Both panels and central actions fit the viewport")
	_check(not right.intersects(left) and not right.intersects(center) and not left.intersects(center), "Left statistics, central actions, and right history do not overlap")
	for node: Node in _panel.entries.find_children("*", "Label", true, false):
		var label: Label = node as Label
		_check(label.autowrap_mode != TextServer.AUTOWRAP_OFF and label.get_global_rect().end.x <= right.end.x + 0.01 and label.global_position.x >= right.position.x - 0.01, "History names and descriptions wrap within the right panel")
	_check(_panel.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Long descriptions cannot create horizontal scrolling")

func _all_text() -> Array[String]:
	var texts: Array[String] = []
	for node: Node in _panel.entries.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts

func _upgrade_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for node: Node in _panel.entries.get_children():
		var details: VBoxContainer = node.get_node_or_null("Details") as VBoxContainer
		if details != null:
			var labels: Array[String] = _texts(details)
			rows.append({"name": labels[0], "description": labels[1] if labels.size() > 1 else ""})
	return rows

func _capture(filename: String) -> void:
	if _output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_check(not image.is_empty() and image.save_png(_output.path_join(filename)) == OK, "Rendered %s" % filename)

func _send_key(code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await _wait_frames(2)
	event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	Input.parse_input_event(event)
	await _wait_frames(2)

func _send_joy(button: JoyButton) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	await _wait_frames(2)
	event = InputEventJoypadButton.new()
	event.button_index = button
	Input.parse_input_event(event)
	await _wait_frames(2)

func _wait_frames(count: int) -> void:
	for frame: int in range(count):
		await get_tree().process_frame

func _mute_audio(node: Node) -> void:
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stream = null
	elif node is AudioStreamPlayer3D:
		(node as AudioStreamPlayer3D).stream = null

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("PAUSE_MODIFIERS_CHECKS: " + description)
