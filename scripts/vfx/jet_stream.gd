extends MeshInstance3D
## A nozzle-local jet with a world-space wake. +Z is aft, independent of camera angle.

enum Profile { SLIPSTREAM, SHOCKLINE, OVERBURN, BLUEWAKE }

const Bluewake = preload("res://scripts/vfx/bluewake.gd")
const WAKE: Shader = preload("res://scripts/vfx/bluewake_tail.gdshader")
const LIGHT: Shader = preload("res://scripts/vfx/jet_light.gdshader")
const HEAT: Shader = preload("res://scripts/vfx/jet_heat.gdshader")
const SEGMENTS: int = 32
const REACH: float = 12.0

var _strip: ImmediateMesh = ImmediateMesh.new()
var _light: ShaderMaterial = ShaderMaterial.new()
var _heat: ShaderMaterial = ShaderMaterial.new()
var _history: Array[Vector3] = []
var _drift: Array[Vector3] = []
var _emitted: Array[float] = []
var _spine: PackedVector3Array = PackedVector3Array()
var _strength: PackedFloat32Array = PackedFloat32Array()
var _bluewake: Bluewake
var _settings: BluewakeProfile
var _strip_length: float
var _trail_ratio: float
var _width_scale: float
var _profile: Profile = Profile.SHOCKLINE
var _flow: float = 0.0
var _power: float = 0.0

func _ready() -> void:
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spine.resize(SEGMENTS + 1)
	_strength.resize(SEGMENTS + 1)
	# Refract the opaque scene first, then add both luminous streams on top.
	_heat.shader = HEAT
	_heat.render_priority = -10
	_light.shader = LIGHT
	_light.render_priority = 1
	_heat.next_pass = _light
	material_override = _heat
	_flow = position.x * 4.7

## Initialize a mounted effect once. Outboard is expressed in the nozzle frame,
## not derived from position: both jets can be at the origin of separate markers.
func setup_bluewake(settings: BluewakeProfile, outboard: Vector3, multiplier: float = 1.0) -> void:
	_settings = settings
	multiplier = maxf(0.01, multiplier)
	# The wake rounds out behind a slot nozzle; use its equal-area diameter.
	_width_scale = multiplier * settings.size_scale * sqrt(settings.nozzle_aspect)
	# Heat and wake share geometry, but each must end at its own distance.
	var span: float = maxf(settings.trail_length, settings.flame_length * 1.2)
	_strip_length = span * multiplier
	_trail_ratio = span / maxf(0.01, settings.trail_length)
	_heat.set_shader_parameter(&"heat_ratio", span / maxf(0.01, settings.flame_length))
	_flow = outboard.x * 2.52
	if _bluewake != null:
		_bluewake.free()
	_bluewake = Bluewake.new()
	_bluewake.name = &"Bluewake"
	add_child(_bluewake)
	_bluewake.build(settings, outboard, multiplier)
	configure(Profile.BLUEWAKE, true)

func configure(profile: Profile, refraction: bool) -> void:
	_profile = profile
	var hybrid: bool = profile == Profile.BLUEWAKE
	if _bluewake != null:
		_bluewake.visible = hybrid
	_light.shader = WAKE if hybrid else LIGHT
	if hybrid:
		_light.set_shader_parameter(&"trail_ratio", _trail_ratio)
		_light.set_shader_parameter(&"hue_shift", _settings.hue_shift())
		var glow: float = _settings.trail_intensity * _settings.intensity if _settings.trail_length > 0.0 else 0.0
		_light.set_shader_parameter(&"brightness", glow)
		refraction = refraction and _settings.heat_distortion > 0.0
		_heat.set_shader_parameter(&"intensity", 1.15 * _settings.heat_distortion)
	else:
		_light.set_shader_parameter(&"profile", profile)
		_heat.set_shader_parameter(&"intensity", [0.78, 1.0, 1.24][profile])
	_heat.set_shader_parameter(&"compact", hybrid)
	material_override = _heat if refraction else _light

func reset_wake() -> void:
	_history.clear()
	_drift.clear()
	_emitted.clear()
	_strip.clear_surfaces()
	_strength.fill(0.0)
	_power = 0.0
	if _bluewake != null:
		_bluewake.update_plumes(0.0, _flow)

func bell_energy() -> float:
	return (0.13 + 2.0 * _power) * _settings.intensity

