class_name OptionsPanel
extends FoundrySurface

## The same controls live at the original SettingsControls paths in the hangar
## and above the pause screen. Only the caller decides where Back returns.
signal closed
signal motion_changed

const PAGES: Array[String] = ["Display", "Audio", "Flight", "Bindings"]
const ACTION_LABELS: Array[String] = ["Thrust", "Reverse", "Strafe left", "Strafe right", "Roll left", "Roll right", "Boost", "Hull repair"]
const PAD_LABELS: Array[String] = ["Right trigger", "Left trigger", "Right stick left", "Right stick right", "Left shoulder", "Right shoulder", "A  /  Cross", "B  /  Circle"]
const DISPLAY_TIMEOUT_MS: int = 15000
const ROW_X: float = 590.0
const ROW_WIDTH: float = 914.0

@onready var master: HSlider = $MasterVolume
@onready var camera_button: Button = $CameraSettings
@onready var _fullscreen: CheckButton = $Fullscreen
@onready var _motion: CheckButton = $Motion

var camera_panel: CameraSettingsPanel
var _prefs: GamePreferences = GamePreferences.shared()
var _background: ColorRect = ColorRect.new()
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _controls: Dictionary[StringName, Control] = {}
var _readouts: Dictionary[StringName, Label] = {}
var _bindings: Dictionary[StringName, Button] = {}
var _status: Label
var _reset: Button
var _done: Button
var _page: int = 0
var _capture: StringName = &""
var _prompt: Label
var _deadline: int = 0
var _old_mode: Window.Mode
var _old_position: Vector2i
var _old_size: Vector2i
var _pending_size: Vector2i
var _pending_fullscreen: bool
var _axis_held: bool = false
var _dragging: bool = false

func _ready() -> void:
	_prefs.install(get_window())
	theme = Theme.new()
	theme.default_font = face(Face.BODY)
	_background.color = Color.TRANSPARENT
	_background.mouse_force_pass_scroll_events = false
	add_child(_background)
	move_child(_background, 0)
	add_child(content)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.size = FRAME
	_build_quick_settings()
	for i: int in PAGES.size():
		var tab: Button = button(content, Rect2(560 + i * 246, 156, 240, 65), PAGES[i], _select.bind(i), false, 24)
		tab.name = PAGES[i] + "Tab"
		_tabs.append(tab)
		var page: Control = Control.new()
		page.name = PAGES[i]
		page.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(page)
		_pages.append(page)
	_build_pages()
	_status = label(content, Rect2(56, 800, 860, 62), "", 22, SOFT)
	_reset = button(content, Rect2(967, 800, 294, 62), "Reset", _ask_reset)
	_done = button(content, Rect2(1280, 800, 264, 62), "Done", _close, true, 24)
	_prefs.changed.connect(_refresh)
	visibility_changed.connect(_on_visibility_changed)
	get_viewport().size_changed.connect(_fit)
	set_process(false)
	_select(0)
	_fit()

func open_panel() -> void:
	show()
	_select(0)
	_fit()
	master.grab_focus()

func _close() -> void:
	hide()
	closed.emit()

func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_cancel_dialog()
		if _dragging:
			_finish_drag(false)
		_axis_held = false

func _fit() -> void:
	super._fit()
	_background.position = -position / scale
	_background.size = get_viewport_rect().size / scale
	queue_redraw()
	if is_node_ready():
		_refresh()

func _draw() -> void:
	draw_rect(_background.get_rect(), Color("#030d19"))
	shade(Rect2(0, 0, FRAME.x, 280), Color("#0e253ccc"), Color("#0a172700"), true)
	for i: int in range(8):
		slash(944 + i * 26, 61, 14, 53, 22, Color(CYAN, 0.025 + i * 0.009))
	for i: int in range(3):
		slash(56 + i * 14, 43, 9, 18, 7, CYAN if i == 0 else WHITE)
	rule(56, 133, 1488)
	draw_line(Vector2(56, 776), Vector2(1544, 776), EDGE, 2)
	for rect: Rect2 in [Rect2(56, 156, 476, 592), Rect2(560, 230, 984, 518)]:
		plaque(rect, Color("#091929f9"), EDGE, 16)
	shade(Rect2(58, 173, 471, 48), Color("#16354a"), Color("#091929"))
	draw_rect(Rect2(56, 175, 5, 46), CYAN)
	for y: float in [373, 475, 568]:
		draw_line(Vector2(90, y), Vector2(494, y), EDGE)
	caption("FLUXBREAK   /   SYSTEMS", 111, 52, 20, CYAN, Face.SPACED)
	caption("Options", 56, 94, 46, WHITE, Face.BOLD)
	caption("Quick settings", 90, 197, 26, WHITE, Face.BOLD)
	caption("Esc  /  B    Back", 1544, 90, 22, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)

