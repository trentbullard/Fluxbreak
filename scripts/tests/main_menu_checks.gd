extends Node

const MENU_SCENE: PackedScene = preload("res://scenes/main_menu/main_menu.tscn")
const WORLD_SCENE: PackedScene = preload("res://scenes/world/world.tscn")
const REAL_ROSTER: PilotRoster = preload("res://content/data/pilots/pilot_roster.tres")
const BASE_SHIP: ShipDef = preload("res://content/data/ships/starter_fighter.tres")
const BASE_WEAPON: WeaponDef = preload("res://content/data/weapons/pulse_mk1.tres")
const BUTTONS: String = "CenterContainer/MainMenuContainer/ButtonPanel/ButtonMargins/ButtonsContainer/"
const PREVIEW_PATH: NodePath = ^"HangarBackground/HangarViewport/HangarPreview"

var _menu: Control = null
var _roster: PilotRoster = null
var _pilot_a: PilotDef = null
var _pilot_b: PilotDef = null
var _locked_pilot: PilotDef = null
var _ship_a: ShipDef = null
var _ship_b: ShipDef = null
var _ship_c: ShipDef = null
var _weapon_a: WeaponDef = null
var _weapon_b: WeaponDef = null
var _weapon_c: WeaponDef = null
var _locked_weapon: WeaponDef = null
var _campaign_signals: int = 0
var _practice_signals: int = 0
var _selection_signals: int = 0
var _emitted_practice_run: RunDefinition = null
var _checks: int = 0
var _failures: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_checks")

func _run_checks() -> void:
	if str(ProjectSettings.get_setting("application/config/name", "")) != "Fluxbreak Menu Validation":
		push_error("Main menu checks require the isolated Fluxbreak Menu Validation project.")
		get_tree().quit(2)
		return
	# Headless starts with a dummy window size; exercise the authored minimum
	# desktop size from the very first menu layout, before testing later resizes.
	get_tree().root.size = Vector2i(1280, 720)
	await _wait_frames(2)
	get_tree().node_added.connect(_mute_test_audio)
	_make_selection_fixture()
	_set_fixture_selection()
	_menu = _create_menu(_roster)
	await _wait_frames(3)
	await _check_navigation_and_focus()
	_check_selection_cascade()
	await _check_remembered_selection()
	await _check_settings_and_upgrades()
	_check_launch_signals_and_factions()
	await _dispose_menu()
	_check_crew_progression()
	_menu = _create_menu(REAL_ROSTER)
	await _wait_frames(3)
	await _check_animated_hangar()
	await _dispose_menu()
	await _check_world_launch(false, &"cami", &"shrike", &"laser_mk1")
	await _check_world_launch(true, &"captain", &"meridian", &"particle_beam_mk1")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("MAIN_MENU_CHECKS: %s (%d assertions, %d failures)" % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	call_deferred("_finish_checks")

func _make_selection_fixture() -> void:
	_weapon_a = _make_weapon("menu_fixture_pulse", "Fixture Pulse")
	_weapon_b = _make_weapon("menu_fixture_beam", "Fixture Beam")
	_weapon_c = _make_weapon("menu_fixture_cannon", "Fixture Cannon")
	_locked_weapon = _make_weapon("menu_fixture_locked_weapon", "Locked Weapon")
	_ship_a = _make_ship(&"menu_fixture_fighter", "Fixture Fighter")
	_ship_a.starter_weapon_options.assign([_weapon_option(_weapon_a, 0), _weapon_option(_weapon_b, 1), _weapon_option(_locked_weapon, 2, false)])
	_ship_b = _make_ship(&"menu_fixture_bruiser", "Fixture Bruiser")
	_ship_b.starter_weapon_options.assign([_weapon_option(_weapon_c, 0)])
	_ship_c = _make_ship(&"menu_fixture_carrier", "Fixture Carrier")
	_ship_c.starter_weapon_options.assign([_weapon_option(_weapon_a, 0)])
	var locked_ship: ShipDef = _make_ship(&"menu_fixture_locked_ship", "Locked Ship")
	locked_ship.starter_weapon_options.assign([_weapon_option(_weapon_a, 0)])
	_pilot_a = _make_pilot(&"menu_fixture_alpha", "Fixture Alpha", _ship_a, 0)
	_pilot_a.starter_ship_options.assign([_ship_option(_ship_a, 0), _ship_option(_ship_b, 1), _ship_option(locked_ship, 2, false)])
	_pilot_b = _make_pilot(&"menu_fixture_beta", "Fixture Beta", _ship_c, 1)
	_pilot_b.starter_ship_options.assign([_ship_option(_ship_c, 0)])
	_locked_pilot = _make_pilot(&"menu_fixture_locked_pilot", "Locked Pilot", _ship_a, 2)
	_locked_pilot.starts_unlocked = false
	_roster = PilotRoster.new()
	_roster.pilots.assign([_pilot_a, _pilot_b, _locked_pilot])

func _make_weapon(weapon_id: String, display_name: String) -> WeaponDef:
	var weapon: WeaponDef = BASE_WEAPON.duplicate() as WeaponDef
	weapon.weapon_id = weapon_id
	weapon.display_name = display_name
	return weapon

func _make_ship(ship_id: StringName, display_name: String) -> ShipDef:
	var ship: ShipDef = BASE_SHIP.duplicate() as ShipDef
	ship.id = ship_id
	ship.display_name = display_name
	ship.starter_weapon_options = []
	return ship

func _make_pilot(pilot_id: StringName, display_name: String, ship: ShipDef, order: int) -> PilotDef:
	var pilot: PilotDef = PilotDef.new()
	pilot.id = pilot_id
	pilot.display_name = display_name
	pilot.ship = ship
	pilot.sort_order = order
	return pilot

func _weapon_option(weapon: WeaponDef, order: int, unlocked: bool = true) -> ShipStarterWeaponOptionDef:
	var option: ShipStarterWeaponOptionDef = ShipStarterWeaponOptionDef.new()
	option.weapon = weapon
	option.sort_order = order
	option.starts_unlocked = unlocked
	return option

func _ship_option(ship: ShipDef, order: int, unlocked: bool = true) -> PilotStarterShipOptionDef:
	var option: PilotStarterShipOptionDef = PilotStarterShipOptionDef.new()
	option.ship = ship
	option.sort_order = order
	option.starts_unlocked = unlocked
	return option

func _set_fixture_selection() -> void:
	GameFlow._cached_roster = _roster
	GameFlow.set_selected_pilot(_pilot_a)
	GameFlow.set_selected_ship(_ship_a)
	GameFlow.set_selected_weapon(_weapon_a)

func _create_menu(roster: PilotRoster) -> Control:
	var menu: Control = MENU_SCENE.instantiate() as Control
	menu.set("pilot_roster", roster)
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu)
	menu.connect("practice_requested", _on_campaign_requested)
	menu.connect("merc_practice_requested", _on_practice_requested)
	menu.connect("selection_changed", _on_selection_changed)
	return menu

