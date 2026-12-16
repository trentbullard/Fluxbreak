extends Node3D
## Run thruster_preview.tscn with F6. This stage never starts a run or edits a loadout.

const JetStream = preload("res://scripts/vfx/jet_stream.gd")
const Bluewake = preload("res://scripts/vfx/bluewake.gd")
const NAMES: Array[String] = ["Slipstream", "Shockline", "Overburn", "Bluewake"]
const VIEWS: Array[String] = ["Quarter", "Close", "Chase", "Outlets"]
const COLORS: Array[Color] = [Color("61f3de"), Color("72ccff"), Color("ffad64"), Color("64adff")]
const PERIOD: float = 8.0
enum Tool { CAMERA = 4, HEAT, BACKGROUND }

## Drop a ship's exhaust resource here, then run F6 to audition it in slot 4.
@export var bluewake_profile: BluewakeProfile

@onready var _ship: MeshInstance3D = $Kestrel
@onready var _jets: Array[JetStream] = [$Kestrel/Port, $Kestrel/Starboard]
@onready var _camera: Camera3D = $Camera
@onready var _spill: OmniLight3D = $Kestrel/Spill
@onready var _readout: Control = $Display/Readout
@onready var _choices: HBoxContainer = $Display/Readout/Choices

var _profile: JetStream.Profile = JetStream.Profile.BLUEWAKE
var _view: int = 0
var _refraction: bool = true
var _clock: float = 0.0
var _power: float = 0.0
var _buttons: Array[Button] = []
var _coast_velocity: Vector3 = Vector3.FORWARD * 15.0
var _bell: StandardMaterial3D

func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if bluewake_profile == null:
		bluewake_profile = BluewakeProfile.new()
	_bell = Bluewake.make_bell(bluewake_profile)
	for jet: JetStream in _jets:
		jet.setup_bluewake(bluewake_profile, Vector3.LEFT if jet.position.x < 0.0 else Vector3.RIGHT)
	_readout.draw.connect(_draw_readout)
	for i: int in NAMES.size() + Tool.size():
		var button: Button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_choose.bind(i))
		_choices.add_child(button)
		_buttons.append(button)
	_configure()
	_process(0.0)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_choose(key.keycode - KEY_1)
		KEY_C:
			_choose(Tool.CAMERA)
		KEY_H:
			_choose(Tool.HEAT)
		KEY_B:
			_choose(Tool.BACKGROUND)
		KEY_SPACE:
			set_process(not is_processing())
			_readout.queue_redraw()
		_:
			return
	get_viewport().set_input_as_handled()

func _choose(index: int) -> void:
	match index:
		Tool.CAMERA:
			var view_count: int = VIEWS.size() if _profile == JetStream.Profile.BLUEWAKE else VIEWS.size() - 1
			_view = (_view + 1) % view_count
		Tool.HEAT:
			_refraction = not _refraction
		Tool.BACKGROUND:
			$Planet.visible = not $Planet.visible
		_:
			_profile = index as JetStream.Profile
			if _profile != JetStream.Profile.BLUEWAKE and _view == 3:
				_view = 2
	_configure()
	if not is_processing():
		_process(0.0)

