extends Node3D
class_name ParticleBeamMk1TurretVisualController

const EPSILON: float = 0.0001
const MAX_PITCH_RAD: float = PI * 0.5

@onready var _turret: PlayerTurret = _find_owner_turret()
@onready var _mount: Node3D = $BeamWeaponAssemblyMesh/BWA_root
@onready var _yaw_pivot: Node3D = _mount.get_node("BWA_yaw_pivot")
@onready var _pitch_pivot: Node3D = _yaw_pivot.get_node("BWA_pitch_pivot")
@onready var _iris: MeshInstance3D = _pitch_pivot.get_node("Iris")
@onready var _field: MeshInstance3D = _pitch_pivot.get_node("Muzzle/Field")
@onready var _sizzle: IrisSizzle = _pitch_pivot.get_node("Muzzle/Sizzle")
@onready var _surfaces: Array[MeshInstance3D] = [
	_mount.get_node("Base"), _yaw_pivot.get_node("Yoke"), _pitch_pivot.get_node("Head"), _iris,
]

var _beam_state: Vector2 = Vector2.ZERO

func _physics_process(delta: float) -> void:
	var target: Node3D = _get_assigned_target() if is_visible_in_tree() else null
	var runtime: BeamWeaponRuntime = _turret.get_runtime() as BeamWeaponRuntime if target != null else null
	# An assignment can change before the runtime has started the new lock.
	if runtime == null or runtime.get_locked_target() != target:
		_drive_iris(delta, 0.0, 0.0, false)
	else:
		_drive_iris(delta, runtime.get_lock_progress(), runtime.get_ramp_ratio(),
			runtime.get_lock_state() == BeamWeaponRuntime.LockState.LOCKED)

	if target == null:
		_restore_rest_pose()
		return

	var clamped_local_target: Vector3 = to_local(target.global_position)
	clamped_local_target.y = maxf(clamped_local_target.y, 0.0)
	if clamped_local_target.length_squared() <= EPSILON:
		_restore_rest_pose()
		return

	_apply_aim(to_global(clamped_local_target))

func _drive_iris(delta: float, acquisition: float, ramp: float, locked: bool) -> void:
	var state: Vector2 = Vector2(acquisition, ramp)
	if _beam_state != state:
		_beam_state = state
		for surface: MeshInstance3D in _surfaces:
			surface.set_instance_shader_parameter(&"beam_state", state)
		_field.visible = ramp > 0.0
	# Only the petals turn. The beam origin stays on the fixed optical axis.
	if acquisition > 0.0:
		var speed: float = deg_to_rad(24.0 * acquisition + 90.0 * ramp)
		_iris.rotation.z = fmod(_iris.rotation.z - speed * delta, TAU)
	if _field.visible:
		_field.set_instance_shader_parameter(&"field", Vector2(ramp, _iris.rotation.z))
	_sizzle.advance(delta, locked, ramp)

func _apply_aim(target_world: Vector3) -> void:
	var yaw_parent: Node3D = _yaw_pivot.get_parent() as Node3D
	if yaw_parent == null:
		_restore_rest_pose()
		return

	var yaw_local_target: Vector3 = yaw_parent.to_local(target_world) - _yaw_pivot.position
	var yaw_flat_sq: float = yaw_local_target.x * yaw_local_target.x + yaw_local_target.z * yaw_local_target.z
	if yaw_flat_sq > EPSILON:
		_yaw_pivot.rotation = Vector3(0.0, atan2(-yaw_local_target.x, -yaw_local_target.z), 0.0)

	var pitch_parent: Node3D = _pitch_pivot.get_parent() as Node3D
	if pitch_parent == null:
		_restore_rest_pose()
		return

	var pitch_local_target: Vector3 = pitch_parent.to_local(target_world) - _pitch_pivot.position
	var pitch_forward: float = -pitch_local_target.z
	var pitch_up: float = maxf(pitch_local_target.y, 0.0)
	if pitch_forward <= EPSILON and pitch_up <= EPSILON:
		_restore_rest_pose()
		return
	_pitch_pivot.rotation = Vector3(clampf(atan2(pitch_up, maxf(pitch_forward, EPSILON)), 0.0, MAX_PITCH_RAD), 0.0, 0.0)

func _restore_rest_pose() -> void:
	if _yaw_pivot != null:
		_yaw_pivot.rotation = Vector3.ZERO
	if _pitch_pivot != null:
		_pitch_pivot.rotation = Vector3.ZERO

func _get_assigned_target() -> Node3D:
	if not is_instance_valid(_turret):
		return null
	var controller: TurretController = _turret.get_controller()
	if controller == null:
		return null
	return controller.get_assigned_target(_turret, _turret.team_id)

func _find_owner_turret() -> PlayerTurret:
	var cursor: Node = get_parent()
	while cursor != null:
		var assembly: TurretAssembly = cursor as TurretAssembly
		if assembly != null:
			return assembly.get_node_or_null("Turret") as PlayerTurret
		cursor = cursor.get_parent()
	return null