func _check_navigation_and_focus() -> void:
	_check(_menu.call("get_current_page") == &"home", "Fresh menus open on Home")
	_check(_button("PlayContainer/Play").is_visible_in_tree() and _button("HangarContainer/Hangar").is_visible_in_tree(), "Home exposes Play and Hangar")
	_check(not _picker("PilotContainer/Row/PilotPicker").is_visible_in_tree() and not _button("PracticeContainer/Practice").is_visible_in_tree(), "Home keeps loadout and launch controls on their dedicated pages")
	_check(get_viewport().gui_get_focus_owner() == _button("PlayContainer/Play"), "Home gives controller and keyboard users a visible default focus")
	_check(get_viewport().get_visible_rect().encloses(_button("PlayContainer/Play").get_global_rect()), "Initial Home layout keeps Play on screen before any window resize (button %s; center %s)" % [str(_button("PlayContainer/Play").get_global_rect()), str((_menu.get_node("CenterContainer") as Control).get_global_rect())])
	await _send_action(&"ui_down")
	_check(get_viewport().gui_get_focus_owner() == _button("HangarContainer/Hangar"), "Controller navigation moves between visible Home actions")
	_button("PlayContainer/Play").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"play", "Play button opens run configuration")
	_check(_picker("FactionContainer/Row/FactionPicker").is_visible_in_tree(), "Play exposes the faction selector")
	_check(_button("PracticeContainer/Practice").is_visible_in_tree() and _button("MercPracticeContainer/MercPractice").is_visible_in_tree(), "Play exposes Campaign and Practice")
	_check(_button("PracticeContainer/Practice").get_global_rect().end.y <= _picker("FactionContainer/Row/FactionPicker").get_global_rect().position.y, "Campaign appears above the Practice-only faction selector")
	_check(not _picker("PilotContainer/Row/PilotPicker").is_visible_in_tree(), "Play keeps pilot editing in Hangar")
	_assert_focus_visible("Play focuses a visible enabled control")
	var faction_picker: OptionButton = _picker("FactionContainer/Row/FactionPicker")
	faction_picker.grab_focus()
	await _send_action(&"ui_accept")
	_check(faction_picker.get_popup().visible, "Controller accept opens the focused faction picker")
	await _send_action(&"ui_cancel")
	_check(not faction_picker.get_popup().visible and _menu.call("get_current_page") == &"play", "Cancel closes a picker popup before leaving the Play page")
	_button("ChangeLoadoutContainer/ChangeLoadout").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"hangar", "Change Loadout opens Hangar")
	_check(_picker("PilotContainer/Row/PilotPicker").is_visible_in_tree() and _picker("ShipContainer/Row/ShipPicker").is_visible_in_tree() and _picker("WeaponContainer/Row/WeaponPicker").is_visible_in_tree(), "Hangar exposes all three loadout selectors")
	_check(not _picker("FactionContainer/Row/FactionPicker").is_visible_in_tree(), "Hangar leaves run faction configuration on Play")
	_button("ContinueContainer/ContinueToPlay").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"play", "Hangar Continue returns to Play")
	await _send_action(&"ui_cancel")
	_check(_menu.call("get_current_page") == &"home", "Cancel returns from Play to Home")
	_button("HangarContainer/Hangar").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"hangar", "Home Hangar button opens loadout selection")
	_button("BackContainer/Back").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"home", "Back returns a subpage to Home")
	await _send_action(&"ui_cancel")
	_check(_menu.call("get_current_page") == &"home" and _menu.visible, "Cancel at Home leaves the menu open")
	get_viewport().gui_release_focus()
	var controller_event: InputEventJoypadButton = InputEventJoypadButton.new()
	controller_event.button_index = JOY_BUTTON_DPAD_DOWN
	controller_event.pressed = true
	Input.parse_input_event(controller_event)
	await _wait_frames(3)
	_assert_focus_visible("A controller event restores missing focus to a visible Home control")
	for page: StringName in [&"home", &"play", &"hangar", &"settings"]:
		_menu.call("show_page", page)
		await _wait_frames(2)
		_assert_focus_visible("Page %s always focuses a visible enabled control" % page)

