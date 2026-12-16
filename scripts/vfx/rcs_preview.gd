extends Node3D
## F6: an isolated firing test with the same hull markers and gas as flight.
## The scripted effort sweep runs independently of player input.

const RcsVisualController = preload("res://scripts/vfx/rcs_visual_controller.gd")
const HULLS: Array[String] = ["starter_fighter", "heavy_bruiser", "drone_carrier", "shrike", "meridian"]
const NAMES: Array[String] = ["Kestrel", "Rampart", "Drone Carrier", "Shrike", "Meridian"]
const MODES: Array[String] = ["Lateral", "Yaw", "Roll", "Pitch", "Braking"]
const CAMERAS: Array[String] = ["Quarter", "Detail", "Chase"]
const FOCUS: Array[NodePath] = [^"RCS/ForeSidePort", ^"RCS/ForeSidePort", ^"RCS/AftTopPort", ^"RCS/ForeTopPort", ^"RCS/BowPort"]
const AXES: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.RIGHT, Vector3.BACK]
const PERIOD: float = 2.8
const ACCENT: Color = Color("90e9ff")
const DIM: Color = Color("a3bcd1")

@onready var _camera: Camera3D = $Camera
@onready var _readout: Control = $HUD/Readout

var _layout: Node3D
var _jets: RcsVisualController
var _center: Vector3
var _span: float
var _hull: int = 0
var _view: int = 0
var _mode: int = 0
var _clock: float = 0.0
var _effort: float = 0.0

func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_readout.draw.connect(_draw_readout)
	_select_hull(0)

func _select_hull(index: int) -> void:
	if _layout != null:
		_layout.hide()
		_layout.queue_free()
	_hull = index
	var ship: ShipDef = load("res://content/data/ships/%s.tres" % HULLS[index]) as ShipDef
	_layout = ship.visuals.layout_scene.instantiate() as Node3D
	add_child(_layout)
	var hull: MeshInstance3D = ship.visuals.model_scene.instantiate() as MeshInstance3D
	_layout.get_node(ship.visuals.model_marker_path).add_child(hull)
	var bounds: AABB = hull.get_aabb()
	_center = bounds.get_center()
	_span = bounds.get_longest_axis_size()
	_jets = RcsVisualController.new(_layout.get_node(^"RCS") as Node3D)
	_pose(0.05)

func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_select_hull(key.keycode - KEY_1)
		KEY_C:
			_view = (_view + 1) % CAMERAS.size()
		KEY_LEFT, KEY_RIGHT:
			_mode = posmod(_mode + (1 if key.keycode == KEY_RIGHT else -1), MODES.size())
			_clock = 0.0
			_jets.reset()
			_pose(0.05)
		KEY_SPACE:
			set_process(not is_processing())
		KEY_H:
			$HUD.visible = not $HUD.visible
		_:
			return
	_pose(0.0)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_clock += delta
	if _clock >= PERIOD:
		_clock -= PERIOD
		_mode = (_mode + 1) % MODES.size()
	_pose(delta)

func _pose(delta: float) -> void:
	# A smooth excursion and return. Effort follows acceleration, not motion:
	# the opposing bank lights as the hull slows, before it reverses direction.
	var phase: float = TAU * minf(_clock / (PERIOD - 0.24), 1.0)
	var cycle: float = cos(phase)
	var amount: float = (1.0 - cycle) * 0.5
	_effort = signf(cycle) * smoothstep(0.4, 0.9, absf(cycle))
	if _clock > PERIOD - 0.24:
		_effort = 0.0
	var rotating: bool = _mode >= 1 and _mode <= 3
	var turn: Vector3 = AXES[_mode] if rotating else Vector3.ZERO
	var travel: Vector3 = Vector3.ZERO if rotating else AXES[_mode]
	_jets.advance(delta, travel * _effort, turn * _effort)
	_layout.rotation = turn * amount * 0.53
	_layout.position = travel * _span * amount * 0.06 - _layout.basis * _center

	var aim: Vector3 = Vector3.ZERO
	var offset: Vector3 = Vector3(-0.98, 0.86, -1.28)
	if _view == 1:
		var focus: Node3D = _layout.get_node_or_null(FOCUS[_mode]) as Node3D
		if focus != null:
			aim = focus.global_position
		offset = _layout.basis * Vector3(-0.21, 0.24, -0.43)
	elif _view == 2:
		offset = Vector3(0.18, 0.74, 1.76)
	_camera.look_at_from_position(aim + offset * _span, aim)
	_readout.queue_redraw()

func _draw_readout() -> void:
	var font: Font = _readout.get_theme_font(&"font")
	var edge: float = _readout.size.x - 34.0
	var bottom: float = _readout.size.y - 32.0
	var state: String = "RCS    /    PULSE TEST" if is_processing() else "RCS    /    PAUSED"
	if _view == 1:
		_readout.draw_rect(Rect2(22, 13, 264, 78), Color("030b17cf"))
		_readout.draw_rect(Rect2(edge - 205, 13, 220, 62), Color("030b17cf"))
	_readout.draw_string(font, Vector2(34, 38), state, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ACCENT)
	_readout.draw_string(font, Vector2(33, 78), NAMES[_hull], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	_readout.draw_string(font, Vector2(edge - 210, 40), MODES[_mode].to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 210, 17, Color.WHITE)
	_readout.draw_rect(Rect2(edge - 190, 57, 190, 4), Color("2c4156"))
	_readout.draw_rect(Rect2(edge - 95 + minf(0, _effort * 95), 57, absf(_effort) * 95, 4), ACCENT)
	_readout.draw_rect(Rect2(edge - 96, 54, 2, 10), Color.WHITE)
	var help: String = "1–5   Hull       ← →   Test       C   %s       Space   Pause       H   Hide" % CAMERAS[_view]
	_readout.draw_rect(Rect2(22, bottom - 25, font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24, 37), Color("030b17cf"))
	_readout.draw_string(font, Vector2(34, bottom), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DIM)