## Call after the ship and camera have moved. Throttle ranges from zero to full boost.
func advance(delta: float, throttle: float, camera: Camera3D) -> void:
	var hybrid: bool = _profile == Profile.BLUEWAKE
	var response: float = 19.0 if hybrid else 10.0
	_power = lerpf(_power, clampf(throttle, 0.0, 1.0), 1.0 - exp(-response * delta))
	# The hybrid keeps its metal outlets and already-expelled wake on cutoff.
	visible = hybrid or _power > 0.01
	if not visible:
		reset_wake()
		return
	if hybrid and _history.is_empty() and _power == 0.0:
		return
	_flow += delta * (1.2 + _power * 1.6)
	if hybrid:
		_bluewake.update_plumes(_power, _flow)
	for pass_material: ShaderMaterial in [_light, _heat]:
		pass_material.set_shader_parameter(&"flow", _flow)
		pass_material.set_shader_parameter(&"power", _power)
	var length_m: float = _strip_length if hybrid else [11.5, 8.6, 7.4][_profile] * (0.19 + _power * 0.81)
	_trace(delta, length_m)
	if hybrid and _power < 0.001 and _emitted.max() < 0.001:
		reset_wake()
		return
	_draw_strip(camera)

func _trace(delta: float, length_m: float) -> void:
	var head: Vector3 = global_position
	var aft: Vector3 = global_basis.z.normalized()
	var reach: float = maxf(REACH, length_m)
	# A fast ship can cover more than a short wake in a single physics tick.
	var jump: float = maxf(32.0, reach * 1.5)
	if _history.is_empty() or head.distance_squared_to(_history[0]) > jump * jump:
		_history.assign([head + aft * reach])
		_drift.assign([aft * 9.0])
		_emitted.assign([0.0])
	# Retain each sample's original direction as the ship rolls away. Even a
	# stationary ship under thrust expels gas, unlike a pure position trail.
	for i: int in _history.size():
		_history[i] += _drift[i] * delta
	if delta > 0.0 or _history.size() == 1:
		_history.push_front(head)
		_drift.push_front(aft * (7.0 + 5.0 * _power))
		_emitted.push_front(_power)

	# Resample by distance, so shock spacing doesn't depend on the frame rate.
	_spine[0] = head
	_strength[0] = _power
	var section: int = 1
	var distance: float = 0.0
	for i: int in range(1, _history.size()):
		var segment: Vector3 = _history[i] - _history[i - 1]
		var step: float = segment.length()
		while section <= SEGMENTS and length_m * section / SEGMENTS <= distance + step:
			var t: float = float(section) / SEGMENTS
			var d: float = t * length_m
			var fraction: float = (d - distance) / maxf(step, 0.00001)
			var point: Vector3 = _history[i - 1] + segment * fraction
			_strength[section] = lerpf(_emitted[i - 1], _emitted[i], fraction)
			# Keep the throat tangent to the bell while the tail bends into the slipstream.
			var bend: float = smoothstep(0.20, 0.81, t) if _profile == Profile.BLUEWAKE else smoothstep(0.0, 0.58, t)
			_spine[section] = (head + aft * d).lerp(point, bend)
			section += 1
		distance += step
		if distance > reach or i >= 128:
			_history.resize(i + 1)
			_drift.resize(i + 1)
			_emitted.resize(i + 1)
			break
	# Fill any deficit on sudden boost or when simulating at unusually high FPS.
	while section <= SEGMENTS:
		_spine[section] = _spine[section - 1] + aft * (length_m / SEGMENTS)
		_strength[section] = _strength[section - 1]
		section += 1

func _draw_strip(camera: Camera3D) -> void:
	var local: Transform3D = global_transform.affine_inverse()
	var side: Vector3 = camera.global_basis.x
	var hybrid: bool = _profile == Profile.BLUEWAKE
	var half_width: float = 1.3 * _width_scale if hybrid else 1.3
	if hybrid:
		# A common lateral axis keeps consecutive quads from twisting into
		# triangles as the wake bends toward a camera looking down the bell.
		var across: Vector3 = global_basis.z.cross(camera.global_position - global_position)
		if across.length_squared() > 0.000001:
			side = across.normalized()
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in _spine.size():
		var tangent: Vector3 = _spine[mini(i + 1, SEGMENTS)] - _spine[maxi(i - 1, 0)]
		var view: Vector3 = camera.global_position - _spine[i]
		var lateral: Vector3 = tangent.cross(view)
		if hybrid:
			# Fade the sheet before it folds back; the volume remains visible.
			var span: float = maxf(0.0, lateral.dot(side))
			var projection: float = span * span / maxf(tangent.length_squared() * view.length_squared(), 0.000001)
			_strip.surface_set_color(Color(smoothstep(0.012, 0.19, projection), 1.0, 1.0, _strength[i]))
		elif lateral.length_squared() > 0.000001:
			lateral = lateral.normalized()
			side = -lateral if lateral.dot(side) < 0.0 else lateral
		var t: float = float(i) / SEGMENTS
		# UV.x is in design units so width scales both heat and glow.
		_strip.surface_set_uv(Vector2(-1.3, t))
		_strip.surface_add_vertex(local * (_spine[i] - side * half_width))
		_strip.surface_set_uv(Vector2(1.3, t))
		_strip.surface_add_vertex(local * (_spine[i] + side * half_width))
	_strip.surface_end()