func _check_selection_cascade() -> void:
	_menu.call("show_page", &"hangar")
	var pilots: OptionButton = _picker("PilotContainer/Row/PilotPicker")
	var ships: OptionButton = _picker("ShipContainer/Row/ShipPicker")
	var weapons: OptionButton = _picker("WeaponContainer/Row/WeaponPicker")
	_check(pilots.item_count == 3 and pilots.is_item_disabled(2), "Locked pilots remain visible and disabled")
	_check(ships.item_count == 3 and ships.is_item_disabled(2), "Locked ships remain visible and disabled")
	_check(weapons.item_count == 3 and weapons.is_item_disabled(2), "Locked weapons remain visible and disabled")
	_select_picker(weapons, 1)
	_check(GameFlow.get_selected_weapon() == _weapon_b, "Weapon selection updates the launch loadout")
	_select_picker(ships, 1)
	_check(GameFlow.get_selected_ship() == _ship_b and GameFlow.get_selected_weapon() == _weapon_c, "Changing hull chooses a compatible weapon")
	_check(weapons.item_count == 1 and weapons.get_selected() == 0, "Changing hull refreshes its compatible weapon choices")
	_select_picker(pilots, 1)
	_check(GameFlow.selected_pilot == _pilot_b and GameFlow.get_selected_ship() == _ship_c, "Changing pilot selects that pilot's valid hull")
	_select_picker(pilots, 0)
	_check(GameFlow.get_selected_ship() == _ship_b, "Returning to a pilot restores that pilot's remembered hull")
	_select_picker(ships, 0)
	_check(GameFlow.get_selected_weapon() == _weapon_b, "Returning to a hull restores its remembered weapon")
	_select_picker(weapons, 2)
	_check(GameFlow.get_selected_weapon() != _locked_weapon and GameFlow.get_selected_weapon() != null and not weapons.is_item_disabled(weapons.get_selected()), "A programmatic locked weapon selection recovers to an unlocked choice")
	_select_picker(ships, 2)
	_check(GameFlow.get_selected_ship() == _ship_a and not ships.is_item_disabled(ships.get_selected()), "A locked hull cannot enter the selected loadout")
	_select_picker(pilots, 2)
	_check(GameFlow.selected_pilot == _pilot_a and not pilots.is_item_disabled(pilots.get_selected()), "A locked pilot cannot enter the selected loadout")
	_check(_selection_signals >= 6, "Loadout edits notify the existing selection signal")
	_select_picker(weapons, 1)
	_menu.call("set_practice_faction_id", &"greys")

func _check_remembered_selection() -> void:
	await _dispose_menu()
	_menu = _create_menu(_roster)
	await _wait_frames(3)
	_check(_menu.call("get_current_page") == &"home", "A recreated menu starts at Home")
	_check(GameFlow.selected_pilot == _pilot_a and GameFlow.get_selected_ship() == _ship_a and GameFlow.get_selected_weapon() == _weapon_b, "Reopening the menu retains the chosen pilot, hull, and weapon")
	_check(_picker("WeaponContainer/Row/WeaponPicker").get_selected() == 1, "Reopened selectors reflect the remembered weapon")
	_check(_menu.call("get_practice_faction_id") == &"greys", "Reopening the menu retains the selected faction")

func _check_displayed_pair(menu: Control, pilot_id: StringName, definition: ShipDef) -> void:
	var preview: Node = menu.get_node(PREVIEW_PATH)
	var portrait: Node = preview.get_node("Portrait")
	var lift: Node = preview.get_node("Bay07/ShipLift")
	var name_text: String = String(pilot_id).capitalize()
	var pilot: Node3D = portrait.get_node_or_null(NodePath(name_text)) as Node3D
	var hull: MeshInstance3D = lift.get_node_or_null("Hull") as MeshInstance3D
	_check(portrait.get_child_count() == 1 and pilot != null and pilot.is_visible_in_tree(), "Only %s stands in the foreground" % name_text)
	_check(lift.get_child_count() == 1 and hull != null and hull.is_visible_in_tree(), "One parked hull is on the lift")
	if pilot != null:
		var player: AnimationPlayer = pilot.get_node_or_null("AnimationPlayer") as AnimationPlayer
		_check(player != null and player.has_animation(&"idle") and player.get_animation(&"idle").loop_mode != Animation.LOOP_NONE, "%s has a looping idle" % name_text)
		var camera: Camera3D = preview.get_node("Camera3D") as Camera3D
		var head: MeshInstance3D = pilot.get_node("Body/Spine/Look") as MeshInstance3D
		# A track can play even when a bake has applied world transforms twice.
		var center: Vector3 = head.get_aabb().get_center()
		_check(center.length_squared() < 0.04 and camera.is_position_in_frustum(head.to_global(center)), "%s's face stays on its pivot and in frame" % name_text)
		var bounds: Rect2 = _projected_bounds(camera, pilot.get_node("Body") as MeshInstance3D)
		var caption: Rect2 = (menu.get_node("PreviewCaption") as Control).get_global_rect()
		_check(bounds.position.x > caption.end.x and bounds.end.x < camera.get_viewport().get_visible_rect().end.x, "%s and their props clear the caption and right edge" % name_text)
	if hull != null:
		var flight: MeshInstance3D = definition.visuals.model_scene.instantiate() as MeshInstance3D
		_check(hull.mesh == flight.mesh and hull.has_node("Skids") and not flight.has_node("Skids"), "%s shares its flight mesh with skids only in the hangar" % definition.display_name)
		flight.free()
	_assert_passive_tree(preview)

