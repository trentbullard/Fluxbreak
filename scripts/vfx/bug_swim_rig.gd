extends EnemyIdleRig
class_name BugSwimRig

@onready var _swim: AnimationPlayer = $Metabolism

func _ready() -> void:
	_start_idle(_swim, $SwimBounds)

func create_portrait_pose(mesh: MeshInstance3D) -> PortraitPose:
	return PortraitPose.new(mesh, $ModelRoot/Anatomy, $Metabolism)
