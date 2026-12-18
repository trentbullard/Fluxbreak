extends ScrollContainer
class_name StatPanel

const Stat = StatTypes.Stat
const COLOR_BASE: Color = VectorCanvas.WHITE
const COLOR_NET_POSITIVE: Color = FoundrySurface.OK
const COLOR_NET_NEGATIVE: Color = Color("#ff8e8e")
const CATEGORIES: Array[String] = ["DEFENSES", "MOBILITY", "ROTATION", "UTILITY"]

enum View { SHIP, PILOT, WEAPONS }

## Body font used for the compact and expanded stat tables.
@export var menu_font: FontFile = preload("res://assets/fonts/Oxanium/Oxanium-Regular.ttf")
@onready var stat_container: VBoxContainer = $StatContainer

var tabs: Array[Button] = []
var picker: OptionButton
var previous: Button
var next: Button
var beam_tabs: Array[Button] = []
var all_stats: Button
var overview: Control
var overview_tabs: Array[Button] = []
var overview_scroll: ScrollContainer
var back: Button
var _grid: HBoxContainer
var _view: int = View.WEAPONS
var _overview_view: int = 0
var _category: int = 0
var _mount: int = 0
var _channel: bool = false
var _generation: int = -1
var _surface: BridgeSurface
var _ship: Ship
var _collected_weapon_stats: Array[Dictionary] = []

# Define which stats to show and their display names
const STAT_DISPLAY_INFO: Array[Dictionary] = [
	# --- Defenses ---
	{ "category": "DEFENSES" },
	{ "stat": Stat.MAX_HULL, "name": "Max Hull", "format": "%.0f" },
	{ "stat": Stat.MAX_SHIELD, "name": "Max Shield", "format": "%.0f" },
	{ "stat": Stat.SHIELD_REGEN, "name": "Shield Regen/s", "format": "%.1f" },
	{ "stat": Stat.EVASION_BASE, "name": "Evasion", "format": "%.0f%%", "is_percent": true },
	{ "stat": Stat.DAMAGE_TAKEN_MULT, "name": "Damage Taken", "format": "%.0f%%", "is_percent": true, "invert": true },

	# --- Mobility ---
	{ "category": "MOBILITY" },
	{ "stat": Stat.MAX_SPEED_FORWARD, "name": "Max Speed", "format": "%.0f" },
	{ "stat": Stat.MAX_SPEED_REVERSE, "name": "Reverse Speed", "format": "%.0f" },
	{ "stat": Stat.ACCEL_FORWARD, "name": "Acceleration", "format": "%.0f" },
	{ "stat": Stat.ACCEL_REVERSE, "name": "Reverse Accel", "format": "%.0f" },
	{ "stat": Stat.BOOST_MULT, "name": "Boost Mult", "format": "%.1f×" },
	{ "stat": Stat.DRAG, "name": "Passive Drag", "format": "%.3f", "invert": true },

	# --- Rotation ---
	{ "category": "ROTATION" },
	{ "stat": Stat.ANGULAR_RATE_PITCH, "name": "Pitch Rate", "format": "%.0f°/s", "is_radians": true },
	{ "stat": Stat.ANGULAR_RATE_YAW, "name": "Yaw Rate", "format": "%.0f°/s", "is_radians": true },
	{ "stat": Stat.ANGULAR_RATE_ROLL, "name": "Roll Rate", "format": "%.0f°/s", "is_radians": true },
	{ "stat": Stat.ANGULAR_ACCEL_PITCH, "name": "Pitch Accel", "format": "%.0f°/s²", "is_radians": true },
	{ "stat": Stat.ANGULAR_ACCEL_YAW, "name": "Yaw Accel", "format": "%.0f°/s²", "is_radians": true },
	{ "stat": Stat.ANGULAR_ACCEL_ROLL, "name": "Roll Accel", "format": "%.0f°/s²", "is_radians": true },

	# --- Utility / Economy ---
	{ "category": "UTILITY" },
	{ "stat": Stat.PICKUP_RANGE, "name": "Pickup Range", "format": "%.0f" },
	{ "stat": Stat.NANOBOT_GAIN_MULT, "name": "Nanobot Gain", "format": "%.0f%%", "is_percent": true },
	{ "stat": Stat.SCORE_GAIN_MULT, "name": "Score Gain", "format": "%.0f%%", "is_percent": true },

	# --- Pilot ---
	{ "category": "PILOT" },
	{ "stat": Stat.PILOT_G_TOLERANCE, "name": "G Tolerance", "format": "%.1fG" },
	{ "stat": Stat.PILOT_G_HARD_LIMIT, "name": "G Hard Limit", "format": "%.1fG" },
	{ "stat": Stat.PILOT_FORWARD_ACCEL_MIN_SCALE, "name": "Fwd Accel Floor", "format": "%.0f%%", "is_percent": true },
	{ "stat": Stat.PILOT_FORWARD_SPEED_MIN_SCALE, "name": "Fwd Speed Floor", "format": "%.0f%%", "is_percent": true },
	{ "stat": Stat.PILOT_FORWARD_G_FROM_ANG_RATE, "name": "G per Ang Rate", "format": "%.2f", "invert": true },
	{ "stat": Stat.PILOT_FORWARD_G_FROM_ANG_ACCEL, "name": "G per Ang Accel", "format": "%.2f", "invert": true },
	{ "stat": Stat.PILOT_FORWARD_G_SMOOTHING_HZ, "name": "G Smoothing", "format": "%.1fHz" },
	{ "stat": Stat.PILOT_PERCEPTION, "name": "Perception", "format": "%.1f" },
	{ "stat": Stat.PILOT_CHARISMA, "name": "Charisma", "format": "%.1f" },
	{ "stat": Stat.PILOT_INGENUITY, "name": "Ingenuity", "format": "%.1f" },
]

