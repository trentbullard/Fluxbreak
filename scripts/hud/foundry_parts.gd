extends SubViewport
class_name FoundryParts

## Orthographic studio for the eight Foundry module illustrations.
## Both menus reuse the same textures. The geometry only lives for one frame.
const PARTS: Array[String] = ["plate", "field", "battery", "core", "jet", "magnet", "gun", "drone"]
const CELL: int = 384
const SPAN: float = 4.9
static var _icons: Dictionary[String, AtlasTexture] = {}
static var _building: bool = false

const BASE: String = "121e32"
const JOINT: String = "303f56"
const STEEL: String = "718495"
const BRIGHT: String = "d4e2eb"
const BLACK: String = "090f1d"
const ICE: String = "1dcdff"
const MINT: String = "6bffc5"
const GOLD: String = "ff9721"
const LILAC: String = "ba82ff"
var stage: Node3D
var item: Node3D
var mats: Dictionary[String, StandardMaterial3D] = {}

static func icon(id: String) -> AtlasTexture:
	if not _icons.has(id):
		_icons[id] = AtlasTexture.new()
	return _icons[id]

static func prepare(parent: Node) -> void:
	if _building or icon("plate").atlas != null or DisplayServer.get_name() == "headless":
		return
	_building = true
	var studio: FoundryParts = FoundryParts.new()
	studio.size = Vector2i(CELL * 4, CELL * 2)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	studio.msaa_3d = Viewport.MSAA_4X
	parent.add_child(studio)

func _exit_tree() -> void:
	_building = false

func _cache_art() -> void:
	var frame: Image = get_texture().get_image()
	for index: int in range(PARTS.size()):
		var origin: Vector2i = Vector2i(index % 4, index >> 2) * CELL
		var tile: Image = frame.get_region(Rect2i(origin, Vector2i(CELL, CELL)))
		var texture: AtlasTexture = icon(PARTS[index])
		texture.region = tile.get_used_rect()
		tile.fix_alpha_edges()
		tile.generate_mipmaps()
		texture.atlas = ImageTexture.create_from_image(tile)
	queue_free()

func sun(location: Vector3, tint: Color, energy: float, shadow: bool = false) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	stage.add_child(light)
	light.light_energy = energy
	light.light_color = tint
	light.shadow_enabled = shadow
	light.directional_shadow_max_distance = 24.0
	light.shadow_bias = 0.018
	light.shadow_normal_bias = 0.4
	light.look_at_from_position(location, Vector3.ZERO)

func _ready() -> void:
	stage = Node3D.new()
	add_child(stage)
	var sky: Environment = Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color.BLACK
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("bcd6f4")
	sky.ambient_light_energy = 0.52
	sky.tonemap_mode = Environment.TONE_MAPPER_ACES
	sky.ssao_enabled = true
	sky.ssao_radius = 0.38
	sky.ssao_intensity = 5.
	sky.ssao_light_affect = 0.8
	sky.ssao_sharpness = 0.76
	var cam: Camera3D = Camera3D.new()
	cam.environment = sky
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN * 2.0
	cam.position.z = 11.0
	stage.add_child(cam)
	cam.make_current()
	sun(Vector3(-4, 7, 3), Color("fff5dd"), 1.41, true)
	sun(Vector3(-2, 1, -5), Color("67edff"), 2.10)
	sun(Vector3(5, 1, -1.5), Color("b2d1ff"), 0.85)
	sun(Vector3(2, -1.5, 3), Color("84adf1"), 0.25)
	for index: int in range(PARTS.size()):
		var id: String = PARTS[index]
		item = Node3D.new()
		stage.add_child(item)
		var view: Vector3 = Vector3(5.2, 5.0, 8)
		match id:
			"plate":
				plate()
				view = Vector3(5.8, 6.0, 8)
			"field":
				field()
				view = Vector3(-4.8, 3.5, 9)
			"battery":
				battery()
				view = Vector3(-4, 4.4, 8)
			"core":
				core()
				view = Vector3(-4.5, 6.5, 8)
			"jet":
				jet()
				view = Vector3(8, 4.7, 5)
			"magnet":
				magnet()
				view = Vector3(5, 6.5, 8)
			"gun":
				gun()
				view = Vector3(8, 3.8, 4.8)
			"drone":
				drone()
				view = Vector3(4.3, 4.8, 8)
		item.basis = Basis.looking_at(-view).inverse()
		item.position = Vector3((index % 4 - 1.5) * SPAN, (0.5 - (index >> 2)) * SPAN, 0.0)
	RenderingServer.frame_post_draw.connect(_cache_art, CONNECT_ONE_SHOT)

