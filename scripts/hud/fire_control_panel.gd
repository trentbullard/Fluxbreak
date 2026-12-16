extends Control
class_name FireControlPanel

signal closed

const Distribution = FireControlState.Distribution
const Priority = FireControlState.Priority
const DISPLAY_FONT: Font = preload("res://assets/fonts/Orbitron/Orbitron-Regular.ttf")
const HELP_COLOR: Color = Color("adc5d4")
const PRIORITY_HELP: Dictionary[Priority, String] = {
	Priority.DEFAULT: "Prefer base range before extended range.",
	Priority.CLOSEST: "Prefer the target nearest to your ship.",
	Priority.FARTHEST: "Prefer the most distant target in reach.",
	Priority.WEAKEST: "Prefer the lowest remaining hull plus shields.",
	Priority.STRONGEST: "Prefer the highest remaining hull plus shields.",
	Priority.BOSS_FIRST: "Prefer bosses, then any other target in reach.",
	Priority.NEUTRAL_FIRST: "Prefer wrecks and asteroids, then other targets.",
}

@onready var _panel: PanelContainer = %Panel
@onready var _unlocked: Label = %Unlocked
@onready var _groups: HBoxContainer = %Groups
@onready var _policy_title: Label = %PolicyTitle
@onready var _policy_count: Label = %PolicyCount
@onready var _rules: VBoxContainer = %Rules
@onready var _scroll: ScrollContainer = %Scroll
@onready var _weapons: VBoxContainer = %Weapons
@onready var _hint: Label = %Hint
@onready var _reset: Button = %ResetDefaults
@onready var _back: Button = %Back

var _state: FireControlState
var _manager: TurretHardpointManager
var _selected: int = FireControlState.FIRST_GROUP
var _distribution: FireControlSelector
var _priority: FireControlSelector
var _distribution_help: Label
var _priority_help: Label
var _buttons: Array[Button] = []
var _rows: Array[Control] = []
var _badges: Dictionary[int, FireGroupBadge] = {}
var _held_axis: int = -1

func _ready() -> void:
	_state = RunState.fire_control
	_state.changed.connect(_on_rules_changed)
	EventBus.weapons_changed.connect(_on_weapons_changed)
	resized.connect(_layout)
	for id: int in range(1, FireControlState.GROUP_LETTERS.length() + 1):
		_build_group(id)
	_distribution = _build_rule("Distribution")
	_priority = _build_rule("Priority")
	_distribution.stepped.connect(_step_distribution)
	_priority.stepped.connect(_step_priority)
	_reset.pressed.connect(_reset_defaults)
	_back.pressed.connect(close_panel)
	_back.add_theme_stylebox_override("normal", _back.get_theme_stylebox("hover"))

func open_panel(manager: TurretHardpointManager) -> void:
	_manager = manager
	_selected = FireControlState.FIRST_GROUP
	_held_axis = -1
	show()
	_rebuild_rows()
	_buttons[0].grab_focus()

func close_panel() -> void:
	if not visible:
		return
	hide()
	_manager = null
	closed.emit()

func _build_group(id: int) -> void:
	var letter: String = FireControlState.group_letter(id)
	var button: Button = Button.new()
	button.name = "Group" + letter
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.pressed.connect(_select_group.bind(id))
	_groups.add_child(button)
	_buttons.append(button)

	var accent: Color = FireGroupBadge.accent(id)
	var selected_style: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	selected_style.bg_color = Color("0c202e").lerp(accent, 0.19)
	selected_style.border_color = accent
	selected_style.set_border_width_all(2)
	selected_style.border_width_bottom = 5
	button.add_theme_stylebox_override("pressed", selected_style)
	button.add_theme_stylebox_override("hover_pressed", selected_style)

	var content: HBoxContainer = HBoxContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 9)
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title: Label = _label(content, "Letter", letter, 20)
	title.add_theme_font_override("font", DISPLAY_FONT)
	_label(content, "Count", "", 16)
	var lock: FireGroupBadge = FireGroupBadge.new()
	lock.name = "Lock"
	lock.group_id = FireControlState.NO_GROUP
	lock.custom_minimum_size = Vector2(17.0, 17.0)
	lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(lock)