# Turret stat display info
const TURRET_STAT_INFO: Array[Dictionary] = [
	{ "key": "damage", "name": "Damage", "format": "%.0f–%.0f", "is_range": true },
	{ "key": "fire_rate", "name": "Fire Rate", "format": "%.2fs", "invert": true },
	{ "key": "accuracy", "name": "Accuracy", "format": "%.0f%%", "is_percent": true },
	{ "key": "range", "name": "Range", "format": "%.0f" },
	{ "key": "falloff", "name": "Range Falloff", "format": "%.0f%%", "is_percent": true, "invert": true },
	{ "key": "crit_chance", "name": "Crit Chance", "format": "%.0f%%", "is_percent": true },
	{ "key": "crit_mult", "name": "Crit Mult", "format": "%.1f×" },
	{ "key": "graze_mult", "name": "Graze Mult", "format": "%.0f%%", "is_percent": true },
]

const CHANNEL_STAT_INFO: Array[Dictionary] = [
	{ "key": "acquire_time", "name": "Acquire Time", "format": "%.2fs", "invert": true },
	{ "key": "tick_interval", "name": "Tick Interval", "format": "%.2fs", "invert": true },
]

const RAMP_STAT_INFO: Array[Dictionary] = [
	{ "key": "max_stacks", "name": "Max Stacks", "format": "%.0f" },
	{ "key": "damage_per_stack", "name": "Damage / Stack", "format": "%.0f%%", "is_percent": true },
	{ "key": "stacks_on_hit", "name": "Stacks On Hit", "format": "%.0f" },
	{ "key": "stacks_on_crit", "name": "Stacks On Crit", "format": "%.0f" },
	{ "key": "stacks_lost_on_graze", "name": "Loss On Graze", "format": "%.0f", "invert": true },
	{ "key": "stacks_lost_on_miss", "name": "Loss On Miss", "format": "%.0f", "invert": true },
]

const DRONE_BAY_STAT_INFO: Array[Dictionary] = [
	{ "key": "count", "name": "Drone Count", "format": "%.0f" },
	{ "key": "charge_capacity", "name": "Charge Capacity", "format": "%.1fs" },
	{ "key": "recharge_rate", "name": "Recharge/s", "format": "%.2f" },
	{ "key": "discharge_rate", "name": "Discharge/s", "format": "%.2f", "invert": true },
	{ "key": "extended_discharge_rate", "name": "Ext Discharge/s", "format": "%.2f", "invert": true },
	{ "key": "radio_range", "name": "Radio Range", "format": "%.0f" },
]

const DRONE_WEAPON_STAT_INFO: Array[Dictionary] = [
	{ "key": "damage", "name": "Damage", "format": "%.0f–%.0f", "is_range": true },
	{ "key": "fire_rate", "name": "Fire Rate", "format": "%.2fs", "invert": true },
	{ "key": "range", "name": "Attack Range", "format": "%.0f" },
]

