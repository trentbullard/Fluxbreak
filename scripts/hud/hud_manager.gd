extends CanvasLayer

const STAGE_HINT_DURATION_SEC: float = 30.0
const STAGE_HINT_FADE_SEC: float = 1.0

## Optional camera override; otherwise follow the active viewport.
@export var camera_path: NodePath
## Player ship supplying telemetry.
@export var ship_path: NodePath
## Source of wave timing and encounter state.
@export var wave_director_path: NodePath
## Source of enemy and salvage counts.
@export var spawner_path: NodePath
## Current wave number or objective.
@export var wave_label_path: NodePath
## Elapsed run clock.
@export var countdown_label_path: NodePath
## Enemy count in the contacts row.
@export var alive_label_path: NodePath
## Mode, faction and stage index.
@export var run_details_label_path: NodePath
## Current stage title.
@export var stage_details_label_path: NodePath
## Optional stage combat instructions; hidden for stages without a hint.
@export var stage_hint_label_path: NodePath
## Screen-space countdown for enemy warnings targeting the player's ship.
@export var attack_warning_label_path: NodePath
## List of active stage effects.
@export var stage_modifiers_label_path: NodePath
## End-of-run message.
@export var victory_label_path: NodePath

@onready var _header: VectorHeader = $ScreenRoot/TopDock
@onready var ship: Node3D = get_node_or_null(ship_path)
@onready var nameplates: NameplateManager = $ScreenRoot/NameplateLayer
@onready var effects: FloatingTextLayer = $ScreenRoot/EffectsLayer
@onready var ship_hud: ShipHud = $ScreenRoot/BottomDock/ShipHud
@onready var offscreen_indicators: OffscreenIndicatorLayer = $ScreenRoot/OffscreenIndicatorLayer

var camera: Camera3D
var _director: WaveDirector = null
var _spawner: Node = null
var _wave_label: Label = null
var _countdown_label: Label = null
var _alive_label: Label = null
var _run_details_label: Label = null
var _stage_details_label: Label = null
var _stage_hint_label: Label = null
var _stage_hint_remaining_sec: float = STAGE_HINT_DURATION_SEC
var _attack_warning_label: Label = null
var _stage_modifiers_label: Label = null
var _victory_label: Label = null

func _ready() -> void:
	_refresh_camera()
	await get_tree().process_frame
	_refresh_camera()

	if nameplates != null and camera != null and ship != null:
		nameplates.init(camera, ship)
	if ship_hud != null and ship != null:
		ship_hud.init(ship)
	if effects != null and camera != null:
		effects.init(camera)
	if offscreen_indicators != null and camera != null and ship != null:
		offscreen_indicators.init(camera, ship)

	if wave_director_path != NodePath(""):
		_director = get_node_or_null(wave_director_path) as WaveDirector
	if spawner_path != NodePath(""):
		_spawner = get_node_or_null(spawner_path)

	if wave_label_path != NodePath(""):
		_wave_label = get_node_or_null(wave_label_path) as Label
	if countdown_label_path != NodePath(""):
		_countdown_label = get_node_or_null(countdown_label_path) as Label
	if alive_label_path != NodePath(""):
		_alive_label = get_node_or_null(alive_label_path) as Label
	if run_details_label_path != NodePath(""):
		_run_details_label = get_node_or_null(run_details_label_path) as Label
	if stage_details_label_path != NodePath(""):
		_stage_details_label = get_node_or_null(stage_details_label_path) as Label
	if stage_hint_label_path != NodePath(""):
		_stage_hint_label = get_node_or_null(stage_hint_label_path) as Label
	if attack_warning_label_path != NodePath(""):
		_attack_warning_label = get_node_or_null(attack_warning_label_path) as Label
	if stage_modifiers_label_path != NodePath(""):
		_stage_modifiers_label = get_node_or_null(stage_modifiers_label_path) as Label
	if victory_label_path != NodePath(""):
		_victory_label = get_node_or_null(victory_label_path) as Label
		if _victory_label != null:
			_victory_label.visible = false

	_header.bind_stage(_run_details_label, _stage_details_label, _stage_modifiers_label, _stage_hint_label, _attack_warning_label)
	_header.bind_readouts(_wave_label, _countdown_label, _alive_label)
	if _spawner != null and _spawner.has_signal("alive_counts_changed"):
		_spawner.connect("alive_counts_changed", Callable(self, "_on_alive_counts_changed"))

		if _spawner.has_method("get_alive_counts"):
			var d: Dictionary = _spawner.call("get_alive_counts")
			_on_alive_counts_changed(
				int(d.get("enemies", 0)),
				int(d.get("targets", 0)),
				int(d.get("total", 0))
			)

	if not GameFlow.stage_changed.is_connected(_on_game_flow_stage_changed):
		GameFlow.stage_changed.connect(_on_game_flow_stage_changed)
	if not GameFlow.run_completed.is_connected(_on_game_flow_run_completed):
		GameFlow.run_completed.connect(_on_game_flow_run_completed)
	if not GameFlow.run_victory_started.is_connected(_on_game_flow_run_victory_started):
		GameFlow.run_victory_started.connect(_on_game_flow_run_victory_started)
	PauseManager.paused_changed.connect(_on_pause_changed)

	_refresh_run_details()
	_refresh_stage_details()

func _process(dt: float) -> void:
	# If the camera changes (e.g., switch to cockpit or different scene), refresh
	if camera == null or not is_instance_valid(camera) or not camera.current:
		_refresh_camera()
	_refresh_timer_readouts()
	_refresh_attack_warning()
	_update_stage_hint(dt)

