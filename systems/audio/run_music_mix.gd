extends RefCounted
class_name RunMusicMix
## The score limits intensity even at full pressure. Only this envelope changes;
## transport, enemy spawning and the run timer never follow a fader.

const HEAT_LIMIT_SEC: float = 20.0

var score: RunMusicScore
var bar_sec: float
var seconds: float = 0.0
var bar: int = 0
var phrase: int = 0
var pressure: float = 0.0
var heat: float = 0.0
var level: int = 0
var target: int = 0
var gains: PackedFloat32Array

var _cooling: bool = false
var _falling: bool = false
var _from: PackedFloat32Array
var _to: PackedFloat32Array
var _start: float = 0.0
var _end: float = 0.0

func _init(definition: RunMusicScore) -> void:
	score = definition
	bar_sec = 240.0 / score.bpm
	gains = score.voicing(0, 0).duplicate()

static func pressure_band(value: float) -> int:
	if value >= 0.79:
		return 5
	if value >= 0.55:
		return 4
	if value >= 0.31:
		return 3
	if value >= 0.12:
		return 2
	return 1 if value > 0.0 else 0

func advance(position_sec: float, live_pressure: float) -> void:
	var elapsed: float = maxf(0.0, position_sec - seconds)
	seconds += elapsed
	var previous_band: int = pressure_band(pressure)
	pressure = clampf(live_pressure, 0.0, 1.0)
	var band: int = pressure_band(pressure)
	# Elapsed time at the front of the mix, not time spent fighting.
	if level >= 4:
		heat += elapsed * (1.15 if level == 5 else 0.85)
	else:
		heat = maxf(0.0, heat - elapsed * 0.38) if level == 3 else 0.0

	var next_bar: int = floori(seconds / bar_sec)
	var new_bar: bool = next_bar != bar
	bar = next_bar
	var new_phrase: bool = phrase != bar / score.phrase_bars
	if new_phrase:
		phrase = bar / score.phrase_bars
		_cooling = heat >= HEAT_LIMIT_SEC
		if _cooling:
			heat = 0.0

	var ceiling: int = mini(score.level_at(phrase), 2 if _cooling else 5)
	target = mini(band, ceiling)
	_sample_faders()
	# A clear can also catch a slower, authored descent already headed to Pulse.
	var cut_short: bool = _falling and band < previous_band and band <= level and _end - seconds > score.release_sec
	if (target < level and band < level) or cut_short:
		# Never queue a pressure drop behind the next downbeat or an unfinished build.
		_fade_to(target, seconds, score.release_sec)
	elif target < level:
		# Under constant fire keep the original breathing room, especially the
		# six-second Tension -> Pulse ride at the start of Under Load.
		_fade_to(target, seconds, bar_sec * (2.5 if ceiling <= 1 else 1.0))
	elif new_bar and seconds >= _end:
		var downbeat: float = bar * bar_sec
		if target > level:
			# A spike can earn only one new tier per bar, even in a boss fight.
			var rise_bars: float = 2.5 if ceiling == 1 else 1.0
			_fade_to(level + 1, downbeat, rise_bars * bar_sec)
		elif new_phrase:
			_fade_to(level, downbeat, (2.5 if ceiling <= 1 else 1.5) * bar_sec)

func _fade_to(destination: int, start: float, duration: float) -> void:
	_falling = destination < level
	level = destination
	_from = gains.duplicate()
	_to = score.voicing(phrase, level)
	_start = start
	_end = start + duration
	_sample_faders()

func _sample_faders() -> void:
	if _to.is_empty():
		return
	if seconds >= _end:
		gains = _to.duplicate()
		_to = PackedFloat32Array()
		return
	var progress: float = (seconds - _start) / (_end - _start)
	var weight: float = 0.5 - 0.5 * cos(PI * progress)
	for i: int in gains.size():
		gains[i] = lerpf(_from[i], _to[i], weight)