func _build_rule(id: String) -> FireControlSelector:
	var row: HBoxContainer = HBoxContainer.new()
	_rules.add_child(row)
	var explanation: VBoxContainer = VBoxContainer.new()
	explanation.add_theme_constant_override("separation", 0)
	explanation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(explanation)
	_label(explanation, "Title", id, 18)
	var help: Label = _label(explanation, id + "Help", "", 15)
	help.add_theme_color_override("font_color", HELP_COLOR)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if id == "Distribution":
		_distribution_help = help
	else:
		_priority_help = help
	var selector: FireControlSelector = FireControlSelector.new()
	selector.name = id
	row.add_child(selector)
	selector.custom_minimum_size.y = 38.0
	return selector

func _label(parent: Control, id: String, caption: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.name = id
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _rebuild_rows() -> void:
	for child: Node in _weapons.get_children():
		_weapons.remove_child(child)
		child.queue_free()
	_rows = [_distribution, _priority]
	_badges.clear()
	var weapons: Array[WeaponDef] = _manager.get_weapons()
	var locked_bay: bool = false
	for index: int in range(weapons.size()):
		_build_weapon(index, weapons[index])
		if not _state.can_assign(weapons[index]):
			locked_bay = true
	if weapons.is_empty():
		_label(_weapons, "Empty", "No weapons mounted.", 17)
	var count: int = _state.get_group_count()
	_unlocked.text = "%d / %d UNLOCKED" % [count, _buttons.size()]
	if count < _buttons.size() and locked_bay:
		_hint.text = "Spend Flux Anchors in Upgrades to unlock more groups or Drone Command Link for bays."
	elif count < _buttons.size():
		_hint.text = "Unlock more groups with Flux Anchors in Upgrades between runs."
	elif locked_bay:
		_hint.text = "Unlock Drone Command Link with Flux Anchors in Upgrades to assign drone bays."
	else:
		_hint.text = "Changes take effect on resume and reset next run."
	_scroll.scroll_vertical = 0
	_refresh()
	_layout()

func _build_weapon(index: int, weapon: WeaponDef) -> void:
	var number: String = "%02d" % (index + 1)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Mount" + number
	row.custom_minimum_size.y = 32
	row.add_theme_constant_override("separation", 12)
	_weapons.add_child(row)
	var slot: Label = _label(row, "Number", number, 15)
	slot.add_theme_color_override("font_color", Color("87a4b8"))
	slot.custom_minimum_size.x = 24.0
	var caption: String = weapon.get_display_name_or_default()
	var title: Label = _label(row, "Weapon", caption, 17)
	var line: ColorRect = ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.custom_minimum_size.y = 1.0
	line.color = Color("1a303f")
	row.add_child(line)
	var editable: bool = _state.can_assign(weapon) and _state.get_group_count() > 1
	if not editable:
		# Read-only rows are still reachable in a scrolling list on a gamepad.
		row.focus_mode = Control.FOCUS_ALL
		row.accessibility_name = number + " " + caption
		_rows.append(row)
		_link_row_focus(row, title, line)
	var control: Control
	if not _state.can_assign(weapon):
		var bay: DroneBayWeaponDef = weapon as DroneBayWeaponDef
		var auto_priority: String = "WEAKEST" if bay.target_priority == DroneBayWeaponDef.TargetPriority.WEAKEST_TOTAL_HP else "CLOSEST"
		var auto_label: Label = _label(row, "Autonomous" + number, "AUTO · " + auto_priority, 15)
		auto_label.add_theme_color_override("font_color", HELP_COLOR)
		auto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		auto_label.custom_minimum_size.x = FireControlSelector.WIDTH
		return
	if editable:
		var selector: FireControlSelector = FireControlSelector.new()
		selector.name = "Assignment" + number
		selector.stepped.connect(_step_mount.bind(index))
		row.add_child(selector)
		_link_row_focus(selector, title, line)
		_rows.append(selector)
		control = selector
	else:
		control = Control.new()
		control.custom_minimum_size.x = FireControlSelector.WIDTH
		row.add_child(control)
	var badge: FireGroupBadge = FireGroupBadge.new()
	badge.name = "Badge"
	control.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	badge.offset_left = -11
	badge.offset_right = 11
	badge.offset_top = -11
	badge.offset_bottom = 11
	_badges[index] = badge

func _link_row_focus(control: Control, title: Label, line: ColorRect) -> void:
	control.focus_entered.connect(_highlight_row.bind(title, line, true))
	control.focus_exited.connect(_highlight_row.bind(title, line, false))

func _highlight_row(title: Label, line: ColorRect, focused: bool) -> void:
	title.modulate = Color("ffdc93") if focused else Color.WHITE
	line.color = Color("b99a66") if focused else Color("1a303f")

func _layout() -> void:
	if not is_node_ready() or not visible:
		return
	var height: float = 390.0 + float(_weapons.get_child_count()) * 35.0
	_panel.custom_minimum_size = Vector2(minf(size.x - 40.0, 868.0), minf(size.y - 36.0, height))

func _refresh() -> void:
	var capacity: int = _state.get_group_count()
	_selected = clampi(_selected, 1, capacity)
	var counts: Array[int] = []
	counts.resize(capacity + 1)
	counts.fill(0)
	for index: int in _badges:
		var id: int = _manager.get_fire_group(index)
		counts[id] += 1
		_badges[index].group_id = id
		var selector: FireControlSelector = _badges[index].get_parent() as FireControlSelector
		if selector != null:
			var title: Label = selector.get_parent().get_node("Weapon") as Label
			selector.accessibility_name = "%02d %s, Group %s" % [index + 1, title.text, FireControlState.group_letter(id)]
	for i: int in range(_buttons.size()):
		var id: int = i + 1
		var button: Button = _buttons[i]
		var letter: Label = button.get_node("Content/Letter") as Label
		var count: Label = button.get_node("Content/Count") as Label
		var lock: Control = button.get_node("Content/Lock") as Control
		button.disabled = id > capacity
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
		button.set_pressed_no_signal(id == _selected)
		lock.visible = button.disabled
		count.visible = not button.disabled
		var color: Color = FireGroupBadge.accent(id)
		letter.add_theme_color_override("font_color", Color("82919c") if button.disabled else color)
		if not button.disabled:
			count.text = str(counts[id])
			var normal: StyleBoxFlat = get_theme_stylebox("normal", "Button").duplicate() as StyleBoxFlat
			if counts[id] == 0:
				normal.draw_center = false
				normal.border_color = Color("637a88")
			else:
				normal.bg_color = Color("0c202e").lerp(color, 0.12)
				normal.border_color = color.darkened(0.4)
			button.add_theme_stylebox_override("normal", normal)
		button.accessibility_name = "Group " + letter.text + (", locked" if button.disabled else ", %s weapons" % count.text)

	_policy_title.text = "GROUP " + FireControlState.group_letter(_selected)
	_policy_count.text = "1 weapon" if counts[_selected] == 1 else "%d weapons" % counts[_selected]
	_policy_title.add_theme_color_override("font_color", FireGroupBadge.accent(_selected))
	var mode: Distribution = _state.get_distribution(_selected)
	var priority: Priority = _state.get_priority(_selected)
	_distribution.text = Distribution.keys()[mode]
	_priority.text = String(Priority.keys()[priority]).replace("_", " ")
	_distribution_help.text = "Assign different targets before sharing." if mode == Distribution.SPREAD else "Share one target. Weapons out of range choose another."
	_priority_help.text = PRIORITY_HELP[priority]
	if priority == Priority.DEFAULT and mode == Distribution.FOCUS:
		_priority_help.text = "Prefer targets within base range of the most weapons."

func _select_group(id: int) -> void:
	if _state.is_group_unlocked(id):
		_selected = id
		_refresh()

func _step_distribution(direction: int) -> void:
	var next: int = posmod(_state.get_distribution(_selected) + direction, Distribution.size())
	_state.set_group_rules(_selected, next as Distribution, _state.get_priority(_selected))

func _step_priority(direction: int) -> void:
	var next: int = posmod(_state.get_priority(_selected) + direction, Priority.size())
	_state.set_group_rules(_selected, _state.get_distribution(_selected), next as Priority)

func _step_mount(direction: int, index: int) -> void:
	var next: int = 1 + posmod(_manager.get_fire_group(index) - 1 + direction, _state.get_group_count())
	_manager.set_fire_group(index, next)

func _reset_defaults() -> void:
	_selected = FireControlState.FIRST_GROUP
	_state.reset_defaults()

func _on_rules_changed() -> void:
	if visible and is_instance_valid(_manager):
		_refresh()

func _on_weapons_changed(_weapons_now: Array[WeaponDef]) -> void:
	if visible and is_instance_valid(_manager):
		_rebuild_rows()
		_buttons[_selected - 1].grab_focus()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	# Consume input before underlying Pause controls or flight can see it.
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close_panel()
		return
	var key: Key = KEY_NONE
	var keyboard: InputEventKey = event as InputEventKey
	if keyboard != null:
		if not keyboard.pressed:
			return
		key = keyboard.physical_keycode if keyboard.physical_keycode != KEY_NONE else keyboard.keycode
	# Latch the left stick so jitter or a held axis cannot repeatedly edit a row.
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null:
		if motion.axis != JOY_AXIS_LEFT_X and motion.axis != JOY_AXIS_LEFT_Y:
			return
		if absf(motion.axis_value) <= 0.3 and motion.axis == _held_axis:
			_held_axis = -1
			return
		if _held_axis != -1 or absf(motion.axis_value) < 0.55:
			return
		_held_axis = motion.axis
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null or not is_ancestor_of(focus):
		_buttons[_selected - 1].grab_focus()
		return
	if key == KEY_TAB:
		_tab(focus, -1 if keyboard.shift_pressed else 1)
	elif key == KEY_LEFT or event.is_action_pressed("ui_left"):
		_horizontal(focus, -1)
	elif key == KEY_RIGHT or event.is_action_pressed("ui_right"):
		_horizontal(focus, 1)
	elif key == KEY_UP or event.is_action_pressed("ui_up"):
		_vertical(focus, -1)
	elif key == KEY_DOWN or event.is_action_pressed("ui_down"):
		_vertical(focus, 1)
	elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or event.is_action_pressed("ui_accept"):
		var button: Button = focus as Button
		if button != null and not button.disabled:
			button.pressed.emit()

func _horizontal(focus: Control, direction: int) -> void:
	var index: int = _buttons.find(focus) if focus is Button else -1
	if index >= 0:
		_buttons[posmod(index + direction, _state.get_group_count())].grab_focus()
	elif focus is FireControlSelector:
		(focus as FireControlSelector).stepped.emit(direction)
	elif focus == _back or focus == _reset:
		(_back if focus == _reset else _reset).grab_focus()

func _vertical(focus: Control, direction: int) -> void:
	var rows: Array[Control] = _navigable_rows()
	if focus is Button and focus in _buttons:
		(rows.front() if direction > 0 else _back).grab_focus()
		return
	if focus == _reset or focus == _back:
		(rows.back() if direction < 0 else _buttons[_selected - 1]).grab_focus()
		return
	var next: int = rows.find(focus) + direction
	if next < 0:
		_buttons[_selected - 1].grab_focus()
	elif next >= rows.size():
		_back.grab_focus()
	else:
		rows[next].grab_focus()

func _navigable_rows() -> Array[Control]:
	if _scroll.get_v_scroll_bar().visible:
		return _rows
	var result: Array[Control] = []
	for row: Control in _rows:
		if row is FireControlSelector or row.has_focus():
			result.append(row)
	return result

func _tab(focus: Control, direction: int) -> void:
	var controls: Array[Control] = []
	for index: int in range(_state.get_group_count()):
		controls.append(_buttons[index])
	controls.append_array(_navigable_rows())
	controls.append_array([_reset, _back])
	controls[posmod(controls.find(focus) + direction, controls.size())].grab_focus()