func _update_stage_hint(delta: float) -> void:
	if _stage_hint_label == null or not _stage_hint_label.visible:
		return
	# HUD processing pauses with gameplay, including docking/upgrade briefings.
	_stage_hint_remaining_sec = maxf(_stage_hint_remaining_sec - delta, 0.0)
	_refresh_stage_hint_visibility()

func _on_pause_changed(is_paused: bool) -> void:
	# Bridge supplies its own readings; don't double-print the HUD behind it.
	$ScreenRoot.visible = not is_paused
	_refresh_stage_hint_visibility()

func _refresh_stage_hint_visibility() -> void:
	if _stage_hint_label == null:
		return
	_stage_hint_label.modulate.a = clampf(_stage_hint_remaining_sec / STAGE_HINT_FADE_SEC, 0.0, 1.0)
	# Make room for the immediate action. Resume the hint with its remaining
	# reading time rather than stacking both messages over the combat lane.
	var urgent: bool = _attack_warning_label != null and _attack_warning_label.visible
	_stage_hint_label.visible = not urgent and not PauseManager.is_paused and not _stage_hint_label.text.is_empty() and _stage_hint_remaining_sec > 0.0

func _refresh_attack_warning() -> void:
	if _attack_warning_label == null:
		return
	var soonest: EnemyAttackTelegraph = null
	var warning_count: int = 0
	for node: Node in get_tree().get_nodes_in_group("enemy_attack_telegraphs"):
		var warning: EnemyAttackTelegraph = node as EnemyAttackTelegraph
		if warning == null or not warning.is_warning_for(ship):
			continue
		warning_count += 1
		if soonest == null or warning.get_time_remaining() < soonest.get_time_remaining():
			soonest = warning
	var was_visible: bool = _attack_warning_label.visible
	_header.set_warning(soonest, warning_count)
	if was_visible != _attack_warning_label.visible:
		_refresh_stage_hint_visibility()

func _refresh_camera() -> void:
	if camera_path != NodePath(""):
		camera = get_node_or_null(camera_path) as Camera3D
	else:
		camera = get_viewport().get_camera_3d()

func _on_alive_counts_changed(enemies: int, targets: int, total: int) -> void:
	if _alive_label != null:
		_header.set_contacts(enemies, targets, total)

func _on_game_flow_stage_changed(_stage: StageDef, _stage_index: int) -> void:
	_stage_hint_remaining_sec = STAGE_HINT_DURATION_SEC
	_refresh_run_details()
	_refresh_stage_details()

func _on_game_flow_run_completed() -> void:
	_refresh_run_details()
	_refresh_stage_details()

func _on_game_flow_run_victory_started(message: String, _return_delay_sec: float) -> void:
	if _victory_label == null:
		return
	_victory_label.text = message
	_victory_label.visible = true

func _refresh_run_details() -> void:
	if _run_details_label == null:
		return

	var run_definition: RunDefinition = GameFlow.get_active_run_definition()
	var stage: StageDef = GameFlow.get_current_stage()
	var boss_index: int = stage.boss_wave_index if stage != null and stage.should_spawn_boss_wave() else 0
	_header.set_stage(VectorHeader.run_mode_text(run_definition), boss_index)
	if run_definition == null:
		_run_details_label.text = "/    INACTIVE"
		return
	var count: int = run_definition.get_stage_count()
	var current: int = clampi(GameFlow.get_active_stage_index() + 1, 0, count)
	var faction: FactionDef = GameFlow.get_run_faction()
	var prefix: String = "/    " + faction.get_display_name_or_default().to_upper() + "    " if faction != null else ""
	_run_details_label.text = prefix + "/    STAGE %d OF %d" % [current, count]

func _refresh_stage_details() -> void:
	var stage: StageDef = GameFlow.get_current_stage()
	if _stage_hint_label != null:
		_stage_hint_label.text = stage.combat_hint if stage != null else ""
		_refresh_stage_hint_visibility()
	if _stage_details_label == null:
		return

	if stage == null:
		_stage_details_label.text = "Stage: Inactive"
		_stage_modifiers_label.text = ""
		return
	_stage_details_label.text = stage.get_display_name_or_default()

	var lines: PackedStringArray = PackedStringArray()
	var modifiers: Array[StageModifierDef] = GameFlow.get_active_stage_modifiers()
	for modifier: StageModifierDef in modifiers:
		if modifier != null:
			lines.append(modifier.get_display_name_or_default())
	if _stage_modifiers_label != null:
		_stage_modifiers_label.text = "   ·   ".join(lines)

func _refresh_timer_readouts() -> void:
	if _countdown_label != null:
		_countdown_label.text = VectorHeader.elapsed_time(GameFlow.get_run_elapsed_seconds())
	if _wave_label == null:
		return
	if _director == null:
		_header.set_wave(0, "", false, "Intermission")
	elif _director.is_gateway_hold_active():
		_header.set_wave(_director.get_wave_index(), "", false, "Boss cleared · Dock to inspect a route")
	elif _director.is_boss_wave_active():
		var boss: EnemyBossDef = _director.get_active_boss_def()
		var title: String = boss.get_display_name_or_default() if boss != null else "Boss"
		_header.set_wave(_director.get_wave_index(), "", false, "BOSS WAVE   /   " + title)
	elif _director.get_state() == RunState.State.IN_WAVE:
		_header.set_wave(_director.get_wave_index(), _fmt_mm_ss(_director.get_wave_time_remaining()))
	else:
		_header.set_wave(_director.get_next_wave_index(), _fmt_mm_ss(_director.get_downtime_remaining()), true)

func _fmt_mm_ss(s: float) -> String:
	var total: int = int(ceil(max(s, 0.0)))
	var m: int = total / 60
	var sec: int = total % 60
	return "%02d:%02d" % [m, sec]