func _build_quick_settings() -> void:
	var heading: Label = $VolumeLabel
	heading.text = "Master volume"
	style_label(heading, 25, WHITE, Face.BOLD)
	position_control(heading, Rect2(90, 254, 280, 46))
	_setup_slider(master, self, &"master_volume", Rect2(90, 308, 404, 48), 276)
	_setup_toggle(_fullscreen, &"fullscreen", Rect2(80, 392, 424, 64), "Fullscreen")
	_setup_toggle(_motion, &"hangar_motion", Rect2(80, 484, 424, 64), "Hangar motion")
	dress(camera_button, 24)
	position_control(camera_button, Rect2(90, 602, 404, 66))
	camera_button.text = "Flight camera   ›"
	label(self, Rect2(90, 672, 408, 57), "Field of view, distance and tracking", 20, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_CENTER)

func _build_pages() -> void:
	var page: Control = _pages[0]
	_choice(page, 0, &"window_size", "Window size", "Choose a size that fits this display.")
	_toggle(page, 1, &"vsync", "Vertical sync", "Match the display refresh to reduce tearing.")
	_choice(page, 2, &"fps", "Frame limit", "Cap frame rate to reduce power and heat.")
	_choice(page, 3, &"aa", "Anti-aliasing", "Smooth jagged edges in flight.")
	_slider(page, 4, &"render_scale", "3D render scale", "Lower for faster flight. HUD stays sharp.")
	page = _pages[1]
	_slider(page, 0, &"music", "Music", "Hangar and flight soundtrack")
	_slider(page, 1, &"effects", "Combat effects", "Weapons, impacts, explosions and warp")
	_slider(page, 2, &"engines", "Engines", "Ship thrusters and boost")
	_slider(page, 3, &"alarms", "Warnings", "Low hull and shield alarms")
	_toggle(page, 4, &"mute_unfocused", "Mute in background", "Silence the game while another app has focus.")
	page = _pages[2]
	_slider(page, 0, &"mouse_gain", "Mouse sensitivity", "Steering response to mouse movement")
	_toggle(page, 1, &"mouse_invert", "Invert mouse Y", "Pull the mouse back to pitch up.")
	_slider(page, 2, &"stick_gain", "Stick response", "How quickly steering builds and settles")
	_toggle(page, 3, &"stick_invert", "Invert stick Y", "Pull the left stick back to pitch up.")
	_slider(page, 4, &"stick_deadzone", "Stick dead zone", "Ignore small movements near center.")
	page = _pages[3]
	label(page, Rect2(ROW_X, 240, 300, 34), "ACTION", 18, CYAN, Face.SPACED)
	label(page, Rect2(925, 240, 280, 34), "CONTROLLER", 18, CYAN, Face.SPACED)
	label(page, Rect2(1240, 240, 266, 34), "KEYBOARD", 18, CYAN, Face.SPACED, HORIZONTAL_ALIGNMENT_CENTER)
	for i: int in GamePreferences.ACTIONS.size():
		var action: StringName = GamePreferences.ACTIONS[i]
		var y: float = 282 + 52 * i
		label(page, Rect2(ROW_X, y, 306, 44), ACTION_LABELS[i], 23, WHITE, Face.BOLD)
		label(page, Rect2(925, y, 306, 44), PAD_LABELS[i], 21, SOFT)
		var binding: Button = button(page, Rect2(1240, y, 266, 44), "", _ask_key.bind(action), false, 21)
		binding.name = action
		_bindings[action] = binding
	label(page, Rect2(ROW_X, 701, ROW_WIDTH, 38), "Steer: mouse or left stick      /      Pause: Esc or Start", 20, SOFT)

func _row(page: Control, index: int, title: String, help: String) -> float:
	var y: float = 244 + index * 98
	label(page, Rect2(ROW_X, y + 8, 510, 41), title, 25, WHITE, Face.BOLD)
	label(page, Rect2(ROW_X, y + 46, 505, 34), help, 20, MUTED)
	if index > 0:
		var line: ColorRect = ColorRect.new()
		line.color = Color(EDGE, 0.65)
		page.add_child(line)
		position_control(line, Rect2(ROW_X, y - 4, ROW_WIDTH, 1))
	return y + 18

