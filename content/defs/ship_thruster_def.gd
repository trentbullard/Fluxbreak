# content/defs/ship_thruster_def.gd (Godot 4.6.3)
extends Resource
class_name ShipThrusterDef

@export var thruster_name: StringName = &""
# Path to a Marker3D (or Node3D) inside ShipVisualDef.layout_scene.
@export var marker_path: NodePath = NodePath("")
## Scales this nozzle's mesh and Bluewake effect relative to the ship-wide profile.
@export var scale_multiplier: float = 1.0
## Aim Bluewake down this marker's local +Z instead of straight aft in layout space.
@export var use_marker_basis: bool = false
@export var mesh: Mesh
@export var material: Material
@export var particles_scene: PackedScene

@export_color_no_alpha var color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export_color_no_alpha var emission_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var emission_energy: float = 1.0
