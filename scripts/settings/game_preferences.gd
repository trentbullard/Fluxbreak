class_name GamePreferences
extends RefCounted

## One session shared by both menus and live flight. This is deliberately
## independent of the pilot save, run state and the camera's six settings.
signal changed
signal bindings_changed

const PATH: String = "user://menu_settings.cfg"
const VOLUMES: Dictionary[StringName, StringName] = {
	&"master_volume": &"Master", &"music": &"Music", &"effects": &"Effects",
	&"engines": &"Engines", &"alarms": &"Alarms",
}
const FRAME_RATES: Array[int] = [0, 30, 60, 90, 120, 144, 165, 240]
const AA: Array[String] = ["Off", "FXAA", "MSAA 2×", "MSAA 4×", "MSAA 8×"]
const SIZES: Array[Vector2i] = [
	Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)
]
const DEFAULTS: Dictionary = {
	"audio": {&"master_volume": 1.0, &"music": 1.0, &"effects": 1.0, &"engines": 1.0, &"alarms": 1.0, &"mute_unfocused": false},
	"display": {&"fullscreen": false, &"hangar_motion": true, &"window_size": Vector2i.ZERO, &"vsync": true, &"fps": 0, &"aa": 0, &"render_scale": 100},
	"flight": {&"mouse_gain": 100, &"mouse_invert": false, &"stick_gain": 100, &"stick_invert": false, &"stick_deadzone": 20},
}
const RANGES: Dictionary[StringName, Vector2i] = {
	&"mouse_gain": Vector2i(25, 250), &"stick_gain": Vector2i(25, 250),
	&"stick_deadzone": Vector2i(0, 50), &"render_scale": Vector2i(50, 100),
}
const ACTIONS: Array[StringName] = [
	&"thrust", &"reverse", &"strafe_left", &"strafe_right",
	&"roll_left", &"roll_right", &"boost", &"hull_repair"
]

static var _instance: GamePreferences
var values: Dictionary = {}
var keys: Dictionary[StringName, Key] = {}
var save_error: Error = OK
var _config: ConfigFile = ConfigFile.new()
var _window: Window
var _unfocused: bool = false

static func shared() -> GamePreferences:
	if _instance == null:
		_instance = GamePreferences.new()
	return _instance

func _init() -> void:
	_config.load(PATH)
	for section: String in DEFAULTS:
		for key: StringName in DEFAULTS[section]:
			var fallback: Variant = DEFAULTS[section][key]
			values[key] = _sanitize(key, _config.get_value(section, key, fallback), fallback)
	keys = default_keys()
	var saved: Dictionary[StringName, Key] = {}
	for action: StringName in ACTIONS:
		var code: Variant = _config.get_value("keys", action, keys[action])
		if code is not int or not valid_key(code) or code in saved.values():
			return # A corrupt map must not strand an action without a binding.
		saved[action] = code as Key
	keys = saved

func _sanitize(key: StringName, value: Variant, fallback: Variant) -> Variant:
	if VOLUMES.has(key):
		if (value is float or value is int) and is_finite(float(value)):
			return clampf(float(value), 0.0, 1.0)
		return fallback
	if typeof(value) != typeof(fallback):
		return fallback
	if RANGES.has(key):
		var bounds: Vector2i = RANGES[key]
		return clampi(int(value), bounds.x, bounds.y)
	if key == &"aa" and (int(value) < 0 or int(value) >= AA.size()):
		return fallback
	if key == &"fps" and not FRAME_RATES.has(value):
		return fallback
	if key == &"window_size" and not SIZES.has(value):
		return fallback
	return value

func install(window: Window) -> void:
	if _window == window:
		return
	_window = window
	_window.focus_entered.connect(_focus_changed.bind(false))
	_window.focus_exited.connect(_focus_changed.bind(true))
	for bus: StringName in VOLUMES.values():
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	for key: StringName in values:
		# Don't change a launcher override or a hand-sized window on startup
		# unless the player has actually chosen a display preference.
		if _config.has_section_key("display", key) or not DEFAULTS.display.has(key):
			_apply(key)
	if DisplayServer.get_name() != "headless":
		var size: Vector2i = values.window_size
		if size != Vector2i.ZERO and usable_sizes().has(size):
			set_window(false, size)
		if _config.has_section_key("display", "fullscreen"):
			set_window(values.fullscreen)
		else:
			values.fullscreen = is_fullscreen()
	_apply_keys()