## Build the controls once. Only the detail list scrolls; changing the mount
## never displaces the ship readout, selector, tabs or All stats shortcut.
func setup(surface: BridgeSurface) -> void:
	_surface = surface
	theme = Theme.new()
	theme.default_font = menu_font
	BridgeSurface.style_scroll(self)
	var rail: Control = surface.content
	all_stats = FoundrySurface.button(rail, Rect2(436, 154, 142, 46), "All stats  ↗", open_overview, false, 20)
	all_stats.name = "AllStats"
	all_stats.add_theme_color_override("font_color", VectorCanvas.CYAN)
	tabs = BridgeSurface.tabs(rail, Rect2(66, 271, 512, 46), ["Ship", "Pilot", "Weapons"], select_tab)
	previous = FoundrySurface.button(rail, Rect2(66, 329, 54, 44), "‹", step.bind(-1), false, 32)
	next = FoundrySurface.button(rail, Rect2(524, 329, 54, 44), "›", step.bind(1), false, 32)
	for arrow: Button in [previous, next]:
		arrow.add_theme_color_override("font_color", VectorCanvas.CYAN)
		arrow.focus_mode = FOCUS_NONE
		arrow.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	picker = OptionButton.new()
	picker.name = "StatPicker"
	picker.fit_to_longest_item = false
	picker.focus_mode = FOCUS_ALL
	picker.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	rail.add_child(picker)
	FoundrySurface.dress(picker, 21)
	for key: String in ["normal", "hover", "pressed", "disabled"]:
		picker.get_theme_stylebox(key).content_margin_left = 13
	FoundrySurface.position_control(picker, Rect2(128, 329, 388, 44))
	var popup: PopupMenu = picker.get_popup()
	popup.add_theme_stylebox_override("panel", FoundrySurface.box(FoundrySurface.PANEL, FoundrySurface.EDGE))
	popup.add_theme_stylebox_override("hover", FoundrySurface.box(Color("#1d475c"), VectorCanvas.CYAN, 1))
	popup.add_theme_constant_override("v_separation", 12)
	popup.add_theme_constant_override("item_start_padding", 10)
	popup.add_theme_color_override("font_color", VectorCanvas.WHITE)
	popup.window_input.connect(_picker_input)
	picker.item_selected.connect(_select_item)
	beam_tabs = BridgeSurface.tabs(rail, Rect2(66, 384, 512, 40), ["Weapon", "Channel & ramp"], _select_beam)
	_build_overview()

## PopupMenu receives input in its own viewport. The game's ui_* map is
## controller-only; translate keyboard commands here, never into flight input.
func _picker_input(event: InputEvent) -> void:
	var popup: PopupMenu = picker.get_popup()
	if not popup.visible or not event.is_pressed():
		return
	var keyboard: InputEventKey = event as InputEventKey
	var key: Key = KEY_NONE
	if keyboard != null:
		key = keyboard.physical_keycode if keyboard.physical_keycode != KEY_NONE else keyboard.keycode
	var index: int = popup.get_focused_item()
	if index < 0:
		index = picker.selected
	if key == KEY_ESCAPE or event.is_action_pressed("pause"):
		popup.hide()
	elif key == KEY_UP or key == KEY_DOWN:
		popup.set_focused_item(posmod(index + (1 if key == KEY_DOWN else -1), picker.item_count))
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.is_echo():
		popup.hide()
		picker.select(index)
		_select_item(index)
	else:
		return
	popup.set_input_as_handled()

func _build_overview() -> void:
	overview = Control.new()
	overview.name = "Overview"
	overview.theme = theme
	overview.size = FoundrySurface.FRAME
	overview.hide()
	_surface.add_child(overview)
	back = BevelButton.new()
	back.name = "Back"
	back.tooltip_text = "Back to pause"
	back.accessibility_name = back.tooltip_text
	overview.add_child(back)
	FoundrySurface.position_header_button(back, 1556, 62)
	back.pressed.connect(close_overview)
	overview_tabs = BridgeSurface.tabs(overview, Rect2(44, 132, 686, 52), ["Ship & pilot", "Weapons"], select_overview)
	overview_scroll = ScrollContainer.new()
	overview_scroll.name = "StatsScroll"
	overview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overview_scroll.focus_mode = FOCUS_ALL
	overview_scroll.mouse_force_pass_scroll_events = false
	BridgeSurface.style_scroll(overview_scroll)
	overview.add_child(overview_scroll)
	FoundrySurface.position_control(overview_scroll, Rect2(44, 206, 1512, 664))
	_grid = HBoxContainer.new()
	_grid.name = "Columns"
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("separation", 20)
	overview_scroll.add_child(_grid)

func refresh() -> void:
	_ship = get_tree().get_first_node_in_group("player") as Ship
	_collect_mounts()
	if _generation != RunState.get_run_generation():
		_generation = RunState.get_run_generation()
		_view = View.WEAPONS if not _collected_weapon_stats.is_empty() else View.SHIP
		_mount = 0
		_category = 0
		_channel = false
	_mount = clampi(_mount, 0, maxi(_collected_weapon_stats.size() - 1, 0))
	select_tab(_view)
	if overview.visible:
		select_overview(_overview_view)

