extends MeshInstance3D
class_name DroneVisual

## Shared by Sling's staged payload and the flying drone, in bay slot order.
@export var variants: Array[ArrayMesh] = []
## Only the twin-fan model needs an animation clock.
@export var impeller_mesh: ArrayMesh

var _fan_angle: float = 0.0

func _ready() -> void:
	set_physics_process(mesh == impeller_mesh)

func set_slot(slot_index: int) -> void:
	if slot_index < 0 or variants.is_empty():
		return
	var model: ArrayMesh = variants[slot_index % variants.size()]
	if mesh != model:
		mesh = model
		set_physics_process(mesh == impeller_mesh)

func _physics_process(delta: float) -> void:
	# Unlike shader TIME, the physics clock stops when the player pauses.
	if is_visible_in_tree():
		_fan_angle = fmod(_fan_angle + delta * 8.0, TAU)
		set_instance_shader_parameter(&"fan_angle", _fan_angle)