func _choice(page: Control, index: int, key: StringName, title: String, help: String) -> void:
	var y: float = _row(page, index, title, help)
	var choice: Button = button(page, Rect2(1124, y, 380, 54), "", _choose.bind(key, title), false, 23)
	choice.name = key
	_controls[key] = choice

func _toggle(page: Control, index: int, key: StringName, title: String, help: String) -> void:
	var toggle: CheckButton = CheckButton.new()
	page.add_child(toggle)
	toggle.name = key
	_setup_toggle(toggle, key, Rect2(1334, _row(page, index, title, help), 170, 54), "")

func _setup_toggle(toggle: CheckButton, key: StringName, rect: Rect2, title: String) -> void:
	dress(toggle, 24, false, true)
	toggle.add_theme_stylebox_override("pressed", toggle.get_theme_stylebox("normal"))
	toggle.add_theme_stylebox_override("hover_pressed", toggle.get_theme_stylebox("hover"))
	toggle.add_theme_icon_override("checked", _switch_icon(true))
	toggle.add_theme_icon_override("unchecked", _switch_icon(false))
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.text = "  " + title
	toggle.toggled.connect(_toggle_changed.bind(key))
	position_control(toggle, rect)
	_controls[key] = toggle

func _switch_icon(enabled: bool) -> GradientTexture2D:
	var icon: GradientTexture2D = GradientTexture2D.new()
	icon.width = 62
	icon.height = 23
	icon.gradient = Gradient.new()
	icon.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	icon.gradient.offsets = [0.0, 0.38, 0.62, 1.0]
	icon.gradient.colors = [EDGE, EDGE, CYAN, CYAN] if enabled else [SOFT, Color("#253c50"), Color("#253c50"), Color("#253c50")]
	return icon

func _slider(page: Control, index: int, key: StringName, title: String, help: String) -> void:
	var slider: HSlider = HSlider.new()
	page.add_child(slider)
	slider.name = key
	var y: float = _row(page, index, title, help)
	_setup_slider(slider, page, key, Rect2(1110, y, 295, 54), y + 27)

func _setup_slider(slider: HSlider, page: Control, key: StringName, rect: Rect2, readout_y: float) -> void:
	var limits: Vector2i = GamePreferences.RANGES.get(key, Vector2i(0, 100))
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = 1
	slider.value_changed.connect(_slider_changed.bind(key))
	slider.drag_started.connect(_start_drag)
	slider.drag_ended.connect(_finish_drag)
	style_slider(slider)
	position_control(slider, rect)
	_controls[key] = slider
	_readouts[key] = label(page, Rect2(388 if slider == master else 1404, readout_y - 24, 106, 48), "", 26, CYAN, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)


func _select(index: int) -> void:
	_page = posmod(index, PAGES.size())
	for i: int in _tabs.size():
		_pages[i].visible = i == _page
		var style: StyleBoxFlat = box(Color("#14344a") if i == _page else Color("#091927"), EDGE, 0)
		if i == _page:
			style.border_color = CYAN
			style.border_width_bottom = 4
		_tabs[i].add_theme_stylebox_override("normal", style)
		_tabs[i].add_theme_color_override("font_color", CYAN if i == _page else SOFT)
	_reset.text = "Reset " + PAGES[_page].to_lower()
	_refresh()

func _refresh() -> void:
	for key: StringName in _controls:
		var control: Control = _controls[key]
		var value: Variant = _prefs.values[key]
		if control is HSlider:
			var amount: float = float(value) * (100.0 if GamePreferences.VOLUMES.has(key) else 1.0)
			(control as HSlider).set_value_no_signal(amount)
			_readouts[key].text = "%d%%" % roundi(amount)
		elif control is CheckButton:
			var toggle: CheckButton = control as CheckButton
			var motion_changed_now: bool = toggle == _motion and toggle.button_pressed != bool(value)
			toggle.set_pressed_no_signal(bool(value))
			if toggle == _motion or toggle == _fullscreen:
				if toggle == _fullscreen:
					toggle.set_pressed_no_signal(_pending_fullscreen if _deadline > 0 else _prefs.is_fullscreen())
				if motion_changed_now:
					motion_changed.emit()
			else:
				toggle.text = "  On" if value else "  Off"
		else:
			var choice: Button = control as Button
			choice.disabled = key == &"window_size" and (_fullscreen.button_pressed or _prefs.usable_sizes().is_empty())
			choice.text = "Desktop" if choice.disabled else _choice_text(key, get_window().size if key == &"window_size" else value) + "    ▾"
	for key: StringName in _bindings:
		_bindings[key].text = OS.get_keycode_string(_prefs.keys[key])
	_status.text = "Select a keyboard key to rebind it. Matching keys swap." if _page == 3 else "Changes save automatically."
	if _prefs.save_error != Error.OK:
		_status.text = "Could not save options. Changes only apply this session."

