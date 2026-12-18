extends Control

@onready var score_label: Label = $VBoxContainer/Score as Label
var _pop: Tween

func _ready() -> void:
	_display_score(RunState.run_score)
	RunState.score_changed.connect(_on_score_changed)

func _display_score(total: int) -> void:
	var value: String = VectorCanvas.digits(total)
	var px: int = 28
	var font: Font = VectorCanvas.face(VectorCanvas.Face.BOLD)
	while px > 14 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 126:
		px -= 1
	score_label.add_theme_font_size_override("font_size", px)
	score_label.text = value

func _on_score_changed(total: int, _delta: int, _reason: String) -> void:
	_display_score(total)
	if _pop != null:
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(score_label, "scale", Vector2.ONE * 1.08, 0.08)
	_pop.tween_property(score_label, "scale", Vector2.ONE, 0.12)
