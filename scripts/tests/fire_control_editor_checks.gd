extends Node

## Drive the actual pause menu, mount manager and HUD in a save-isolated world.
const WORLD: PackedScene = preload("res://scenes/world/world.tscn")
const BUTTONS: String = "CenterContainer/MainMenuContainer/ButtonPanel/ButtonMargins/ButtonsContainer/"
const PULSE: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
const BEAM: BeamWeaponDef = preload("res://content/data/weapons/particle_beam_mk1.tres")
const BAY: DroneBayWeaponDef = preload("res://content/data/weapons/drone_bay_mk1.tres")
const BOLT: WeaponDef = preload("res://content/data/weapons/laser_bolt_mk1.tres")
const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority

var _world: Node3D
var _ship: Ship
var _hud: ShipHud
var _pause: PauseMenu
var _entry: Button
var _editor: Control
var _manager: TurretHardpointManager
var _rules: FireControlState
var _output: String
var _failures: int = 0
var _checks: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if ProjectSettings.get_setting("application/config/name") != "Fluxbreak Fire Control Validation" or not OS.get_user_data_dir().replace("\\", "/").contains("/Fluxbreak Validation/"):
		push_error("Use run_fire_control_checks.ps1 with an isolated save.")
		get_tree().quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
	AudioServer.set_bus_mute(0, true)
	get_tree().root.size = Vector2i(1280, 720)
	GameFlow.abandon_run()
	_world = WORLD.instantiate() as Node3D
	get_tree().root.add_child(_world)
	get_tree().current_scene = _world
	await _wait_frames(5)
	var menu: Control = _world.get_node("MainMenuOverlay") as Control
	menu.call("show_page", &"play")
	(menu.get_node(BUTTONS + "PracticeContainer/Practice") as Button).pressed.emit()
	await _wait_frames(5)
	_ship = _world.get_node("Ship") as Ship
	_ship.freeze = true
	_world.get_node("StageRoot/WaveDirector").process_mode = Node.PROCESS_MODE_DISABLED
	_manager = _ship.hardpoint_manager
	_hud = _world.get_node("HUD/ScreenRoot/BottomDock/ShipHud") as ShipHud
	_pause = _world.get_node("PauseMenu") as PauseMenu
	_rules = RunState.fire_control
	_entry = _pause.get_node_or_null("ScreenRoot/FireControl") as Button
	_editor = _pause.get_node_or_null("ScreenRoot/FireControlPanel") as Control
	_check(_entry != null and _editor != null, "Pause has a separate Fire Control action and editor")
	print("Controller devices: ", Input.get_connected_joypads())
	if _entry != null and _editor != null:
		await _check_editor()
		await _check_resume_and_readouts()
		await _check_mount_inheritance()
		await _check_boundaries()
		await _check_full_loadout()
	PauseManager.resume_requested.emit()
	GameFlow.abandon_run()
	_world.queue_free()
	get_tree().current_scene = self
	await _wait_frames(5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("FIRE_CONTROL_CHECKS editor %s (%d checks, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _check_editor() -> void:
	_rules.start_run(2, false)
	_manager.set_weapons([PULSE, PULSE, BEAM, BAY] as Array[WeaponDef])
	_manager.set_fire_group(2, 2)
	await _wait_frames(4)
	PauseManager.pause_requested.emit()
	await _wait_frames(4)
	var right: Rect2 = _pause.run_modifiers_panel.get_global_rect()
	_check(_entry.is_visible_in_tree() and _entry.global_position.y > right.end.y and _entry.global_position.x == right.position.x, "Entry has a separate fixed footer below the modifiers")
	_check(_entry.get_parent() == _pause.root and get_viewport().get_visible_rect().encloses(_entry.get_global_rect()), "Entry is on screen outside the scrolling and central controls")
	_check(_entry.text.contains("2 / 3"), "Pause reports occupied vs. unlocked groups")
	await _capture("pause.png")
	await _send_key(KEY_UP)
	_check(_focus() == _entry, "One keyboard step reaches Fire Control from Resume")
	await _send_key(KEY_ENTER)
	_check(_editor.is_visible_in_tree() and _focus() == _control("GroupA") and get_tree().paused, "Opening focuses A and holds pause")
	_check(_control("GroupC").focus_mode == Control.FOCUS_ALL and _button("GroupD").disabled and _control("GroupD").focus_mode == Control.FOCUS_NONE, "Empty C is interactive; locked D is not")
	_check(_count("A") == "2" and _count("C") == "0", "Group strip counts duplicates and empty groups")
	_check(_label("Autonomous04").text.contains("AUTO") and _label("Autonomous04").text.contains("WEAKEST") and _control("Assignment04") == null, "Autonomous bay is a label, not a disabled selector")
	_check(_badge(3) == 0 and _badge(2) == 2, "A locked bay shows the lock; the beam shows B")
	_pause.open_camera_settings()
	_check(not _pause.camera_settings_panel.visible, "Camera Settings cannot open over the editor")
	await _send_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(_focus() == _control("GroupB") and _button("GroupA").button_pressed, "Controller hover and selection are separate")
	await _send_joy(JOY_BUTTON_A)
	await _send_key(KEY_DOWN)
	await _send_key(KEY_RIGHT)
	_check(_rules.get_distribution(2) == Distribution.FOCUS and _rules.get_distribution(1) == Distribution.SPREAD, "A keyboard step changes only the selected group once")
	await _send_key(KEY_DOWN)
	await _send_joy(JOY_BUTTON_DPAD_LEFT)
	_check(_rules.get_priority(2) == Priority.NEUTRAL_FIRST, "Priority wraps backward with the controller")
	for sample: Vector2 in [Vector2(0.7, 0.0), Vector2(0.9, 0.04), Vector2(0.8, 0.0)]:
		_axis(JOY_AXIS_LEFT_X, sample.x)
		_axis(JOY_AXIS_LEFT_Y, sample.y)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_check(_rules.get_priority(2) == Priority.DEFAULT, "Holding the stick with vertical jitter cannot double-step")
	await _send_key(KEY_LEFT)
	await _click(_control("Priority").get_node("Next") as Control)
	_check(_rules.get_priority(2) == Priority.DEFAULT, "Mouse arrow wraps priority in one click")
	await _click(_control("GroupC"))
	await _click(_control("Distribution").get_node("Previous") as Control)
	_check(_rules.get_distribution(3) == Distribution.FOCUS and _manager.get_fire_group(2) == 2, "An empty group can be configured without moving a weapon")
	var chip: WeaponChip = _hud._weapon_chip_nodes[0]
	await _click(_control("Assignment01").get_node("Previous") as Control)
	_check(_manager.get_fire_group(0) == 3 and _manager.get_fire_group(1) == 1 and _badge(0) == 3 and _hud._weapon_chip_nodes[0] == chip, "A wraps to C for one duplicate, updating the same HUD chip while paused")
	_check(_count("A") == "1" and _count("C") == "1" and _entry.text.contains("3 / 3"), "Counts and active status update immediately")
	await _send_key(KEY_LEFT)
	_check(_manager.get_fire_group(0) == 2 and _button("GroupC").button_pressed and _count("C") == "0", "Editing a mount does not change the selected group")
	await _send_key(KEY_RIGHT)
	await _send_key(KEY_RIGHT)
	await _click(_control("GroupA"))
	await _send_key(KEY_DOWN)
	await _send_key(KEY_DOWN)
	for i: int in range(3):
		await _send_key(KEY_RIGHT)
	_check(_rules.get_priority(1) == Priority.WEAKEST and _label("PriorityHelp").text.to_lower().contains("shield"), "Weakest updates its explanation and the live policy")
	await _capture("editor.png", true)
	await _send_key(KEY_ESCAPE)
	_check(not _editor.visible and _focus() == _entry and get_tree().paused and _rules.get_priority(1) == Priority.WEAKEST, "Escape closes only the editor, restores focus and keeps edits")
	await _send_joy(JOY_BUTTON_A)
	await _send_joy(JOY_BUTTON_B)
	_check(not _editor.visible and _focus() == _entry and get_tree().paused, "Controller B closes only the editor")
	await _click(_entry)
	await _send_joy(JOY_BUTTON_START)
	_check(not _editor.visible and _focus() == _entry and get_tree().paused, "Gamepad Pause closes only the editor")
	await _click(_entry)
	await _click(_control("ResetDefaults"))
	_check(_rules.get_priority(1) == Priority.DEFAULT and _rules.get_distribution(3) == Distribution.SPREAD and _count("A") == "3" and _manager.get_fire_group(3) == 0, "Reset restores every rule and controllable membership, not locked bays")
	# Leave real edits in place for the first encounter after resuming.
	await _click(_control("Distribution").get_node("Next") as Control)
	for step: int in range(3):
		await _click(_control("Priority").get_node("Previous") as Control)
	await _click(_control("Assignment03").get_node("Next") as Control)
	await _click(_control("Back"))
	_check(_focus() == _entry and get_tree().paused, "Back leaves the pilot in Pause")
	await _send_key(KEY_LEFT)
	_check(_focus() == _pause.btn_resume, "Left returns directly to Resume")

func _axis(axis: JoyAxis, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	get_viewport().push_input(event, true)

func _add_wreck(offset: Vector3, hull: float) -> TargetObject:
	var wreck: TargetObject = preload("res://scenes/targets/target_object.tscn").instantiate() as TargetObject
	wreck.player_ship = _ship
	wreck.configure_target(preload("res://content/data/targets/wreck_medium.tres") as TargetDef)
	wreck.max_hull = hull
	wreck.position = _ship.global_position + offset
	_world.add_child(wreck)
	return wreck

func _check_resume_and_readouts() -> void:
	_ship.hull = _ship.eff_max_hull - 30.0
	_ship.collect_nanobots(1500)
	var hull: float = _ship.hull
	var funds: int = _ship.get_nanobots()
	await _send_joy(JOY_BUTTON_B)
	var near: TargetObject = _add_wreck(Vector3(100.0, 0.0, -40.0), 10000.0)
	var strong: TargetObject = _add_wreck(Vector3(-110.0, 0.0, -80.0), 100000.0)
	await _wait_frames(12)
	_check(not get_tree().paused and _ship.hull == hull and _ship.get_nanobots() == funds, "Canceling Pause cannot trigger repair on the first flight tick")
	var mounts: Array[TurretAssembly] = _manager.get_turret_assemblies()
	for index: int in range(3):
		var turret: PlayerTurret = mounts[index].turret
		var target: Node3D = turret.get_controller().get_assigned_target(turret, turret.team_id)
		_check(target == (strong if index < 2 else near), "After editor changes A focuses Strongest and B takes the nearer contact: mount %d" % (index + 1))
	var status: Label = _hud._weapon_chip_nodes[2].get_node("ContentMargin/VBox/ChargeLabel") as Label
	_check(status.visible and status.text.begins_with("LOCK") and _badge(3) == 0, "Beam acquisition and autonomous lock coexist on live HUD")
	_check(_hud._weapon_chip_nodes[2]._beam_ramp < 0.0, "Stack gauge stays hidden during acquisition")
	await _capture("hud_lock.png", true)
	await _wait_frames(36)
	_check(status.visible and status.text.begins_with("STACK") and _badge(2) == 2, "Beam stack readout survives the new badge")
	var beam: BeamWeaponRuntime = mounts[2].turret.get_runtime() as BeamWeaponRuntime
	_check(is_equal_approx(_hud._weapon_chip_nodes[2]._beam_ramp, beam.get_ramp_ratio()), "Stack gauge follows the equipped beam's effective cap")
	await _capture("hud_stack.png")
	near.queue_free()
	strong.queue_free()
	PauseManager.pause_requested.emit()
	await _wait_frames(3)

func _check_mount_inheritance() -> void:
	_manager.set_weapons([PULSE, PULSE] as Array[WeaponDef])
	await _wait_frames(3)
	await _click(_entry)
	await _click(_control("Assignment01").get_node("Previous") as Control)
	await _click(_control("Assignment02").get_node("Next") as Control)
	_manager.push_weapon(BOLT)
	await _wait_frames(3)
	_check(_count("A") == "0" and _count("C") == "2" and _badge(2) == 3, "A purchase inherits mount 01's edited group, not the selected group or first occupied letter")
	_manager.set_weapons([BAY, PULSE] as Array[WeaponDef])
	await _wait_frames(3)
	await _click(_control("Assignment02").get_node("Next") as Control)
	_manager.push_weapon(BOLT)
	await _wait_frames(3)
	_check(_count("A") == "1" and _count("B") == "1" and _badge(2) == 1, "A purchase falls back to A when mount 01 is autonomous")
	await _send_key(KEY_ESCAPE)
	await _send_key(KEY_LEFT)

func _check_boundaries() -> void:
	_rules.start_run(0, false)
	_manager.set_weapons([BAY, BAY] as Array[WeaponDef])
	await _wait_frames(3)
	await _send_joy(JOY_BUTTON_DPAD_UP)
	_check(_focus() == _entry, "Fire Control is directly reachable with a gamepad")
	await _send_joy(JOY_BUTTON_A)
	_check(_count("A") == "0" and _entry.text.contains("0 / 1") and _badge(0) == 0, "All-autonomous starter has an editable empty A and lock badges")
	await _send_key(KEY_RIGHT)
	_check(_focus() == _control("GroupA"), "With one group, keyboard navigation cannot select a locked slot")
	await _send_key(KEY_DOWN)
	await _send_key(KEY_RIGHT)
	_check(_rules.get_distribution(1) == Distribution.FOCUS, "Free A still supports policy changes")
	await _capture("autonomous.png")
	await _send_key(KEY_ESCAPE)
	_rules.start_run(0, true)
	await _wait_frames(3)
	await _click(_entry)
	_check(_badge(0) == 1 and _badge(1) == 1 and _control("Assignment01") == null and _control("Autonomous01") == null, "On a new run the same linked bays show A without misleading arrows")
	_check(_rules.get_distribution(1) == Distribution.SPREAD, "New run clears previous rules")
	await _send_key(KEY_ESCAPE)
	get_tree().root.size = Vector2i(960, 540)
	_manager.set_weapons([PULSE, BEAM, BAY, BOLT, PULSE, PULSE, BEAM, BAY] as Array[WeaponDef])
	await _wait_frames(4)
	await _click(_entry)
	await _send_key(KEY_DOWN)
	await _send_key(KEY_DOWN)
	for step: int in range(8):
		await _send_joy(JOY_BUTTON_DPAD_DOWN)
	var scroll: ScrollContainer = _control("Scroll") as ScrollContainer
	_check(scroll.get_global_rect().encloses(_control("Mount08").get_global_rect()), "A-only loadouts can scroll to the last read-only row without a mouse")
	await _send_key(KEY_ESCAPE)
	get_tree().root.size = Vector2i(1280, 720)
	await _wait_frames(3)

func _check_full_loadout() -> void:
	_rules.start_run(9, true)
	_manager.set_weapons([PULSE, BEAM, BOLT, BAY, PULSE, BEAM, BOLT, BAY] as Array[WeaponDef])
	for index: int in range(8):
		_manager.set_fire_group(index, index + 1)
	await _wait_frames(4)
	await _click(_entry)
	_check(_count("H") == "1" and _count("J") == "0" and not _button("GroupJ").disabled, "All ten groups available with two empty slots")
	await _send_key(KEY_LEFT)
	await _send_key(KEY_ENTER)
	_check(_button("GroupJ").button_pressed, "A wraps to J and activates without reassigning anything")
	await _click(_control("Assignment08").get_node("Next") as Control)
	_check(_badge(7) == 9 and _count("I") == "1" and _manager.get_fire_group(7) == 9, "An unlocked bay uses the same editable group selector")
	_check_layout()
	await _capture("eight.png", true)
	get_tree().root.size = Vector2i(960, 540)
	await _wait_frames(5)
	_control("GroupA").grab_focus()
	for step: int in range(10):
		await _send_key(KEY_DOWN)
	var scroll: ScrollContainer = _control("Scroll") as ScrollContainer
	_check(_focus() == _control("Assignment08") and scroll.get_global_rect().encloses(_focus().get_global_rect()), "Small window follows focus down to mount 08")
	var focus_box: StyleBoxFlat = _focus().get_theme_stylebox("focus") as StyleBoxFlat
	_check(scroll.get_global_rect().encloses(_focus().get_global_rect().grow(focus_box.expand_margin_right)), "Focus border fits inside the scroll viewport")
	_check_layout()
	await _capture("small.png")
	for step: int in range(24):
		await _send_key(KEY_TAB)
		_check(_editor.is_ancestor_of(_focus()), "Tab cannot leave the modal")
	await _send_key(KEY_ESCAPE)
	get_tree().root.size = Vector2i(1280, 720)
	await _wait_frames(4)
	# Keep both upgraded bays in a full rack; no charge list may push a row down.
	var bay: DroneBayWeaponRuntime = _manager.get_turret_assemblies()[3].turret.get_runtime() as DroneBayWeaponRuntime
	bay.eff_minion_count = 8.0
	var second: DroneBayWeaponRuntime = _manager.get_turret_assemblies()[7].turret.get_runtime() as DroneBayWeaponRuntime
	second.eff_minion_count = 8.0
	await _send_key(KEY_LEFT)
	await _send_key(KEY_ENTER)
	await _wait_frames(8)
	_check(not get_tree().paused and not _pause.visible and not _editor.visible, "Explicit resume returns to flight")
	var indicators: OffscreenIndicatorLayer = _world.get_node("HUD/ScreenRoot/OffscreenIndicatorLayer") as OffscreenIndicatorLayer
	for sibling: Node in indicators.get_parent().get_children():
		if sibling is CanvasItem and sibling != indicators:
			_check(indicators.z_index > (sibling as CanvasItem).z_index, "Offscreen markers draw above " + sibling.name)
	_check_hud()
	await _capture("hud.png", true)
	for dimensions: Vector2i in [Vector2i(960, 540), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		get_tree().root.size = dimensions
		await _wait_frames(5)
		_check_hud()
		await _capture("hud_%d.png" % dimensions.y)
	await _check_vector_telemetry(bay)

func _check_layout() -> void:
	var panel: Rect2 = _control("Panel").get_global_rect()
	_check(get_viewport().get_visible_rect().encloses(panel), "Modal fits the current viewport")
	for item: String in ["GroupA", "GroupJ", "Priority", "ResetDefaults", "Back"]:
		_check(panel.encloses(_control(item).get_global_rect()), item + " fits the modal")

func _check_hud() -> void:
	_check(_hud._weapon_chip_nodes.size() == 8, "Eight HUD chips")
	var header: VectorHeader = _world.get_node("HUD/ScreenRoot/TopDock") as VectorHeader
	var screen: Rect2 = get_viewport().get_visible_rect()
	for instrument: Label in [header._stage, header._run, header._wave, header._elapsed, header._score, header._alive, _hud._repair_label, _hud._repair_hotkey_label]:
		_check(instrument.is_visible_in_tree() and screen.encloses(instrument.get_global_rect()), "Visible Vector readout: " + instrument.name)
	_check(header._stage.get_global_rect().end.x < header._wave.global_position.x and header._wave.get_global_rect().end.x < header._elapsed.global_position.x, "Stage, wave and run time have separate lanes")
	var center: Rect2 = _hud.get_global_transform() * _hud._hud_frame_rect
	_check(screen.encloses(center) and is_equal_approx(center.get_center().x, screen.size.x * 0.5), "The scaled flight rail stays centered and visible")
	var previous: Array[Rect2] = []
	for chip: WeaponChip in _hud._weapon_chip_nodes:
		var bounds: Rect2 = chip.get_global_rect()
		for other: Rect2 in previous:
			_check(not other.intersects(bounds), "Each weapon has its own row")
		previous.append(bounds)
		_check(screen.encloses(bounds) and not bounds.intersects(center), "Chips stay on screen and clear of the flight instruments")
		_check(not bounds.intersects((_world.get_node("HUD/ScreenRoot/LockedAttackWarning") as Control).get_global_rect()), "Attack warnings stay clear of badges")
		var label: Label = chip.get_node("ContentMargin/VBox/TopRow/NameLabel") as Label
		var width: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_check(width <= label.size.x, "Full chip name fits: " + label.text)
	for index: int in [3, 7]:
		var row: WeaponChip = _hud._weapon_chip_nodes[index]
		var charge: Label = row.get_node("ContentMargin/VBox/ChargeLabel") as Label
		var cells: Rect2 = row.get_global_transform() * row._cells
		_check(row._levels.size() == 8 and charge.visible and charge.get_line_count() == 1 and charge.text.ends_with("/8"), "Eight cells and one active count per bay")
		_check(row.get_global_rect().encloses(cells) and row.get_global_rect().encloses(charge.get_global_rect()), "Cells and active count fit in the weapon row")
		_check(row._name_label.get_global_rect().end.x < cells.position.x and cells.end.x < charge.global_position.x, "Charge bars clear both name and count")

func _check_vector_telemetry(bay: DroneBayWeaponRuntime) -> void:
	# Freeze just the simulation while sampling a repeatable spread of states.
	_ship.process_mode = Node.PROCESS_MODE_DISABLED
	var row: WeaponChip = _hud._weapon_chip_nodes[3]
	if bay.get_slot_count() != 8:
		_check(false, "The live bay owns all eight upgraded slots")
		return
	var fractions: Array[float] = [0.9, 0.6, 0.35, 0.2, 0.95, 0.55, 0.7, 0.25]
	for index: int in range(8):
		var slot: DroneBayWeaponRuntime.DroneSlot = bay._drone_slots[index]
		slot.max_charge = 30.0
		slot.charge_remaining = 30.0 * fractions[index]
		slot.state = DroneBayWeaponRuntime.DRONE_STATE_DOCKED if index in [2, 5, 7] else DroneBayWeaponRuntime.DRONE_STATE_ATTACKING
	_ship.hull = 0.2 * _ship.eff_max_hull
	_ship.shield = 0.0
	_ship.linear_velocity = _ship.transform.basis.z * 45.0
	_hud._update_values()
	_check(row._charge_label.text == "5/8" and row._states[2] == DroneBayWeaponRuntime.DRONE_STATE_CHARGING, "Partially charged docked drones recover, not active")
	for i: int in range(8):
		_check(is_equal_approx(row._levels[i], fractions[i]), "Stable charge fractions use upgraded slot capacity")
	_check(_hud._display_forward_speed < 0 and _hud._display_shield == 0 and _hud._display_hull < _hud._display_hull_max * ShipHud.CRITICAL_HULL, "Reverse, depleted shield and critical hull update from the ship")
	await _capture("vector_recovery.png")
	bay._drone_slots[0].state = DroneBayWeaponRuntime.DRONE_STATE_RETURNING
	bay._drone_slots[2].charge_remaining = 30.0
	_hud._update_values()
	_check(row._charge_label.text == "4/8" and row._states[0] == DroneBayWeaponRuntime.DRONE_STATE_RETURNING and row._states[2] == DroneBayWeaponRuntime.DRONE_STATE_DOCKED, "Returning and fully docked are distinct from recharging")
	_manager.set_weapons([PULSE, BEAM, BAY, BOLT] as Array[WeaponDef])
	_hud._refresh_weapons_ui()
	_check(_hud._weapon_chip_nodes[3] == row and row._levels.is_empty() and not row._charge_label.visible, "Replacing a bay clears its bars and count from the reused row")
	_manager.set_weapons([BOLT] as Array[WeaponDef])
	_hud._refresh_weapons_ui()
	_check(_hud._weapon_chip_nodes.size() == 1 and _hud._weapon_chip_nodes[0]._levels.is_empty(), "A smaller loadout drops unused rows")

func _badge(index: int) -> int:
	return int(_hud._weapon_chip_nodes[index].get_node("ContentMargin/VBox/TopRow/Icon").get("group_id"))

func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()

func _control(id: String) -> Control:
	return _editor.find_child(id, true, false) as Control

func _button(id: String) -> Button:
	return _control(id) as Button

func _label(id: String) -> Label:
	return _control(id) as Label

func _count(letter: String) -> String:
	return (_control("Group" + letter).find_child("Count", true, false) as Label).text

func _click(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await _wait_frames(2)

func _capture(filename: String, grayscale: bool = false) -> void:
	if _output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_check(not image.is_empty() and image.save_png(_output.path_join(filename)) == OK, "Rendered " + filename)
	if not grayscale:
		return
	# Test the game's own live framebuffer without depending on color cues.
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = 120
	add_child(overlay)
	var filter: ColorRect = ColorRect.new()
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
void fragment() {
	float luma = dot(texture(screen, SCREEN_UV).rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(luma), 1.0);
}"""
	filter.material = material
	overlay.add_child(filter)
	await _wait_frames(2)
	await RenderingServer.frame_post_draw
	image = get_viewport().get_texture().get_image()
	_check(image.save_png(_output.path_join("gray_" + filename)) == OK, "Grayscale " + filename)
	overlay.queue_free()
	await _wait_frames(2)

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

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: ", description)
