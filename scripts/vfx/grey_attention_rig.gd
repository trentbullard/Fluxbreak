extends EnemyIdleRig

func _ready() -> void:
	_start_idle($Attention, $MotionBounds)

func create_portrait_pose(mesh: MeshInstance3D) -> PortraitPose:
	return PortraitPose.new(mesh, $ModelRoot/Intent, $Attention)
