extends Node3D

const PANEL: PackedScene = preload("res://scenes/main_menu/upgrades_panel.tscn")
const CAPACITY: String = "fire_group_capacity"
const LINK: String = "drone_command_link"
const BAY: DroneBayWeaponDef = preload("res://content/data/weapons/drone_bay_mk1.tres")
const PULSE: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
const BEAM: BeamWeaponDef = preload("res://content/data/weapons/particle_beam_mk1.tres")
const SHIP: PackedScene = preload("res://scenes/ship/ship.tscn")
const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority

var _checks: int = 0
var _failures: int = 0
var _changes: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run_checks.call_deferred()

func _run_checks() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Fire Control Validation" or not OS.get_user_data_dir().replace("\\", "/").contains("/Fluxbreak Validation/"):
		push_error("Use run_fire_control_checks.ps1 with an isolated save.")
		get_tree().quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	var phase: String = OS.get_cmdline_user_args()[0]
	if phase == "purchase":
		_check_default_access()
		await _check_purchases()
	else:
		_check(GameFlow.get_meta_upgrade_level(CAPACITY) == 9 and GameFlow.get_meta_upgrade_level(LINK) == 1, "Both capabilities survive a process restart")
		_check(GameFlow.high_score == 4321 and GameFlow.get_meta_upgrade_level("composite_hull_materials") == 1 and GameFlow.get_logistics_level("refresh_stock") == 1, "Existing progression survives the new purchases")
		_check_run_state()
		await _check_membership()
		_check_invalid_levels()
	GameFlow.abandon_run()
	await get_tree().process_frame
	print("FIRE_CONTROL_CHECKS %s %s (%d checks, %d failures)" % [phase, "PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_purchases() -> void:
	var legacy: ConfigFile = ConfigFile.new()
	legacy.set_value(GameFlow.META_SECTION, GameFlow.META_KEY_SAVE_SCHEMA_VERSION, GameFlow.CURRENT_SAVE_SCHEMA_VERSION)
	legacy.set_value(GameFlow.META_SECTION, GameFlow.META_KEY_GAME_VERSION, ProjectSettings.get_setting("application/config/version"))
	legacy.set_value(GameFlow.SCORE_SECTION, GameFlow.SCORE_KEY_HIGH_SCORE, 4321)
	legacy.set_value(GameFlow.META_UPGRADES_SECTION, "composite_hull_materials", 1)
	legacy.set_value(GameFlow.META_UPGRADES_SECTION, "retired_upgrade", 2)
	legacy.set_value(GameFlow.LOGISTICS_SECTION, "refresh_stock", 1)
	_check(legacy.save(GameFlow.SAVE_PATH) == OK, "Write isolated pre-Fire Control save")
	GameFlow._load_user_data()
	_check_default_access()
	GameFlow._save_user_data()
	var round_trip: ConfigFile = ConfigFile.new()
	_check(round_trip.load(GameFlow.SAVE_PATH) == OK and round_trip.get_value(GameFlow.META_UPGRADES_SECTION, "retired_upgrade", 0) == 2, "Opening and saving an older profile preserves unrelated, uncatalogued purchases")
	var panel: UpgradesPanel = PANEL.instantiate() as UpgradesPanel
	add_child(panel)
	panel.show_panel()
	await get_tree().process_frame
	var groups: Dictionary = {}
	var bays: Dictionary = {}
	for row: Dictionary in panel._row_data:
		var upgrade: MetaUpgradeDef = row["upgrade"] as MetaUpgradeDef
		if upgrade.id == CAPACITY:
			groups = row
		elif upgrade.id == LINK:
			bays = row
	_check(not groups.is_empty(), "The permanent upgrade screen offers additional fire groups")
	_check(not bays.is_empty(), "The permanent upgrade screen offers independent drone control")
	if groups.is_empty() or bays.is_empty():
		panel.queue_free()
		return
	var group_def: MetaUpgradeDef = groups["upgrade"] as MetaUpgradeDef
	var bay_def: MetaUpgradeDef = bays["upgrade"] as MetaUpgradeDef
	var first_price: int = group_def.get_tier_cost(1)
	var link_price: int = bay_def.get_tier_cost(1)
	_check(first_price > 0 and link_price > 0 and group_def.modifiers_per_tier.is_empty() and bay_def.modifiers_per_tier.is_empty(), "Capability purchases cost anchors but add no stat bonuses")
	_check((groups["plus_btn"] as Button).disabled and (bays["plus_btn"] as Button).disabled, "Unaffordable purchase controls are disabled")
	var levels: Dictionary = GameFlow.get_current_meta_upgrade_levels()
	levels[CAPACITY] = 1
	levels[LINK] = 1
	GameFlow.add_flux_anchors(first_price + link_price - 1)
	var saved: String = FileAccess.get_file_as_string(GameFlow.SAVE_PATH)
	_check(not GameFlow.apply_meta_upgrades(levels) and FileAccess.get_file_as_string(GameFlow.SAVE_PATH) == saved, "One anchor short rejects both purchases without changing the save")
	GameFlow.add_flux_anchors(10000)
	var wallet: int = GameFlow.flux_anchors
	panel.show_panel()
	_check((groups["tier_label"] as Label).text.contains("1/10"), "Capacity preview includes the free group")
	(groups["plus_btn"] as Button).pressed.emit()
	_check((groups["tier_label"] as Label).text.contains("2/10") and GameFlow.get_meta_upgrade_level(CAPACITY) == 0, "Preview shows staged capacity without applying it")
	_check((groups["tier_label"] as Label).text.contains("A–B"), "The first purchase previews letters A and B, not tier number one")
	panel._reset_btn.pressed.emit()
	_check((groups["tier_label"] as Label).text.contains("1/10") and panel._apply_btn.disabled and GameFlow.flux_anchors == wallet, "Reset discards pending groups")
	(bays["plus_btn"] as Button).pressed.emit()
	_check((bays["plus_btn"] as Button).disabled, "Drone control is a single purchase")
	panel._apply_btn.pressed.emit()
	_check(GameFlow.get_meta_upgrade_level(LINK) == 1 and GameFlow.get_meta_upgrade_level(CAPACITY) == 0 and GameFlow.flux_anchors == wallet - link_price, "Drone access is independent of extra groups")
	(bays["minus_btn"] as Button).pressed.emit()
	panel._apply_btn.pressed.emit()
	_check(GameFlow.get_meta_upgrade_level(LINK) == 0 and GameFlow.flux_anchors == wallet, "Refund returns the original price")
	for i: int in range(9):
		(groups["plus_btn"] as Button).pressed.emit()
	_check((groups["tier_label"] as Label).text.contains("10/10") and (groups["plus_btn"] as Button).disabled, "The ninth additional group unlocks J and caps the control")
	_check((groups["tier_label"] as Label).text.contains("A–J"), "The fully upgraded preview maps group ten to J")
	(bays["plus_btn"] as Button).pressed.emit()
	panel._apply_btn.pressed.emit()
	_check(GameFlow.get_meta_upgrade_level(CAPACITY) == 9 and GameFlow.flux_anchors == wallet - link_price - group_def.get_total_cost_for_levels(0, 9), "Apply charges the authored total once")
	panel.queue_free()
	await get_tree().process_frame

func _check_default_access() -> void:
	RunState.start_run()
	var state: FireControlState = RunState.fire_control
	_check(state.get_group_count() == 1 and not state.is_group_unlocked(2), "Profiles without purchases have only A")
	_check(not state.set_group_rules(2, Distribution.FOCUS, Priority.WEAKEST), "Locked groups cannot be configured")
	_check(state.can_assign(PULSE) and not state.can_assign(BAY), "Drones start autonomous; only ordinary weapons are assignable")

func _check_run_state() -> void:
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"machines", false))
	var wallet: int = GameFlow.flux_anchors
	var saved: String = FileAccess.get_file_as_string(GameFlow.SAVE_PATH)
	for id: String in [CAPACITY, LINK]:
		var pending: Dictionary = GameFlow.get_current_meta_upgrade_levels()
		pending.erase(id)
		_check(not GameFlow.apply_meta_upgrades(pending), "Cannot refund %s mid-run" % id)
	_check(GameFlow.flux_anchors == wallet and FileAccess.get_file_as_string(GameFlow.SAVE_PATH) == saved, "Denied transactions leave wallet and save intact")
	var state: FireControlState = RunState.fire_control
	_check(state.get_group_count() == 10 and state.can_assign(BAY), "A fully invested profile has ten groups and assignable bays")
	_check(state.get_distribution(10) == Distribution.SPREAD and state.get_priority(10) == Priority.DEFAULT, "Empty J starts at Spread / Default")
	_check(state.set_group_rules(10, Distribution.FOCUS, Priority.WEAKEST) and state.get_distribution(1) == Distribution.SPREAD and state.get_priority(1) == Priority.DEFAULT, "Editing empty J leaves A alone")
	_check(not state.set_group_rules(0, Distribution.SPREAD, Priority.CLOSEST) and not state.set_group_rules(11, Distribution.FOCUS, Priority.FARTHEST), "Reject invalid group IDs")
	_check(not state.set_group_rules(10, 42 as Distribution, Priority.DEFAULT) and not state.set_group_rules(10, Distribution.SPREAD, -1 as Priority), "Reject unknown rules")
	var routes: Array[SectorRouteDef] = GameFlow.get_current_stage().get_gateway_routes()
	_check(not routes.is_empty() and GameFlow.advance_to_next_stage(routes[0].get_destination_id()), "Real Campaign sector transition")
	_check(state.get_distribution(10) == Distribution.FOCUS and state.get_priority(10) == Priority.WEAKEST, "Empty group retains both choices through transfer")
	GameFlow.abandon_run()
	_check(state.get_priority(10) == Priority.DEFAULT, "Leaving the run discards custom rules")
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"bugs", true))
	_check(state.get_group_count() == 10 and state.can_assign(BAY) and state.get_priority(10) == Priority.DEFAULT, "Practice starts with purchases but fresh rules")
	saved = FileAccess.get_file_as_string(GameFlow.SAVE_PATH)
	state.set_group_rules(1, Distribution.FOCUS, Priority.NEUTRAL_FIRST)
	GameFlow.abandon_run()
	_check(GameFlow.flux_anchors == wallet and FileAccess.get_file_as_string(GameFlow.SAVE_PATH) == saved, "Practice edits do not write the permanent profile")