# Shared hard-surface primitives. A leading + marks an emissive material.
func mat(tone: String) -> StandardMaterial3D:
	if mats.has(tone): return mats[tone]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var hot: bool = tone.begins_with("+")
	m.albedo_color = Color(tone.trim_prefix("+"))
	m.roughness = 0.37
	m.metallic = 0.43
	if hot:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.33
		m.metallic = 0.0
		m.roughness = 0.8
	mats[tone] = m
	return m

func mesh(p: Node3D, model: Mesh, center: Vector3, tone: String, rot: Vector3) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	p.add_child(part)
	part.mesh = model
	part.position = center
	part.material_override = mat(tone)
	part.rotation_degrees = rot
	return part

func group(p: Node3D, x: float, y: float, z: float, rx: float = 0, ry: float = 0, rz: float = 0) -> Node3D:
	var g: Node3D = Node3D.new()
	p.add_child(g)
	g.position = Vector3(x, y, z)
	g.rotation_degrees = Vector3(rx, ry, rz)
	return g

func box(p: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, tone: String, angle: float = 0.0) -> void:
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3(w, h, d)
	mesh(p, b, Vector3(x, y, z), tone, Vector3(0, angle, 0))

func disc(p: Node3D, x: float, y: float, z: float, r: float, h: float, tone: String, seg: int = 16, top: float = -1.0) -> void:
	var c: CylinderMesh = CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top<0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	mesh(p, c, Vector3(x, y, z), tone, Vector3.ZERO)

func face(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var norm: Vector3 = (c-a).cross(b-a).normalized()
	if norm.dot(a+b+c)<0:
		var swap: Vector3 = c
		c = b
		b = swap
		norm *= -1
	s.set_normal(norm)
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)

# Four rings give each housing a cut corner and a shallow bevel on each lip.
func case(p: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, cut: float, tone: String, angle: float = 0.0) -> void:
	var s: SurfaceTool = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var lip: float = minf(0.046, 0.23*h)
	for i: int in range(4):
		var t: float = lip if i==0 or i==3 else 0
		var a: float = w*.5-t
		var b: float = d*.5-t
		var f: float = minf(cut, minf(a, b)*.94)
		var q: float = (-h*.5 + (lip-t)) * (1.0 if i<2 else -1.0)
		rings.append(PackedVector3Array([Vector3(-a+f, q, -b), Vector3(a-f, q, -b), Vector3(a, q, -b+f), Vector3(a, q, b-f), Vector3(a-f, q, b), Vector3(-a+f, q, b), Vector3(-a, q, b-f), Vector3(-a, q, -b+f)]))
	for i: int in range(8):
		var j: int = (i+1)%8
		for n: int in range(3):
			face(s, rings[n][i], rings[n][j], rings[n+1][i])
			face(s, rings[n][j], rings[n+1][j], rings[n+1][i])
		for n: int in [0, 3]:
			face(s, Vector3(0, rings[n][i].y, 0), rings[n][i], rings[n][j])
	mesh(p, s.commit(), Vector3(x, y, z), tone, Vector3(0, angle, 0))

func bolt(p: Node3D, x: float, y: float, z: float) -> void:
	disc(p, x, y, z, 0.075, 0.023, BLACK, 8)
	disc(p, x, y+.012, z, 0.047, 0.029, STEEL, 6)