func _check_animated_hangar() -> void:
	_menu.call("show_page", &"hangar")
	var preview: Node = _menu.get_node(PREVIEW_PATH)
	var viewport: SubViewport = preview.get_viewport() as SubViewport
	var camera: Camera3D = preview.get_node("Camera3D") as Camera3D
	var lift: MeshInstance3D = preview.get_node("Bay07/ShipLift") as MeshInstance3D
	var orbit: MeshInstance3D = preview.get_node("Bay07/Orbit") as MeshInstance3D
	var motion: CheckButton = _menu.get_node(BUTTONS + "SettingsControls/Motion") as CheckButton
	var original_motion: bool = motion.button_pressed
	var pilots: OptionButton = _picker("PilotContainer/Row/PilotPicker")
	var ships: OptionButton = _picker("ShipContainer/Row/ShipPicker")
	var weapons: OptionButton = _picker("WeaponContainer/Row/WeaponPicker")
	var crew: Array[PilotDef] = REAL_ROSTER.get_pilots()
	var indices: Dictionary[StringName, int] = {}
	for index: int in crew.size():
		indices[crew[index].id] = index
	# The preceding save fixture restored Laura with a non-default hull.
	var bruiser: ShipDef = load("res://content/data/ships/heavy_bruiser.tres") as ShipDef
	_check_displayed_pair(_menu, &"laura", bruiser)
	motion.button_pressed = false
	_select_picker(ships, 0)
	for index: int in crew.size():
		_select_picker(pilots, index)
		_check_displayed_pair(_menu, crew[index].id, crew[index].ship)
	_select_picker(pilots, indices[&"trey"])
	var pilot: MeshInstance3D = preview.get_node("Portrait/Trey/Body") as MeshInstance3D
	var ship: MeshInstance3D = lift.get_node("Hull") as MeshInstance3D
	var skids: MeshInstance3D = ship.get_node("Skids") as MeshInstance3D
	_check(viewport.own_world_3d and viewport.get_camera_3d() == camera, "Bay 07 uses its own menu camera and world")
	_check(camera.projection == Camera3D.PROJECTION_PERSPECTIVE and camera.keep_aspect == Camera3D.KEEP_WIDTH, "Bay 07 preserves horizontal framing as the window changes shape")
	_check(Vector2(ship.position.x, ship.position.z).is_zero_approx(), "The ship is centered on the lift's rotation axis")
	_check(camera.is_position_in_frustum(lift.global_position) and camera.is_position_in_frustum(orbit.to_global(orbit.get_aabb().get_center())), "Camera includes the lift and orbital backdrop")
	_check(lift.mesh != null and orbit.mesh != null and not preview.has_node("Bays"), "The imported set replaces the grid")
	var head: MeshInstance3D = pilot.get_node("Spine/Look") as MeshInstance3D
	_check(camera.is_position_in_frustum(head.to_global(head.get_aabb().get_center())) and camera.is_position_in_frustum(ship.global_position), "The pilot's head and ship origin are in frame")
	var gallery: MeshInstance3D = preview.get_node("Bay07/FlightDeck") as MeshInstance3D
	var floor_y: float = (gallery.global_transform * gallery.get_aabb()).end.y
	# Blender's lift origin is below the flat pan; its raised trim extends above it.
	var pan_y: float = lift.to_global(Vector3.UP * 0.0265).y
	_check(absf((pilot.global_transform * pilot.get_aabb()).position.y - floor_y) < 0.001, "Trey stands on the gallery floor")
	_check(absf((skids.global_transform * skids.get_aabb()).position.y - pan_y) < 0.001, "Bruiser skids sit on the lift's raised deck")
	var pose: Transform3D = camera.global_transform
	var parked: Transform3D = lift.transform
	var resting_head: Transform3D = head.global_transform
	await _check_responsive_controls()
	_check(lift.transform.is_equal_approx(parked) and head.global_transform.is_equal_approx(resting_head), "Reduced motion holds the approved pose across page changes and resizing")

	_menu.call("show_page", &"hangar")
	_select_picker(pilots, indices[&"cami"])
	var player: AnimationPlayer = preview.get_node("Portrait/Cami/AnimationPlayer") as AnimationPlayer
	head = preview.get_node("Portrait/Cami/Body/Spine/Look") as MeshInstance3D
	resting_head = head.global_transform
	motion.button_pressed = true
	await _wait_frames(24)
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and not lift.basis.is_equal_approx(parked.basis), "Animate hangar turns the lift and renders it continuously")
	_check(player.is_playing() and not head.global_transform.is_equal_approx(resting_head), "Idle motion actually moves the pilot")
	ship = lift.get_node("Hull") as MeshInstance3D
	var idle_time: float = player.current_animation_position
	_select_picker(weapons, 1)
	_check(GameFlow.get_selected_weapon().get_weapon_id() == &"pulse_mk1", "An alternate starter is selected without changing the hull")
	_select_picker(weapons, 0)
	_menu.call("show_page", &"play")
	_menu.call("show_page", &"hangar")
	_check(lift.get_node("Hull") == ship and preview.get_node("Portrait/Cami/AnimationPlayer") == player and is_equal_approx(idle_time, player.current_animation_position), "Page and weapon changes do not restart the scene")

	_select_picker(ships, 1)
	await _wait_frames(18)
	_check(lift.position.y < parked.origin.y - 0.01, "The departing ship descends on the lift")
	_select_picker(pilots, indices[&"roman"])
	await _wait_frames(3)
	_select_picker(pilots, indices[&"captain"])
	await _wait_frames(110)
	var caption: Label = _menu.get_node("PreviewCaption/Margin/Names/ShipName") as Label
	_check(caption.text == "MERIDIAN" and is_equal_approx(lift.position.y, parked.origin.y), "Latest selection reaches deck height and matches the caption")
	_check_displayed_pair(_menu, &"captain", crew[indices[&"captain"]].ship)
	_check(camera.global_transform.is_equal_approx(pose) and viewport.get_camera_3d() == camera, "Loadout changes leave the cinematic shot fixed")
	# Restore Cami's first ship for the campaign launch below.
	_select_picker(pilots, indices[&"cami"])
	_select_picker(ships, 0)
	await _wait_frames(8)
	motion.button_pressed = false
	_check_displayed_pair(_menu, &"cami", crew[indices[&"cami"]].ship)
	_check(is_equal_approx(lift.position.y, parked.origin.y), "Disabling motion during a swap immediately parks the selected hull")
	motion.button_pressed = original_motion
	_check(not GameFlow._run_active, "Preview navigation cannot start combat")