func _check_membership() -> void:
	var levels: Dictionary = GameFlow.get_current_meta_upgrade_levels()
	levels[CAPACITY] = 2
	levels.erase(LINK)
	_check(GameFlow.apply_meta_upgrades(levels), "Prepare groups A–C and autonomous bays")
	var ship: Ship = SHIP.instantiate() as Ship
	ship.freeze = true
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(ship)
	var manager: TurretHardpointManager = ship.hardpoint_manager
	manager.set_weapons([BAY, PULSE] as Array[WeaponDef])
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"machines", false))
	var mounts: Array[TurretAssembly] = manager.get_turret_assemblies()
	_check(mounts[0].team_id == 0 and mounts[1].team_id == 1, "Autonomous bays have no membership; starting guns use A")
	_check_mount_edits(manager, mounts)
	GameFlow.abandon_run()
	ship.queue_free()
	for frame: int in range(3):
		await get_tree().process_frame

func _check_mount_edits(manager: TurretHardpointManager, mounts: Array[TurretAssembly]) -> void:
	var state: FireControlState = RunState.fire_control
	_check(not manager.set_fire_group(0, 2) and not manager.set_fire_group(1, 4), "Cannot assign autonomous bays or select locked D")
	_check(mounts[0].turret.get_controller() != null and not mounts[0].turret.get_controller()._by_team.has(0), "A locked bay still has its detector without a registration")
	_check(not manager.set_fire_group(-1, 1) and not manager.set_fire_group(2, 1), "Reject invalid and stowed mounts")
	_check(manager.set_fire_group(1, 2), "Move the second mount independently")
	EventBus.add_gun_requested.emit(PULSE)
	_check(manager.get_fire_group(2) == 1, "First weapon autonomous: new purchase falls back to A, not the next armed group")
	manager.swap_weapon_at(1, BAY)
	_check(manager.get_fire_group(1) == 0 and mounts[1].team_id == 0, "Replacing a grouped weapon with an autonomous bay clears membership")
	manager.swap_weapon_at(1, BEAM)
	_check(manager.get_fire_group(1) == 1, "A replacement beam is assignable without Drone Command Link")
	manager.set_weapons([PULSE, PULSE] as Array[WeaponDef])
	var controller: TurretController = mounts[0].turret.get_controller()
	_check(not controller._by_team.has(0) and controller._by_team[1].size() == 2, "A loadout change removes registrations for discarded and autonomous mounts immediately")
	var runtime: WeaponRuntime = mounts[0].turret.get_runtime()
	runtime.set_cooldown(0.75)
	_check(manager.set_fire_group(0, 3) and manager.set_fire_group(1, 2), "Duplicate weapons can occupy C and B independently")
	_check(mounts[0].team_id == 3 and mounts[0].turret.team_id == 3 and controller._by_team[3].count(mounts[0].turret) == 1, "Membership reaches assembly, turret and controller once")
	_check(mounts[0].turret.get_runtime() == runtime and is_equal_approx(runtime.get_cooldown(), 0.75), "Editing membership preserves runtime and cooldown")
	state.set_group_rules(1, Distribution.FOCUS, Priority.BOSS_FIRST)
	EventBus.add_gun_requested.emit(BEAM)
	mounts = manager.get_turret_assemblies()
	_check(manager.get_fire_group(2) == 3 and mounts[2].turret.team_id == 3, "With A empty and C first, a purchased beam inherits C rather than B")
	manager.pop_weapon(0)
	_check(controller._by_team[3].size() == 1 and controller._by_team[3].has(mounts[1].turret), "An assembly queued for deletion cannot keep a group slot")
	_check(manager.get_fire_group(0) == 2 and manager.get_fire_group(1) == 3, "Removing the first gun preserves B and C when survivors realign")
	var routes: Array[SectorRouteDef] = GameFlow.get_current_stage().get_gateway_routes()
	_check(GameFlow.advance_to_next_stage(routes[-1].get_destination_id()), "Transfer using the other Campaign route")
	_check(manager.get_fire_group(1) == 3 and state.get_priority(1) == Priority.BOSS_FIRST, "Sector change keeps membership and empty A's rules")
	state.changed.connect(_count_change)
	_changes = 0
	var beam: WeaponRuntime = mounts[1].turret.get_runtime()
	state.reset_defaults()
	_check(_changes == 1 and manager.get_fire_group(0) == 1 and manager.get_fire_group(1) == 1 and state.get_priority(1) == Priority.DEFAULT, "Reset emits once for the whole loadout and rules")
	_check(mounts[1].turret.get_runtime() == beam and state.get_group_count() == 3, "Reset preserves the beam runtime and purchased capacity")
	state.changed.disconnect(_count_change)
	GameFlow.abandon_run()
	manager.set_weapons([BAY, PULSE] as Array[WeaponDef])
	var levels: Dictionary = GameFlow.get_current_meta_upgrade_levels()
	levels[LINK] = 1
	_check(GameFlow.apply_meta_upgrades(levels), "Purchase drone control after the preview loadout exists")
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"bugs", true))
	var bay: WeaponRuntime = mounts[0].turret.get_runtime()
	_check(manager.get_fire_group(0) == 1 and manager.set_fire_group(0, 3), "The next Practice launch puts the previously autonomous bay in A and permits edits")
	_check(bay is DroneBayWeaponRuntime and mounts[0].turret.get_runtime() == bay, "Assigning a bay preserves its deployed runtime")
	EventBus.add_gun_requested.emit(BAY)
	_check(manager.get_fire_group(2) == 3, "A newly purchased controllable bay inherits the first bay's group")
	GameFlow.start_new_run(PracticeRunFactory.create_run(&"machines", false))
	_check(manager.get_fire_group(0) == 1 and manager.get_fire_group(2) == 1, "Fresh launch resets membership even without recreating the ship")
	var source: MountLoadoutDef = MountLoadoutDef.new()
	source.weapon = BEAM
	var loadout: ShipLoadoutDef = ShipLoadoutDef.new()
	loadout.mounts = [source]
	manager.apply_loadout(loadout)
	_check(manager.set_fire_group(0, 2) and source.team_id == 1, "Assignment edits only the run's clone, never the authored loadout")
	manager.push_weapon(null)
	_check(manager.get_fire_group(1) == 2 and manager.get_weapons()[1] != BEAM, "Duplicating the first weapon uses the same inheritance path")

func _count_change() -> void:
	_changes += 1

func _check_invalid_levels() -> void:
	GameFlow.abandon_run()
	var cfg: ConfigFile = ConfigFile.new()
	_check(cfg.load(GameFlow.SAVE_PATH) == OK, "Read test save for malformed level checks")
	cfg.set_value(GameFlow.META_UPGRADES_SECTION, CAPACITY, 999)
	cfg.set_value(GameFlow.META_UPGRADES_SECTION, LINK, 7)
	_check(cfg.save(GameFlow.SAVE_PATH) == OK, "Update isolated save")
	GameFlow._load_user_data()
	_check(GameFlow.get_meta_upgrade_level(CAPACITY) == 9 and GameFlow.get_meta_upgrade_level(LINK) == 1, "A malformed profile cannot expose extra tiers or inflate refunds")
	cfg.set_value(GameFlow.META_UPGRADES_SECTION, CAPACITY, -1)
	cfg.set_value(GameFlow.META_UPGRADES_SECTION, LINK, "broken")
	_check(cfg.save(GameFlow.SAVE_PATH) == OK, "Seed invalid entries")
	GameFlow._load_user_data()
	_check_default_access()

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", message)