func plate() -> void:
	var g: Node3D = group(item, 0, -.05, 0, 8)
	for k: int in range(3):
		var sub: Node3D = group(g, 0.03*k, 0.4*k-.6, -.24*k+.24)
		case(sub, 0, 0, 0, 3.3, 0.29, 2.42, 0.41, JOINT)
		case(sub, 0, 0.116, 0, 3.31, 0.14, 2.44, 0.43, STEEL if k==2 else BASE)
		case(sub, 0, 0.22, 0, 3.02, 0.12, 2.25, 0.39, BLACK)
		for side: int in [-1, 1]:
			box(sub, 0.69*side, 0.18, 1.223, 0.79, 0.067, 0.031, "+"+MINT)
			case(sub, 1.62*side, 0.1, 0, 0.18, 0.26, 1.27, 0.07, BASE)
			for z: float in [-.45, -.15, 0.15, 0.45]:
				box(sub, 1.695*side, 0.12, z, 0.08, 0.19, 0.09, STEEL)
	for side: int in [-1, 1]:
		case(g, 1.13*side, 0.496, -.24, 0.66, 0.23, 2.18, 0.22, BRIGHT)
		case(g, 1.13*side, 0.63, -.22, 0.38, 0.075, 1.4, 0.09, JOINT)
		for i: int in range(5): box(g, 1.13*side, 0.68, 0.17-i*.225, 0.26, 0.046, 0.1, BLACK)
		for j: int in [-1, 1]: bolt(g, side*1.12, 0.62, -.24+j*.84)
	case(g, 0, 0.56, -.24, 1.48, 0.2, 2.08, 0.17, "287476")
	case(g, 0, 0.68, -.24, 1.32, 0.12, 1.97, 0.17, "2b8e8a")
	for k: int in range(3):
		for side: int in [-1, 1]:
			box(g, side*.202, 0.753, -.62+k*.37, 0.446, 0.026, 0.16, "+"+MINT if k==2 else BRIGHT, -side*27)
	for side: int in [-1, 1]: bolt(g, 0.47*side, 0.746, 0.505)

func field() -> void:
	var p: Node3D = group(item, 0, -.18, 0, 57)
	for part: Array in [[1.44, -.22, 0.37, BASE], [1.52, -.05, 0.13, STEEL], [1.43, 0.035, 0.085, "+"+ICE], [1.4, 0.165, 0.2, JOINT], [1.27, 0.249, 0.101, BRIGHT], [1.17, 0.33, 0.095, BASE], [1.09, 0.39, 0.076, "+"+ICE], [1., 0.417, 0.12, BLACK], [.849, 0.48, 0.13, "135187"], [.712, 0.565, 0.066, "+"+ICE], [.615, 0.619, 0.07, "0a2447"]]:
		disc(p, 0, part[1], 0, part[0], part[2], part[3], 24)
	disc(p, 0, 0.72, 0, 0.53, 0.22, "+"+ICE, 6, 0.355)
	disc(p, 0, 0.857, 0, 0.29, 0.023, "163058", 6)
	disc(p, 0, 0.879, 0, 0.193, 0.042, "+69f5ff", 6)
	for i: int in range(12):
		var t: Node3D = group(p, 0, 0, 0, 0, i*30)
		case(t, 0, 0.31, 1.335, 0.6, 0.289, 0.47, 0.1, BRIGHT if i%3==0 else STEEL)
		case(t, 0, 0.475, 1.35, 0.358, 0.067, 0.184, 0.04, BASE)
		box(t, 0, 0.517, 1.36, 0.19, 0.046, 0.06, "+"+ICE)
		case(t, 0, 0.498, 0.912, 0.12, 0.11, 0.267, 0.035, JOINT)
		if i%3==0:
			case(t, 0, -.06, 1.543, 0.51, 0.73, 0.21, 0.07, JOINT)
			box(t, 0, 0.13, 1.67, 0.32, 0.086, 0.045, "+"+ICE)

