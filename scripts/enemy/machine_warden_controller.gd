@tool
extends MachineRotorRig

@export_group("Node Paths")
## Armor cage rotating around the hull.
@export var shield_mesh_path: NodePath = ^"MachineWardenShieldsMesh"
## Inner sensor ring.
@export var sensor_ring_1_path: NodePath = ^"MachineWardenSensorRing1Mesh"
## Outer sensor ring.
@export var sensor_ring_2_path: NodePath = ^"MachineWardenSensorRing2Mesh"

@export_group("Shield Rotation")
## Minimum target speed in degrees per second.
@export var shield_speed_min_deg: float = 7.0
## Maximum speed per axis in degrees per second.
@export var shield_speed_max_deg: float = 20.0
## Minimum seconds between armor course changes.
@export var shield_retarget_min_sec: float = 1.6
## Maximum seconds between armor course changes.
@export var shield_retarget_max_sec: float = 3.8

@export_group("Sensor Ring Rotation")
## Minimum target speed in degrees per second.
@export var sensor_speed_min_deg: float = 16.0
## Maximum speed per axis in degrees per second.
@export var sensor_speed_max_deg: float = 38.0
## Minimum seconds between ring course changes.
@export var sensor_retarget_min_sec: float = 0.9
## Maximum seconds between ring course changes.
@export var sensor_retarget_max_sec: float = 2.4

func create_rotors() -> Dictionary[Node3D, Rotor]:
	var rotors: Dictionary[Node3D, Rotor] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var shield: Node3D = get_node_or_null(shield_mesh_path) as Node3D
	if shield != null:
		rotors[shield] = Rotor.new(rng, angular_lerp_rate, shield_speed_min_deg, shield_speed_max_deg,
			shield_retarget_min_sec, shield_retarget_max_sec)
	for path: NodePath in [sensor_ring_1_path, sensor_ring_2_path]:
		var sensor: Node3D = get_node_or_null(path) as Node3D
		if sensor != null:
			rotors[sensor] = Rotor.new(rng, angular_lerp_rate, sensor_speed_min_deg, sensor_speed_max_deg,
				sensor_retarget_min_sec, sensor_retarget_max_sec)
	return rotors
