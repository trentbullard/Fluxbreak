extends VectorCanvas
## Optional live faders; never modifies the mix or receives mouse input.

@onready var _music: RunMusicDirector = $"../../RunMusicDirector"

func _ready() -> void:
	set_process(false)
	set_process_unhandled_key_input(OS.is_debug_build())

func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or key.keycode != KEY_F3 or not key.pressed or key.echo or _music.mix == null:
		return
	if KEY_F3 in GamePreferences.shared().keys.values():
		return
	visible = not visible
	set_process(visible)
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _music.mix == null:
		hide()
		set_process(false)
		return
	var viewport: Vector2 = get_viewport_rect().size
	var factor: float = clampf(minf(viewport.x / DESIGN_SIZE.x, viewport.y / DESIGN_SIZE.y), 0.65, 1.4)
	scale = Vector2.ONE * factor
	position = Vector2(viewport.x - 326.0 * factor, viewport.y * 0.5 - 168.0 * factor)
	queue_redraw()

func _draw() -> void:
	var mix: RunMusicMix = _music.mix
	if mix == null:
		return
	var score: RunMusicScore = mix.score
	var bar: float = mix.seconds / mix.bar_sec
	var boundary: int = (mix.phrase + 1) * score.phrase_bars
	var next_bar: int = mix.bar + 1 if mix.level < mix.target else boundary
	var next: int = mix.level + 1
	if next_bar == boundary:
		next = mini(next, mini(score.level_at(mix.phrase + 1), RunMusicMix.pressure_band(mix.pressure)))
		if mix.heat >= RunMusicMix.HEAT_LIMIT_SEC:
			next = mini(next, 2)
	plaque(Rect2(0, 0, 308, 336), Color(INK, 0.93), STEEL, 10)
	caption(score.resource_name.to_upper(), 16, 22, 18, CYAN, Face.SPACED)
	caption("%d BPM    F3" % score.bpm, 292, 22, 13, SOFT, Face.BOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	rule(16, 40, 276)
	caption("Phrase %02d    Bar %03d" % [mix.phrase + 1, mix.bar + 1], 16, 60, 15, WHITE)
	for beat: int in 4:
		var lit: bool = beat == floori(fposmod(bar, 1.0) * 4.0)
		draw_rect(Rect2(224 + beat * 18, 57, 14, 6), CYAN if lit else STEEL)
	caption("Pressure %3d%%" % roundi(mix.pressure * 100), 16, 86, 16, AMBER, Face.BOLD)
	caption("Fatigue %3d%%" % mini(100, roundi(mix.heat * 100 / RunMusicMix.HEAT_LIMIT_SEC)), 292, 86, 16, SOFT, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	caption(RunMusicScore.NAMES[mix.level], 16, 115, 20, WHITE, Face.BOLD)
	caption("Next  %s   %.1fs" % [RunMusicScore.NAMES[next], (next_bar - bar) * mix.bar_sec], 292, 115, 15, CYAN, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
	rule(16, 137, 276)
	for i: int in score.layers.size():
		var y: float = 158 + i * 25
		var gain: float = mix.gains[i]
		caption(score.layers[i], 16, y, 14, SOFT)
		draw_rect(Rect2(148, y - 3, 102, 6), Color(STEEL, 0.4))
		draw_rect(Rect2(148, y - 3, 102 * minf(gain, 1.0), 6), CYAN)
		caption("%d%%" % roundi(gain * 100), 292, y, 14, WHITE, Face.BODY, HORIZONTAL_ALIGNMENT_RIGHT)
