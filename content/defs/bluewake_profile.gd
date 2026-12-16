extends Resource
class_name BluewakeProfile
## Shared exhaust design for one ship. Create a new profile or make it unique
## to tune a hull without changing any other ship that uses the same preset.

const BLUE_HUE: float = 215.0

@export_group("Flame")
## Rotates the whole blue palette, retaining the white-hot core. 215° is the original.
@export_range(0.0, 360.0, 1.0, "degrees") var hue_degrees: float = BLUE_HUE
## Light output of the cone, vents, engine glow and wake; independent of throttle.
@export_range(0.0, 4.0, 0.01) var intensity: float = 1.0
## Nozzle diameter, outlet spacing and trail width. Lengths are independent.
@export_range(0.1, 4.0, 0.01) var size_scale: float = 1.0
## Width relative to height: 1 for a round nozzle, larger for horizontal slots.
@export_range(0.25, 6.0, 0.01) var nozzle_aspect: float = 1.0
## Main cone length at full boost, before the individual marker's scale multiplier.
@export_range(0.2, 20.0, 0.05, "suffix:m") var flame_length: float = 4.6
## Local refraction around the hot plume. Zero skips the screen-reading pass.
@export_range(0.0, 3.0, 0.01) var heat_distortion: float = 1.0

@export_group("Expansion Outlets")
## Extra fixed gas jets per engine. Zero leaves the main cone only.
@export_range(0, 8, 1) var expansion_count: int = 3
## Span centered outboard, mirrored left/right. 360° makes an evenly spaced ring.
@export_range(10.0, 360.0, 1.0, "degrees") var expansion_arc_degrees: float = 180.0
## Roll the pattern from outboard toward the top of the engine.
@export_range(-180.0, 180.0, 1.0, "degrees") var expansion_rotation_degrees: float = 0.0
## Angle of the gas jets away from the main exhaust axis.
@export_range(0.0, 75.0, 0.1, "degrees") var expansion_angle_degrees: float = 34.216
## Length of each gas jet at full boost.
@export_range(0.05, 8.0, 0.05, "suffix:m") var expansion_length: float = 1.65

@export_group("Wake")
## Distance from the nozzle to the end of the curved trail. Zero disables the trail.
@export_range(0.0, 40.0, 0.1, "suffix:m") var trail_length: float = 10.8
## Multiplier on the faint wake alone. Does not brighten the main flame.
@export_range(0.0, 4.0, 0.01) var trail_intensity: float = 1.0

func hue_shift() -> float:
	return (hue_degrees - BLUE_HUE) / 360.0

func tint(blue: Color) -> Color:
	return Color.from_hsv(fposmod(blue.h + hue_shift(), 1.0), blue.s, blue.v, blue.a)