func battery() -> void:
	var p: Node3D = group(item, 0, 0.02, 0, 11, -6, -4)
	for k: int in [-1, 1]:
		case(p, 0, 1.076*k, 0, 3, 0.261, 1.68, 0.33, JOINT)
		case(p, 0, 1.2*k, 0, 2.85, 0.13, 1.5, 0.28, STEEL)
		for side: int in [-1, 1]:
			case(p, side*1.28, 1.12*k, 0, 0.64, 0.36, 1.71, 0.196, BRIGHT)
			bolt(p, side*1.29, 1.31, k*.5)
	for i: int in [-1, 0, 1]:
		var q: Node3D = group(p, i*.949, 0, 0)
		for k: int in [-1, 1]:
			disc(q, 0, 1.24*k, 0, 0.39, 0.187, BASE, 10)
			disc(q, 0, 1.36*k, 0, 0.28, 0.145, "b46c3d", 10)
			disc(q, 0, 1.433*k, 0, 0.17, 0.01, "+"+GOLD, 10)
			disc(q, 0, 0.814*k, 0, 0.467, 0.258, STEEL, 10)
			disc(q, 0, 0.665*k, 0, 0.46, 0.106, BASE, 10)
			disc(q, 0, 0.57*k, 0, 0.45, 0.076, "ef8224", 10)
		disc(q, 0, 0, 0, 0.397, 1.4, "+"+GOLD)
		for m: int in range(5): disc(q, 0, -.389+.192*m, 0, 0.41, 0.066, "873622", 16)
		for side: int in [-1, 1]:
			case(q, side*.32, 0, 0.271, 0.128, 1.48, 0.179, 0.04, BASE)
			box(q, side*.322, 0, 0.371, 0.078, 0.776, 0.02, STEEL)
		case(q, 0, 0, 0.44, 0.175, 1.243, 0.12, 0.04, BASE)
		box(q, 0, 0.14, 0.523, 0.065, 0.58, 0.025, "+ffe687")

func core() -> void:
	var p: Node3D = group(item, 0, -.07, 0, 14)
	case(p, 0, -.53, 0, 3.09, 0.2, 3.09, 0.4, STEEL)
	case(p, 0, -.31, 0, 3.14, 0.35, 3.14, 0.28, BASE)
	case(p, 0, -.1, 0, 2.83, 0.096, 2.83, 0.17, "+"+LILAC)
	case(p, 0, 0.02, 0, 3.02, 0.19, 3.02, 0.3, JOINT)
	for i: int in range(4):
		var t: Node3D = group(p, 0, 0, 0, 0, 90*i)
		for k: int in range(9):
			box(t, (k-4)*.206, -.28, 1.58, 0.109, 0.234, 0.346, "cb8854")
			box(t, (k-4)*.206, 0.12, 1.24, 0.049, 0.034, 0.231, "+"+LILAC)
		case(t, 0, 0.235, 1.334, 1.86, 0.213, 0.224, 0.063, BASE)
		for s: int in range(5): box(t, (s-2)*.295, 0.35, 1.33, 0.17, 0.045, 0.076, STEEL)
		case(t, 1.147, 0.219, 1.147, 0.709, 0.25, 0.709, 0.152, BRIGHT)
		bolt(t, 1.18, 0.36, 1.196)
		box(t, 0, 0.403, 1.015, 0.76, 0.046, 0.06, "+"+LILAC)
	case(p, 0, 0.242, 0, 2.14, 0.264, 2.14, 0.23, STEEL)
	case(p, 0, 0.446, 0, 1.86, 0.196, 1.86, 0.16, BLACK)
	case(p, 0, 0.56, 0, 1.59, 0.083, 1.59, 0.141, "+"+LILAC)
	case(p, 0, 0.625, 0, 1.42, 0.096, 1.42, 0.101, "462a8a")
	for edge:int in range(4):
		var pad:Node3D = group(p, 0, 0, 0, 0, 90*edge)
		for i:int in range(4):
			box(pad, -.56+.096*i, 0.677, 0.55, 0.05, 0.02, 0.149, "+8455d6")
	case(p, 0, 0.713, 0, 0.801, 0.106, 0.801, 0.026, "+"+LILAC, 45)
	case(p, 0, 0.783, 0, 0.474, 0.05, 0.474, 0.021, "392260", 45)
	case(p, 0, 0.819, 0, 0.24, 0.07, 0.24, 0.02, "+e5bcff", 45)