func select_tab(index: int) -> void:
	_view = index
	BridgeSurface.select_tab(tabs, index)
	picker.clear()
	if index == View.SHIP:
		for category: String in CATEGORIES:
			picker.add_item(category.capitalize())
		picker.select(_category)
	elif index == View.WEAPONS:
		for data: Dictionary in _collected_weapon_stats:
			picker.add_item("%02d  ·  %s" % [int(data.mount_index) + 1, data.display_name])
		if picker.item_count > 0:
			picker.select(_mount)
	picker.visible = picker.item_count > 0
	picker.disabled = picker.item_count <= 1
	picker.accessibility_name = "Ship category" if index == View.SHIP else "Weapon mount"
	for arrow: Button in [previous, next]:
		arrow.visible = picker.visible
		arrow.disabled = picker.disabled
		arrow.accessibility_name = ("Previous " if arrow == previous else "Next ") + picker.accessibility_name.to_lower()
	_show_detail()

func step(direction: int) -> void:
	if picker.disabled:
		return
	picker.select(posmod(picker.selected + direction, picker.item_count))
	_select_item(picker.selected)
	picker.grab_focus()

func _select_item(index: int) -> void:
	if _view == View.SHIP:
		_category = index
	else:
		_mount = index
		_channel = false
	_show_detail()

func _select_beam(index: int) -> void:
	_channel = index == 1
	_show_detail()

func _show_detail() -> void:
	BridgeSurface.clear_list(stat_container)
	scroll_vertical = 0
	var weapon: Dictionary = {}
	if _view == View.WEAPONS and not _collected_weapon_stats.is_empty():
		weapon = _collected_weapon_stats[_mount]
	var beam: bool = weapon.get("has_channel", false) or weapon.get("has_ramp", false)
	for tab: Button in beam_tabs:
		tab.visible = beam
	BridgeSurface.select_tab(beam_tabs, int(_channel))
	offset_top = 435.0 if beam else (384.0 if picker.visible else 329.0)
	if _ship == null:
		BridgeSurface.text_cell(stat_container, "No ship available.", 21, VectorCanvas.SOFT)
	elif _view == View.SHIP:
		_ship_block(stat_container, CATEGORIES[_category])
		_permanent(stat_container)
	elif _view == View.PILOT:
		_ship_block(stat_container, "PILOT")
	elif weapon.is_empty():
		BridgeSurface.text_cell(stat_container, "No weapons equipped.", 21, VectorCanvas.SOFT)
	else:
		_weapon_blocks(stat_container, weapon, false)

func open_overview() -> void:
	if _surface.dialog != null or overview.visible:
		return
	_surface.show_overview(true)
	overview.show()
	select_overview(0)
	overview_tabs[0].grab_focus()

func close_overview(restore_focus: bool = true) -> void:
	if not overview.visible:
		return
	overview.hide()
	BridgeSurface.clear_list(_grid)
	_surface.show_overview(false)
	if restore_focus:
		all_stats.grab_focus()

func select_overview(index: int) -> void:
	_overview_view = index
	overview_tabs[1].text = "Weapons · %d" % _collected_weapon_stats.size()
	BridgeSurface.select_tab(overview_tabs, index)
	BridgeSurface.clear_list(_grid)
	overview_scroll.scroll_vertical = 0
	var columns: Array[VBoxContainer] = []
	for i: int in 3:
		var column: VBoxContainer = VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 16)
		_grid.add_child(column)
		columns.append(column)
	if _ship == null:
		BridgeSurface.text_cell(columns[0], "No ship available.", 21, VectorCanvas.SOFT)
		return
	if index == 0:
		var defenses: VBoxContainer = _card(columns[0])
		_ship_block(defenses, "DEFENSES")
		_ship_block(defenses, "MOBILITY")
		var other: VBoxContainer = _card(columns[1])
		_ship_block(other, "ROTATION")
		_ship_block(other, "UTILITY")
		_permanent(other)
		_ship_block(_card(columns[2]), "PILOT")
		return
	if _collected_weapon_stats.is_empty():
		BridgeSurface.text_cell(columns[0], "No weapons equipped.", 21, VectorCanvas.SOFT)
		return
	# Estimate stack heights by row count before Godot's container layout
	# pass. A beam can be twice as tall as the adjacent gun.
	var heights: Array[int] = [0, 0, 0]
	for weapon: Dictionary in _collected_weapon_stats:
		var column_index: int = heights.find(heights.min())
		var card: VBoxContainer = _card(columns[column_index])
		var title: HBoxContainer = _row(card, 33)
		BridgeSurface.text_cell(title, "%02d  " % (int(weapon.mount_index) + 1), 19, VectorCanvas.AMBER, true)
		BridgeSurface.text_cell(title, weapon.display_name, 24, VectorCanvas.WHITE, true)
		_weapon_blocks(card, weapon, true)
		heights[column_index] += card.get_child_count() + 1