func _choice_text(key: StringName, value: Variant) -> String:
	match key:
		&"window_size":
			return "%d × %d" % [value.x, value.y]
		&"fps":
			return "%d FPS" % value if value else "Unlimited"
	return GamePreferences.AA[value]

func _start_drag() -> void:
	_dragging = true

func _finish_drag(_value_changed: bool) -> void:
	_dragging = false
	_prefs.save()
	_refresh()

func _slider_changed(amount: float, key: StringName) -> void:
	if GamePreferences.VOLUMES.has(key):
		_prefs.change(key, amount / 100.0, not _dragging)
	else:
		_prefs.change(key, roundi(amount), not _dragging)

func _toggle_changed(enabled: bool, key: StringName) -> void:
	if key == &"fullscreen":
		_preview_display(enabled)
		return
	_prefs.change(key, enabled)
	if key == &"hangar_motion":
		motion_changed.emit()

func _choices(key: StringName) -> Array:
	match key:
		&"window_size":
			return _prefs.usable_sizes()
		&"fps":
			return GamePreferences.FRAME_RATES
	return range(GamePreferences.AA.size())

func _choose(key: StringName, title: String) -> void:
	var items: Array = _choices(key)
	var current: Variant = get_window().size if key == &"window_size" else _prefs.values[key]
	var height: float = 179 + 62 * items.size()
	var panel: Panel = popup(title, Vector2(640, height), CYAN)
	var buttons: Array[Button] = []
	for i: int in items.size():
		var item: Variant = items[i]
		buttons.append(button(panel, Rect2(36, 86 + 62 * i, 568, 54), _choice_text(key, item), _pick.bind(key, item), item == current))
	buttons.append(button(panel, Rect2(36, height - 74, 568, 50), "Cancel", _cancel_dialog))
	cycle(buttons)
	buttons[maxi(0, items.find(current))].grab_focus()

func _pick(key: StringName, value: Variant) -> void:
	dismiss()
	if key == &"window_size":
		if get_window().size != value:
			_preview_display(false, value)
		return
	_prefs.change(key, value)

func _preview_display(fullscreen: bool, size: Vector2i = Vector2i.ZERO) -> void:
	var window: Window = get_window()
	_old_mode = window.mode
	_old_position = window.position
	_old_size = window.size
	_pending_size = size
	_pending_fullscreen = fullscreen
	_deadline = Time.get_ticks_msec() + DISPLAY_TIMEOUT_MS
	_prefs.set_window(fullscreen, size)
	var panel: Panel = popup("Keep this display?", Vector2(760, 262))
	_prompt = paragraph(panel, Rect2(36, 73, 690, 82), "")
	var revert: Button = button(panel, Rect2(36, 174, 329, 58), "Revert", _cancel_dialog)
	var keep: Button = button(panel, Rect2(385, 174, 339, 58), "Keep", _keep_display, true)
	cycle([revert, keep])
	revert.grab_focus()
	set_process(true)
	_process(0.0)

func _process(_delta: float) -> void:
	var left: int = _deadline - Time.get_ticks_msec()
	if left <= 0:
		_cancel_dialog()
	else:
		_prompt.text = "Reverting to the previous display in %d seconds." % ceili(left / 1000.0)

func _keep_display() -> void:
	set_process(false)
	_deadline = 0
	if _pending_size != Vector2i.ZERO:
		_prefs.change(&"window_size", _pending_size, false)
	_prefs.change(&"fullscreen", _prefs.is_fullscreen())
	dismiss()

func _cancel_dialog() -> void:
	if dialog == null:
		return
	if _deadline > 0:
		set_process(false)
		_deadline = 0
		var window: Window = get_window()
		if DisplayServer.get_name() != "headless":
			window.mode = _old_mode
			if _old_mode == Window.MODE_WINDOWED:
				window.size = _old_size
				window.position = _old_position
		_refresh()
	_capture = &""
	dismiss(is_visible_in_tree())

