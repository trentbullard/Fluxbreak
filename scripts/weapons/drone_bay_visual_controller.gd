extends LaserTurretVisualController
class_name DroneBayVisualController

## Holographic assembly effect on the staged model only.
@export var assembly_material: ShaderMaterial

const LOAD_TIME: float = 0.65
const STROKE_TIME: float = 0.36
const RESET_TIME: float = 0.54

@onready var _deck: Node3D = $"Drone Bay Mk I"
@onready var _chassis: MeshInstance3D = _deck.get_node("Chassis")
@onready var _left: MeshInstance3D = _deck.get_node("ClampL")
@onready var _right: MeshInstance3D = _deck.get_node("ClampR")
@onready var _shuttle: MeshInstance3D = _deck.get_node("Shuttle")
@onready var _payload: DroneVisual = _deck.get_node("Payload")
@onready var _release: Vector3 = _deck.transform.affine_inverse() * $Muzzle.position
@onready var _park_z: float = _shuttle.position.z

var _elapsed: float = RESET_TIME
var _drive: Vector2 = Vector2.ZERO
var _reserve: Vector3 = Vector3.ONE

func launch() -> void:
	_elapsed = 0.0

func advance(delta: float, bay: DroneBayWeaponRuntime, remaining: float, slot_index: int) -> void:
	_update_reserve(bay)
	# An immediate launch still kicks the shuttle. Never delay the actual drone
	# or leave the assembly mesh visible on the release tick.
	var loading: bool = _elapsed > 0.0 and remaining > 0.0 and remaining < LOAD_TIME
	if not loading and _elapsed >= RESET_TIME and _left.rotation.z == 0.0 and not _payload.visible:
		return
	var stroke: float = 1.0 - minf(remaining / STROKE_TIME, 1.0) if loading else 0.0
	var ejecting: bool = _elapsed < RESET_TIME
	var spread: float = 0.64 if loading or ejecting else 0.0
	var speed: float = 6.0 if spread > 0.0 else 2.0
	_left.rotation.z = spread if _elapsed == 0.0 else move_toward(_left.rotation.z, spread, speed * delta)
	_right.rotation.z = -_left.rotation.z

	var travel: float = stroke * stroke
	if ejecting:
		var recovery: float = 1.0 - smoothstep(0.08, RESET_TIME, _elapsed)
		travel = maxf(travel, recovery)
	_shuttle.position.z = lerpf(_park_z, _release.z, travel)
	_payload.visible = loading
	if loading:
		_payload.set_slot(slot_index)
		_payload.position = Vector3(0.0, _release.y, lerpf(-0.018, _release.z, stroke * stroke))
		var fill: float = clampf((LOAD_TIME - remaining) / (LOAD_TIME - STROKE_TIME), 0.0, 1.0)
		_payload.material_override = assembly_material if fill < 1.0 else null
		if fill < 1.0:
			_payload.set_instance_shader_parameter(&"fill", fill)

	var drive: Vector2 = Vector2(stroke, 1.0 - smoothstep(0.0, 0.32, _elapsed))
	if drive != _drive:
		_drive = drive
		_chassis.set_instance_shader_parameter(&"drive", drive)
		_left.set_instance_shader_parameter(&"drive", drive)
		_right.set_instance_shader_parameter(&"drive", drive)
	_elapsed = minf(_elapsed + delta, RESET_TIME)

func _update_reserve(bay: DroneBayWeaponRuntime) -> void:
	# Extra slots share the three physical lamps. Each lamp shows the share
	# of its bank's charge actually in the bay, not charge still out in flight.
	var counts: Vector3 = Vector3.ZERO
	var reserve: Vector3 = Vector3.ZERO
	for i: int in bay.get_slot_count():
		var bank: int = i % 3
		counts[bank] += 1.0
		var state: int = bay.get_slot_state(i)
		if state == DroneBayWeaponRuntime.DRONE_STATE_DOCKED or state == DroneBayWeaponRuntime.DRONE_STATE_CHARGING:
			reserve[bank] += bay.get_slot_charge_fraction(i)
	reserve /= counts.max(Vector3.ONE)
	if reserve != _reserve:
		_reserve = reserve
		_chassis.set_instance_shader_parameter(&"reserve", reserve)
