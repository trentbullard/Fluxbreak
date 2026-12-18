@abstract
extends Node3D
class_name EnemyIdleRig

const DISTANT_INTERVAL: float = 1.0 / 15.0

## Camera range in metres for smooth, per-frame animation of this model.
@export var full_rate_range: float = 260.0

var _player: AnimationPlayer
var _bounds: VisibleOnScreenNotifier3D

var _elapsed: float = 0.0
var _sample_clock: float = 0.0

func _start_idle(player: AnimationPlayer, bounds: VisibleOnScreenNotifier3D) -> void:
	_player = player
	_bounds = bounds
	# Separate even siblings released on the same tick without consuming gameplay RNG.
	var phase: float = float(hash(get_instance_id()) & 0xffffff) / 16777216.0
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.seek(phase * _player.current_animation_length, true)
	_sample_clock = phase * DISTANT_INTERVAL

func _process(delta: float) -> void:
	# Keep time offscreen, but only skin visible models. Far away, sample at the
	# authored key rate; interpolate every frame throughout the close orbit.
	_elapsed += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		if not _bounds.is_on_screen():
			return
		if global_position.distance_squared_to(camera.global_position) > full_rate_range * full_rate_range:
			_sample_clock += delta
			if _sample_clock < DISTANT_INTERVAL and _elapsed < DISTANT_INTERVAL:
				return
			_sample_clock = fmod(_sample_clock, DISTANT_INTERVAL)
	_player.advance(fmod(_elapsed, _player.current_animation_length))
	_elapsed = 0.0

## Sample only skeletal transforms in portraits, never run a scene's animation player.
@abstract func create_portrait_pose(mesh: MeshInstance3D) -> PortraitPose

class PortraitPose:
	var _bones: Skeleton3D = Skeleton3D.new()
	var _animation: Animation
	var _tracks: Dictionary[int, int] = {}
	var _time: float = 0.0

	func _init(mesh: MeshInstance3D, source: Skeleton3D, player: AnimationPlayer) -> void:
		_bones.name = source.name
		for bone: int in source.get_bone_count():
			_bones.add_bone(source.get_bone_name(bone))
			_bones.set_bone_parent(bone, source.get_bone_parent(bone))
			_bones.set_bone_rest(bone, source.get_bone_rest(bone))
		_bones.reset_bone_poses()
		mesh.add_child(_bones)
		mesh.skeleton = NodePath(_bones.name)
		_animation = player.get_animation(player.autoplay)
		var skeleton_path: StringName = player.get_node(player.root_node).get_path_to(source).get_concatenated_names()
		for track: int in _animation.get_track_count():
			var path: NodePath = _animation.track_get_path(track)
			if path.get_concatenated_names() != skeleton_path or path.get_subname_count() != 1:
				continue
			var bone: int = _bones.find_bone(path.get_subname(0))
			if bone >= 0 and _animation.track_is_enabled(track):
				_tracks[track] = bone
		advance(0.0)

	func advance(delta: float) -> void:
		_time = fposmod(_time + delta, _animation.length)
		for track: int in _tracks:
			var bone: int = _tracks[track]
			match _animation.track_get_type(track):
				Animation.TYPE_POSITION_3D:
					_bones.set_bone_pose_position(bone, _animation.position_track_interpolate(track, _time))
				Animation.TYPE_ROTATION_3D:
					_bones.set_bone_pose_rotation(bone, _animation.rotation_track_interpolate(track, _time))
				Animation.TYPE_SCALE_3D:
					_bones.set_bone_pose_scale(bone, _animation.scale_track_interpolate(track, _time))