func _configure() -> void:
	for jet: JetStream in _jets:
		jet.configure(_profile, _refraction)
	var hybrid: bool = _profile == JetStream.Profile.BLUEWAKE
	Bluewake.set_bells(_ship, _bell if hybrid else null)
	_spill.light_color = bluewake_profile.tint(COLORS[_profile]) if hybrid else COLORS[_profile]
	for i: int in _buttons.size():
		var button: Button = _buttons[i]
		if i < NAMES.size():
			button.text = "%d    %s" % [i + 1, NAMES[i]]
		elif i == Tool.CAMERA:
			button.text = "C    " + VIEWS[_view]
		elif i == Tool.HEAT:
			var heat: bool = _refraction and (not hybrid or bluewake_profile.heat_distortion > 0.0)
			button.text = "H    Heat " + ("on" if heat else "off")
		else:
			button.text = "B    " + ("Orbit" if $Planet.visible else "Space")
		var accent: Color = COLORS[_profile] if i == _profile else Color("b7cedb")
		var base: StyleBoxFlat = StyleBoxFlat.new()
		base.bg_color = Color("07111cef")
		base.border_color = accent
		base.border_width_bottom = 2 if i == _profile else 0
		base.content_margin_left = 12.0
		base.content_margin_right = 12.0
		base.set_corner_radius_all(4)
		button.add_theme_color_override("font_color", accent)
		button.add_theme_stylebox_override("normal", base)
		var hover: StyleBoxFlat = base.duplicate() as StyleBoxFlat
		hover.bg_color = Color("1d3547")
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, PERIOD)
	var phase: float = TAU * _clock / PERIOD
	var turn: float = sin(phase)
	var bank: float = cos(phase)
	var boost: float = smoothstep(1.3, 2.5, _clock) * (1.0 - smoothstep(4.8, 6.3, _clock))
	_power = 0.54 + 0.46 * boost
	var hybrid: bool = _profile == JetStream.Profile.BLUEWAKE
	if hybrid and _clock >= 5.55 and _clock < 6.72:
		_power = 0.0
	if Input.is_key_pressed(KEY_UP):
		_power = 1.0
	elif Input.is_key_pressed(KEY_DOWN):
		_power = 0.0
	# Let velocity lag the heading during each reversal so the expelled gas
	# follows the previous path rather than rotating rigidly with the engines.
	var heading: Basis = Basis(Vector3.UP, 0.86 * turn)
	var travel: Basis = Basis(Vector3.UP, 0.86 * sin(phase - 0.51))
	if not hybrid or _power > 0.0:
		_coast_velocity = -travel.z * (10.0 + 9.0 * _power)
	_ship.position += _coast_velocity * delta
	$Planet.position = _ship.position + Vector3.DOWN * 515.0
	_ship.basis = heading * Basis(Vector3.RIGHT, 0.13 * sin(2.0 * phase)) * Basis(Vector3.BACK, 0.58 * bank)
	_spill.light_energy = _power * (2.0 + 0.18 * sin(27.0 * _clock))
	if hybrid:
		_spill.light_energy *= bluewake_profile.intensity
		_bell.emission_energy_multiplier = (0.13 + 2.0 * _power) * bluewake_profile.intensity
	var orbit: Basis = heading * Basis(Vector3.BACK, 0.42 * bank)
	match _view:
		0:
			var aim: Vector3 = _ship.position + _ship.basis.z * 2.8
			var offset: Vector3 = Vector3(-16.5, 10.8, 10.2 + 2.5 * turn)
			_camera.fov = 41.0
			_camera.look_at_from_position(aim + orbit * offset, aim)
		1:
			var aim: Vector3 = _ship.position + _ship.basis.z * (6.6 if hybrid else 7.75)
			_camera.fov = 28.0 if hybrid else 39.0
			_camera.look_at_from_position(aim + orbit * Vector3(-8.6, 5.7, 4.5), aim)
		2:
			var aim: Vector3 = _ship.position + heading.z * 4.5
			_camera.fov = 55.0
			_camera.look_at_from_position(aim + heading * Vector3(0, 6.5, 17.5), aim)
		3:
			var aim: Vector3 = _ship.position + _ship.basis.z * 5.8
			var rear: Basis = _ship.basis * Basis(Vector3.BACK, -0.16 * bank)
			var offset: Vector3 = Vector3(-5.25 + 1.25 * bank, 2.8, 13.5)
			_camera.fov = 16.0
			_camera.look_at_from_position(aim + rear * offset, aim, rear.y)
	for jet: JetStream in _jets:
		jet.advance(delta, _power, _camera)
	_readout.queue_redraw()

func _draw_readout() -> void:
	var font: Font = _readout.get_theme_default_font()
	var accent: Color = COLORS[_profile]
	var right: float = _readout.size.x - 36.0
	_readout.draw_string(font, Vector2(36, 42), "KESTREL    /    EXHAUST STUDY", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, accent)
	_readout.draw_string(font, Vector2(35, 85), "0%d    %s" % [_profile + 1, NAMES[_profile]], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	var state: String = "BOOST" if _power > 0.78 else "CRUISE"
	if _power == 0.0:
		state = "COAST"
	if not is_processing():
		state = "PAUSED"
	_readout.draw_string(font, Vector2(right - 190, 42), "%s     %d%%" % [state, roundi(_power * 100)], HORIZONTAL_ALIGNMENT_RIGHT, 190, 14, Color.WHITE)
	for i: int in 20:
		var color: Color = accent if i < roundi(_power * 20) else Color("324459")
		_readout.draw_rect(Rect2(right - 178 + i * 9, 55, 7, 6), color)
