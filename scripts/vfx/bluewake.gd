extends Node3D
## Rigid part of an engine, in the bell's local frame (+Z aft).
## The long, drifting part is rendered separately by JetStream.

const PLUME: Shader = preload("res://scripts/vfx/bluewake.gdshader")

var _core: ShaderMaterial = ShaderMaterial.new()
var _bleed: ShaderMaterial = ShaderMaterial.new()
var _lip: StandardMaterial3D = StandardMaterial3D.new()
var _volumes: Node3D = Node3D.new()
var _intensity: float

## Override only glowing engine faces on this instance. Some hulls also have
## a dark, non-emissive metal surface named Jet which must stay untouched.
static func set_bells(model: MeshInstance3D, material: StandardMaterial3D) -> void:
	if model == null or not model.mesh is ArrayMesh:
		return
	var hull: ArrayMesh = model.mesh as ArrayMesh
	for surface: String in ["Core", "Jet"]:
		var slot: int = hull.surface_find_by_name(surface)
		if slot >= 0:
			var original: BaseMaterial3D = hull.surface_get_material(slot) as BaseMaterial3D
			if original != null and original.emission_enabled:
				model.set_surface_override_material(slot, material)

static func make_bell(profile: BluewakeProfile) -> StandardMaterial3D:
	var bell: StandardMaterial3D = StandardMaterial3D.new()
	bell.albedo_color = profile.tint(Color("112740"))
	bell.emission_enabled = true
	bell.emission = profile.tint(Color("85caff"))
	bell.emission_energy_multiplier = 0.13 * profile.intensity
	return bell

func build(profile: BluewakeProfile, outboard: Vector3, multiplier: float) -> void:
	_intensity = profile.intensity
	for plume: ShaderMaterial in [_core, _bleed]:
		plume.shader = PLUME
		plume.render_priority = 2
		plume.set_shader_parameter(&"hue_shift", profile.hue_shift())
		plume.set_shader_parameter(&"brightness", _intensity)
	_bleed.set_shader_parameter(&"peripheral", true)
	_volumes.name = &"Gas"
	add_child(_volumes)
	var width: float = multiplier * profile.size_scale
	var proxy: BoxMesh = BoxMesh.new()
	var nozzle: Vector3 = Vector3.BACK * (0.08 * width)
	var cone: Transform3D = _volume(nozzle, Vector3.BACK, 1.28 * width, profile.flame_length * multiplier)
	cone.basis.x *= profile.nozzle_aspect
	_add_mesh(_volumes, proxy, _core, cone)
	update_plumes(0.0, 0.0)

	var count: int = clampi(profile.expansion_count, 0, 8)
	if count == 0:
		return
	# Cap the step at one full ring so the first and last ports never coincide.
	var arc: float = deg_to_rad(profile.expansion_arc_degrees)
	var step: float = minf(arc / maxi(count - 1, 1), TAU / count)
	var start: float = deg_to_rad(profile.expansion_rotation_degrees) + 0.5 * step * (count - 1)
	var tilt: float = deg_to_rad(profile.expansion_angle_degrees)
	var up: Vector3 = Vector3.UP if outboard != Vector3.UP else Vector3.RIGHT
	# Narrow densely packed fittings instead of letting neighbouring shells overlap.
	var fitting: float = width * (minf(1.0, 3.0 * sin(step * 0.5)) if count > 1 else 1.0)
	var shell: CylinderMesh = CylinderMesh.new()
	shell.radial_segments = 8
	shell.top_radius = 0.090 * fitting
	shell.bottom_radius = 0.118 * fitting
	shell.height = 0.24 * fitting
	var metal: StandardMaterial3D = StandardMaterial3D.new()
	metal.albedo_color = Color("657287")
	metal.metallic = 0.72
	metal.roughness = 0.38
	var outlet: CylinderMesh = CylinderMesh.new()
	outlet.radial_segments = 8
	outlet.top_radius = 0.064 * fitting
	outlet.bottom_radius = 0.064 * fitting
	outlet.height = 0.01 * fitting
	_lip.albedo_color = profile.tint(Color("142132"))
	_lip.emission_enabled = true
	_lip.emission = profile.tint(Color("7dcaff"))
	for i: int in count:
		var angle: float = start - i * step
		var radial: Vector3 = outboard * cos(angle) + up * sin(angle)
		var axis: Vector3 = Vector3.BACK * cos(tilt) + radial * sin(tilt)
		var base: Vector3 = (radial * 0.366 + Vector3.BACK * 0.04) * width
		# Seat the fittings on the rim without stretching the round fittings themselves.
		base.x *= profile.nozzle_aspect
		var face: Vector3 = base + axis * shell.height
		var right: Vector3 = Vector3.BACK.cross(radial)
		var orientation: Basis = Basis(right, axis, right.cross(axis))
		_add_mesh(self, shell, metal, Transform3D(orientation, base.lerp(face, 0.5)))
		_add_mesh(self, outlet, _lip, Transform3D(orientation, face))
		_add_mesh(_volumes, proxy, _bleed, _volume(face, axis, 0.48 * fitting, profile.expansion_length * multiplier))

func _volume(start: Vector3, axis: Vector3, diameter: float, reach: float) -> Transform3D:
	var frame: Basis = Basis.looking_at(axis, Vector3.UP, true)
	frame = frame.scaled_local(Vector3(diameter, diameter, reach))
	return Transform3D(frame, start + frame.z * 0.5)

func _add_mesh(parent_node: Node3D, shape: Mesh, material: Material, pose: Transform3D) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.transform = pose
	parent_node.add_child(part)

func update_plumes(power: float, flow: float) -> void:
	_volumes.visible = power > 0.01 and _intensity > 0.0
	_lip.emission_energy_multiplier = (0.09 + power * 2.1) * _intensity
	for plume: ShaderMaterial in [_core, _bleed]:
		plume.set_shader_parameter(&"power", power)
		plume.set_shader_parameter(&"flow", flow)
