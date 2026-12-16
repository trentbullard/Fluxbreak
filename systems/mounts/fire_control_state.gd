extends RefCounted
class_name FireControlState

## Membership lives on the ship. Reset it before notifying observers of new rules.
signal defaults_reset
signal changed

enum Distribution { SPREAD, FOCUS }
enum Priority { DEFAULT, CLOSEST, FARTHEST, WEAKEST, STRONGEST, BOSS_FIRST, NEUTRAL_FIRST }

const NO_GROUP: int = 0
const FIRST_GROUP: int = 1
const GROUP_LETTERS: String = "ABCDEFGHIJ"

var _distributions: Array[Distribution] = [Distribution.SPREAD]
var _priorities: Array[Priority] = [Priority.DEFAULT]
var _drone_command_link: bool = false

static func group_letter(group_id: int) -> String:
	if group_id < FIRST_GROUP or group_id > GROUP_LETTERS.length():
		return ""
	return GROUP_LETTERS[group_id - FIRST_GROUP]

## Take a new snapshot only on launch. Empty groups retain their rules until reset.
func start_run(extra_groups: int, drone_command_link: bool) -> void:
	var count: int = FIRST_GROUP + clampi(extra_groups, 0, GROUP_LETTERS.length() - FIRST_GROUP)
	_distributions.resize(count)
	_priorities.resize(count)
	_drone_command_link = drone_command_link
	reset_defaults()

func reset_defaults() -> void:
	_distributions.fill(Distribution.SPREAD)
	_priorities.fill(Priority.DEFAULT)
	defaults_reset.emit()
	changed.emit()

func get_group_count() -> int:
	return _distributions.size()

func is_group_unlocked(group_id: int) -> bool:
	return group_id >= FIRST_GROUP and group_id <= get_group_count()

func can_assign(weapon: WeaponDef) -> bool:
	return weapon != null and (_drone_command_link or not weapon is DroneBayWeaponDef)

func get_distribution(group_id: int) -> Distribution:
	return _distributions[group_id - FIRST_GROUP] if is_group_unlocked(group_id) else Distribution.SPREAD

func get_priority(group_id: int) -> Priority:
	return _priorities[group_id - FIRST_GROUP] if is_group_unlocked(group_id) else Priority.DEFAULT

func set_group_rules(group_id: int, distribution: Distribution, priority: Priority) -> bool:
	if not is_group_unlocked(group_id) or not Distribution.values().has(distribution) or not Priority.values().has(priority):
		return false
	var index: int = group_id - FIRST_GROUP
	if _distributions[index] != distribution or _priorities[index] != priority:
		_distributions[index] = distribution
		_priorities[index] = priority
		changed.emit()
	return true