func _projected_bounds(camera: Camera3D, model: MeshInstance3D) -> Rect2:
	# A rotated bounding box overestimates the tapered nose and wingtips.
	var pose: Transform3D = model.global_transform
	var bounds: Rect2 = Rect2(camera.unproject_position(pose.origin), Vector2.ZERO)
	for surface: int in range(model.mesh.get_surface_count()):
		var vertices: PackedVector3Array = model.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			bounds = bounds.expand(camera.unproject_position(pose * vertex))
	for child: Node in model.get_children():
		if child is MeshInstance3D:
			bounds = bounds.merge(_projected_bounds(camera, child as MeshInstance3D))
	return bounds

func _check_hangar_framing() -> void:
	var preview: Node = _menu.get_node(PREVIEW_PATH)
	var camera: Camera3D = preview.get_node("Camera3D") as Camera3D
	# Compare the subviewport projection with controls in window pixels.
	var to_window: Transform2D = (_menu.get_node("HangarBackground") as Control).get_global_transform()
	var hull: Rect2 = to_window * _projected_bounds(camera, preview.get_node("Bay07/ShipLift/Hull") as MeshInstance3D)
	var pilot: Rect2 = to_window * _projected_bounds(camera, preview.get_node("Portrait/Trey/Body") as MeshInstance3D)
	var controls: Rect2 = (_menu.get_node("CenterContainer") as Control).get_global_rect()
	var caption: Rect2 = (_menu.get_node("PreviewCaption") as Control).get_global_rect()
	var screen: Rect2 = get_viewport().get_visible_rect()
	_check(screen.encloses(hull) and hull.position.x > controls.end.x and hull.end.y < caption.position.y, "Both wingtips and skids clear the menu at %s" % screen.size)
	_check(hull.size.x > pilot.size.x * 2.0 and pilot.position.y > hull.end.y, "The hull stays prominent and clear of Trey at %s" % screen.size)
	_check(pilot.end.x < screen.end.x and pilot.position.x > caption.end.x, "Trey stays to the right of the loadout caption at %s" % screen.size)

func _check_settings_and_upgrades() -> void:
	_menu.call("show_page", &"home")
	_button("SettingsContainer/Settings").pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"settings", "Settings button opens its page")
	var motion: CheckButton = _menu.get_node(BUTTONS + "SettingsControls/Motion") as CheckButton
	var volume: HSlider = _menu.get_node(BUTTONS + "SettingsControls/MasterVolume") as HSlider
	var original_volume: float = volume.value
	var original_motion: bool = motion.button_pressed
	var test_volume: float = 37.0 if not is_equal_approx(original_volume, 37.0) else 42.0
	_check(motion.is_visible_in_tree(), "Settings exposes the hangar motion preference")
	volume.value = test_volume
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), test_volume / 100.0), "Master volume immediately updates the actual audio bus")
	motion.button_pressed = false
	motion.toggled.emit(false)
	_menu.call("show_page", &"hangar")
	var camera: Camera3D = _menu.get_node(PREVIEW_PATH).get_node("Camera3D") as Camera3D
	var pose: Transform3D = camera.global_transform
	_select_picker(_picker("ShipContainer/Row/ShipPicker"), 1)
	_check(camera.global_transform.is_equal_approx(pose), "Hull selection respects reduced motion")
	_select_picker(_picker("ShipContainer/Row/ShipPicker"), 0)
	await _dispose_menu()
	_menu = _create_menu(_roster)
	await _wait_frames(3)
	volume = _menu.get_node(BUTTONS + "SettingsControls/MasterVolume") as HSlider
	motion = _menu.get_node(BUTTONS + "SettingsControls/Motion") as CheckButton
	_check(is_equal_approx(volume.value, test_volume), "Master volume preference survives menu recreation")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), test_volume / 100.0), "Reopened menus apply the saved volume to the audio bus")
	_check(not motion.button_pressed, "Reduced motion preference survives menu recreation")
	var preview: Node = _menu.get_node(PREVIEW_PATH)
	_check(not preview.is_processing() and (preview.get_viewport() as SubViewport).render_target_update_mode != SubViewport.UPDATE_ALWAYS, "Restored reduced motion stops continuous playback and rendering")
	_menu.call("show_page", &"hangar")
	camera = _menu.get_node(PREVIEW_PATH).get_node("Camera3D") as Camera3D
	_select_picker(_picker("ShipContainer/Row/ShipPicker"), 1)
	_check(camera.global_transform.is_equal_approx(pose), "Reopened menus retain the stationary shot")
	_select_picker(_picker("ShipContainer/Row/ShipPicker"), 0)
	volume.value = original_volume
	motion.button_pressed = original_motion
	_menu.call("show_page", &"home")
	_button("UpgradesContainer/Upgrades").pressed.emit()
	await _wait_frames(2)
	var upgrades: UpgradesPanel = _menu.get_node("UpgradesPanel") as UpgradesPanel
	_check(upgrades.visible and _menu.call("get_current_page") == &"home", "Upgrades opens over the originating page")
	upgrades.btn_close.pressed.emit()
	await _wait_frames(2)
	_check(not upgrades.visible and _menu.call("get_current_page") == &"home", "Closing upgrades restores its originating page")
	_check(get_viewport().gui_get_focus_owner() == _button("UpgradesContainer/Upgrades"), "Closing upgrades restores focus to the invoking action")
	_menu.call("show_page", &"hangar")
	_menu.call("_on_upgrades_pressed")
	upgrades.btn_close.pressed.emit()
	await _wait_frames(2)
	_check(_menu.call("get_current_page") == &"hangar", "A programmatic upgrades overlay retains its non-Home origin")
	_assert_focus_visible("Closing upgrades from Hangar never focuses a hidden Home action")

