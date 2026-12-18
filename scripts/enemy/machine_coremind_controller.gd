@tool
extends MachineRotorRig

@export_group("Node Paths")
## Innermost set of logic nodes.
@export var inner_sphere_path: NodePath = ^"MachineCoremindInnerSphereMesh"
## Intermediate memory shell.
@export var secondary_sphere_path: NodePath = ^"MachineCoremindSecondarySphereMesh"
## Outer address nodes, just inside the shield.
@export var outer_sphere_path: NodePath = ^"MachineCoremindOuterSphereMesh"

@export_group("Sphere Rotation")
## Minimum target speed in degrees per second.
@export var sphere_speed_min_deg: float = 14.0
## Maximum speed per axis in degrees per second.
@export var sphere_speed_max_deg: float = 34.0
## Minimum seconds before a shell picks another angular velocity.
@export var sphere_retarget_min_sec: float = 0.9
## Maximum seconds before a shell picks another angular velocity.
@export var sphere_retarget_max_sec: float = 2.2

func create_rotors() -> Dictionary[Node3D, Rotor]:
	var rotors: Dictionary[Node3D, Rotor] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for path: NodePath in [inner_sphere_path, secondary_sphere_path, outer_sphere_path]:
		var shell: Node3D = get_node_or_null(path) as Node3D
		if shell != null:
			rotors[shell] = Rotor.new(rng, angular_lerp_rate, sphere_speed_min_deg, sphere_speed_max_deg,
				sphere_retarget_min_sec, sphere_retarget_max_sec)
	return rotors
