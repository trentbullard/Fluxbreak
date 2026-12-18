@tool
@abstract
extends Node3D
class_name MachineRotorRig

@export_group("Motion")
## How quickly each layer blends toward its next angular velocity.
@export var angular_lerp_rate: float = 2.5
## Animate the model while editing the scene.
@export var preview_in_editor: bool = true

@onready var _rotors: Dictionary[Node3D, Rotor] = create_rotors()

func _ready() -> void:
	set_process(not _rotors.is_empty() and (not Engine.is_editor_hint() or preview_in_editor))

func _process(delta: float) -> void:
	for part: Node3D in _rotors:
		_rotors[part].advance(part, delta)

## The portrait can reuse the same motion on plain mesh copies without running this scene.
@abstract func create_rotors() -> Dictionary[Node3D, Rotor]

class Rotor:
	var _rng: RandomNumberGenerator
	var _lerp_rate: float
	var _min_rate: float
	var _max_rate: float
	var _min_interval: float
	var _max_interval: float
	var _remaining: float
	var _rate: Vector3
	var _target_rate: Vector3

	func _init(rng: RandomNumberGenerator, lerp_rate: float, min_deg: float, max_deg: float,
			min_sec: float, max_sec: float) -> void:
		_rng = rng
		_lerp_rate = lerp_rate
		_min_rate = deg_to_rad(minf(min_deg, max_deg))
		_max_rate = deg_to_rad(maxf(min_deg, max_deg))
		_min_interval = minf(min_sec, max_sec)
		_max_interval = maxf(min_sec, max_sec)
		_retarget()
		_rate = _target_rate

	func advance(part: Node3D, delta: float) -> void:
		_remaining -= delta
		if _remaining <= 0.0:
			_retarget()
		_rate = _rate.lerp(_target_rate, clampf(_lerp_rate * delta, 0.0, 1.0))
		part.rotate_object_local(Vector3.RIGHT, _rate.x * delta)
		part.rotate_object_local(Vector3.UP, _rate.y * delta)
		part.rotate_object_local(Vector3.BACK, _rate.z * delta)

	func _retarget() -> void:
		_target_rate = Vector3(
			_rng.randf_range(-_max_rate, _max_rate),
			_rng.randf_range(-_max_rate, _max_rate),
			_rng.randf_range(-_max_rate, _max_rate)
		)
		if _target_rate.length_squared() < _min_rate * _min_rate:
			var axis: Vector3 = Vector3(
				_rng.randf_range(-1.0, 1.0),
				_rng.randf_range(-1.0, 1.0),
				_rng.randf_range(-1.0, 1.0)
			)
			if axis.length_squared() < 0.0001:
				axis = Vector3.UP
			_target_rate = axis.normalized() * _rng.randf_range(_min_rate, _max_rate)
		_remaining = _rng.randf_range(_min_interval, _max_interval)