func jet() -> void:
	var p: Node3D = group(item, 0, 0, 0, 90, 0, 0)
	for arg: Array in [[-1.73, 0.77, 0.22, JOINT], [-1.42, 1.02, 0.486, STEEL], [-1.136, 0.98, 0.144, "+"+ICE], [-.507, 1., 1.187, BASE], [.204, 0.844, 0.508, "+"+ICE], [.57, 1.134, 0.329, STEEL], [.771, 1.048, 0.124, BLACK], [1.082, 0.932, 0.599, JOINT], [1.375, 0.963, 0.11, STEEL], [1.434, 0.861, 0.067, "+"+ICE], [1.477, 0.795, 0.096, BASE], [1.543, 0.635, 0.084, "+"+ICE], [1.609, 0.532, 0.08, "137299"], [1.662, 0.408, 0.052, "+adffff"]]:
		disc(p, 0, arg[0], 0, arg[1], arg[2], arg[3], 16)
	for i: int in range(12):
		var t: Node3D = group(p, 0, 0, 0, 0, i*30)
		case(t, 0, -.51, 1.04, 0.441, 1.98, 0.22, 0.083, BRIGHT if i%2==1 else JOINT)
		case(t, 0, -.547, 1.157, 0.262, 1.15, 0.07, 0.05, BASE)
		box(t, 0, -.437, 1.204, 0.114, 0.663, 0.044, "+"+ICE if i%2==0 else STEEL)
		case(t, 0, 1.174, 0.981, 0.377, 0.84, 0.166, 0.077, BASE if i%2 else STEEL)
		case(t, 0, 0.46, 1.101, 0.281, 0.288, 0.21, 0.055, "f48525")
		box(t, 0, 1.666, 0.49, 0.068, 0.047, 0.322, BASE)

func magnet() -> void:
	var p: Node3D = group(item, 0, 0, 0, 18, 0)
	case(p, 0, -.12, -1.13, 3.218, 1.099, 1.214, 0.309, JOINT)
	case(p, 0, 0.468, -1.15, 2.782, 0.12, 1.069, 0.248, "cd7128")
	case(p, 0, 0.572, -1.15, 1.612, 0.14, 0.942, 0.191, BASE)
	for i: int in range(4): box(p, (i-1.5)*.3, 0.661, -1.15, 0.136, 0.063, 0.544, "+"+GOLD, 12)
	for s: int in [-1, 1]:
		var t: Node3D = group(p, s*1.108, 0, 0.342, 90)
		disc(t, 0, -.35, 0, 0.61, 1.965, BASE, 10)
		disc(t, 0, -.211, 0, 0.577, 1.59, "+"+GOLD, 12)
		for k: int in range(5): disc(t, 0, -.8+k*.25, 0, 0.611, 0.129, "b34e16", 12)
		for k: int in range(4):
			var q: Node3D = group(t, 0, 0, 0, 0, k*90)
			case(q, 0, -.304, 0.561, 0.28, 1.8, 0.171, 0.076, JOINT)
		case(t, 0, -1.2, 0, 1.329, 0.417, 1.387, 0.25, BRIGHT)
		case(t, 0, 0.503, 0, 1.38, 0.42, 1.36, 0.267, BRIGHT)
		case(t, 0, 0.751, 0, 1.27, 0.19, 1.25, 0.231, BASE)
		case(t, 0, 0.874, 0, 1.24, 0.106, 1.21, 0.23, "+"+GOLD)
		case(t, 0, 1.075, 0, 1.345, 0.348, 1.336, 0.254, JOINT)
		disc(t, 0, 1.291, 0, 0.505, 0.136, STEEL, 8)
		disc(t, 0, 1.364, 0, 0.406, 0.136, BLACK, 8)
		disc(t, 0, 1.453, 0, 0.299, 0.087, "+"+GOLD, 8)

