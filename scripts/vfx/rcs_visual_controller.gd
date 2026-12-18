extends RefCounted
## An optional hull-local rack of cosmetic jets. A marker's +Z points out
## along its exhaust. No marker names, physics bodies or cameras are required.

## The first visible frame of a burn, after opposing demands have cancelled.
signal port_fired(port: Marker3D)
## The plume finished fading after all demands on this port ceased.
signal port_released(port: Marker3D)
## A hard reset is not a maneuver. Silence the rack without closing sounds.
signal ports_reset()

const PLUME: PackedScene = preload("res://scenes/vfx/rcs_plume.tscn")

var _plumes: Array[MeshInstance3D] = []
var _linear: PackedVector3Array = PackedVector3Array()
var _angular: PackedVector3Array = PackedVector3Array()
var _levels: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _active: bool = false

func _init(rack: Node3D) -> void:
	var ports: Array[Marker3D] = []
	var bounds: AABB
	for child: Node in rack.get_children():
		if child is Marker3D:
			var port: Marker3D = child as Marker3D
			bounds = AABB(port.position, Vector3.ZERO) if ports.is_empty() else bounds.expand(port.position)
			ports.append(port)

	# Use the center of the outlets, not the layout origin: asymmetric hulls
	# may be offset. Cache each vent's translation and rotation contributions.
	var center: Vector3 = bounds.get_center()
	var peak: Vector3 = Vector3.ONE * 0.001
	for port: Marker3D in ports:
		var reaction: Vector3 = -port.basis.z.normalized()
		var leverage: Vector3 = (port.position - center).cross(reaction)
		_linear.append(reaction)
		_angular.append(leverage)
		peak = peak.max(leverage.abs())
		var plume: MeshInstance3D = PLUME.instantiate() as MeshInstance3D
		plume.visible = false
		port.add_child(plume)
		_plumes.append(plume)
	for i: int in _plumes.size():
		_angular[i] = _angular[i] / peak
	_levels.resize(_plumes.size())
	if not ports.is_empty():
		_add_collars(rack, ports)

## Give the gas a small recessed metal lip without modifying the hull mesh.
## All fixed collars on a hull share one draw, including when the ship is idle.
static func _add_collars(rack: Node3D, ports: Array[Marker3D]) -> void:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var section: Array[Vector2] = [
		Vector2(0.078, -0.055), Vector2(0.078, 0.016), Vector2(0.064, 0.030),
		Vector2(0.048, 0.030), Vector2(0.038, 0.011), Vector2(0.0, 0.011)
	]
	var colors: Array[Color] = [Color("2d3644"), Color("536171"), Color("8d9ba8"), Color("36414c"), Color("04070b")]
	for side: int in 8:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, TAU * side / 8.0)
		var b: Vector3 = a.rotated(Vector3.BACK, TAU / 8.0)
		for j: int in colors.size():
			var p: Vector2 = section[j]
			var q: Vector2 = section[j + 1]
			var v0: Vector3 = a * p.x + Vector3.BACK * p.y
			var v1: Vector3 = a * q.x + Vector3.BACK * q.y
			var v2: Vector3 = b * p.x + Vector3.BACK * p.y
			surface.set_color(colors[j])
			surface.add_vertex(v0)
			surface.add_vertex(v1)
			surface.add_vertex(v2)
			if q.x > 0.0:
				surface.add_vertex(v2)
				surface.add_vertex(v1)
				surface.add_vertex(b * q.x + Vector3.BACK * q.y)
	surface.generate_normals()
	var metal: StandardMaterial3D = StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.metallic = 0.54
	metal.roughness = 0.45
	surface.set_material(metal)
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = surface.commit()
	batch.instance_count = ports.size()
	for i: int in ports.size():
		batch.set_instance_transform(i, ports[i].transform)
	var trim: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trim.name = &"VentTrim"
	trim.multimesh = batch
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack.add_child(trim)

## Signed accelerations, normalized independently per axis in the ship frame.
func advance(delta: float, linear: Vector3, angular: Vector3) -> void:
	if not _active and linear.is_zero_approx() and angular.is_zero_approx():
		return
	_time += delta
	_active = false
	for i: int in _plumes.size():
		# Opposing demands cancel on this port before saturation.
		var demand: float = _linear[i].dot(linear) + _angular[i].dot(angular)
		var target: float = clampf(demand, 0.0, 1.0) if demand > 0.025 else 0.0
		var level: float = move_toward(_levels[i], target, delta * (30.0 if target > _levels[i] else 9.0))
		if level == 0.0 and _levels[i] == 0.0:
			continue
		_levels[i] = level
		var plume: MeshInstance3D = _plumes[i]
		var igniting: bool = level > 0.0 and not plume.visible
		plume.visible = level > 0.0
		if plume.visible:
			_active = true
			plume.set_instance_shader_parameter(&"pulse", Vector2(level, _time + float(i) * 0.73))
			if igniting:
				port_fired.emit(plume.get_parent() as Marker3D)
		else:
			port_released.emit(plume.get_parent() as Marker3D)

func reset() -> void:
	if not _active:
		return
	for plume: MeshInstance3D in _plumes:
		plume.visible = false
	_levels.fill(0.0)
	_active = false
	ports_reset.emit()
