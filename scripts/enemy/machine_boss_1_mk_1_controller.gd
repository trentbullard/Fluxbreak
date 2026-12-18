@tool
extends MachineRotorRig

@export_group("Node Paths")
## Rear dial, behind the command hull.
@export var back_orbiters_path: NodePath = ^"MachineBoss1Mesh/machine_boss_1_root/machine_boss_1_back_orbiters"
## Crown around the forward lens.
@export var front_orbiters_path: NodePath = ^"MachineBoss1Mesh/machine_boss_1_root/machine_boss_1_front_orbiters"
## Inner ring between the hull and the wing roots.
@export var inner_orbiters_path: NodePath = ^"MachineBoss1Mesh/machine_boss_1_root/machine_boss_1_inner_orbiters"
## Outer halo behind the fixed wings.
@export var outer_orbiters_path: NodePath = ^"MachineBoss1Mesh/machine_boss_1_root/machine_boss_1_outer_orbiters"

@export_group("Orbiter Rotation")
## Minimum target speed in degrees per second.
@export var orbiter_speed_min_deg: float = 12.0
## Maximum target speed in degrees per second.
@export var orbiter_speed_max_deg: float = 30.0
## Minimum seconds before a ring picks a new rate and direction.
@export var orbiter_retarget_min_sec: float = 1.0
## Maximum seconds between rate changes.
@export var orbiter_retarget_max_sec: float = 2.8

func create_rotors() -> Dictionary[Node3D, Rotor]:
	var rotors: Dictionary[Node3D, Rotor] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for path: NodePath in [back_orbiters_path, front_orbiters_path, inner_orbiters_path, outer_orbiters_path]:
		var ring: Node3D = get_node_or_null(path) as Node3D
		if ring != null:
			rotors[ring] = Orbiter.new(rng, angular_lerp_rate, orbiter_speed_min_deg, orbiter_speed_max_deg,
				orbiter_retarget_min_sec, orbiter_retarget_max_sec)
	return rotors

## Unlike a free-tumbling machine shell, an orbiter must stay in the local XY plane.
class Orbiter extends Rotor:
	func _retarget() -> void:
		var speed: float = _rng.randf_range(_min_rate, _max_rate)
		_target_rate = Vector3.BACK * (-speed if _rng.randf() < 0.5 else speed)
		_remaining = _rng.randf_range(_min_interval, _max_interval)
