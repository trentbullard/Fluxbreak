extends VectorCanvas
class_name ShipHud

const WEAPON_CHIP_SCENE: PackedScene = preload("res://scenes/hud/weapon_chip.tscn")
const DOCK_HEIGHT: float = 280.0
const MARGIN: float = 48.0
const ROW_STEP: float = WeaponChip.HEIGHT + 4
const CRITICAL_HULL: float = 0.25

## Shield glass tint.
@export var shield_color: Color = Color("#52bcff")
## Healthy hull glass tint; falls through amber to red at critical hull.
@export var hull_color: Color = Color("#63f7bd")
## Empty segment backing.
@export var back_color: Color = Color("#263946")
## Hotkey and repair cost accent.
@export var repair_color: Color = AMBER
## Sampling frequency for ship and weapon telemetry.
@export var ui_hz: float = 20.0

var _ship: Ship
var _accum: float = 0.0
var _weapon_chip_nodes: Array[WeaponChip] = []
var _display_hull: float = 0.0
var _display_hull_max: float = 1.0
var _display_shield: float = 0.0
var _display_shield_max: float = 1.0
var _display_forward_speed: float = 0.0
var _display_forward_max: float = 1.0
var _display_reverse_max: float = 1.0
var _display_nanobots: int = 0
var _ship_title: String
var _hud_frame_rect: Rect2
var _hotkey_width: float = 32.0

@onready var _abilities_container: Control = $AbilitiesContainer
@onready var _shield_bar: ProgressBar = $ShipStatsContainer/ShieldHullContainer/Shield/Bar
@onready var _shield_val: Label = $ShipStatsContainer/ShieldHullContainer/Shield/Value
@onready var _hull_bar: ProgressBar = $ShipStatsContainer/ShieldHullContainer/Hull/Bar
@onready var _hull_val: Label = $ShipStatsContainer/ShieldHullContainer/Hull/Value
@onready var _vel_val: Label = $ShipStatsContainer/VelocityContainer/Label
@onready var _ship_stats_container: VBoxContainer = $ShipStatsContainer
@onready var _weapons_container: Control = $WeaponsContainer
@onready var _repair_label: Label = $AbilitiesContainer/RepairPanel/RepairLabel
@onready var _repair_hotkey_label: Label = $AbilitiesContainer/RepairPanel/HotkeyLabel
@onready var _repair_cooldown_label: Label = $AbilitiesContainer/RepairPanel/CooldownLabel

const ACTION_HULL_REPAIR: StringName = &"hull_repair"

const CONTROLLER_XBOX: StringName = &"xbox"
const CONTROLLER_PLAYSTATION: StringName = &"playstation"
const CONTROLLER_NINTENDO: StringName = &"nintendo"
const CONTROLLER_GENERIC: StringName = &"generic"

const BUTTON_LABELS_XBOX: Dictionary = {
	0: "A",
	1: "B",
	2: "X",
	3: "Y",
	4: "LB",
	5: "RB",
	6: "View",
	7: "Menu",
	8: "LS",
	9: "RS",
	10: "Guide",
	11: "D-Up",
	12: "D-Down",
	13: "D-Left",
	14: "D-Right",
}

const BUTTON_LABELS_PLAYSTATION: Dictionary = {
	0: "Cross",
	1: "Circle",
	2: "Square",
	3: "Triangle",
	4: "L1",
	5: "R1",
	6: "Share",
	7: "Options",
	8: "L3",
	9: "R3",
	10: "PS",
	11: "D-Up",
	12: "D-Down",
	13: "D-Left",
	14: "D-Right",
}

const BUTTON_LABELS_NINTENDO: Dictionary = {
	0: "B",
	1: "A",
	2: "Y",
	3: "X",
	4: "L",
	5: "R",
	6: "-",
	7: "+",
	8: "LS",
	9: "RS",
	10: "Home",
	11: "D-Up",
	12: "D-Down",
	13: "D-Left",
	14: "D-Right",
}

const BUTTON_LABELS_GENERIC: Dictionary = {
	0: "South",
	1: "East",
	2: "West",
	3: "North",
	4: "L1",
	5: "R1",
	6: "Back",
	7: "Start",
	8: "LS",
	9: "RS",
	10: "Guide",
	11: "D-Up",
	12: "D-Down",
	13: "D-Left",
	14: "D-Right",
}

var _prefer_controller_prompt: bool = false
var _active_controller_device: int = -1

