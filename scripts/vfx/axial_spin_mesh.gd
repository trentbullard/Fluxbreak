extends MeshInstance3D
class_name AxialSpinMesh

## Signed roll rate about the mesh's local Z axis, in degrees per second.
@export var spin_deg_per_sec: float = 0.0

func _process(delta: float) -> void:
	advance(self, spin_deg_per_sec, delta)

## The Information viewport advances a script-free copy at its own frame rate.
static func advance(part: MeshInstance3D, rate: float, delta: float) -> void:
	part.rotation.z = fmod(part.rotation.z + deg_to_rad(rate) * delta, TAU)
