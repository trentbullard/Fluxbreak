extends Resource
class_name RcsSoundBank
## Shared recordings only. Each flight rig owns its random draws and 3D mix.

## Each clip starts with one valve opening, then loops only the sustained gas.
@export var hold_loops: Array[AudioStream] = []
## Short non-looping pressure releases, drawn independently at shutoff.
@export var releases: Array[AudioStream] = []
## Fractional playback-rate variation per ignition, shared with its release.
@export_range(0.0, 0.1, 0.001) var pitch_variation: float = 0.022