func _card(column: VBoxContainer) -> VBoxContainer:
	var frame: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = FoundrySurface.box(BridgeSurface.WASH, FoundrySurface.EDGE, 1)
	style.set_content_margin_all(16)
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	frame.add_theme_stylebox_override("panel", style)
	frame.draw.connect(_card_accent.bind(frame))
	column.add_child(frame)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	frame.add_child(stack)
	return stack

func _card_accent(frame: PanelContainer) -> void:
	frame.draw_rect(Rect2(16, 0, 110, 3), VectorCanvas.CYAN)

func _row(parent: VBoxContainer, height: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size.y = height
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row

func _heading(parent: VBoxContainer, title: String, suffix: String = "BASE → NOW") -> void:
	if parent.get_child_count() > 0:
		var gap: Control = Control.new()
		gap.custom_minimum_size.y = 10 if parent == stat_container else 6
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		parent.add_child(gap)
	var row: HBoxContainer = _row(parent, 32 if parent == stat_container else 26)
	var heading: Label = BridgeSurface.text_cell(row, title.to_upper(), 18, VectorCanvas.CYAN, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	BridgeSurface.text_cell(row, suffix, 17, FoundrySurface.MUTED, true)
	_rule(parent, FoundrySurface.EDGE)

func _rule(parent: VBoxContainer, tint: Color = BridgeSurface.DIVIDER) -> void:
	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = tint
	line.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(line)

func _permanent(parent: VBoxContainer) -> void:
	var entries: Array[Dictionary] = GameFlow.get_purchased_meta_upgrade_entries()
	if entries.is_empty():
		return
	_heading(parent, "PERMANENT UPGRADES", "TIER")
	for entry: Dictionary in entries:
		var upgrade: MetaUpgradeDef = entry.get("upgrade") as MetaUpgradeDef
		var level: int = int(entry.get("level", 0))
		if upgrade == null or level <= 0:
			continue
		var row: HBoxContainer = _row(parent, 35)
		var title: String = upgrade.display_name if not upgrade.display_name.is_empty() else upgrade.id
		var name_label: Label = BridgeSurface.text_cell(row, title, 20, VectorCanvas.WHITE)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.mouse_filter = MOUSE_FILTER_PASS
		row.tooltip_text = upgrade.description
		BridgeSurface.text_cell(row, upgrade.get_tier_display(level), 20, VectorCanvas.AMBER, true)
		_rule(parent)

func _ship_block(parent: VBoxContainer, category: String) -> void:
	var active: bool = false
	for info: Dictionary in STAT_DISPLAY_INFO:
		if info.has("category"):
			active = info.category == category
			if active:
				_heading(parent, _surface.pilot_name + " · G forces" if category == "PILOT" else category)
		elif active:
			var id: int = info.stat
			if id == Stat.PILOT_PERCEPTION:
				_heading(parent, "Attributes")
			_stat_row(parent, info, _get_base_value(id), _get_net_value(id))

func _weapon_blocks(parent: VBoxContainer, data: Dictionary, full: bool) -> void:
	var group: int = _ship.hardpoint_manager.get_fire_group(data.mount_index)
	var status: String = "Autonomous" if group == FireControlState.NO_GROUP else "Group " + FireControlState.group_letter(group)
	if data.type == "drone_bay":
		_weapon_block(parent, "Bay · " + status, DRONE_BAY_STAT_INFO, data.bay_base, data.bay_effective)
		_weapon_block(parent, "Drone weapon", DRONE_WEAPON_STAT_INFO, data.drone_weapon_base, data.drone_weapon_effective)
		return
	if full or not _channel or not (data.has_channel or data.has_ramp):
		_weapon_block(parent, status, TURRET_STAT_INFO, data.base, data.effective)
	if full or _channel:
		if data.has_channel:
			_weapon_block(parent, "Channel", CHANNEL_STAT_INFO, data.channel_base, data.channel_effective)
		if data.has_ramp:
			_weapon_block(parent, "Ramp", RAMP_STAT_INFO, data.ramp_base, data.ramp_effective)

func _weapon_block(parent: VBoxContainer, title: String, definitions: Array[Dictionary], base: Dictionary, effective: Dictionary) -> void:
	_heading(parent, title)
	for info: Dictionary in definitions:
		if info.get("is_range", false):
			_stat_row(parent, info, base.damage_min, effective.damage_min, base.damage_max, effective.damage_max)
		else:
			_stat_row(parent, info, base.get(info.key, 0.0), effective.get(info.key, 0.0))

## Use the same units, precision and favorable direction on both pages.
func _stat_row(parent: VBoxContainer, info: Dictionary, base: float, effective: float, base_max: float = 0.0, effective_max: float = 0.0) -> void:
	var pattern: String = info.format
	var before: String
	var after: String
	if info.get("is_range", false):
		before = pattern % [base, base_max]
		after = pattern % [effective, effective_max]
	else:
		var factor: float = 100.0 if info.get("is_percent", false) else 1.0
		if info.get("is_radians", false):
			factor = 180.0 / PI
		before = pattern % (base * factor)
		after = pattern % (effective * factor)
	var tint: Color = COLOR_BASE
	var changed: bool = before != after
	if changed and not is_equal_approx(base + base_max, effective + effective_max):
		var better: bool = (effective + effective_max > base + base_max) != bool(info.get("invert", false))
		tint = COLOR_NET_POSITIVE if better else COLOR_NET_NEGATIVE
	var height: int = 32
	if parent != stat_container:
		height = 27
	elif beam_tabs[0].visible:
		height = 28
	elif _view == View.WEAPONS:
		height = 30 if _collected_weapon_stats[_mount].type == "drone_bay" else 39
	var row: HBoxContainer = _row(parent, height)
	var key: Label = BridgeSurface.text_cell(row, info.name, 21, VectorCanvas.SOFT)
	key.size_flags_horizontal = SIZE_EXPAND_FILL
	var old: Label = BridgeSurface.text_cell(row, before, 21, FoundrySurface.MUTED)
	old.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var symbol: Label = BridgeSurface.text_cell(row, "→" if changed else "·", 20, FoundrySurface.MUTED)
	symbol.custom_minimum_size.x = 28
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var current: Label = BridgeSurface.text_cell(row, after, 21, tint, true)
	current.custom_minimum_size.x = 88
	current.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rule(parent)

func _get_base_value(stat_id: int) -> float:
	if _ship == null:
		return 0.0

	match stat_id:
		Stat.MAX_HULL: return _ship.max_hull
		Stat.MAX_SHIELD: return _ship.max_shield
		Stat.SHIELD_REGEN: return _ship.shield_regen
		Stat.EVASION_BASE: return _ship.base_evasion
		Stat.DAMAGE_TAKEN_MULT: return 1.0
		Stat.MAX_SPEED_FORWARD: return _ship.max_speed_forward
		Stat.MAX_SPEED_REVERSE: return _ship.max_speed_reverse
		Stat.ACCEL_FORWARD: return _ship.accel_forward
		Stat.ACCEL_REVERSE: return _ship.accel_reverse
		Stat.BOOST_MULT: return _ship.boost_mult
		Stat.DRAG: return _ship.drag
		Stat.ANGULAR_RATE_PITCH: return _ship.max_ang_rate.x
		Stat.ANGULAR_RATE_YAW: return _ship.max_ang_rate.y
		Stat.ANGULAR_RATE_ROLL: return _ship.max_ang_rate.z
		Stat.ANGULAR_ACCEL_PITCH: return _ship.angular_accel.x
		Stat.ANGULAR_ACCEL_YAW: return _ship.angular_accel.y
		Stat.ANGULAR_ACCEL_ROLL: return _ship.angular_accel.z
		Stat.PICKUP_RANGE: return _ship.pickup_range
		Stat.NANOBOT_GAIN_MULT: return _ship.nanobot_gain_mult
		Stat.SCORE_GAIN_MULT: return _ship.score_gain_mult
		Stat.PILOT_G_TOLERANCE: return _ship.get_pilot_g_tolerance()
		Stat.PILOT_G_HARD_LIMIT: return _ship.get_pilot_g_hard_limit()
		Stat.PILOT_FORWARD_ACCEL_MIN_SCALE: return _ship.get_pilot_forward_accel_min_scale()
		Stat.PILOT_FORWARD_SPEED_MIN_SCALE: return _ship.get_pilot_forward_speed_min_scale()
		Stat.PILOT_FORWARD_G_FROM_ANG_RATE: return _ship.get_pilot_forward_g_from_ang_rate()
		Stat.PILOT_FORWARD_G_FROM_ANG_ACCEL: return _ship.get_pilot_forward_g_from_ang_accel()
		Stat.PILOT_FORWARD_G_SMOOTHING_HZ: return _ship.get_pilot_forward_g_smoothing_hz()
		Stat.PILOT_PERCEPTION: return _ship.get_pilot_perception()
		Stat.PILOT_CHARISMA: return _ship.get_pilot_charisma()
		Stat.PILOT_INGENUITY: return _ship.get_pilot_ingenuity()
	return 0.0

func _get_net_value(stat_id: int) -> float:
	if _ship == null:
		return 0.0

	match stat_id:
		Stat.MAX_HULL: return _ship.eff_max_hull
		Stat.MAX_SHIELD: return _ship.eff_max_shield
		Stat.SHIELD_REGEN: return _ship.eff_shield_regen
		Stat.EVASION_BASE: return _ship.eff_evasion
		Stat.DAMAGE_TAKEN_MULT: return _ship.eff_damage_taken_mult
		Stat.MAX_SPEED_FORWARD: return _ship.eff_max_speed_forward
		Stat.MAX_SPEED_REVERSE: return _ship.eff_max_speed_reverse
		Stat.ACCEL_FORWARD: return _ship.eff_accel_forward
		Stat.ACCEL_REVERSE: return _ship.eff_accel_reverse
		Stat.BOOST_MULT: return _ship.eff_boost_mult
		Stat.DRAG: return _ship.eff_drag
		Stat.ANGULAR_RATE_PITCH: return _ship.eff_max_ang_rate.x
		Stat.ANGULAR_RATE_YAW: return _ship.eff_max_ang_rate.y
		Stat.ANGULAR_RATE_ROLL: return _ship.eff_max_ang_rate.z
		Stat.ANGULAR_ACCEL_PITCH: return _ship.eff_angular_accel.x
		Stat.ANGULAR_ACCEL_YAW: return _ship.eff_angular_accel.y
		Stat.ANGULAR_ACCEL_ROLL: return _ship.eff_angular_accel.z
		Stat.PICKUP_RANGE: return _ship.eff_pickup_range
		Stat.NANOBOT_GAIN_MULT: return _ship.eff_nanobot_gain_mult
		Stat.SCORE_GAIN_MULT: return _ship.eff_score_gain_mult
		Stat.PILOT_G_TOLERANCE: return _ship.get_effective_pilot_g_tolerance()
		Stat.PILOT_G_HARD_LIMIT: return _ship.get_effective_pilot_g_hard_limit()
		Stat.PILOT_FORWARD_ACCEL_MIN_SCALE: return _ship.get_effective_pilot_forward_accel_min_scale()
		Stat.PILOT_FORWARD_SPEED_MIN_SCALE: return _ship.get_effective_pilot_forward_speed_min_scale()
		Stat.PILOT_FORWARD_G_FROM_ANG_RATE: return _ship.get_effective_pilot_forward_g_from_ang_rate()
		Stat.PILOT_FORWARD_G_FROM_ANG_ACCEL: return _ship.get_effective_pilot_forward_g_from_ang_accel()
		Stat.PILOT_FORWARD_G_SMOOTHING_HZ: return _ship.get_effective_pilot_forward_g_smoothing_hz()
		Stat.PILOT_PERCEPTION: return _ship.get_effective_pilot_perception()
		Stat.PILOT_CHARISMA: return _ship.get_effective_pilot_charisma()
		Stat.PILOT_INGENUITY: return _ship.get_effective_pilot_ingenuity()
	return 0.0

## One record per equipped mount, including identical weapons in different groups.
func get_collected_weapon_stats() -> Array[Dictionary]:
	return _collected_weapon_stats.duplicate()

func _collect_mounts() -> void:
	_collected_weapon_stats.clear()
	if _ship == null or _ship.hardpoint_manager == null:
		return
	for assembly: TurretAssembly in _ship.hardpoint_manager.get_turret_assemblies():
		if assembly == null or not assembly.has_weapon() or assembly.turret == null:
			continue
		var weapon: WeaponDef = assembly.turret.get_weapon()
		if weapon != null:
			_collected_weapon_stats.append(_collect_weapon_stats(weapon, assembly.turret, assembly.mount_index))

func _collect_weapon_stats(weapon: WeaponDef, turret: PlayerTurret, mount_index: int) -> Dictionary:
	"""Collects base and effective stats for a single weapon/turret pair."""
	var drone_runtime: DroneBayWeaponRuntime = turret.get_runtime() as DroneBayWeaponRuntime
	if weapon is DroneBayWeaponDef and drone_runtime != null:
		return {
			"weapon": weapon,
			"type": "drone_bay",
			"display_name": weapon.display_name if weapon.display_name != "" else weapon.weapon_id,
			"mount_index": mount_index,
			"bay_base": drone_runtime.get_drone_bay_base_stats(),
			"bay_effective": drone_runtime.get_drone_bay_effective_stats(),
			"drone_weapon_base": drone_runtime.get_drone_weapon_base_stats(),
			"drone_weapon_effective": drone_runtime.get_drone_weapon_effective_stats(),
		}

	var base_stats: Dictionary = _get_weapon_base_stats(weapon)
	var effective_stats: Dictionary = _get_turret_effective_stats(turret)
	var has_channel: bool = weapon.uses_channel_stats()
	var has_ramp: bool = weapon.uses_ramp_stats()

	return {
		"weapon": weapon,
		"type": "standard",
		"display_name": weapon.display_name if weapon.display_name != "" else weapon.weapon_id,
		"mount_index": mount_index,
		"base": base_stats,
		"effective": effective_stats,
		"has_channel": has_channel,
		"channel_base": _get_weapon_channel_base_stats(weapon) if has_channel else {},
		"channel_effective": _get_turret_effective_channel_stats(turret) if has_channel else {},
		"has_ramp": has_ramp,
		"ramp_base": _get_weapon_ramp_base_stats(weapon) if has_ramp else {},
		"ramp_effective": _get_turret_effective_ramp_stats(turret) if has_ramp else {},
	}

func _get_weapon_base_stats(weapon: WeaponDef) -> Dictionary:
	"""Extracts base stat values directly from the WeaponDef."""
	return {
		"damage_min": weapon.damage_min,
		"damage_max": weapon.damage_max,
		"fire_rate": weapon.fire_rate,
		"accuracy": weapon.base_accuracy,
		"range": weapon.base_range,
		"falloff": weapon.accuracy_range_falloff,
		"crit_chance": weapon.crit_chance,
		"crit_mult": weapon.crit_mult,
		"graze_on_hit": weapon.graze_on_hit,
		"graze_on_miss": weapon.graze_on_miss,
		"graze_mult": weapon.graze_mult,
	}

func _get_turret_effective_stats(turret: PlayerTurret) -> Dictionary:
	"""Extracts effective (modified) stat values from the PlayerTurret."""
	return {
		"damage_min": turret.eff_damage_min,
		"damage_max": turret.eff_damage_max,
		"fire_rate": turret.eff_fire_rate,
		"accuracy": turret.eff_base_accuracy,
		"range": turret.eff_base_range,
		"falloff": turret.eff_range_falloff,
		"crit_chance": turret.eff_crit_chance,
		"crit_mult": turret.eff_crit_mult,
		"graze_on_hit": turret.eff_graze_on_hit,
		"graze_on_miss": turret.eff_graze_on_miss,
		"graze_mult": turret.eff_graze_mult,
		"range_bonus": turret.eff_range_bonus_add,
		"systems_bonus": turret.eff_systems_bonus_add,
		"projectile_speed": turret.eff_projectile_speed,
		"projectile_life": turret.eff_projectile_life,
		"projectile_spread": turret.eff_projectile_spread_deg,
	}

func _get_weapon_channel_base_stats(weapon: WeaponDef) -> Dictionary:
	return {
		"acquire_time": weapon.get_channel_acquire_time(),
		"tick_interval": weapon.get_channel_tick_interval(),
	}

func _get_weapon_ramp_base_stats(weapon: WeaponDef) -> Dictionary:
	return {
		"max_stacks": float(weapon.get_ramp_max_stacks()),
		"damage_per_stack": weapon.get_ramp_damage_per_stack(),
		"stacks_on_hit": float(weapon.get_ramp_stacks_on_hit()),
		"stacks_on_crit": float(weapon.get_ramp_stacks_on_crit()),
		"stacks_lost_on_graze": float(weapon.get_ramp_stacks_lost_on_graze()),
		"stacks_lost_on_miss": float(weapon.get_ramp_stacks_lost_on_miss()),
	}

func _get_turret_effective_channel_stats(turret: PlayerTurret) -> Dictionary:
	return {
		"acquire_time": turret.eff_channel_acquire_time,
		"tick_interval": turret.eff_channel_tick_interval,
	}

func _get_turret_effective_ramp_stats(turret: PlayerTurret) -> Dictionary:
	return {
		"max_stacks": float(turret.get_effective_ramp_max_stacks()),
		"damage_per_stack": turret.eff_ramp_damage_per_stack,
		"stacks_on_hit": float(turret.get_effective_ramp_stacks_on_hit()),
		"stacks_on_crit": float(turret.get_effective_ramp_stacks_on_crit()),
		"stacks_lost_on_graze": float(turret.get_effective_ramp_stacks_lost_on_graze()),
		"stacks_lost_on_miss": float(turret.get_effective_ramp_stacks_lost_on_miss()),
	}
