extends Node3D
class_name HangarPreview

## Bay 07 is a visual set, not a second instance of the gameplay ship.
## Keep its landing gear, framing and performances out of flight resources.
const PORTRAITS: Dictionary[StringName, PackedScene] = {
	&"laura": preload("res://scenes/main_menu/laura.tscn"),
	&"trey": preload("res://scenes/main_menu/trey.tscn"),
	&"roman": preload("res://scenes/main_menu/roman.tscn"),
	&"cami": preload("res://scenes/main_menu/cami.tscn"),
	&"captain": preload("res://scenes/main_menu/captain.tscn"),
}
const PARKED: Dictionary[StringName, PackedScene] = {
	&"starter_fighter": preload("res://scenes/main_menu/parked/starter_fighter.tscn"),
	&"heavy_bruiser": preload("res://scenes/main_menu/heavy_bruiser.tscn"),
	&"drone_carrier": preload("res://scenes/main_menu/parked/drone_carrier.tscn"),
	&"shrike": preload("res://scenes/main_menu/parked/shrike.tscn"),
	&"meridian": preload("res://scenes/main_menu/parked/meridian.tscn"),
}

const PAN_HEIGHT: float = 0.0265
const TRAVEL: float = 10.8
const LIFT_SECONDS: float = 0.75
const STEP_SECONDS: float = 0.24
const TURN_SPEED: float = TAU / 68.0
const ARRIVAL_TURN: float = PI / 4.0

@onready var _lift: MeshInstance3D = $Bay07/ShipLift
@onready var _deck_y: float = _lift.position.y
@onready var _portrait: Node3D = $Portrait
@onready var _mark: Transform3D = _portrait.transform
@onready var _camera: Camera3D = $Camera3D

var _pilot_id: StringName = &""
var _ship_id: StringName = &""
var _wanted_pilot: StringName = &""
var _wanted_ship: StringName = &""
var _hull_scene: PackedScene
var _idle: AnimationPlayer
var _depth: float = 0.0
var _step: float = 0.0

func _ready() -> void:
	set_process(false)

func set_selection(pilot: PilotDef, ship: ShipDef) -> void:
	_wanted_pilot = pilot.get_pilot_id() if pilot != null else &""
	_wanted_ship = ship.get_ship_id() if ship != null else &""
	_hull_scene = PARKED.get(_wanted_ship)
	if _hull_scene == null and ship != null and ship.visuals != null:
		_hull_scene = ship.visuals.model_scene

	# Initial display, empty selections and reduced motion never queue a swap.
	if not is_processing() or _pilot_id == &"" or _wanted_pilot == &"":
		_step = 0.0
		_portrait.transform = _mark
		_change_pilot()
	if not is_processing() or _ship_id == &"" or _wanted_ship == &"":
		_park()

func set_playback(active: bool, motion: bool) -> void:
	set_process(active and motion)
	if not is_processing():
		_step = 0.0
		_portrait.transform = _mark
		_change_pilot()
		_park()
		if _idle != null:
			_idle.seek(0.0, true)
			_idle.pause()
	elif _idle != null and not _idle.is_playing():
		_idle.play(&"idle")

func _process(delta: float) -> void:
	# Each transition has only one target. Reversing a pick retraces the
	# current move instead of queuing another pair of tweens or models.
	if _pilot_id != _wanted_pilot or _step > 0.0:
		_step = move_toward(_step, 1.0 if _pilot_id != _wanted_pilot else 0.0, delta / STEP_SECONDS)
		if _step == 1.0:
			_change_pilot()
		var t: float = smoothstep(0.0, 1.0, _step)
		_portrait.transform = _mark
		_portrait.position += _camera.basis.x * (1.55 * t)
		_portrait.position.y += sin(t * PI) * 0.03
		_portrait.rotate_y(0.38 * t)

	if _ship_id == &"":
		return
	_lift.rotation.y = wrapf(_lift.rotation.y + TURN_SPEED * delta, -PI, PI)
	if _ship_id == _wanted_ship and _depth == 0.0:
		return
	var descending: bool = _ship_id != _wanted_ship
	var previous: float = smoothstep(0.0, 0.75, _depth)
	_depth = move_toward(_depth, 1.0 if descending else 0.0, delta / LIFT_SECONDS)
	# Ease at deck height, not underground. Most of the turn should be visible.
	_lift.position.y = _deck_y - _depth * _depth * TRAVEL
	_lift.rotation.y += absf(smoothstep(0.0, 0.75, _depth) - previous) * ARRIVAL_TURN
	if _depth == 1.0:
		# The tallest hull is now below the sightline past the rim.
		_change_ship()
		_lift.rotation.y = -ARRIVAL_TURN

func _park() -> void:
	_depth = 0.0
	_lift.position.y = _deck_y
	_lift.rotation.y = 0.0
	_change_ship()

func _change_pilot() -> void:
	if _pilot_id == _wanted_pilot:
		return
	_pilot_id = _wanted_pilot
	_idle = null
	if _portrait.get_child_count() > 0:
		_portrait.get_child(0).free()
	var scene: PackedScene = PORTRAITS.get(_pilot_id)
	if scene == null:
		return
	var actor: Node3D = scene.instantiate() as Node3D
	# Small shifts along the gallery keep the handheld props clear of the caption.
	match _pilot_id:
		&"laura":
			actor.position = Vector3(0.0, 0.0, -0.27)
		&"roman":
			actor.position = Vector3(0.045, 0.0, -0.25)
		&"cami", &"captain":
			actor.position = Vector3(0.046, 0.0, -0.068)
	_portrait.add_child(actor)
	_idle = actor.get_node("AnimationPlayer") as AnimationPlayer
	_idle.play(&"idle")
	_idle.advance(0.0)
	if not is_processing():
		_idle.pause()

func _change_ship() -> void:
	if _ship_id == _wanted_ship:
		return
	_ship_id = _wanted_ship
	if _lift.get_child_count() > 0:
		_lift.get_child(0).free()
	if _hull_scene == null:
		return
	var model: Node = _hull_scene.instantiate()
	if not model is MeshInstance3D:
		model.free()
		return
	var hull: MeshInstance3D = model as MeshInstance3D
	hull.name = "Hull"
	_lift.add_child(hull)
	var skids: MeshInstance3D = hull.get_node_or_null("Skids") as MeshInstance3D
	var base_y: float = skids.get_aabb().position.y if skids != null else hull.get_aabb().position.y
	var size: float = 1.0
	var offset: Vector3 = Vector3.ZERO
	var yaw: float = 140.0
	match _ship_id:
		&"heavy_bruiser":
			yaw = 170.0
		&"starter_fighter":
			size = 1.1
		&"shrike":
			yaw = 185.0
		&"drone_carrier":
			# The asymmetric carrier's flight origin is on the command pod.
			offset = Vector3(2.7, 0.0, 0.49)
			size = 0.75
	hull.rotation_degrees.y = yaw
	hull.scale = Vector3.ONE * size
	hull.position = hull.basis * offset + Vector3.UP * (PAN_HEIGHT - base_y * size)