func _check_launch_signals_and_factions() -> void:
	_menu.call("show_page", &"play")
	_menu.call("set_practice_faction_id", &"bugs")
	var campaign_before: int = _campaign_signals
	var practice_before: int = _practice_signals
	_button("PracticeContainer/Practice").pressed.emit()
	_check(_campaign_signals == campaign_before + 1 and _practice_signals == practice_before, "Campaign retains its existing launch signal")
	var campaign: RunDefinition = _menu.call("build_practice_run", false) as RunDefinition
	_check(campaign != null and campaign.run_mode == RunDefinition.RunMode.STORY and campaign.get_stage_count() == 2, "Campaign creates the full two-stage run")
	_button("MercPracticeContainer/MercPractice").pressed.emit()
	_check(_practice_signals == practice_before + 1 and _campaign_signals == campaign_before + 1, "Practice retains its existing typed run signal")
	_check(_emitted_practice_run != null and _emitted_practice_run.run_mode == RunDefinition.RunMode.PRACTICE and _emitted_practice_run.get_stage_count() == 1, "Practice emits the shorter run definition")
	_check(_emitted_practice_run != null and _emitted_practice_run.enemy_faction.get_faction_id() == &"bugs", "Only Practice uses the selected faction")
	_check(_menu.call("get_practice_faction_id") == &"bugs", "Campaign randomization preserves the Practice preference")
	for run: RunDefinition in [campaign, _emitted_practice_run]:
		if run != null:
			_check(run.enemy_faction != null, "Launch resolves one faction before play begins")
			for stage: StageDef in run.get_stages():
				for card: WaveCard in stage.get_wave_cards():
					_check(card.get_faction_bias_id() == run.enemy_faction.get_faction_id(), "Launch decks keep one faction across every stage")
	_menu.call("set_practice_faction_id", &"random")
	var random_run: RunDefinition = _menu.call("build_practice_run", false) as RunDefinition
	_check(random_run != null and random_run.enemy_faction != null, "Random resolves its faction before launch")
	_check(_menu.call("get_practice_faction_id") == &"random", "A random roll does not replace the player's Random preference")
	_menu.call("show_page", &"hangar")
	_menu.call("show_page", &"play")
	_check(_menu.call("get_practice_faction_id") == &"random", "Page changes cannot reroll or reset the faction preference")

func _check_responsive_controls() -> void:
	var old_size: Vector2i = get_tree().root.size
	for resolution: Vector2i in [Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1280, 900), Vector2i(1920, 1080)]:
		get_tree().root.size = resolution
		for page: StringName in [&"home", &"play", &"hangar", &"settings"]:
			_menu.call("show_page", page)
			await _wait_frames(3)
			if page == &"hangar":
				_check_hangar_framing()
			var viewport_rect: Rect2 = get_viewport().get_visible_rect()
			for node: Node in _menu.find_children("*", "Control", true, false):
				var control: Control = node as Control
				if control.is_visible_in_tree() and (control is BaseButton or control is HSlider) and control.get_parent() is not Popup:
					var rect: Rect2 = control.get_global_rect()
					_check(viewport_rect.encloses(rect), "%s keeps %s reachable at %dx%d (control %s; viewport %s)" % [page, control.name, resolution.x, resolution.y, str(rect), str(viewport_rect)])
	get_tree().root.size = old_size
	await _wait_frames(2)

func _load_crew_save(save: ConfigFile) -> void:
	_check(save.save(GameFlow.SAVE_PATH) == OK, "Write isolated crew fixture")
	GameFlow._cached_roster = REAL_ROSTER
	GameFlow.selected_pilot = null
	GameFlow._load_user_data()
	GameFlow._ensure_default_pilot()

