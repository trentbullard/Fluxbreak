extends VectorCanvas
class_name VectorHeader

## The center rail shows the current stage's regular waves, not elapsed run
## time. The boss gets a separate marker so a short Practice run reads correctly.
const WAVE_WIDTH: float = 252.0
const ALERT_Y: float = 145.0
const ALERT_WIDTH: float = 534.0

@onready var _score: Label = $ScoreLayer/VBoxContainer/Score
@onready var _pois: PoiListLayer = $ScoreLayer/VBoxContainer/PoiListLayer

var _run: Label
var _stage: Label
var _modifiers: Label
var _elapsed: Label
var _wave: Label
var _alive: Label
var _hint: Label
var _warning: Label
var _mode: String
var _targets: int
var _total: int
var _index: int
var _regular_waves: int
var _downtime: bool
var _time: String
var _special: String
var _alert_width: float = ALERT_WIDTH
var _attack_width: float = 0.0
var _countdown: String
var _response: String
var _extra: int

func bind_stage(run: Label, stage: Label, modifiers: Label, hint: Label, warning: Label) -> void:
	_run = run
	_stage = stage
	_modifiers = modifiers
	_hint = hint
	_warning = warning
	style_label(_run, 16, SOFT)
	style_label(_stage, 26, WHITE, Face.BOLD)
	style_label(_modifiers, 16, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	if _hint != null:
		style_label(_hint, 17, Color("#ffdaa1"), Face.BODY, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.add_theme_constant_override("outline_size", 4)
	if _warning != null:
		style_label(_warning, 18, AMBER, Face.BOLD)
	_pois.position = Vector2(48, 118)
	_pois.size = Vector2(336, 155)

func bind_readouts(wave: Label, elapsed: Label, alive: Label) -> void:
	_wave = wave
	_elapsed = elapsed
	_alive = alive
	style_label(_wave, 36, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	style_label(_elapsed, 23, WHITE, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	style_label(_alive, 21, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
	style_label(_score, 28, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_layout()
	get_viewport().size_changed.connect(_layout)

func _layout() -> void:
	fit_dock(280.0, false)
	place(_stage, 98, 50, 515, 40)
	place(_run, 158, 86, 460)
	_modifiers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(_modifiers, size.x - 494, 144, 448, 56)
	place(_score, size.x - 179, 47, 133, 42)
	_score.pivot_offset = Vector2(133, 21)
	place(_elapsed, size.x - 380, 48, 109)
	place(_alive, size.x - 405, 102, 48)
	_layout_wave()
	_layout_alert()

func set_stage(mode: String, boss_index: int) -> void:
	_mode = mode.to_upper()
	_regular_waves = maxi(boss_index - 1, 0)
	queue_redraw()

func set_contacts(enemies: int, targets: int, total: int) -> void:
	_alive.text = str(enemies)
	_targets = targets
	_total = total
	queue_redraw()

func set_wave(index: int, time: String, downtime: bool = false, special: String = "") -> void:
	if _time == time and _index == index and _downtime == downtime and _special == special:
		return
	_time = time
	_index = index
	_downtime = downtime
	_special = special
	_layout_wave()
	queue_redraw()

func _layout_wave() -> void:
	var middle: float = size.x * 0.5
	if not _special.is_empty():
		_wave.text = _special
		_wave.add_theme_font_size_override("font_size", 20)
		place(_wave, middle - 230, 49, 460, 46)
	else:
		_wave.text = "%02d" % _index
		_wave.add_theme_font_size_override("font_size", 36 if _index < 100 else 29)
		place(_wave, middle - 63, 49, 70, 46)

func _layout_alert() -> void:
	if _warning != null:
		_warning.scale = scale
		_warning.position = Vector2((size.x - _alert_width) * 0.5 + 53, ALERT_Y - 21) * scale
		_warning.size = Vector2(_attack_width, 42)
	if _hint != null:
		_hint.scale = scale
		_hint.position = Vector2(size.x * 0.5 - 432, 107) * scale
		_hint.size = Vector2(864, 0)
	queue_redraw()

func set_warning(attack: EnemyAttackTelegraph, count: int) -> void:
	if attack == null:
		if _warning.visible:
			_warning.hide()
			queue_redraw()
		return
	var title: String = attack.get_attack_label()
	var response: String = attack.get_response_hint().to_upper()
	var countdown: String = "%.1fs" % attack.get_time_remaining()
	if _warning.visible and _warning.text == title and _response == response and _countdown == countdown and _extra == count - 1:
		return
	_warning.text = title
	_warning.show()
	_countdown = countdown
	_response = response
	_extra = count - 1
	_attack_width = maxf(155, face(Face.BOLD).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x)
	var response_width: float = face(Face.SPACED).get_string_size(_response, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_alert_width = maxf(ALERT_WIDTH, 244 + _attack_width + response_width + (38 if _extra > 0 else 0))
	_layout_alert()

func _draw() -> void:
	if _wave == null:
		return
	shade(Rect2(0, 0, size.x, 190), Color("#030b16ad"), Color("#01081400"), true)
	for i: int in range(3):
		slash(46 + i * 11, 40, 6.8, 22, 8, CYAN if i == 0 else WHITE)
	caption(_mode, 48, 86, 16, CYAN, Face.SPACED, HORIZONTAL_ALIGNMENT_LEFT, 102)
	rule(48, 108, 336)
	_draw_wave(size.x * 0.5)
	_draw_counts(size.x - 46)
	if _warning != null and _warning.visible and not _warning.text.is_empty():
		_draw_alert(size.x * 0.5)

func _draw_counts(right: float) -> void:
	symbol(&"time", right - 402, 48, 19, SOFT)
	caption("RUN", right - 381, 49, 16, SOFT, Face.SPACED)
	draw_line(Vector2(right - 208, 34), Vector2(right - 208, 63), STEEL)
	caption("SCORE", right - 192, 49, 16, SOFT, Face.SPACED)
	rule(right - 418, 78, 418, true)
	symbol(&"enemy", right - 380, 103, 20, Color("#ff8c83"))
	caption("ENEMY" if _alive.text == "1" else "ENEMIES", right - 310, 103, 15, SOFT)
	symbol(&"target", right - 211, 103, 20, SOFT)
	caption(str(_targets), right - 180, 103, 21, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 38)
	caption("TARGET" if _targets == 1 else "TARGETS", right - 154, 103, 15, SOFT)
	draw_line(Vector2(right - 78, 93), Vector2(right - 78, 113), Color(STEEL, 0.75))
	caption("ALL", right - 66, 103, 15, SOFT)
	caption(str(_total), right, 103, 21, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 35)

func _draw_wave(mid: float) -> void:
	glow(Vector2(mid, 38), Vector2(540, 164), Color("#2da4ce20"))
	if _special.is_empty():
		for side: int in [-1, 1]:
			var inner: float = 182 if _downtime else 136
			draw_polyline(PackedVector2Array([Vector2(mid + side * 247, 35), Vector2(mid + side * (inner + 31), 35), Vector2(mid + side * (inner + 18), 48), Vector2(mid + side * inner, 48)]), Color(STEEL, 0.76), 1.4, true)
		caption("INTERMISSION" if _downtime else "WAVE", mid - 65, 51, 17, AMBER if _downtime else CYAN, Face.SPACED, HORIZONTAL_ALIGNMENT_RIGHT, 113)
		draw_line(Vector2(mid + 16, 34), Vector2(mid + 6, 65), STEEL, 1.6, true)
		caption(_time, mid + 38, 50, 33, WHITE, Face.BODY, HORIZONTAL_ALIGNMENT_LEFT, 102)
	if _regular_waves <= 0:
		return
	var step: float = (WAVE_WIDTH - 18.0) / _regular_waves
	var gap: float = minf(5.0, step * 0.3)
	var left: float = mid - WAVE_WIDTH * 0.5
	for i: int in range(_regular_waves):
		var current: bool = i == _index - 1 and not _downtime
		var tint: Color = CYAN if i < _index - 1 else Color("#364f66")
		var x: float = left + i * step
		slash(x, 83, step - gap, 5, gap * 0.45, WHITE if current else tint)
		if current:
			glow(Vector2(x + step * 0.45, 85), Vector2(step + 6, 25), Color(CYAN, 0.32))
	symbol(&"enemy", left + WAVE_WIDTH - 4, 85, 18, HOT)

func _draw_alert(mid: float) -> void:
	var x: float = mid - _alert_width * 0.5
	glow(Vector2(mid, ALERT_Y), Vector2(_alert_width + 150, 112), Color("#ff86292b"))
	plaque(Rect2(x, ALERT_Y - 23, _alert_width, 46), Color("#251911ee"), AMBER, 12)
	symbol(&"warn", x + 28, ALERT_Y, 23, AMBER)
	var divider: float = x + _attack_width + 144
	caption(_countdown, divider - 46, ALERT_Y, 25, WHITE, Face.BOLD, HORIZONTAL_ALIGNMENT_CENTER, 74)
	draw_line(Vector2(divider, ALERT_Y - 13), Vector2(divider, ALERT_Y + 13), Color(AMBER, 0.7), 1.5)
	caption(_response, divider + 24, ALERT_Y, 18, WHITE, Face.SPACED)
	if _extra > 0:
		caption("+%d" % _extra, x + _alert_width - 19, ALERT_Y, 17, AMBER, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in range(2):
		slash(x - 22 - i * 9, ALERT_Y - 11, 4, 22, 9, AMBER)
		slash(x + _alert_width + 14 + i * 9, ALERT_Y - 11, 4, 22, 9, AMBER)

static func run_mode_text(run_definition: RunDefinition) -> String:
	if run_definition == null:
		return "Run"

	match run_definition.run_mode:
		RunDefinition.RunMode.STORY:
			return "Campaign"
		RunDefinition.RunMode.PRACTICE:
			return "Practice"
		RunDefinition.RunMode.ENDLESS:
			return "Endless"
	return "Run"

static func elapsed_time(s: float) -> String:
	var total: int = int(floor(max(s, 0.0)))
	var hours: int = total / 3600
	var minutes: int = (total % 3600) / 60
	var seconds: int = total % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds]
	return "%02d:%02d" % [minutes, seconds]