func change(key: StringName, value: Variant, persist: bool = true) -> void:
	for section: String in DEFAULTS:
		if DEFAULTS[section].has(key):
			values[key] = _sanitize(key, value, DEFAULTS[section][key])
			_config.set_value(section, key, values[key])
			_apply(key)
			if persist:
				save()
			changed.emit()
			return

func save() -> void:
	save_error = _config.save(PATH)

func _focus_changed(unfocused: bool) -> void:
	_unfocused = unfocused
	_apply(&"master_volume")

func _apply(key: StringName) -> void:
	if VOLUMES.has(key):
		var level: float = values[key]
		if key == &"master_volume" and _unfocused and values.mute_unfocused:
			level = 0.0
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(VOLUMES[key]), level)
		return
	match key:
		&"mute_unfocused":
			_apply(&"master_volume")
		&"vsync":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
		&"fps":
			Engine.max_fps = values.fps
		&"render_scale":
			_window.scaling_3d_scale = float(values.render_scale) / 100.0
		&"aa":
			_window.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if values.aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
			_window.msaa_3d = maxi(0, int(values.aa) - 1) as Viewport.MSAA
		&"stick_deadzone":
			for axis: StringName in [&"pitch_up", &"pitch_down", &"yaw_left", &"yaw_right"]:
				InputMap.action_set_deadzone(axis, float(values.stick_deadzone) / 100.0)

func is_fullscreen() -> bool:
	return _window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func usable_sizes() -> Array[Vector2i]:
	if DisplayServer.get_name() == "headless":
		return SIZES.duplicate()
	var room: Vector2i = DisplayServer.screen_get_usable_rect(_window.current_screen).size
	var frame: Vector2i = _window.get_size_with_decorations() - _window.size
	var result: Array[Vector2i] = []
	for size: Vector2i in SIZES:
		if size.x + frame.x <= room.x and size.y + frame.y <= room.y:
			result.append(size)
	return result

## The panel persists a mode or size only after the player confirms it.
func set_window(fullscreen: bool, size: Vector2i = Vector2i.ZERO) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if not fullscreen and size != Vector2i.ZERO:
		var work: Rect2i = DisplayServer.screen_get_usable_rect(_window.current_screen)
		_window.size = size
		_window.position = work.get_center() - _window.size / 2

static func default_keys() -> Dictionary[StringName, Key]:
	var result: Dictionary[StringName, Key] = {}
	for action: StringName in ACTIONS:
		var mapping: Dictionary = ProjectSettings.get_setting("input/" + String(action))
		for event: InputEvent in mapping.events:
			if event is InputEventKey:
				result[action] = (event as InputEventKey).physical_keycode
				break
	return result

static func valid_key(code: int) -> bool:
	return code > 0 and code <= KEY_UNKNOWN and code not in [
		KEY_UNKNOWN, KEY_ESCAPE, KEY_TAB, KEY_META, KEY_PRINT, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK
	] and not OS.get_keycode_string(code).is_empty()

func bind_key(action: StringName, code: Key) -> void:
	if not keys.has(action) or not valid_key(code):
		return
	for other: StringName in ACTIONS:
		if keys[other] == code:
			keys[other] = keys[action]
			break
	keys[action] = code
	_save_keys()

func reset_keys() -> void:
	keys = default_keys()
	_save_keys()

func _save_keys() -> void:
	_apply_keys()
	for action: StringName in ACTIONS:
		_config.set_value("keys", action, keys[action])
	save()
	changed.emit()

func _apply_keys() -> void:
	for action: StringName in ACTIONS:
		# Leave analog axes, pad buttons and menu actions alone.
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var binding: InputEventKey = InputEventKey.new()
		binding.physical_keycode = keys[action]
		InputMap.action_add_event(action, binding)
	bindings_changed.emit()
