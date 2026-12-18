extends Resource
class_name ShipAudioDef
## Hull-specific flight sounds. Each section uses the camera's real distance
## to the emitter, not the ship's speed or a camera preference multiplier.

@export_group("Idle")
## Looping engine bed at the center of the ship.
@export var idle_loop: AudioStream
## Level before distance attenuation.
@export_range(-60.0, 6.0, 0.1, "suffix:dB") var idle_volume_db: float = 0.0
## Distance falloff curve for the hull.
@export var idle_attenuation: AudioStreamPlayer3D.AttenuationModel = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
## Reference distance. Increase to carry the sound farther.
@export_range(0.1, 100.0, 0.1, "or_greater", "suffix:m") var idle_unit_size: float = 10.0
## Optional fade to silence at this distance. Zero leaves the curve unbounded.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var idle_max_distance: float = 0.0

@export_group("Forward thrust")
## Single sustained burn at the center of the main engine outlets.
@export var thrust_loop: AudioStream
## Level at full forward thrust before distance attenuation.
@export_range(-60.0, 6.0, 0.1, "suffix:dB") var thrust_volume_db: float = 0.0
## Peak gain ripple near maximum forward speed. Zero keeps thrust steady.
@export_range(0.0, 3.0, 0.05, "suffix:dB") var thrust_vibration_db: float = 0.0
## Pitch rise from rest to maximum forward speed. Zero keeps the original pitch.
@export_range(0.0, 4.0, 0.1, "suffix:st") var thrust_pitch_rise_semitones: float = 0.0
## Distance falloff curve for the rear emitter.
@export var thrust_attenuation: AudioStreamPlayer3D.AttenuationModel = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
## Reference distance measured from the main exhaust, not the hull center.
@export_range(0.1, 100.0, 0.1, "or_greater", "suffix:m") var thrust_unit_size: float = 10.0
## Optional fade to silence at this distance. Zero leaves the curve unbounded.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var thrust_max_distance: float = 0.0

@export_group("RCS")
## Shared gas loops and releases. Gain and falloff remain local to this profile.
@export var rcs_bank: RcsSoundBank
## Per-port level before falloff. The default allows for 3–6 simultaneous jets.
@export_range(-60.0, 6.0, 0.1, "suffix:dB") var rcs_volume_db: float = -12.1
## Distance falloff curve shared by the maneuvering jets.
@export var rcs_attenuation: AudioStreamPlayer3D.AttenuationModel = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
## Reference distance measured independently from each active port.
@export_range(0.1, 100.0, 0.1, "or_greater", "suffix:m") var rcs_unit_size: float = 10.0
## Optional fade to silence at this distance. Zero leaves the curve unbounded.
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var rcs_max_distance: float = 0.0