func _check_crew_progression() -> void:
	var save: ConfigFile = ConfigFile.new()
	save.set_value("meta", "save_schema_version", 2)
	_load_crew_save(save)
	_check(GameFlow.selected_pilot.id == &"laura" and GameFlow.get_selected_ship().id == &"starter_fighter", "New games start with Laura in the Fighter")
	_check_crew_unlocks([&"laura"], [&"starter_fighter"])

	# Old profiles must retain their earned unlocks without lending the saved
	# Fighter to every pilot who has never picked a ship.
	save.set_value("meta", "selected_pilot_id", "rookie")
	save.set_value("meta", "selected_ship_id", "starter_fighter")
	save.set_value("pilot_stats.rookie", "highest_wave_reached", 10)
	save.set_value("pilot_stats.ace", "highest_wave_reached", 14)
	_load_crew_save(save)
	_check_crew_unlocks([&"laura", &"trey", &"cami"], [&"starter_fighter", &"heavy_bruiser", &"shrike"])
	save.set_value("pilot_stats.ace", "highest_wave_reached", 15)
	save.set_value("meta_stats.pilot.ace", "kills", 37)
	save.set_value("boss_stats.pilot.technician.test_boss", "kills", 2)
	_load_crew_save(save)
	_check_crew_unlocks([&"laura", &"trey", &"cami", &"roman", &"captain"], [&"starter_fighter", &"heavy_bruiser", &"shrike", &"meridian"])
	_check(GameFlow.get_meta_stat_value(&"kills", &"trey") == 37 and GameFlow.get_boss_stats(&"test_boss", &"roman").kills == 2, "Legacy pilot and boss statistics follow their new identities")
	save.set_value("pilot_stats.technician", "death_runs", 1)
	_load_crew_save(save)
	var pairs: Dictionary = {&"laura": &"starter_fighter", &"trey": &"heavy_bruiser", &"roman": &"drone_carrier", &"cami": &"shrike", &"captain": &"meridian"}
	for pilot: PilotDef in GameFlow.get_all_pilots():
		if not pairs.has(pilot.id) or not GameFlow.is_pilot_unlocked(pilot):
			continue
		GameFlow.set_selected_pilot(pilot)
		_check(GameFlow.get_selected_ship().id == pairs[pilot.id], "%s starts with the canonical ship" % pilot.display_name)
		var available: Array[StringName] = []
		for option: PilotStarterShipOptionDef in GameFlow.get_starter_ship_options(pilot):
			if GameFlow.is_ship_option_unlocked(option):
				available.append(option.get_ship_id())
		_check(available.size() == 5, "%s can fly all five unlocked hulls" % pilot.display_name)
	# Restore a non-default ship and verify a second save/load keeps it.
	save.set_value("meta", "selected_pilot_id", "ace")
	save.set_value("meta", "selected_ship_id", "heavy_bruiser")
	save.set_value("pilot_ship_selection.rookie", "selected_ship_id", "heavy_bruiser")
	_load_crew_save(save)
	_check(GameFlow.selected_pilot.id == &"trey", "Legacy active pilot survives the roster change")
	GameFlow.set_selected_pilot(GameFlow.get_all_pilots()[0])
	# Exported 0.5.8.1 shares this save. It must see the same records rather
	# than creating a second set of pilot statistics when switching builds.
	var persisted: ConfigFile = ConfigFile.new()
	_check(persisted.load(GameFlow.SAVE_PATH) == OK, "Read updated crew save")
	_check(persisted.get_value("meta", "selected_pilot_id", "") == "rookie" and persisted.get_value("pilot_ship_selection.rookie", "selected_ship_id", "") == "heavy_bruiser", "Previous builds recognize the selected pilot and hull")
	_check(persisted.get_value("pilot_stats.rookie", "highest_wave_reached", 0) == 10 and persisted.get_value("meta_stats.pilot.ace", "kills", 0) == 37 and persisted.get_value("boss_stats.pilot.technician.test_boss", "kills", 0) == 2, "Previous builds can still read unlock, combat and boss records")
	GameFlow.selected_pilot = null
	GameFlow._load_user_data()
	GameFlow._ensure_default_pilot()
	_check(GameFlow.selected_pilot.id == &"laura" and GameFlow.get_selected_ship().id == &"heavy_bruiser", "An explicit hull choice survives migration and reloading")

func _check_crew_unlocks(pilots: Array[StringName], ships: Array[StringName]) -> void:
	var crew: Array[PilotDef] = GameFlow.get_all_pilots()
	_check(crew.size() == 5, "The selectable roster contains the five crew members")
	for pilot: PilotDef in crew:
		_check(GameFlow.is_pilot_unlocked(pilot) == pilots.has(pilot.id), "Pilot progression: %s" % pilot.display_name)
	var options: Array[PilotStarterShipOptionDef] = GameFlow.get_starter_ship_options(crew[0])
	_check(options.size() == 5, "Laura can see all five hulls")
	for option: PilotStarterShipOptionDef in options:
		_check(GameFlow.is_ship_option_unlocked(option) == ships.has(option.get_ship_id()), "Ship progression: %s" % option.get_display_name_or_default())