func init(ship: Node3D) -> void:
	_ship = ship as Ship
	if _ship == null:
		return
	_on_selection_changed(GameFlow.selected_pilot, GameFlow.get_selected_ship())
	_update_values()

func _on_selection_changed(pilot: PilotDef, selected: ShipDef) -> void:
	var definition: ShipDef = selected
	if is_instance_valid(_ship) and _ship.ship_override != null:
		definition = _ship.ship_override
	elif definition == null and pilot != null:
		definition = pilot.ship
	_ship_title = definition.get_display_name_or_default().to_upper() if definition != null else "SHIP"
	queue_redraw()

func _ready() -> void:
	_ship_stats_container.hide()
	style_label(_repair_label, 17, repair_color)
	style_label(_repair_hotkey_label, 19, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	style_label(_repair_cooldown_label, 17, AMBER, Face.BOLD)
	GamePreferences.shared().bindings_changed.connect(_update_repair_hotkey_prompt)
	_update_repair_hotkey_prompt()
	_layout()
	get_viewport().size_changed.connect(_layout)
	GameFlow.selection_changed.connect(_on_selection_changed)
	EventBus.weapons_changed.connect(_on_weapons_changed)
	RunState.fire_control.changed.connect(_refresh_weapons_ui)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	RunState.nanobots_updated.connect(_on_nanobots_updated)

func _input(event: InputEvent) -> void:
	var joy_button: InputEventJoypadButton = event as InputEventJoypadButton
	if joy_button != null and joy_button.pressed:
		_prefer_controller_prompt = true
		_active_controller_device = joy_button.device
		_update_repair_hotkey_prompt()
		return

	var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if joy_motion != null and absf(joy_motion.axis_value) >= 0.5:
		_prefer_controller_prompt = true
		_active_controller_device = joy_motion.device
		_update_repair_hotkey_prompt()
		return

	var key_event: InputEventKey = event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo:
		if _prefer_controller_prompt:
			_prefer_controller_prompt = false
			_update_repair_hotkey_prompt()
		return

	var mouse_button: InputEventMouseButton = event as InputEventMouseButton
	if mouse_button != null and mouse_button.pressed and _prefer_controller_prompt:
		_prefer_controller_prompt = false
		_update_repair_hotkey_prompt()
		return

	var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
	if mouse_motion != null and _prefer_controller_prompt and mouse_motion.relative.length_squared() > 0.0:
		_prefer_controller_prompt = false
		_update_repair_hotkey_prompt()

func _process(delta: float) -> void:
	_accum += delta
	if _accum < 1.0 / max(ui_hz, 1.0):
		return
	_accum = 0.0
	_update_values()

func _update_values() -> void:
	if not is_instance_valid(_ship):
		return
	_refresh_weapons_ui()
	_display_hull = maxf(_ship.hull, 0.0)
	_display_hull_max = _ship.eff_max_hull
	_display_shield = maxf(_ship.shield, 0.0)
	_display_shield_max = _ship.eff_max_shield
	_display_forward_speed = _ship.linear_velocity.dot(-_ship.transform.basis.z)
	var caps: Vector2 = _ship.get_speed_caps()
	_display_reverse_max = maxf(caps.x, 1.0)
	_display_forward_max = maxf(caps.y, 1.0)
	_display_nanobots = _ship.get_nanobots()
	# Keep the original scene readouts available to HUD consumers.
	_apply_bar(_shield_bar, _shield_val, _display_shield, _display_shield_max)
	_apply_bar(_hull_bar, _hull_val, _display_hull, _display_hull_max)
	_vel_val.text = "v: %dm/s | max: %dm/s" % [roundi(_display_forward_speed), roundi(_display_forward_max)]
	_update_repair()
	queue_redraw()

func _apply_bar(bar: ProgressBar, label: Label, value: float, maximum: float) -> void:
	bar.max_value = maxf(maximum, 1.0)
	bar.value = value
	label.text = "%d/%d" % [roundi(value), roundi(maximum)]

func _on_weapons_changed(_weapons: Array[WeaponDef]) -> void:
	_refresh_weapons_ui()

func _on_nanobots_updated(amount: int) -> void:
	_display_nanobots = amount
	_update_repair()
	queue_redraw()

func _refresh_weapons_ui() -> void:
	if not is_instance_valid(_ship) or _ship.hardpoint_manager == null:
		return
	var before: int = _weapon_chip_nodes.size()
	var index: int = 0
	for assembly: TurretAssembly in _ship.hardpoint_manager.get_turret_assemblies():
		if assembly == null or assembly.turret == null:
			continue
		var weapon: WeaponDef = assembly.turret.get_weapon()
		if weapon == null:
			continue
		if index == _weapon_chip_nodes.size():
			var row: WeaponChip = WEAPON_CHIP_SCENE.instantiate() as WeaponChip
			_weapons_container.add_child(row)
			_weapon_chip_nodes.append(row)
		var chip: WeaponChip = _weapon_chip_nodes[index]
		chip.configure(weapon, weapon.get_display_name_or_default())
		chip.set_fire_group(assembly.team_id)
		var runtime: WeaponRuntime = assembly.turret.get_runtime()
		if weapon is DroneBayWeaponDef:
			chip.set_drone_bay(runtime as DroneBayWeaponRuntime)
		elif weapon is BeamWeaponDef:
			var beam: BeamWeaponRuntime = runtime as BeamWeaponRuntime
			var locked: bool = beam != null and beam.get_lock_state() == BeamWeaponRuntime.LockState.LOCKED
			chip.set_charge_text(_format_beam_status(beam), beam.get_ramp_ratio() if locked else -1.0)
		index += 1
	while _weapon_chip_nodes.size() > index:
		var extra: WeaponChip = _weapon_chip_nodes.pop_back()
		_weapons_container.remove_child(extra)
		extra.queue_free()
	if before != index:
		_layout()

func _format_beam_status(runtime: BeamWeaponRuntime) -> String:
	if runtime == null:
		return ""

	match runtime.get_lock_state():
		BeamWeaponRuntime.LockState.ACQUIRING:
			var acquire_time: float = runtime.get_effective_lock_acquire_time()
			var lock_progress: float = clamp(runtime.get_lock_progress(), 0.0, 1.0)
			var remaining: float = clamp(acquire_time * (1.0 - lock_progress), 0.0, acquire_time)
			return "LOCK %.2fs" % remaining
		BeamWeaponRuntime.LockState.LOCKED:
			var current_stacks: int = max(0, runtime.get_ramp_stacks())
			var max_stacks: int = max(0, runtime.get_effective_max_ramp_stacks())
			return "STACK %d/%d" % [current_stacks, max_stacks]
		_:
			return ""

func _layout() -> void:
	fit_dock(DOCK_HEIGHT, true)
	_hud_frame_rect = Rect2(size.x * 0.5 - 178, size.y - 128, 356, 88)
	_abilities_container.position = Vector2(MARGIN, size.y - 56)
	_layout_repair()
	var count: int = _weapon_chip_nodes.size()
	_weapons_container.visible = count > 0
	var columns: int = 2 if count > 4 else 1
	var rows: int = maxi(4, ceili(count / 2.0)) if columns == 2 else count
	var width: float = 348.0 if columns == 2 else 364.0
	var rack_width: float = columns * width + (columns - 1) * 18
	_weapons_container.position = Vector2(size.x - MARGIN - rack_width, size.y - 45 - rows * ROW_STEP)
	_weapons_container.size = Vector2(rack_width, rows * ROW_STEP)
	for i: int in range(count):
		var chip: WeaponChip = _weapon_chip_nodes[i]
		chip.position = Vector2(floorf(float(i) / rows) * (width + 18), (i % rows) * ROW_STEP)
		chip.size = Vector2(width, WeaponChip.HEIGHT)
	queue_redraw()

func _update_repair() -> void:
	if not is_instance_valid(_ship):
		return
	var cost: int = _ship.get_hull_repair_cost()
	var remaining: float = _ship.get_hull_repair_cooldown_remaining()
	_repair_label.text = "%s NB" % digits(cost)
	_repair_label.modulate = Color.WHITE if _display_nanobots >= cost else Color(1, 0.55, 0.5)
	_repair_cooldown_label.text = "%.2fs" % remaining if remaining > 0.0 else ""
	_repair_cooldown_label.visible = remaining > 0.0

func _layout_repair() -> void:
	var width: float = face(Face.BOLD).get_string_size(_repair_hotkey_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_hotkey_width = maxf(32.0, width + 16.0)
	place(_repair_hotkey_label, 0, 0, _hotkey_width)
	place(_repair_cooldown_label, _hotkey_width + 40, 0, 88)
	place(_repair_label, _hotkey_width + 123, 0, 104)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(_ship):
		return
	shade(Rect2(0, size.y - 190, size.x, 190), Color("#01081400"), Color("#020b16af"), true)
	_draw_status()
	_draw_speed()
	if _weapons_container.visible:
		var bank: Vector2 = _weapons_container.position
		caption("FIRE CONTROL", size.x - MARGIN, bank.y - 33, 17, SOFT, Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT)
		rule(bank.x, bank.y - 9, _weapons_container.size.x, true)

func _draw_status() -> void:
	var x: float = MARGIN
	var y: float = size.y - 198
	glow(Vector2(132, size.y - 89), Vector2(1080, 368), Color("#10436134"))
	var ratio: float = _display_hull / maxf(_display_hull_max, 1.0)
	var tint: Color = hull_color
	if ratio <= CRITICAL_HULL:
		tint = HOT
		symbol(&"warn", x + 11, y - 24, 24, tint)
		caption("HULL CRITICAL", x + 36, y - 24, 18, tint, Face.SPACED)
	else:
		tint = AMBER.lerp(hull_color, smoothstep(0.45, 0.8, ratio))
		caption(_ship_title, x, y - 24, 17, SOFT, Face.SPACED, HORIZONTAL_ALIGNMENT_LEFT, 465)
	rule(x, y, 465)
	_draw_resource(&"hull", "HULL", y + 33, _display_hull, _display_hull_max, tint)
	_draw_resource(&"shield", "SHLD", y + 77, _display_shield, _display_shield_max, shield_color)
	draw_line(Vector2(x, y + 108), Vector2(x + 465, y + 108), Color(STEEL, 0.65))
	var mid: float = _abilities_container.position.y
	plaque(Rect2(x, mid - 15, _hotkey_width, 30), Color("#0c202d"), repair_color, 5)
	symbol(&"plus", x + _hotkey_width + 22, mid, 20, repair_color)
	if not _repair_cooldown_label.visible:
		caption("REPAIR", x + _hotkey_width + 40, mid + 1, 17, WHITE, Face.BOLD)
	var balance: String = digits(_display_nanobots)
	var space: float = clampf(face(Face.BOLD).get_string_size(balance, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x, 70, 114)
	symbol(&"nb", x + 406 - space, mid, 23, LIME)
	caption("NB", x + 429 - space, mid + 1, 17, LIME, Face.BOLD)
	caption(balance, x + 464, mid, 25, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, space)

func _draw_resource(icon: StringName, title: String, y: float, value: float, maximum: float, color: Color) -> void:
	symbol(icon, MARGIN + 12, y, 25, color)
	caption(title, MARGIN + 35, y + 1, 17, color, Face.SPACED)
	_draw_glass(MARGIN + 105, y - 8, clampf(value / maxf(maximum, 1), 0, 1), color)
	var cap: String = "/ %d" % roundi(maximum)
	var cap_width: float = clampf(face(Face.BOLD).get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, 42, 65)
	caption(str(roundi(value)), MARGIN + 454 - cap_width, y, 29, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 95 - cap_width)
	caption(cap, MARGIN + 464, y + 2, 17, SOFT, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, cap_width)

func _draw_glass(x: float, y: float, fraction: float, color: Color) -> void:
	const SEGMENTS: int = 10
	const PITCH: float = 24.95
	const SPAN: float = PITCH - 2.5
	glow(Vector2(x + fraction * 126, y + 8), Vector2(252 * fraction + 60, 70), Color(color, 0.08))
	for i: int in range(SEGMENTS):
		var left: float = x + i * PITCH
		slash(left, y, SPAN, 16, 5, back_color)
		draw_line(Vector2(left + 5, y), Vector2(left + SPAN + 5, y), STEEL, 0.9, true)
		var amount: float = clampf(fraction * SEGMENTS - i, 0, 1)
		if amount <= 0.001:
			continue
		var filled: float = amount * SPAN
		var top: Vector2 = Vector2(left + 5, y)
		var bottom: Vector2 = Vector2(left, y + 16)
		var across: Vector2 = Vector2(filled, 0)
		draw_polygon(PackedVector2Array([top, top + across, bottom + across, bottom]), PackedColorArray([color, color, color.darkened(0.37), color.darkened(0.37)]))
		slash(left + 3, y, filled, 6, 2, Color(color.lightened(0.72), 0.62))
		draw_line(top, top + across, color.lightened(0.58), 1.1, true)
		draw_line(bottom, bottom + across, color.lightened(0.25), 1.2, true)

func _draw_speed() -> void:
	var x: float = _hud_frame_rect.get_center().x
	var y: float = size.y - 80
	var reversing: bool = _display_forward_speed < -0.5
	var tint: Color = AMBER if reversing else CYAN
	caption("V", x - 122, y - 14, 19, tint, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	caption(str(roundi(_display_forward_speed)), x - 66, y - 16, 38, AMBER if reversing else WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 81)
	caption("m/s", x - 7, y - 11, 18, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_CENTER)
	caption("MAX", x + 58, y - 11, 16, SOFT, Face.SPACED, HORIZONTAL_ALIGNMENT_CENTER)
	caption(str(roundi(_display_forward_max)), x + 121, y - 13, 23, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 70)
	var zero: float = x - 91
	for direction: int in [-1, 1]:
		var count: int = 4 if direction < 0 else 12
		var pitch: float = 19.5 if direction < 0 else 21.5
		var limit: float = _display_reverse_max if direction < 0 else _display_forward_max
		for i: int in range(count):
			var amount: float = clampf(direction * _display_forward_speed / limit * count - i, 0.0, 1.0)
			var start: float = zero + direction * (4 + i * pitch)
			var span: float = pitch - 3.5
			slash(start - span if direction < 0 else start, y + 16, span, 10, direction * 3.5, Color("#465e72") if direction < 0 else Color("#32495e"))
			if amount > 0.0:
				slash(start - span * amount if direction < 0 else start, y + 16, span * amount, 10, direction * 3.5, tint)
	draw_line(Vector2(zero, y + 13), Vector2(zero, y + 29), WHITE, 2.0)

func _update_repair_hotkey_prompt() -> void:
	if _repair_hotkey_label == null:
		return

	if _prefer_controller_prompt:
		var button_index: int = _get_action_joy_button_index(ACTION_HULL_REPAIR)
		if button_index >= 0:
			_set_prompt(_get_controller_button_label(button_index, _active_controller_device))
			return

	_set_prompt(_get_action_keyboard_label(ACTION_HULL_REPAIR))

func _get_action_joy_button_index(action_name: StringName) -> int:
	if not InputMap.has_action(action_name):
		return -1
	for event: InputEvent in InputMap.action_get_events(action_name):
		var joy_button: InputEventJoypadButton = event as InputEventJoypadButton
		if joy_button != null:
			return joy_button.button_index
	return -1

func _get_action_keyboard_label(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action_name):
		var key_event: InputEventKey = event as InputEventKey
		if key_event == null:
			continue
		var code: int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		var key_name: String = OS.get_keycode_string(code)
		if key_name != "":
			return key_name
	return "?"

func _get_controller_button_label(button_index: int, device_id: int) -> String:
	var labels: Dictionary = _get_controller_label_map(device_id)
	if labels.has(button_index):
		return String(labels[button_index])
	return "Btn %d" % button_index

func _get_controller_label_map(device_id: int) -> Dictionary:
	match _detect_controller_family(device_id):
		CONTROLLER_XBOX:
			return BUTTON_LABELS_XBOX
		CONTROLLER_PLAYSTATION:
			return BUTTON_LABELS_PLAYSTATION
		CONTROLLER_NINTENDO:
			return BUTTON_LABELS_NINTENDO
		_:
			return BUTTON_LABELS_GENERIC

func _detect_controller_family(device_id: int) -> StringName:
	var joy_name: String = ""
	if device_id >= 0:
		joy_name = Input.get_joy_name(device_id)
	var id: String = joy_name.to_lower()

	if "xbox" in id or "xinput" in id or "microsoft" in id:
		return CONTROLLER_XBOX
	if "dualsense" in id or "dualshock" in id or "playstation" in id or "wireless controller" in id:
		return CONTROLLER_PLAYSTATION
	if "switch" in id or "nintendo" in id or "joy-con" in id:
		return CONTROLLER_NINTENDO
	return CONTROLLER_GENERIC

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	if device != _active_controller_device:
		return
	var connected_pads: PackedInt32Array = Input.get_connected_joypads()
	if connected_pads.is_empty():
		_prefer_controller_prompt = false
		_active_controller_device = -1
	else:
		_active_controller_device = connected_pads[0]
	_update_repair_hotkey_prompt()

func _set_prompt(value: String) -> void:
	if _repair_hotkey_label.text != value:
		_repair_hotkey_label.text = value
		_layout_repair()
