extends Node3D
class_name LaserTurretVisualController

## Emission immediately after firing.
@export var rest_strength: float = 0.02
## Emission of a fully charged exciter.
@export var max_strength: float = 2.97
## Ring meshes in charge order, from the receiver to the muzzle.
@export var exciter_path: NodePath = ^"Exciter"

var _materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	_materials.clear()
	var exciter: Node3D = get_node_or_null(exciter_path) as Node3D
	if exciter == null:
		return
	for child: Node in exciter.get_children():
		var ring: MeshInstance3D = child as MeshInstance3D
		if ring == null or ring.mesh == null or ring.mesh.get_surface_count() == 0:
			continue
		var source: StandardMaterial3D = ring.get_active_material(0) as StandardMaterial3D
		if source == null:
			push_error("Expected an exciter material on %s" % ring.get_path())
			continue
		# One mesh pairs the ring with its rear indicator. Only this gun owns the glow.
		var material: StandardMaterial3D = source.duplicate() as StandardMaterial3D
		material.emission_enabled = true
		ring.material_override = material
		_materials.append(material)
	set_charge(0.0)

func set_charge(t: float) -> void:
	# Follow the actual cooldown, reserving one last beat with all rings lit.
	var beat: float = clampf(t, 0.0, 1.0) * (_materials.size() + 1)
	for i: int in _materials.size():
		var glow: float = smoothstep(0.45, 0.83, beat - i)
		var energy: float = lerpf(rest_strength, max_strength, glow)
		var material: StandardMaterial3D = _materials[i]
		if not is_equal_approx(material.emission_energy_multiplier, energy):
			material.emission_energy_multiplier = energy

func reset_after_shot() -> void:
	set_charge(0.0)