func _check_world_launch(short_practice: bool, pilot_id: StringName, ship_id: StringName, weapon_id: StringName) -> void:
	var world: Node3D = WORLD_SCENE.instantiate() as Node3D
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await _wait_frames(3)
	var menu: Control = world.get_node("MainMenuOverlay") as Control
	_check(menu.call("get_current_page") == &"home" and get_tree().paused, "Actual world starts paused at Home")
	var preview: Node = menu.get_node(PREVIEW_PATH)
	var motion: CheckButton = menu.get_node(BUTTONS + "SettingsControls/Motion") as CheckButton
	var original_motion: bool = motion.button_pressed
	motion.button_pressed = true
	menu.call("show_page", &"hangar")
	var picker: OptionButton = menu.get_node(BUTTONS + "PilotContainer/Row/PilotPicker") as OptionButton
	var crew: Array[PilotDef] = GameFlow.get_all_pilots()
	var ship: Ship = world.get_node("Ship") as Ship
	if not short_practice:
		# Removing Roman's second bay must also release its off-tree drone stats.
		# The isolated runner fails on any leaked objects at shutdown.
		for index: int in crew.size():
			if crew[index].id == &"roman":
				_select_picker(picker, index)
				break
		_check(ship.hardpoint_manager.get_weapon_count() == 2 and ship.get_equipped_weapon_ids() == [&"drone_bay_mk1"], "Roman starts with two drone bays")
		var ship_picker: OptionButton = menu.get_node(BUTTONS + "ShipContainer/Row/ShipPicker") as OptionButton
		var options: Array[PilotStarterShipOptionDef] = GameFlow.get_starter_ship_options(GameFlow.selected_pilot)
		for index: int in options.size():
			if options[index].ship == BASE_SHIP:
				_select_picker(ship_picker, index)
				break
		await _wait_frames(2)
		_check(ship.hardpoint_manager.get_weapon_count() == 1 and ship.get_equipped_weapon_ids() == [&"pulse_mk1"], "Switching from Roman's carrier to Fighter leaves just one pulse mount")
	for index: int in crew.size():
		if crew[index].id == pilot_id and not picker.is_item_disabled(index):
			_select_picker(picker, index)
			break
	_check(GameFlow.selected_pilot.id == pilot_id and GameFlow.get_selected_ship().id == ship_id, "Picker selects %s / %s" % [pilot_id, ship_id])
	var caption: Label = menu.get_node("PreviewCaption/Margin/Names/PilotName") as Label
	var summary: Label = menu.get_node(BUTTONS + "LoadoutSummary") as Label
	var pair_text: String = "2× Laser Bolt Mk I" if ship_id == &"shrike" else "2× Particle Beam Mk I"
	_check(caption.text.contains(pair_text) and summary.text.contains(pair_text), "The hangar and launch summary show both starting mounts for %s" % ship_id)
	menu.call("show_page", &"play")
	await _wait_frames(110)
	_check_displayed_pair(menu, pilot_id, GameFlow.get_selected_ship())
	var lift: Node3D = preview.get_node("Bay07/ShipLift") as Node3D
	var pose: Transform3D = lift.transform
	await _wait_frames(5)
	_check(not pose.is_equal_approx(lift.transform), "The turntable runs while gameplay is paused")
	menu.call("set_practice_faction_id", &"greys")
	var launch_button: Button = menu.get_node(BUTTONS + ("MercPracticeContainer/MercPractice" if short_practice else "PracticeContainer/Practice")) as Button
	launch_button.pressed.emit()
	var run: RunDefinition = GameFlow.get_active_run_definition()
	_check(run != null and run.get_stage_count() == (1 if short_practice else 2), "Actual %s button launches the correct run length" % ("Practice" if short_practice else "Campaign"))
	_check(run != null and run.enemy_faction != null and (not short_practice or run.enemy_faction.get_faction_id() == &"greys"), "Actual Campaign resolves a random faction while Practice uses the selected Greys")
	_check(menu.call("get_practice_faction_id") == &"greys", "Actual launch preserves the Practice selector preference")
	_check(not menu.visible and not get_tree().paused and (world.get_node("Ship") as Ship).visible, "Actual launch hides the menu and enables the playing ship")
	var weapons: Array[WeaponDef] = ship.hardpoint_manager.get_weapons()
	_check(weapons.size() == 2 and weapons[0].get_weapon_id() == weapon_id and weapons[1].get_weapon_id() == weapon_id, "%s launches with two %s" % [ship_id, weapon_id])
	var mounts: Array[TurretAssembly] = ship.hardpoint_manager.get_turret_assemblies()
	_check(mounts.size() >= 2 and mounts[0].get_parent().name == &"WingLT" and mounts[1].get_parent().name == &"WingRT", "Both starting weapons attach to the wing sockets")
	if ship_id == &"shrike":
		_check(ship.hull < 100.0 and ship.shield < 100.0 and ship.eff_max_speed_forward > 340.0, "Shrike trades defenses for speed")
	else:
		_check(ship.hull >= 140.0 and ship.shield > 110.0 and ship.eff_max_speed_forward < 340.0, "Meridian trades speed for heavy defenses")
	_check((world.get_node("HUD") as CanvasLayer).visible, "Actual launch enables the gameplay HUD")
	_check(not menu.get_node(PREVIEW_PATH).is_processing(), "Launching a run stops the hidden hangar preview")
	_check((menu.get_node("HangarBackground/HangarViewport") as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED, "Launching a run stops hidden hangar rendering")
	pose = lift.transform
	var head: Node3D = preview.get_node("Portrait/%s/Body/Spine/Look" % String(pilot_id).capitalize()) as Node3D
	var head_pose: Transform3D = head.global_transform
	await _wait_frames(5)
	_check(pose.is_equal_approx(lift.transform) and head_pose.is_equal_approx(head.global_transform), "Hidden ship and pilot both stop moving")
	motion.button_pressed = original_motion
	GameFlow._run_active = false
	GameFlow._clear_run_progression()
	get_tree().paused = false
	world.queue_free()
	get_tree().current_scene = self
	await _wait_frames(4)

func _assert_passive_tree(root: Node) -> void:
	var pending: Array[Node] = [root]
	var unsafe_nodes: Array[String] = []
	var hazard_groups: Array[String] = []
	while not pending.is_empty():
		var node: Node = pending.pop_back() as Node
		if node is Ship or node is Enemy or node is PlayerTurret or node is EnemyTurret or node is CollisionObject3D or node is Spawner:
			unsafe_nodes.append(String(node.get_path()))
		for group: StringName in node.get_groups():
			if String(group) in ["player", "targets", "enemies", "enemy_attack_telegraphs", "bug_brood", "bug_spore_zones", "grey_tethers", "grey_displacements", "merc_escorts"]:
				hazard_groups.append(String(group))
		for child: Node in node.get_children():
			pending.append(child)
	_check(unsafe_nodes.is_empty(), "Hangar preview contains no combat actors, weapons, spawners, or collision objects: %s" % str(unsafe_nodes))
	_check(hazard_groups.is_empty(), "Hangar preview never joins live combat or hazard groups")

func _assert_focus_visible(description: String) -> void:
	var focus: Control = get_viewport().gui_get_focus_owner()
	_check(focus != null and focus.is_visible_in_tree() and focus.focus_mode == Control.FOCUS_ALL and (not focus is BaseButton or not (focus as BaseButton).disabled), description)

func _send_action(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _wait_frames(2)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await _wait_frames(2)

func _select_picker(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)

func _picker(path: String) -> OptionButton:
	return _menu.get_node(BUTTONS + path) as OptionButton

func _button(path: String) -> Button:
	return _menu.get_node(BUTTONS + path) as Button

func _on_campaign_requested() -> void:
	_campaign_signals += 1

func _on_practice_requested(run: RunDefinition) -> void:
	_practice_signals += 1
	_emitted_practice_run = run

func _on_selection_changed() -> void:
	_selection_signals += 1

func _mute_test_audio(node: Node) -> void:
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stream = null
	elif node is AudioStreamPlayer3D:
		(node as AudioStreamPlayer3D).stream = null

func _dispose_menu() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null
	await _wait_frames(3)

func _wait_frames(count: int) -> void:
	for frame: int in range(count):
		await get_tree().process_frame

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("MAIN_MENU_CHECKS: " + description)

func _finish_checks() -> void:
	get_tree().quit(0 if _failures == 0 else 1)