func gun() -> void:
	var p: Node3D = group(item, 0, 0, 0)
	disc(p, 0, -.721, -.532, 1.284, 0.34, BASE)
	disc(p, 0, -.547, -.532, 1.196, 0.154, STEEL)
	disc(p, 0, -.388, -.532, 1.03, 0.237, "+"+GOLD)
	disc(p, 0, -.242, -.532, 0.97, 0.213, BLACK)
	case(p, 0, 0.27, -.878, 2.135, 1.044, 1.96, 0.4, STEEL)
	case(p, 0, 0.642, -.884, 2.201, 0.326, 2.088, 0.285, BRIGHT)
	case(p, 0, 0.867, -.888, 1.67, 0.17, 1.473, 0.181, JOINT)
	for i: int in range(4): box(p, 0, 0.969, -1.403+i*.298, 1.02, 0.08, 0.12, BLACK)
	for side: int in [-1, 1]:
		var t: Node3D = group(p, 0.494*side, 0.202, 1.089, 90)
		disc(t, 0, -.499, 0, 0.441, 1.55, JOINT, 10)
		disc(t, 0, -.046, 0, 0.458, 0.152, "e5762c", 10)
		disc(t, 0, 0.612, 0, 0.261, 1.308, BLACK, 10)
		for k: int in range(4):
			disc(t, 0, 0.244+.138*k, 0, 0.353, 0.076, STEEL, 10)
		disc(t, 0, 0.989, 0, 0.35, 0.401, JOINT, 10)
		disc(t, 0, 1.194, 0, 0.33, 0.096, STEEL, 10)
		disc(t, 0, 1.24, 0, 0.284, 0.063, BLACK, 10)
		disc(t, 0, 1.298, 0, 0.186, 0.082, "+ffe08a", 10)
		case(p, 1.093*side, 0.092, -.553, 0.415, 0.831, 1.762, 0.122, BASE)
		case(p, 1.266*side, 0.115, -.493, 0.344, 0.55, 1.194, 0.1, "ec702a")
		box(p, 1.439*side, 0.145, -.421, 0.069, 0.136, 0.704, "+"+GOLD)

func drone() -> void:
	var p: Node3D = group(item, 0, 0, 0, 5)
	case(p, 0, 0, 0, 2.167, 0.903, 1.814, 0.477, STEEL)
	case(p, 0, 0.416, 0.145, 1.716, 0.301, 1.521, 0.38, BRIGHT)
	case(p, 0, 0.62, 0.233, 0.986, 0.177, 1.215, 0.34, BASE)
	for i: int in range(3): box(p, 0, 0.72, 0.02+i*.195, 0.471, 0.072, 0.107, "+"+MINT)
	var f: Node3D = group(p, 0, 0, 0.963, 90)
	disc(f, 0, 0, 0, 0.608, 0.354, BASE, 10)
	disc(f, 0, 0.23, 0, 0.492, 0.172, STEEL, 10)
	disc(f, 0, 0.328, 0, 0.409, 0.115, BLACK, 10)
	disc(f, 0, 0.445, 0, 0.311, 0.202, "+"+MINT, 10, 0.168)
	for side: int in [-1, 1]:
		var q: Node3D = group(p, 1.632*side, 0.125, 0, 0, side*-15, side*12)
		case(q, -.501*side, -.171, 0, 0.786, 0.439, 0.795, 0.16, JOINT)
		disc(q, 0, -.331, 0, 0.54, 0.731, BASE, 10)
		disc(q, 0, -.556, 0, 0.554, 0.138, "+"+MINT, 10)
		case(q, 0, 0.107, 0, 1.173, 0.518, 1.84, 0.381, "147b88")
		case(q, 0, 0.354, -.174, 0.825, 0.235, 1.772, 0.247, BRIGHT)
		for k: int in range(4): box(q, 0, 0.469, -.85+k*.188, 0.425, 0.034, 0.093, BLACK)
		case(q, 0, 0.048, -.936, 0.545, 0.482, 1.585, 0.249, BASE)
		box(q, 0, 0.311, -1.333, 0.128, 0.038, 0.506, "+"+MINT)
		box(q, 0, 0.157, 0.93, 0.604, 0.088, 0.037, "+"+MINT)