func _ask_key(action: StringName) -> void:
	_capture = action
	var title: String = ACTION_LABELS[GamePreferences.ACTIONS.find(action)]
	var panel: Panel = popup("Bind key   /   " + title, Vector2(760, 292), CYAN)
	_prompt = paragraph(panel, Rect2(36, 74, 690, 104), "Press a new key. If another action uses it, the two keys will swap. Esc cancels.")
	button(panel, Rect2(36, 202, 688, 56), "Cancel", _cancel_dialog).grab_focus()

func _ask_reset() -> void:
	var sections: Array[String] = ["sync, frame limit and graphics quality", "all volume levels and background muting", "mouse and controller steering", "the eight flight keys"]
	confirm("Reset " + PAGES[_page].to_lower() + "?", "Restore " + sections[_page] + " to their original defaults?", "Reset", _reset_page)

func _reset_page() -> void:
	if _page == 3:
		_prefs.reset_keys()
		return
	var section: String = PAGES[_page].to_lower()
	for key: StringName in GamePreferences.DEFAULTS[section]:
		if key not in [&"fullscreen", &"window_size", &"hangar_motion"]:
			_prefs.change(key, GamePreferences.DEFAULTS[section][key], false)
	_prefs.save()
	_refresh()

func _navigation() -> Array[Control]:
	var result: Array[Control] = []
	if dialog != null:
		for node: Node in dialog.get_children():
			if node is Button:
				result.append(node as Button)
		return result
	result.assign([master, _fullscreen, _motion, camera_button, _tabs[_page]])
	for node: Node in _pages[_page].get_children():
		if node is HSlider or (node is Button and not (node as Button).disabled):
			result.append(node as Control)
	result.append_array([_reset, _done])
	return result

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (camera_panel != null and camera_panel.visible):
		return
	if event is InputEventMouse:
		return
	var keyboard: InputEventKey = event as InputEventKey
	var code: Key = KEY_NONE
	if keyboard != null:
		if not keyboard.pressed:
			return
		code = keyboard.physical_keycode if keyboard.physical_keycode != KEY_NONE else keyboard.keycode
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		get_viewport().set_input_as_handled()
		if absf(motion.axis_value) < 0.35:
			_axis_held = false
			return
		if _axis_held or absf(motion.axis_value) < 0.6:
			return
		_axis_held = true
	elif not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if code == KEY_ESCAPE or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if not event.is_echo():
			if dialog != null:
				_cancel_dialog()
			else:
				_close()
		return
	if _capture != &"":
		if keyboard != null and not keyboard.echo:
			if GamePreferences.valid_key(code):
				_prefs.bind_key(_capture, code)
				_cancel_dialog()
			else:
				_prompt.text = "That key is reserved. Try another key or press Esc to cancel."
		elif event.is_action_pressed("ui_accept"):
			_cancel_dialog()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var controls: Array[Control] = _navigation()
	var index: int = controls.find(focused)
	if index < 0:
		controls[0].grab_focus()
		return
	var joy: InputEventJoypadButton = event as InputEventJoypadButton
	if dialog == null and joy != null and joy.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_select(_page + (-1 if joy.button_index == JOY_BUTTON_LEFT_SHOULDER else 1))
		_tabs[_page].grab_focus()
		return
	if code in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER] or event.is_action_pressed("ui_accept"):
		if not event.is_echo() and focused is Button:
			var target: Button = focused as Button
			if target.toggle_mode:
				target.button_pressed = not target.button_pressed
			target.pressed.emit()
		return
	var left: bool = code == KEY_LEFT or event.is_action_pressed("ui_left")
	var right: bool = code == KEY_RIGHT or event.is_action_pressed("ui_right")
	if left or right:
		var step: int = -1 if left else 1
		if focused is HSlider:
			var slider: HSlider = focused as HSlider
			slider.value += slider.step * step
		elif focused in _tabs:
			_select(_page + step)
			_tabs[_page].grab_focus()
		elif focused is CheckButton and not event.is_echo():
			(focused as CheckButton).button_pressed = right
		elif dialog != null or focused in [_done, _reset]:
			controls[posmod(index + step, controls.size())].grab_focus()
		else:
			_tabs[_page].grab_focus()
		return
	var up: bool = code == KEY_UP or event.is_action_pressed("ui_up") or (code == KEY_TAB and keyboard.shift_pressed)
	if up or code == KEY_TAB or code == KEY_DOWN or event.is_action_pressed("ui_down"):
		controls[posmod(index + (-1 if up else 1), controls.size())].grab_focus()
