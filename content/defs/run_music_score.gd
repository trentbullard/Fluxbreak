extends Resource
class_name RunMusicScore
## Each cue names a fader preset, never a clip to play or seek to.

const TIERS: String = "IMNDAS"
const NAMES: PackedStringArray = ["Pulse", "Tension", "Motion", "Drive", "Attack", "Peak"]

## Subdirectory of the external Practice music bank.
@export var bank: String
## Stereo loops in fader order, without their .wav extension.
@export var layers: PackedStringArray
## Quarter notes per minute in 4/4.
@export_range(30.0, 250.0, 0.1) var bpm: float = 100.0
## Length of each loop, in bars.
@export_range(1, 64) var loop_bars: int = 8
## Length of an orchestration phrase, in bars.
@export_range(1, 16) var phrase_bars: int = 4
## Seconds for a direct descent to any quieter pressure band.
@export_range(0.1, 3.0, 0.1) var release_sec: float = 1.2
## One-time introduction followed by a continuing performance, one cue per phrase.
@export var opening: PackedStringArray
## The return never replays the introduction.
@export var cycle: PackedStringArray
## Linear fader levels indexed by the cue IDs from the stage score.
@export var mixes: Dictionary[String, PackedFloat32Array]

func cue_at(phrase: int) -> String:
	if phrase < opening.size():
		return opening[phrase]
	return cycle[(phrase - opening.size()) % cycle.size()]

func level_at(phrase: int) -> int:
	return TIERS.find(cue_at(phrase)[0])

func voicing(phrase: int, level: int) -> PackedFloat32Array:
	if level == level_at(phrase):
		return mixes[cue_at(phrase)]
	# When combat thins the score, alternate compatible colours of the same tier.
	var choices: PackedStringArray = []
	for key: String in mixes:
		if key[0] == TIERS[level]:
			choices.append(key)
	return mixes[choices[phrase % choices.size()]]

func is_valid() -> bool:
	if cycle.is_empty() or layers.is_empty() or bpm <= 0.0 or phrase_bars < 1 or loop_bars < 1:
		return false
	for cue: String in opening + cycle:
		if not mixes.has(cue):
			return false
	for key: String in mixes:
		if key.is_empty() or not TIERS.contains(key[0]) or mixes[key].size() != layers.size():
			return false
	for tier: int in TIERS.length():
		if not mixes.has(TIERS[tier] + "0"):
			return false
	return true
