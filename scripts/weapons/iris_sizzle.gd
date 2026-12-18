extends AudioStreamPlayer3D
class_name IrisSizzle

## One shared coil loop, with an independent envelope and pitch per aperture.
static var _coil: AudioStreamWAV

const SAMPLE_RATE: int = 24000
const PEAK_DB: float = -9.5
const ATTACK_SEC: float = 0.08
const RELEASE_SEC: float = 0.12

func _ready() -> void:
	if _coil == null:
		_coil = _build_loop()
	stream = _coil
	volume_linear = 0.0

func advance(delta: float, locked: bool, ramp: float) -> void:
	if not locked and not playing:
		return
	var peak: float = db_to_linear(PEAK_DB)
	var target: float = peak * lerpf(0.24, 1.0, ramp) if locked else 0.0
	var duration: float = ATTACK_SEC if target > volume_linear else RELEASE_SEC
	volume_linear = move_toward(volume_linear, target, peak * delta / duration)
	if volume_linear <= 0.0001:
		stop()
		return
	if locked:
		pitch_scale = move_toward(pitch_scale, lerpf(0.80, 1.32, ramp), 1.6 * delta) if playing else 0.80
	if not playing:
		# Stagger simultaneous locks without touching the combat RNG.
		play(float(get_instance_id() % 997) / 997.0)

static func _build_loop() -> AudioStreamWAV:
	# A one-second, phase-matched carrier under band-limited electrical crackle.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 47201
	var pcm: PackedByteArray = []
	pcm.resize(SAMPLE_RATE * 2)
	var low: float = 0.0
	var high: float = 0.0
	var spark: float = 0.0
	for i: int in SAMPLE_RATE:
		var phase: float = TAU * i / SAMPLE_RATE
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.16)
		high = lerpf(high, noise, 0.67)
		spark = 0.82 if noise > 0.994 else spark * 0.977
		var seam: float = minf(1.0, float(mini(i, SAMPLE_RATE - i)) / 100.0)
		var hiss: float = (high - low) * (0.32 + spark + 0.05 * sin(phase * 37.0))
		var coil: float = sin(phase * 182.0 + 0.42 * sin(phase * 31.0))
		var sample: float = hiss * seam + 0.065 * coil + 0.035 * sin(phase * 728.0 + coil)
		pcm.encode_s16(i * 2, roundi(clampf(sample, -1.0, 1.0) * 32767.0))
	var loop: AudioStreamWAV = AudioStreamWAV.new()
	loop.format = AudioStreamWAV.FORMAT_16_BITS
	loop.mix_rate = SAMPLE_RATE
	loop.data = pcm
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = SAMPLE_RATE
	return loop
