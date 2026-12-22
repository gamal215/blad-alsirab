class_name World
extends Node3D

const KitLib: = preload("res://scripts/kit.gd")




const SIZE: = 320.0
const TOWN_R: = 44.0

var noise_main: FastNoiseLite
var noise_detail: FastNoiseLite
# False until the staged build finishes. The game loop keeps running while the world is
# being built, so anything that touches sun/sky must check this first.
var built: = false
var oasis: = Vector2(-88.0, -62.0)
var ruins: = Vector2(92.0, -84.0)

var mat_sand: StandardMaterial3D
var mat_rock: StandardMaterial3D
var mat_stone: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_cloth_red: StandardMaterial3D
var mat_cloth_blue: StandardMaterial3D
var mat_awning: StandardMaterial3D
var mat_banner: StandardMaterial3D
var mat_gold: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_leaf: Material
var mat_dark: StandardMaterial3D
var mat_roof: StandardMaterial3D
var mat_marble: StandardMaterial3D

var world_env: WorldEnvironment
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var lantern_lights: Array[OmniLight3D] = []

var player_spawn: = Vector3(0.0, 1.5, 10.0)
var horse_spawn: = Vector3(8.0, 0.6, 24.0)
var boss_spawn: = Vector3.ZERO
var enemy_spawns: Array[Vector3] = []
var npcs: Array = []
var gate_guard_pos: = Vector3(0.0, 0.0, 30.0)
var well_pos: = Vector3(0.0, 0.0, 0.0)
var ruins_pos: = Vector3.ZERO
var doors: Array = []
var interior_origin: = Vector3(0.0, -80.0, 0.0)
var interior_spawn: = Vector3(0.0, -78.6, 1.5)
var interior_exit: = Vector3(0.0, -80.0, 6.2)
var interior_npc: Dictionary = {}

var _quality: = 1

func build(quality: int) -> void :
	_quality = quality
	noise_main = FastNoiseLite.new()
	noise_main.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_main.frequency = 0.0075
	noise_main.fractal_octaves = 4
	noise_main.fractal_gain = 0.52
	noise_detail = FastNoiseLite.new()
	noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_detail.frequency = 0.035
	noise_detail.fractal_octaves = 2

	_make_materials()
	_build_environment()
	_build_sky()
	_build_horizon()
	_build_terrain()
	_build_town()
	_build_wilds()
	_dress_town(get_node("Town"))
	_kit_town(get_node("Town"))
	_dress_wilds(get_node("Wilds"))
	_build_ground_cover(self)
	_merge_static(get_node("Town"))
	_merge_static(get_node("Wilds"))
	_place_spawns()
	built = true


# Same build as build(), but split into steps that yield a frame between each one so
# the loading screen can draw its progress. A phone is much slower than a desktop:
# one long blocking call looks like a frozen game, which is what players report.
var step_label: = ""

const STEP_NAMES: = [
	"تجهيز المواد", "تجهيز الإضاءة", "السماء", "خط الأفق", "الأرض", "البلدة", "البراري", 
	"زينة البلدة", "مباني البلدة", "زينة البراري", "النباتات", "دمج البلدة", "دمج البراري", "المواقع", 
]

func build_staged(quality: int, on_progress: Callable = Callable()) -> void :
	_quality = quality
	noise_main = FastNoiseLite.new()
	noise_main.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise_main.frequency = 0.0075
	noise_main.fractal_octaves = 4
	noise_main.fractal_gain = 0.52
	noise_detail = FastNoiseLite.new()
	noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_detail.frequency = 0.035
	noise_detail.fractal_octaves = 2

	var steps: Array = [
		func():
			_make_materials(), 
		func():
			_build_environment(), 
		func():
			_build_sky(), 
		func():
			_build_horizon(), 
		func():
			_build_terrain(), 
		func():
			_build_town(), 
		func():
			_build_wilds(), 
		func():
			_dress_town(get_node("Town")), 
		func():
			_kit_town(get_node("Town")), 
		func():
			_dress_wilds(get_node("Wilds")), 
		func():
			_build_ground_cover(self), 
		func():
			_merge_static(get_node("Town")), 
		func():
			_merge_static(get_node("Wilds")), 
		func():
			_place_spawns(), 
	]
	var total: = float(steps.size())
	for i in steps.size():
		step_label = String(STEP_NAMES[i]) if i < STEP_NAMES.size() else ""
		if on_progress.is_valid():
			on_progress.call(float(i) / total)
		await get_tree().process_frame
		(steps[i] as Callable).call()
	if on_progress.is_valid():
		on_progress.call(1.0)
	built = true
	await get_tree().process_frame



func _merge_static(root: Node3D) -> void :
	var inv: = root.global_transform.affine_inverse()
	var buckets: = {}
	var victims: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is MeshInstance3D:
				var mi: = c as MeshInstance3D
				var m: Material = mi.material_override
				if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
					m = mi.get_active_material(0)
				if mi.mesh == null or mi.mesh.get_surface_count() < 1 or m == null:
					stack.append(c)
					continue
				var fmt: int = 1
				if mi.mesh is ArrayMesh:
					fmt = (mi.mesh as ArrayMesh).surface_get_format(0)
				var key: = "%d_%d" % [m.get_instance_id(), fmt]
				if not buckets.has(key):
					buckets[key] = {"mat": m, "items": []}
				buckets[key]["items"].append([mi.mesh, inv * mi.global_transform])
				victims.append(mi)
			else:
				stack.append(c)
	var made: = 0
	for key in buckets:
		var b: Dictionary = buckets[key]
		var items: Array = b["items"]
		if items.size() < 2:
			continue
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in items:
			st.append_from(it[0], 0, it[1])
		var m: = MeshInstance3D.new()
		m.name = "Merged_%d" % made
		m.mesh = st.commit()
		m.material_override = b["mat"]
		root.add_child(m)
		made += 1
	for v in victims:
		if v.get_parent() != null:
			v.get_parent().remove_child(v)
	print("MERGE town: merged ", victims.size(), " meshes into ", made, " draws")



func _shore_r(angle: float) -> float:

	return 26.0 * (1.0 + 0.13 * sin(3.0 * angle + 0.7)
		+ 0.075 * sin(7.0 * angle + 2.1) + 0.045 * sin(11.0 * angle + 4.3))

const WATER_Y: = -0.55
const SHORE_N: = 180
var _shore_tab: PackedFloat32Array = PackedFloat32Array()

func _build_shore_tab() -> void :


	_shore_tab = PackedFloat32Array()
	_shore_tab.resize(SHORE_N)
	for i in SHORE_N:
		var a: = TAU * float(i) / float(SHORE_N)
		var ca: = cos(a)
		var sa: = sin(a)
		var found: = 62.0
		var r: = 5.0
		while r < 62.0:
			if height_at(oasis.x + ca * r, oasis.y + sa * r) >= WATER_Y:
				found = r
				break
			r += 0.5
		_shore_tab[i] = found

func _shore_at(angle: float) -> float:
	if _shore_tab.is_empty():
		_build_shore_tab()
	var t: = fposmod(angle, TAU) / TAU * float(SHORE_N)
	var i0: = int(t) % SHORE_N
	var i1: = (i0 + 1) % SHORE_N
	return lerpf(_shore_tab[i0], _shore_tab[i1], t - floor(t))

func height_at(x: float, z: float) -> float:
	var d: = Vector2(x, z).length()
	var h: = noise_main.get_noise_2d(x, z) * 15.0 + noise_detail.get_noise_2d(x, z) * 2.6
	h *= smoothstep(TOWN_R, TOWN_R + 30.0, d)
	var od: = Vector2(x - oasis.x, z - oasis.y).length()

	var odw: = od / (_shore_r(atan2(z - oasis.y, x - oasis.x)) / 26.0)
	if odw < 34.0:
		h = lerpf(-2.4, h, smoothstep(15.0, 34.0, odw))
	var rd: = Vector2(x - ruins.x, z - ruins.y).length()
	if rd < 34.0:
		h = lerpf(1.4, h, smoothstep(18.0, 34.0, rd))
	return h

func normal_at(x: float, z: float) -> Vector3:
	var e: = 1.2
	var hl: = height_at(x - e, z)
	var hr: = height_at(x + e, z)
	var hd: = height_at(x, z - e)
	var hu: = height_at(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hd - hu).normalized()



func _noise_tex(freq: float, octaves: int, lo: = 0.7, hi: = 1.0) -> NoiseTexture2D:
	var n: = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	var t: = NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true



	var grad: = Gradient.new()
	grad.set_color(0, Color(lo, lo, lo))
	grad.set_color(1, Color(hi, hi, hi))
	t.color_ramp = grad
	t.noise = n
	return t

func _std(c: Color, rough: = 0.9, metal: = 0.0, tex: Texture2D = null, uv: = 1.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(uv, uv, 1.0)
	return m

func _leaf_mat() -> Material:




	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode cull_disabled, depth_draw_opaque;\nuniform vec4 tint : source_color = vec4(0.30, 0.45, 0.17, 1.0);\nuniform float clear_radius = 8.0;\nvoid fragment() {\n\tvec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\tif (distance(wp, CAMERA_POSITION_WORLD) < clear_radius) {\n\t\tdiscard;\n\t}\n\tALBEDO = tint.rgb;\n\tROUGHNESS = 0.92;\n\tSPECULAR = 0.15;\n}\n"














	var m: = ShaderMaterial.new()
	m.shader = sh
	return m

func _sand_normal_tex() -> ImageTexture:


	var n: = 128
	var hgt: = PackedFloat32Array()
	hgt.resize(n * n)
	for y in n:
		var fy: = TAU * float(y) / float(n)
		for x in n:
			var fx: = TAU * float(x) / float(n)

			var rip: = sin(fx * 7.0 + sin(fy * 3.0) * 1.5) * 0.34
			rip += sin(fx * 13.0 + fy * 4.0 + 1.1) * 0.22
			var g: = noise_detail.get_noise_2d(float(x) * 0.9, float(y) * 0.9) * 0.8
			hgt[y * n + x] = rip + g
	var px: = PackedByteArray()
	px.resize(n * n * 3)
	for y in n:
		for x in n:
			var hl: = hgt[y * n + (x - 1 + n) % n]
			var hr: = hgt[y * n + (x + 1) % n]
			var hd: = hgt[((y - 1 + n) % n) * n + x]
			var hu: = hgt[((y + 1) % n) * n + x]
			var v: = Vector3((hl - hr) * 1.5, (hd - hu) * 1.5, 1.0).normalized()
			var o: = (y * n + x) * 3
			px[o] = int(clampf(v.x * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			px[o + 1] = int(clampf(v.y * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			px[o + 2] = int(clampf(v.z * 0.5 + 0.5, 0.0, 1.0) * 255.0)
	var img: = Image.create_from_data(n, n, false, Image.FORMAT_RGB8, px)
	return ImageTexture.create_from_image(img)

func _make_materials() -> void :
	mat_sand = _std(Color(1.18, 1.14, 1.06), 0.99)
	mat_sand.vertex_color_use_as_albedo = true
	mat_sand.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_sand.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var sand_tex: Texture2D = load("res://assets/tex/sand.jpg")
	if sand_tex != null:
		mat_sand.albedo_texture = sand_tex
		# Triplanar on the sand made the first terrain frame never finish on GL
		# Compatibility (the loading screen froze for good). Plain UVs are cheap
		# and always render.
		mat_sand.uv1_scale = Vector3(6.0, 6.0, 1.0)
		mat_sand.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	# normal map off: the sand shader variant stalled the first terrain frame
	pass

	var stone_tex: = _noise_tex(0.15, 3, 0.4, 0.85)
	mat_stone = _std(Color(0.68, 0.64, 0.57), 0.95, 0.0, stone_tex, 3.0)
	mat_rock = _std(Color(0.42, 0.37, 0.32), 0.96, 0.0, stone_tex, 2.2)
	mat_marble = _std(Color(0.8, 0.77, 0.7), 0.9, 0.0, stone_tex, 1.2)
	mat_roof = _std(Color(0.44, 0.26, 0.15), 0.92, 0.0, _noise_tex(0.16, 3, 0.48, 1.0), 1.1)
	mat_wood = _std(Color(0.26, 0.17, 0.1), 0.9)
	mat_dark = _std(Color(0.1, 0.08, 0.07), 0.9)
	mat_cloth_red = _std(Color(0.52, 0.12, 0.1), 0.94)
	mat_cloth_blue = _std(Color(0.46, 0.14, 0.11), 0.94)

	mat_awning = _std(Color(0.74, 0.62, 0.43), 0.95, 0.0, _noise_tex(0.12, 2, 0.75, 1.0), 3.0)
	mat_banner = _std(Color(0.65, 0.35, 0.22), 0.94, 0.0, _noise_tex(0.14, 2, 0.75, 1.0), 2.0)
	mat_gold = _std(Color(0.78, 0.58, 0.22), 0.35, 0.75)
	mat_leaf = _leaf_mat()
	mat_water = _std(Color(0.04, 0.16, 0.18), 0.06, 0.55)
	mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_water.albedo_color.a = 0.93



func _build_environment() -> void :
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: = Sky.new()
	var sm: = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.19, 0.34, 0.55)
	sm.sky_horizon_color = Color(0.97, 0.83, 0.62)
	sm.sky_curve = 0.16
	sm.sky_energy_multiplier = 1.05
	sm.ground_bottom_color = Color(0.3, 0.25, 0.19)
	sm.ground_horizon_color = Color(0.8, 0.69, 0.5)
	sm.sun_angle_max = 14.0
	sm.sun_curve = 0.12
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_color = Color(0.66, 0.63, 0.6)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.92, 0.8, 0.63)
	env.fog_density = 0.0022 if _quality >= 1 else 0.0032
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 320.0 if _quality >= 2 else (260.0 if _quality == 1 else 180.0)
	env.fog_depth_curve = 1.35
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.45
	env.glow_enabled = _quality >= 2
	env.glow_intensity = 0.35
	env.glow_bloom = 0.03
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.14
	env.adjustment_brightness = 1.0
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-20.0, -30.0, 0.0)
	sun.light_energy = 1.35
	sun.light_color = Color(0.95, 0.82, 0.65)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 120.0 if _quality >= 2 else (90.0 if _quality == 1 else 60.0)
	sun.shadow_bias = 0.006
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 6.5
	sun.shadow_opacity = 0.86
	sun.light_angular_distance = 2.4
	add_child(sun)


	fill = DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-24.0, 148.0, 0.0)
	fill.light_energy = 0.42
	fill.light_color = Color(0.72, 0.75, 0.86)
	fill.shadow_enabled = false
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)



func _build_terrain() -> void :
	var cells: = 128 if _quality >= 2 else (104 if _quality == 1 else 76)
	var step: = SIZE / float(cells)
	var half: = SIZE * 0.5
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array = []
	for i in cells:
		var row: Array = []
		for j in cells:
			var x: = - half + i * step
			var z: = - half + j * step
			row.append(Vector3(x, height_at(x, z), z))
		verts.append(row)

	for i in cells - 1:
		for j in cells - 1:
			var p00: Vector3 = verts[i][j]
			var p10: Vector3 = verts[i + 1][j]
			var p01: Vector3 = verts[i][j + 1]
			var p11: Vector3 = verts[i + 1][j + 1]
			_tri(st, p00, p10, p11)
			_tri(st, p00, p11, p01)

	var mesh: = st.commit()
	var mi: = MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = mat_sand
	add_child(mi)

	var body: = StaticBody3D.new()
	body.name = "TerrainBody"
	var shape: = CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void :
	for p in [a, b, c]:
		st.set_color(_terrain_color(p.x, p.z, p.y))
		st.set_normal(normal_at(p.x, p.z))
		st.set_uv(Vector2(p.x, p.z) * 0.06)
		st.add_vertex(p)

func _terrain_color(x: float, z: float, h: float) -> Color:
	var _c: = _terrain_color_base(x, z, h)

	var sl: = absf(h - height_at(x + 1.6, z)) + absf(h - height_at(x, z + 1.6))
	var shade: = 1.0 - clampf(sl * 0.055, 0.0, 0.22)
	return Color(_c.r * shade, _c.g * shade, _c.b * shade)

func _terrain_color_base(x: float, z: float, h: float) -> Color:
	var n: = noise_detail.get_noise_2d(x * 2.3, z * 2.3) * 0.5 + 0.5
	var n2: = noise_main.get_noise_2d(x * 0.6, z * 0.6) * 0.5 + 0.5
	var c: = Color(0.55, 0.42, 0.24).lerp(Color(0.4, 0.3, 0.17), n)
	c = c.lerp(Color(0.47, 0.35, 0.21), n2 * 0.45)
	var od: = Vector2(x - oasis.x, z - oasis.y).length()
	var dsh: = od - _shore_at(atan2(z - oasis.y, x - oasis.x))
	od = od / (_shore_r(atan2(z - oasis.y, x - oasis.x)) / 26.0)
	if od < 38.0:
		var g: = clampf(1.0 - od / 38.0, 0.0, 1.0)
		c = c.lerp(Color(0.3, 0.36, 0.18), g * 0.85)



	if dsh < 2.6:
		c = c.lerp(Color(0.3, 0.25, 0.17), clampf((2.6 - dsh) / 2.0, 0.0, 1.0) * 0.7)
	if dsh < 0.9:
		c = c.lerp(Color(0.23, 0.19, 0.13), clampf((0.9 - dsh) / 0.9, 0.0, 1.0) * 0.92)
	if dsh < 0.25:
		c = c.lerp(Color(0.15, 0.13, 0.09), clampf((0.25 - dsh) / 0.25, 0.0, 1.0))
	if h > 5.0:
		c = c.lerp(Color(0.4, 0.35, 0.3), clampf((h - 5.0) / 6.0, 0.0, 1.0))

	var rip: = sin(x * 0.42 + sin(z * 0.13) * 3.0 + z * 0.11) * 0.5 + 0.5
	var rip2: = sin(x * 1.31 - z * 0.77 + sin(x * 0.07) * 4.0) * 0.5 + 0.5
	var grain: = sin(x * 5.3 + z * 4.1) * 0.5 + 0.5
	c = c * lerpf(0.94, 1.07, rip * 0.65 + rip2 * 0.35)
	c = c * lerpf(0.97, 1.03, grain)

	var broad: = noise_main.get_noise_2d(x * 0.12 + 8.0, z * 0.12 - 5.0) * 0.5 + 0.5
	c = c.lerp(Color(0.62, 0.47, 0.28), clampf((broad - 0.45) * 1.5, 0.0, 1.0) * 0.35)
	c = c.lerp(Color(0.44, 0.31, 0.18), clampf((0.45 - broad) * 1.5, 0.0, 1.0) * 0.35)
	var d: = Vector2(x, z).length()
	if d < TOWN_R + 6.0:
		c = c.lerp(Color(0.52, 0.44, 0.32), 0.6)

	if absf(x) < 4.5 and z > TOWN_R - 6.0 and z < 190.0:
		c = c.lerp(Color(0.46, 0.36, 0.24), 0.55)
	return c



func _build_town() -> void :
	var town: = Node3D.new()
	town.name = "Town"
	add_child(town)


	var plaza_ring: = MeshInstance3D.new()
	var prm: = CylinderMesh.new()
	prm.top_radius = 15.0
	prm.bottom_radius = 15.0
	prm.height = 0.08
	prm.radial_segments = 40
	plaza_ring.mesh = prm
	plaza_ring.material_override = _std(Color(0.44, 0.37, 0.27), 0.99)
	plaza_ring.position = Vector3(0, 0.04, 0)
	town.add_child(plaza_ring)


	var wall_h: = 8.0
	var wall_t: = 2.0
	var half: = 40.0
	var wmat: = _masonry_mat()
	_box(town, Vector3(half * 2.0, wall_h, wall_t), Vector3(0, wall_h * 0.5, - half), wmat)
	_box(town, Vector3(wall_t, wall_h, half * 2.0), Vector3( - half, wall_h * 0.5, 0), wmat)
	_box(town, Vector3(wall_t, wall_h, half * 2.0), Vector3(half, wall_h * 0.5, 0), wmat)
	_box(town, Vector3(half - 8.5, wall_h, wall_t), Vector3( - (half + 8.5) * 0.5, wall_h * 0.5, half), wmat)
	_box(town, Vector3(half - 8.5, wall_h, wall_t), Vector3((half + 8.5) * 0.5, wall_h * 0.5, half), wmat)
	var merlon: Array = []
	var mx: = - half
	while mx < half:
		merlon.append(KitLib.xform(Vector3(mx, wall_h, - half), 0.0, Vector3(1.1, 1.1, wall_t)))
		if absf(mx) > 9.0:
			merlon.append(KitLib.xform(Vector3(mx, wall_h, half), 0.0, Vector3(1.1, 1.1, wall_t)))
		mx += 1.9
	var mz: = - half
	while mz < half:
		merlon.append(KitLib.xform(Vector3( - half, wall_h, mz), 0.0, Vector3(wall_t, 1.1, 1.1)))
		merlon.append(KitLib.xform(Vector3(half, wall_h, mz), 0.0, Vector3(wall_t, 1.1, 1.1)))
		mz += 1.9
	var mbox: = BoxMesh.new()
	_multimesh(town, mbox, wmat, merlon)
	var tower_xy: = [Vector3( - half, 0, - half), Vector3(half, 0, - half), Vector3( - half, 0, half), Vector3(half, 0, half), 
		Vector3(-8.6, 0, half), Vector3(8.6, 0, half)]
	for tp in tower_xy:
		var t: Vector3 = tp
		for part in [["tower-square-base", 0.0], ["tower-square-mid", 4.24], ["tower-square-top", 8.48], ["tower-square-roof", 9.74]]:
			var nd: = KitLib.place(town, String(part[0]), t + Vector3(0, float(part[1]), 0), 0.0, 4.2)
			if nd != null:
				_tint_meshes(nd, _roof_mat() if String(part[0]).ends_with("roof") else _masonry_mat())

	_box(town, Vector3(18.5, 1.6, 2.2), Vector3(0, 8.2, half), mat_stone)
	_box(town, Vector3(18.5, 0.5, 2.6), Vector3(0, 9.1, half), mat_gold)

	for sx in [-1.0, 1.0]:
		_box(town, Vector3(0.22, 5.2, 0.22), Vector3(sx * 7.0, 8.4, half + 2.35), mat_wood)
		_box(town, Vector3(3.0, 0.2, 0.2), Vector3(sx * 7.0, 10.9, half + 2.35), mat_gold)
		var bn: = KitLib.place(town, "banner-red", Vector3(sx * 7.0, 6.4, half + 2.45), 0.0, 5.2)
		if bn != null:
			bn.rotation.z = sx * 0.02
			_tint_meshes(bn, mat_cloth_red)
			for k in bn.find_children("*", "GeometryInstance3D", true, false):
				(k as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	var houses: = [
		Vector3(-24, 0, -14), Vector3(-24, 0, 6), Vector3(-22, 0, 24), 
		Vector3(24, 0, -16), Vector3(25, 0, 4), Vector3(23, 0, 22), 
		Vector3(-6, 0, -28), Vector3(12, 0, -27), Vector3(-34, 0, -30), Vector3(34, 0, -32), 
	]
	var idx: = 0
	for p in houses:
		_house(town, p, 0.0 if idx % 2 == 0 else PI * 0.5, idx)
		idx += 1

	_mosque(town, Vector3(-30.0, 0.0, -30.0))


	_build_interior()
	well_pos = Vector3(0, 0, 0)
	# The well is the town landmark and the camera kept sliding inside it: give it a
	# real body so both the player and the spring arm stop at the stone rim.
	var well_body: = StaticBody3D.new()
	well_body.name = "WellBody"
	var well_shape: = CollisionShape3D.new()
	var well_cyl: = CylinderShape3D.new()
	well_cyl.radius = 2.35
	well_cyl.height = 2.6
	well_shape.shape = well_cyl
	well_body.add_child(well_shape)
	well_body.position = Vector3(0, 1.3, 0)
	town.add_child(well_body)
	# Stone rim built from individual blocks instead of one smooth cylinder: it reads
	# as masonry up close and casts a broken shadow on the sand.
	var blocks: = 20
	var stone_ring: = mat_stone
	var stone_dark: = _std(Color(0.60, 0.56, 0.49), 0.95, 0.0, _noise_tex(0.15, 3, 0.4, 0.85), 3.0)
	# Two courses of masonry standing up off the sand. A well reads as a well by the
	# height of its parapet and by the dark shaft inside it, not by stones laid flat.
	for course in 2:
		var r: = 1.76 - 0.03 * float(course)
		for bi in blocks:
			var a: = TAU * (float(bi) + 0.5 * float(course)) / float(blocks)
			var h: = 0.34 + 0.03 * float((bi + course) % 3) + 0.13 * clampf(cos(a), 0.0, 1.0)
			var bpos: = Vector3(sin(a) * r, 0.16 + 0.38 * float(course) + h * 0.5 + 0.13 * clampf(cos(a), 0.0, 1.0), cos(a) * r)
			_box_rot(town, Vector3(0.58, h, 0.4), bpos, stone_ring if course == 0 else stone_dark, a + PI * 0.5)
	# the shaft: a dark wall you can see down into, and water well below the rim
	var shaft: = MeshInstance3D.new()
	var sc: = CylinderMesh.new()
	sc.top_radius = 1.62
	sc.bottom_radius = 1.42
	sc.height = 3.4
	sc.radial_segments = 20
	sc.cap_top = false
	sc.cap_bottom = false
	shaft.mesh = sc
	var shaft_m: = _std(Color(0.025, 0.022, 0.02), 1.0)
	shaft_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft.material_override = shaft_m
	shaft.position = Vector3(0, -0.7, 0)
	town.add_child(shaft)
	var water: = MeshInstance3D.new()
	var wc: = CylinderMesh.new()
	wc.top_radius = 1.45
	wc.bottom_radius = 1.45
	wc.height = 0.08
	wc.radial_segments = 20
	water.mesh = wc
	water.material_override = mat_water
	water.position = Vector3(0, -1.6, 0)
	town.add_child(water)
	# stone footing and a darker wet band at the foot
	var lip: = MeshInstance3D.new()
	var lc: = CylinderMesh.new()
	lc.top_radius = 2.12
	lc.bottom_radius = 2.3
	lc.height = 0.2
	lc.radial_segments = 20
	lip.mesh = lc
	lip.material_override = _std(Color(0.5, 0.46, 0.4), 0.95)
	lip.position = Vector3(0, 0.06, 0)
	town.add_child(lip)
	var damp: = MeshInstance3D.new()
	var dc: = CylinderMesh.new()
	dc.top_radius = 2.9
	dc.bottom_radius = 2.9
	dc.height = 0.04
	dc.radial_segments = 20
	damp.mesh = dc
	damp.material_override = _std(Color(0.42, 0.33, 0.22), 1.0)
	damp.position = Vector3(0, 0.02, 0)
	town.add_child(damp)
	# winch standing on the parapet: posts, crossbeam, windlass, rope and bucket
	for sx in [-1.0, 1.0]:
		_box(town, Vector3(0.2, 2.05, 0.2), Vector3(sx * 1.82, 2.0, 0), mat_wood)
	_box(town, Vector3(4.0, 0.19, 0.22), Vector3(0, 3.08, 0), mat_wood)
	var drum: = MeshInstance3D.new()
	var dm: = CylinderMesh.new()
	dm.top_radius = 0.16
	dm.bottom_radius = 0.16
	dm.height = 1.7
	dm.radial_segments = 10
	drum.mesh = dm
	drum.material_override = mat_wood
	drum.rotation.z = PI * 0.5
	drum.position = Vector3(0, 2.88, 0)
	town.add_child(drum)
	_box(town, Vector3(0.045, 1.55, 0.045), Vector3(0, 2.1, 0), mat_dark)
	var bucket: = MeshInstance3D.new()
	var bc: = CylinderMesh.new()
	bc.top_radius = 0.24
	bc.bottom_radius = 0.19
	bc.height = 0.34
	bc.radial_segments = 10
	bucket.mesh = bc
	bucket.material_override = mat_wood
	bucket.position = Vector3(0, 1.2, 0)
	town.add_child(bucket)


	for sp in [Vector3(-18.0, 0, 17.5), Vector3(18.0, 0, 17.5), Vector3(-15.0, 0, 6.0)]:
		_stall(town, sp, _stall_i)
		_stall_i += 1


	var clutter: = [
		Vector3(-18.5, 0, 12.0), Vector3(-17.0, 0, 13.4), Vector3(16.5, 0, 11.0), 
		Vector3(18.0, 0, 12.6), Vector3(-9.0, 0, 20.5), Vector3(9.5, 0, 20.0), 
		Vector3(-25.0, 0, -3.0), Vector3(26.0, 0, -4.0), Vector3(-4.0, 0, -22.0), 
		Vector3(6.0, 0, -22.5), Vector3(-31.0, 0, 8.0), Vector3(31.0, 0, 9.0), 
	]
	var barrel: = _cyl_mesh(0.42, 0.46, 1.0, 8)
	var crate: = BoxMesh.new()
	crate.size = Vector3(0.9, 0.9, 0.9)
	var pot: = _cyl_mesh(0.3, 0.42, 0.75, 8)
	var barrels: Array = []
	var crates: Array = []
	var pots: Array = []
	for i in clutter.size():
		var b: = Basis(Vector3.UP, randf() * TAU)
		var p: Vector3 = clutter[i] + Vector3(0, 0, 0)
		if i % 3 == 0:
			barrels.append(Transform3D(b, p + Vector3(0, 0.5, 0)))
		elif i % 3 == 1:
			crates.append(Transform3D(b, p + Vector3(0, 0.45, 0)))
		else:
			pots.append(Transform3D(b, p + Vector3(0, 0.38, 0)))
	_multimesh(town, barrel, mat_wood, barrels)
	_multimesh(town, crate, mat_wood, crates)
	_multimesh(town, pot, _std(Color(0.55, 0.34, 0.22), 0.9), pots)


	for p in [Vector3(-12, 0, 20), Vector3(12, 0, 20), Vector3(-12, 0, -20), Vector3(12, 0, -20)]:
		var pole: = _box(town, Vector3(0.18, 3.6, 0.18), p + Vector3(0, 1.8, 0), mat_dark)
		var lamp: = _box(town, Vector3(0.5, 0.7, 0.5), p + Vector3(0, 3.8, 0), mat_gold)
		var l: = OmniLight3D.new()
		l.position = p + Vector3(0, 3.8, 0)
		l.light_color = Color(1.0, 0.78, 0.45)
		l.light_energy = 1.2
		l.omni_range = 11.0
		l.shadow_enabled = false
		town.add_child(l)
		lantern_lights.append(l)


	var spots: = [Vector3(-16, 0, -6), Vector3(16, 0, -8), Vector3(-28, 0, 16), Vector3(28, 0, -2)]
	var trunks: Array = []
	var crowns: Array = []
	for p in spots:
		var b: = Basis(Vector3.UP, randf() * TAU)
		trunks.append(Transform3D(b, p + Vector3(0, 2.2, 0)))
		crowns.append(Transform3D(b, p + Vector3(0, 4.3, 0)))
	_multimesh(town, _cyl_mesh(0.16, 0.26, 4.4, 6), mat_wood, trunks)
	_multimesh(town, _frond_mesh(), mat_leaf, crowns)

func _mosque(parent: Node3D, p: Vector3) -> void :
	_box(parent, Vector3(14.0, 7.0, 11.0), p + Vector3(0, 3.5, 0), mat_stone)
	_box(parent, Vector3(14.6, 0.5, 11.6), p + Vector3(0, 7.2, 0), mat_stone)

	var drum: = MeshInstance3D.new()
	var dm: = CylinderMesh.new()
	dm.top_radius = 4.0
	dm.bottom_radius = 4.2
	dm.height = 1.4
	dm.radial_segments = 16
	drum.mesh = dm
	drum.material_override = mat_stone
	drum.position = p + Vector3(0, 7.9, 0)
	parent.add_child(drum)
	var dome: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = 4.0
	sm.height = 4.6
	sm.radial_segments = 18
	sm.rings = 10
	dome.mesh = sm
	dome.material_override = _std(Color(0.46, 0.38, 0.24), 0.62, 0.25)
	dome.position = p + Vector3(0, 10.3, 0)
	dome.scale = Vector3(1.0, 0.88, 1.0)
	parent.add_child(dome)
	var tip: = MeshInstance3D.new()
	var cone: = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.35
	cone.height = 1.6
	cone.radial_segments = 8
	tip.mesh = cone
	tip.material_override = mat_gold
	tip.position = p + Vector3(0, 13.9, 0)
	parent.add_child(tip)

	var min_h: = 15.0
	var min: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.5
	cyl.height = min_h
	cyl.radial_segments = 10
	min.mesh = cyl
	min.material_override = mat_stone
	min.position = p + Vector3(8.5, min_h * 0.5, -4.0)
	parent.add_child(min)
	_box(parent, Vector3(3.4, 0.6, 3.4), p + Vector3(8.5, min_h * 0.72, -4.0), mat_stone)
	var mcap: = MeshInstance3D.new()
	var cs: = SphereMesh.new()
	cs.radius = 1.3
	cs.height = 1.9
	cs.radial_segments = 10
	cs.rings = 6
	mcap.mesh = cs
	mcap.material_override = mat_gold
	mcap.position = p + Vector3(8.5, min_h + 0.6, -4.0)
	parent.add_child(mcap)

	_box(parent, Vector3(2.6, 4.0, 0.3), p + Vector3(0, 2.0, 5.6), mat_wood)
	_box(parent, Vector3(3.2, 0.5, 0.4), p + Vector3(0, 4.2, 5.6), mat_gold)

func _house(parent: Node3D, p: Vector3, rot: float, idx: int) -> void :


	var h: = 3.4 + float(idx % 3) * 0.5
	var w: = 7.0
	var d: = 6.0
	var b: = Basis(Vector3.UP, rot)
	_kit_panel(parent, p, rot + PI * 0.5, Vector3(0, 0, - d * 0.5), w, h, "wall")
	_kit_panel(parent, p, rot, Vector3( - w * 0.5, 0, 0), d, h, "wall")
	_kit_panel(parent, p, rot, Vector3(w * 0.5, 0, 0), d, h, "wall")
	_kit_panel(parent, p, rot + PI * 0.5, Vector3(0, 0, d * 0.5), 2.0, h, "wall-door")
	_kit_panel(parent, p, rot + PI * 0.5, Vector3(-2.45, 0, d * 0.5), 2.4, h, "wall-window-shutters")
	_kit_panel(parent, p, rot + PI * 0.5, Vector3(2.45, 0, d * 0.5), 2.4, h, "wall-window-shutters")
	var roof: = MeshInstance3D.new()
	var pm: = PrismMesh.new()
	pm.size = Vector3(w + 1.0, 2.0, d + 0.8)
	roof.mesh = pm
	roof.material_override = mat_roof
	roof.position = p + Vector3(0, h + 1.0, 0)
	roof.rotation.y = rot
	parent.add_child(roof)
	_box_rot(parent, Vector3(w + 1.2, 0.18, 0.22), p + Vector3(0, h + 0.05, 0), mat_wood, rot)

	var cp: = p + b * Vector3(0, h - 0.55, d * 0.5 + 0.75)
	for s in [-1.0, 1.0]:
		var panel: = _box_rot(parent, Vector3(w * 0.94, 0.06, 1.15), cp + b * Vector3(0, 0.22, s * 0.5), mat_awning, rot)
		panel.rotate_object_local(Vector3.RIGHT, s * 0.42)
	_box_rot(parent, Vector3(w * 0.96, 0.08, 0.08), cp + b * Vector3(0, 0.44, 0), mat_wood, rot)
	doors.append({
		"pos": p + b * Vector3(0.0, 0.0, d * 0.5 + 1.6), 
		"yaw": rot, 
		"name": ["بيت الشيخ", "بيت الحدّاد", "بيت النجار", "بيت العطّار", "بيت الخيّاط", "بيت الفخّاري", "بيت السقّا", "بيت الحلاق", "بيت المعلّم", "بيت التاجر"][idx % 10], 
	})

func _kit_panel(parent: Node3D, base_p: Vector3, base_rot: float, offset: Vector3, width: float, height: float, key: String) -> void :
	var b: = Basis(Vector3.UP, base_rot)
	var world_p: = base_p + b * offset
	var nd: = KitLib.place(parent, key, world_p, base_rot, 1.0)
	if nd == null:
		return
	nd.scale = Vector3(2.2, height, width)
	_tint_meshes(nd, _plaster_mat())

var _stall_i: = 0

func _stall(parent: Node3D, p: Vector3, i: int) -> void :
	var mat: = mat_cloth_red if i % 2 == 0 else mat_cloth_blue
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(parent, Vector3(0.14, 2.3, 0.14), p + Vector3(sx * 1.5, 1.15, sz * 1.1), mat_wood)

	for s in [-1.0, 1.0]:
		var slope: = _box(parent, Vector3(3.6, 0.07, 1.55), p + Vector3(0, 2.32, s * 0.72), mat)
		slope.rotate_object_local(Vector3.RIGHT, s * 0.38)
		var val: = _box(parent, Vector3(3.6, 0.34, 0.05), p + Vector3(0, 2.02, s * 1.42), mat)
		val.rotation.x = 0.0
	_cam_blocker(parent, Vector3(3.8, 0.5, 3.2), p + Vector3(0, 2.45, 0))
	_box(parent, Vector3(3.7, 0.09, 0.09), p + Vector3(0, 2.62, 0), mat_wood)
	_box(parent, Vector3(0.09, 0.5, 0.09), p + Vector3(-1.7, 2.35, 0), mat_wood)
	_box(parent, Vector3(0.09, 0.5, 0.09), p + Vector3(1.7, 2.35, 0), mat_wood)
	_box(parent, Vector3(3.0, 0.9, 2.0), p + Vector3(0, 0.55, 0), mat_wood)
	_box(parent, Vector3(0.7, 0.5, 0.7), p + Vector3(-0.7, 1.15, 0), mat_gold)



func probe_ground(x: float, z: float) -> float:
	var space: = get_world_3d().direct_space_state
	var q: = PhysicsRayQueryParameters3D.create(Vector3(x, 80.0, z), Vector3(x, -80.0, z))
	var hit: = space.intersect_ray(q)
	if hit.is_empty():
		return -999.0
	return hit["position"].y

func _build_wilds() -> void :
	var wilds: = Node3D.new()
	wilds.name = "Wilds"
	add_child(wilds)


	var rock_mesh: = SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 2.0
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 3
	var rock_xf: Array = []
	var sh_xf: Array = []
	var rock_count: = 90 if _quality >= 1 else 55
	for i in rock_count:
		var a: = randf() * TAU
		var r: = randf_range(TOWN_R + 8.0, 150.0)
		var x: = cos(a) * r
		var z: = sin(a) * r
		if Vector2(x - oasis.x, z - oasis.y).length() < 24.0:
			continue
		if Vector2(x - ruins.x, z - ruins.y).length() < 22.0:
			continue
		var s: = randf_range(0.7, 3.4)
		var b: = Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s * randf_range(0.6, 1.3), s))
		rock_xf.append(Transform3D(b, Vector3(x, height_at(x, z) + s * 0.25, z)))
		sh_xf.append(Transform3D(Basis().scaled(Vector3(s * 2.1, 1.0, s * 2.1)), 
			Vector3(x, height_at(x, z) + 0.05, z)))
	_multimesh(wilds, rock_mesh, mat_rock, rock_xf)
	_contact_shadows(wilds, sh_xf, "RockShadows")


	var trunks: Array = []
	var crowns: Array = []
	var bushes: Array = []
	for i in 26:
		var a: = randf() * TAU
		var r: = maxf(randf_range(25.0, 38.0), _shore_r(a) + 3.0)
		var x: = oasis.x + cos(a) * r
		var z: = oasis.y + sin(a) * r
		var y: = height_at(x, z)
		var b: = Basis(Vector3.UP, randf() * TAU)
		var sc: = randf_range(0.85, 1.25)
		trunks.append(Transform3D(b.scaled(Vector3(sc, sc, sc)), Vector3(x, y + 3.1 * sc, z)))
		crowns.append(Transform3D(b.scaled(Vector3(sc, sc, sc)), Vector3(x, y + 6.2 * sc, z)))
	for i in 40:
		var a: = randf() * TAU
		var r: = maxf(randf_range(24.0, 42.0), _shore_r(a) + 2.0)
		var x: = oasis.x + cos(a) * r
		var z: = oasis.y + sin(a) * r
		var s: = randf_range(0.5, 1.2)
		bushes.append(Transform3D(Basis().scaled(Vector3(s, s * 0.7, s)), Vector3(x, height_at(x, z) + 0.2, z)))
	_multimesh(wilds, _cyl_mesh(0.15, 0.24, 6.2, 6), mat_wood, trunks)
	_multimesh(wilds, _frond_mesh(), mat_leaf, crowns)
	var bush_mesh: = SphereMesh.new()
	bush_mesh.radius = 0.9
	bush_mesh.height = 1.2
	bush_mesh.radial_segments = 6
	bush_mesh.rings = 3
	_multimesh(wilds, bush_mesh, mat_leaf, bushes)


	var blade: = BoxMesh.new()
	blade.size = Vector3(0.13, 0.7, 0.13)
	var grass_xf: Array = []
	for i in 320:
		var a: = randf() * TAU
		var r: = randf_range(24.0, 48.0)
		var x: = oasis.x + cos(a) * r
		var z: = oasis.y + sin(a) * r
		var y: = height_at(x, z)
		for k in 3:
			var b: = Basis(Vector3.UP, randf() * TAU).scaled(Vector3(1.0, randf_range(0.7, 1.5), 1.0))
			grass_xf.append(Transform3D(b, Vector3(x + randf_range(-0.4, 0.4), y + 0.22, z + randf_range(-0.4, 0.4))))
	var grass_mat: = _std(Color(0.5, 0.45, 0.28), 0.97)
	_multimesh(wilds, blade, grass_mat, grass_xf)


	var w: = MeshInstance3D.new()
	var stw: = SurfaceTool.new()
	stw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segw: = 144
	for k in segw:
		var aw0: = TAU * float(k) / float(segw)
		var aw1: = TAU * float(k + 1) / float(segw)
		var rw0: = _shore_at(aw0) + 0.25
		var rw1: = _shore_at(aw1) + 0.25
		var tri: = [
			[Vector3.ZERO, Vector2(1.0, 0.0)], 
			[Vector3(cos(aw1) * rw1, 0.0, sin(aw1) * rw1), Vector2(0.0, 0.0)], 
			[Vector3(cos(aw0) * rw0, 0.0, sin(aw0) * rw0), Vector2(0.0, 0.0)]]
		for item in tri:
			stw.set_normal(Vector3.UP)
			stw.set_uv(item[1])
			stw.add_vertex(item[0])
	w.mesh = stw.commit()
	w.material_override = _water_mat()
	w.position = Vector3(oasis.x, -0.55, oasis.y)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.name = "OasisWater"
	add_child(w)


	ruins_pos = Vector3(ruins.x, height_at(ruins.x, ruins.y), ruins.y)
	boss_spawn = ruins_pos
	var arena: = Node3D.new()
	arena.name = "Ruins"
	arena.position = Vector3(ruins.x, ruins_pos.y, ruins.y)
	wilds.add_child(arena)


	var rng_r: = RandomNumberGenerator.new()
	rng_r.seed = 90210
	for i in 12:
		var a: = TAU * i / 12.0 + rng_r.randf_range(-0.09, 0.09)
		var r: = rng_r.randf_range(12.0, 14.5)
		var h: = rng_r.randf_range(1.5, 7.2)
		var base: = Vector3(cos(a) * r, 0.0, sin(a) * r)
		if rng_r.randf() < 0.28:
			var drum: = MeshInstance3D.new()
			var dm: = CylinderMesh.new()
			dm.top_radius = 0.7
			dm.bottom_radius = 0.7
			dm.height = rng_r.randf_range(2.2, 3.8)
			dm.radial_segments = 12
			drum.mesh = dm
			drum.material_override = mat_marble
			drum.rotation = Vector3(PI * 0.5, rng_r.randf() * TAU, 0.0)
			drum.position = base + Vector3(0, 0.72, 0)
			arena.add_child(drum)
		else:
			var col: = MeshInstance3D.new()
			var cyl: = CylinderMesh.new()
			cyl.top_radius = 0.6
			cyl.bottom_radius = 0.74
			cyl.height = h
			cyl.radial_segments = 12
			col.mesh = cyl
			col.material_override = mat_marble
			col.position = base + Vector3(0, h * 0.5, 0)
			col.rotation = Vector3(rng_r.randf_range(-0.05, 0.05), rng_r.randf() * TAU, rng_r.randf_range(-0.05, 0.05))
			arena.add_child(col)
			_box(arena, Vector3(1.9, 0.35, 1.9), base + Vector3(0, 0.17, 0), mat_stone)
			if h > 4.0:
				_box(arena, Vector3(1.7, 0.3, 1.7), base + Vector3(0, h - 0.15, 0), mat_stone)
				_box(arena, Vector3(2.0, 0.22, 2.0), base + Vector3(0, h - 0.4, 0), mat_marble)
			else:
				_box_rot(arena, Vector3(1.2, 0.5, 1.1), base + Vector3(0.1, h + 0.1, -0.05), mat_marble, rng_r.randf() * TAU)
		for k in 3:
			var ra: = rng_r.randf() * TAU
			var rr: = rng_r.randf_range(0.9, 2.2)
			_box_rot(arena, Vector3(rng_r.randf_range(0.4, 1.1), rng_r.randf_range(0.3, 0.7), rng_r.randf_range(0.4, 1.1)), 
				base + Vector3(cos(ra) * rr, 0.22, sin(ra) * rr), mat_stone, rng_r.randf() * TAU)

	_box(arena, Vector3(14, 1.0, 14), Vector3(0, 0.4, 0), mat_marble)
	_box(arena, Vector3(9, 0.8, 9), Vector3(0, 1.1, 0), mat_marble)
	_box(arena, Vector3(11, 1.1, 1.6), Vector3(-4, 0.6, 9.5), mat_stone)
	_box(arena, Vector3(1.6, 1.1, 9.0), Vector3(8.5, 0.6, 2.0), mat_stone)
	for i in 4:
		var a2: = TAU * i / 4.0 + 0.6
		_box(arena, Vector3(0.9, 4.2, 0.9), Vector3(cos(a2) * 6.5, 2.1, sin(a2) * 6.5), mat_stone)

	var head: = MeshInstance3D.new()
	var hm: = BoxMesh.new()
	hm.size = Vector3(3.6, 3.0, 3.4)
	head.mesh = hm
	head.material_override = mat_stone
	head.position = Vector3(17.0, 1.6, -13.0)
	head.rotation = Vector3(0.2, 0.7, 0.35)
	arena.add_child(head)



	for i in 7:
		var a: = randf() * TAU
		var r: = randf_range(TOWN_R + 20.0, 120.0)
		var x: = cos(a) * r
		var z: = sin(a) * r
		var y: = height_at(x, z)
		_box(wilds, Vector3(0.35, 4.2, 0.35), Vector3(x, y + 2.1, z), mat_wood)
		var br: = _box(wilds, Vector3(0.22, 2.4, 0.22), Vector3(x + 0.8, y + 3.6, z), mat_wood)
		br.rotation.z = 0.7

func _build_mountains(parent: Node3D) -> void :
	var cone: = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	var near_xf: Array = []
	var far_xf: Array = []
	for i in 30:
		var a: = TAU * float(i) / 30.0 + randf_range(-0.06, 0.06)
		var r: = randf_range(150.0, 200.0)
		var h: = randf_range(30.0, 66.0)
		var w: = randf_range(46.0, 88.0)
		var b: = Basis(Vector3.UP, randf() * TAU).scaled(Vector3(w, h, w * randf_range(0.7, 1.3)))
		far_xf.append(Transform3D(b, Vector3(cos(a) * r, -10.0, sin(a) * r)))
	for i in 9:
		var a: = TAU * float(i) / 9.0 + 0.35
		var r: = randf_range(112.0, 142.0)
		var h: = randf_range(11.0, 22.0)
		var w: = randf_range(24.0, 44.0)
		var b: = Basis(Vector3.UP, randf() * TAU).scaled(Vector3(w, h, w))
		near_xf.append(Transform3D(b, Vector3(cos(a) * r, -4.0, sin(a) * r)))
	var far_mat: = _std(Color(0.24, 0.21, 0.25), 0.96)
	far_mat.vertex_color_use_as_albedo = false
	_multimesh(parent, cone, far_mat, far_xf)
	var near_mat: = _std(Color(0.36, 0.3, 0.25), 0.96, 0.0, _noise_tex(0.1, 3, 0.4, 0.85), 6.0)
	_multimesh(parent, cone, near_mat, near_xf)

func _place_spawns() -> void :
	player_spawn = Vector3(0.0, 1.6, 8.0)
	horse_spawn = Vector3(9.0, 0.8, 22.0)
	gate_guard_pos = Vector3(-4.0, 0.0, 33.0)
	enemy_spawns.clear()
	var ring: = [
		Vector3(-30, 0, 70), Vector3(28, 0, 64), Vector3(-64, 0, 40), 
		Vector3(62, 0, 30), Vector3(-40, 0, -60), Vector3(46, 0, -52), 
		Vector3(10, 0, 96), Vector3(-90, 0, 10), 
	]
	for p in ring:
		enemy_spawns.append(Vector3(p.x, height_at(p.x, p.z) + 1.2, p.z))

	npcs = [
		{
			"pos": gate_guard_pos, "name": "حارس البوابة", "yaw": PI, 
			"cloth": Color(0.32, 0.34, 0.46), "cloak": Color(0.3, 0.18, 0.14), 
			"line": "الرمل مش زي الأول يا سراج. خمسة من قُطّاع الرمل نزلوا على الطريق، والبئر بقى في مرماهم. طردهم الأول، وبعدها كلّم العجوز عند البئر.", 
			"line_en": "The sand is not what it was, Siraj. Five raiders came down on the road and the well is in their reach. Drive them off first, then speak to the elder at the well.", 
		}, 
		{
			"pos": Vector3(-14.0, 0.0, 16.5), "name": "بياعة التمر", "yaw": 1.4, 
			"cloth": Color(0.44, 0.26, 0.34), "cloak": Color(0.34, 0.22, 0.16), 
			"line": "خد تمرة، على حساب البلد. وإنت راجع من الأطلال هات معاك اسم أمير الرمل، مش راسه.", 
			"line_en": "Take a date, on the town. And when you come back from the ruins, bring the Sand Prince's name, not his head.", 
		}, 
		{
			"pos": Vector3(3.5, 0.0, -4.0), "name": "عجوز البئر", "yaw": -0.6, 
			"cloth": Color(0.52, 0.48, 0.4), "cloak": Color(0.3, 0.26, 0.22), 
			"line": "البئر ده أقدم من الأسوار. اللي حفره مش عايز مية، عايز اسم. أمير الرمل قاعد في الأطلال، تحت وش التمثال المكسور. امشِ على الطريق جنوب وانت هتلاقيه.", 
			"line_en": "This well is older than the walls. Whoever dug it did not want water, they wanted a name. The Sand Prince sits in the ruins under the broken statue's face. Follow the road south and you will find him.", 
		}, 
		{
			"pos": Vector3(-8.5, 0.0, 9.0), "name": "صبي السوق", "yaw": 0.9, 
			"cloth": Color(0.4, 0.42, 0.3), "cloak": Color(0.36, 0.24, 0.18), 
			"line": "يا سراج، البضاعة بقت غالية من يوم ما نزلوا قُطّاع الرمل على الطريق. لو رجعت بالطريق سالم، السوق هيبقى غير.", 
			"line_en": "Siraj, goods are dear since the raiders came down on the road. Come back with the road safe and the market will be different.", 
		}, 
		{
			"pos": Vector3(11.0, 0.0, 12.5), "name": "الحدّاد", "yaw": -1.9, 
			"cloth": Color(0.34, 0.28, 0.24), "cloak": Color(0.22, 0.18, 0.16), 
			"line": "حديد البلد كله بيعدّي من هنا. سيفك ده محتاج سنّ قبل ما تقابل أمير الرمل.", 
			"line_en": "Every blade in this town passes through here. Your sword needs an edge before you meet the Sand Prince.", 
		}, 
		{
			"pos": Vector3(18.5, 0.0, 5.5), "name": "راعي الجمال", "yaw": 2.6, 
			"cloth": Color(0.56, 0.44, 0.26), "cloak": Color(0.38, 0.26, 0.16), 
			"line": "الجمال شمّت ريحة الرمل قبلنا بثلاث أيام. لو شفتها بتشد الحبل، ارجع.", 
			"line_en": "The camels smelled the sand three days before we did. If you see them pull at the rope, turn back.", 
		}, 
		{
			"pos": Vector3(-19.5, 0.0, 2.0), "name": "ساقية الجرار", "yaw": -1.1, 
			"cloth": Color(0.48, 0.32, 0.3), "cloak": Color(0.3, 0.2, 0.18), 
			"line": "البئر بقت بعيدة عن البلد. كل يوم بامشي أطول من اليوم اللي قبله.", 
			"line_en": "The well has grown far from town. Every day the walk is longer than the day before.", 
		}, 
		{
			"pos": Vector3(6.0, 0.0, 20.5), "name": "تاجر التمر", "yaw": 0.3, 
			"cloth": Color(0.38, 0.36, 0.28), "cloak": Color(0.34, 0.22, 0.14), 
			"line": "خد قبضة تمر على حسابي. الرمل بياكل الجوعان قبل العطشان.", 
			"line_en": "Take a handful of dates on me. The sand eats the hungry before the thirsty.", 
		}, 
	]
	if not interior_npc.is_empty():
		npcs.append(interior_npc)



# The camera sat inside the market canopies and house awnings because those are
# visual meshes with no collider. A thin blocker above head height stops the
# spring arm short of them without touching the player.
func _cam_blocker(parent: Node3D, size: Vector3, pos: Vector3) -> void :
	var body: = StaticBody3D.new()
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box_rot(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: float) -> MeshInstance3D:
	var mi: = _box(parent, size, pos, mat)
	mi.rotation.y = rot
	return mi

func _cyl_mesh(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c: = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _frond_mesh() -> ArrayMesh:
	# A palm crown used to be flat boxes, which read as green slabs from any
	# distance. Each frond is now a tapered blade built from a few segments with a
	# raised spine, so it curves, droops and catches light like a leaf.
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: = 11
	for i in count:
		var ang: = TAU * float(i) / float(count) + 0.11 * float(i % 3)
		var dir: = Vector3(sin(ang), 0.0, cos(ang))
		var side: = Vector3(dir.z, 0.0, -dir.x)
		var length: = 2.7 + 0.45 * float(i % 4)
		var rise: = 0.62 - 0.12 * float(i % 3)
		var droop: = 1.15 + 0.3 * float(i % 4)
		var segs: = 6
		var rows: = []
		for sgi in segs + 1:
			var t: = float(sgi) / float(segs)
			var p: = dir * (length * t) + Vector3(0.0, rise * t - droop * t * t, 0.0)
			var w: = 0.26 * pow(1.0 - t, 0.6) + 0.014
			var fold: = w * 0.7
			rows.append([p - side * w, p + Vector3(0.0, fold, 0.0), p + side * w])
		for sgi in segs:
			var a1: Vector3 = rows[sgi][0]
			var b1: Vector3 = rows[sgi][1]
			var c1: Vector3 = rows[sgi][2]
			var a2: Vector3 = rows[sgi + 1][0]
			var b2: Vector3 = rows[sgi + 1][1]
			var c2: Vector3 = rows[sgi + 1][2]
			st.add_vertex(a1)
			st.add_vertex(b1)
			st.add_vertex(b2)
			st.add_vertex(a1)
			st.add_vertex(b2)
			st.add_vertex(a2)
			st.add_vertex(b1)
			st.add_vertex(c1)
			st.add_vertex(c2)
			st.add_vertex(b1)
			st.add_vertex(c2)
			st.add_vertex(b2)
	st.generate_normals()
	return st.commit()

func _multimesh(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array) -> MultiMeshInstance3D:
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi: = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi



func set_time(t: float) -> void :
	if not built:
		return

	var elev: = sin(t * TAU)
	var azim: = -50.0 + t * 360.0
	sun.rotation_degrees = Vector3( - elev * 54.0, azim, 0.0)
	var day: = clampf(elev * 2.4 + 0.42, 0.0, 1.0)
	var dusk: = clampf(1.0 - absf(elev) * 3.2, 0.0, 1.0)
	sun.light_energy = lerpf(0.03, 1.35, day)
	var warm: = Color(1.0, 0.58, 0.3)
	var noon: = Color(0.95, 0.82, 0.65)
	sun.light_color = warm.lerp(noon, clampf(day, 0.0, 1.0))
	env.ambient_light_energy = lerpf(0.12, 0.55, day)
	env.fog_light_color = Color(0.09, 0.12, 0.2).lerp(Color(0.84, 0.71, 0.54), day)
	if sky_mat:
		sky_mat.set_shader_parameter("top_color", Color(0.03, 0.05, 0.12).lerp(Color(0.07, 0.19, 0.5), day))
		var lowsun: = clampf(1.0 - elev * 1.4, 0.0, 1.0)
		sky_mat.set_shader_parameter("horizon_color", 
			Color(0.07, 0.09, 0.16).lerp(Color(0.97, 0.71, 0.44), day)
				.lerp(Color(1.0, 0.62, 0.36), maxf(dusk * 0.6, lowsun * 0.45)))


		sky_mat.set_shader_parameter("ground_color", Color(0.05, 0.05, 0.07).lerp(Color(0.86, 0.73, 0.56), day))
		sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.55, 0.3).lerp(Color(1.0, 0.93, 0.78), clampf(day * 1.3, 0.0, 1.0)))
		sky_mat.set_shader_parameter("sun_energy", lerpf(0.15, 1.0, day))
		sky_mat.set_shader_parameter("cloud_cover", lerpf(0.22, 0.3, day))
		sky_mat.set_shader_parameter("night_mix", clampf(1.0 - day * 2.2, 0.0, 0.7))
	if fill:
		fill.light_energy = lerpf(0.05, 0.42, day)
	for l in lantern_lights:
		l.light_energy = lerpf(2.2, 0.0, day)





const SKY_SHADER: = "\nshader_type sky;\nuniform vec3 top_color : source_color = vec3(0.15, 0.33, 0.62);\nuniform vec3 horizon_color : source_color = vec3(0.95, 0.78, 0.58);\nuniform vec3 ground_color : source_color = vec3(0.33, 0.26, 0.19);\nuniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.76);\nuniform float sun_energy = 1.0;\nuniform float cloud_cover = 0.40;\nuniform float cloud_soft = 0.20;\nuniform float night_mix = 0.0;\n\nfloat hash21(vec2 p) {\n\treturn fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);\n}\nfloat vnoise(vec2 p) {\n\tvec2 i = floor(p);\n\tvec2 f = fract(p);\n\tvec2 u = f * f * (3.0 - 2.0 * f);\n\tfloat a = hash21(i);\n\tfloat b = hash21(i + vec2(1.0, 0.0));\n\tfloat c = hash21(i + vec2(0.0, 1.0));\n\tfloat d = hash21(i + vec2(1.0, 1.0));\n\treturn mix(mix(a, b, u.x), mix(c, d, u.x), u.y);\n}\nfloat fbm(vec2 p) {\n\tfloat v = 0.0;\n\tfloat a = 0.5;\n\tfor (int i = 0; i < 4; i++) {\n\t\tv += a * vnoise(p);\n\t\tp *= 2.03;\n\t\ta *= 0.5;\n\t}\n\treturn v;\n}\nvoid sky() {\n\tfloat y = EYEDIR.y;\n\tvec3 c = mix(horizon_color, top_color, pow(clamp(y, 0.0, 1.0), 0.38));\n\tc = mix(c, ground_color, smoothstep(0.02, -0.30, y));\n\tfloat d = dot(EYEDIR, LIGHT0_DIRECTION);\n\tfloat disc = smoothstep(0.9992, 0.9997, d);\n\tfloat glow = pow(max(d, 0.0), 90.0) * 0.55 + pow(max(d, 0.0), 10.0) * 0.16;\n\tc += sun_color * (disc * 2.4 + glow) * sun_energy;\n\tif (y > 0.015) {\n\t\tvec2 uv = EYEDIR.xz / max(y, 0.02) * 0.30;\n\t\tfloat n = fbm(uv * 1.3);\n\t\tfloat cover = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + cloud_soft, n);\n\t\tfloat fade = smoothstep(0.02, 0.20, y);\n\t\tvec3 cloud_col = mix(vec3(0.97, 0.95, 0.93), sun_color, 0.22);\n\t\tc = mix(c, cloud_col, cover * fade * 0.88);\n\t}\n\tc = mix(c, c * vec3(0.42, 0.48, 0.66), night_mix);\n\tCOLOR = c;\n}\n"






















































var sky_mat: ShaderMaterial
var _ridge_near: Node3D
var _mtn_mat: ShaderMaterial = null
var _wall_m: StandardMaterial3D = null
var _roof_m: StandardMaterial3D = null
var _cloth_m: StandardMaterial3D = null
var _plaster_m: StandardMaterial3D = null
var _masonry_m: ShaderMaterial = null
var _wood_m: StandardMaterial3D = null
var _metal_m: StandardMaterial3D = null
var _palm_m: ShaderMaterial = null
var _terra_m: StandardMaterial3D = null
var _ridge_far: Node3D

func _build_sky() -> void :
	var sh: = Shader.new()
	sh.code = SKY_SHADER
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sh
	var sky: = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.62
	env.ambient_light_energy = 0.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.74, 0.79)
	env.fog_density = 0.0
	env.fog_aerial_perspective = 0.85
	env.fog_sky_affect = 0.18
	env.fog_sun_scatter = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.24
	env.adjustment_contrast = 1.16
	env.adjustment_brightness = 1.02
	if _quality >= 2:
		env.glow_enabled = true
		env.glow_intensity = 0.45
		env.glow_bloom = 0.06
		env.glow_hdr_threshold = 1.05
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

func _ridge_color(y: float, h: float, base: Color, snow: Color, line: float) -> Color:
	var t: = clampf(y / maxf(h, 0.001), 0.0, 1.0)
	var c: = base.darkened(0.4)
	c = c.lerp(base, smoothstep(0.0, 0.58, t))
	c = c.lerp(base.lightened(0.22), smoothstep(0.55, line, t) * 0.65)
	var s: = smoothstep(line - 0.08, line + 0.12, t)
	c = c.lerp(snow, s)

	c = c.lerp(Color(0.8, 0.78, 0.72), clampf(1.0 - t / 0.26, 0.0, 1.0) * 0.88)
	return c


func _build_skirt() -> void :

	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: = 12
	var seg: = 84
	var r0: = 148.0
	var r1: = 520.0
	var pts: Array = []
	for ri in rings + 1:
		var t: = float(ri) / float(rings)
		var r: = lerpf(r0, r1, pow(t, 1.35))
		var row: Array = []
		for si in seg + 1:
			var a: = TAU * float(si) / float(seg)
			var x: = cos(a) * r
			var z: = sin(a) * r
			var inner: = height_at(clampf(x, -156.0, 156.0), clampf(z, -156.0, 156.0)) - 0.7
			var far: = noise_main.get_noise_2d(x * 0.35, z * 0.35) * 9.0 + noise_detail.get_noise_2d(x * 1.1, z * 1.1) * 1.6 - 2.0
			row.append(Vector3(x, lerpf(inner, far, smoothstep(0.0, 0.55, t)), z))
		pts.append(row)
	for ri in rings:
		for si in seg:
			var p00: Vector3 = pts[ri][si]
			var p10: Vector3 = pts[ri + 1][si]
			var p01: Vector3 = pts[ri][si + 1]
			var p11: Vector3 = pts[ri + 1][si + 1]
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				for v in tri:
					var t: float = clampf((Vector2(v.x, v.z).length() - r0) / (r1 - r0), 0.0, 1.0)
					var c: = Color(0.55, 0.42, 0.24).lerp(Color(0.44, 0.34, 0.22), noise_main.get_noise_2d(v.x * 0.6, v.z * 0.6) * 0.5 + 0.5)
					c = c.lerp(Color(0.58, 0.52, 0.44), t * 0.75)
					st.set_color(c)
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(v.x, v.z) * 0.06)
					st.add_vertex(v)
	var mi: = MeshInstance3D.new()
	mi.name = "Skirt"
	mi.mesh = st.commit()
	var m: = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.98
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)

func _build_ridge(parent: Node3D, radius: float, seg: int, hmin: float, hmax: float, 
		seed_off: float, base: Color, snow: Color, snow_line: float, jitter: float) -> Node3D:
	var node: = Node3D.new()
	node.name = "Ridge"
	parent.add_child(node)
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tops: Array = []
	for i in seg + 1:
		var n: = noise_main.get_noise_2d(float(i) * 26.0 + seed_off, seed_off * 1.7)
		var n2: = noise_detail.get_noise_2d(float(i) * 44.0 + seed_off, 7.0 + seed_off)
		var n3: = noise_detail.get_noise_2d(float(i) * 96.0 - seed_off, 21.0)
		var ridge: = absf(n)
		var h: = hmin + pow(ridge, 0.65) * (hmax - hmin) + n2 * jitter + n3 * jitter * 0.35
		tops.append(maxf(h, hmin * 0.6))

	for _pass in 2:
		var smoothed: Array = tops.duplicate()
		for i in range(1, tops.size() - 1):
			smoothed[i] = tops[i - 1] * 0.26 + tops[i] * 0.48 + tops[i + 1] * 0.26
		tops = smoothed
	var base_r: = radius * 1.24


	var levels: = [[1.24, -1.0], [1.12, 0.2], [1.05, 0.44], [1.01, 0.68], [0.995, 0.88], [1.0, 1.0]]
	for i in seg:
		var a0: = TAU * float(i) / float(seg)
		var a1: = TAU * float(i + 1) / float(seg)
		var h0: float = tops[i]
		var h1: float = tops[i + 1]

		var amid: = (a0 + a1) * 0.5
		var lit: = Vector3(cos(amid), 0.0, sin(amid)).dot(Vector3(0.62, 0.0, 0.78))
		var facet: = 0.74 + 0.34 * (lit * 0.5 + 0.5)
		var haze: = clampf((radius - 260.0) / 640.0, 0.0, 1.0) * 0.34

		var rings: Array = []
		for k in levels.size():
			var rf: float = levels[k][0]
			var hf: float = levels[k][1]
			var jit0: = noise_detail.get_noise_2d(float(i) * 51.0 + seed_off, float(k) * 13.0) * 0.05 * float(k)
			var jit1: = noise_detail.get_noise_2d(float(i + 1) * 51.0 + seed_off, float(k) * 13.0) * 0.05 * float(k)
			var rr: float = radius * rf
			var y0: float = -14.0 if hf < 0.0 else h0 * hf
			var y1: float = -14.0 if hf < 0.0 else h1 * hf
			rings.append([
				Vector3(cos(a0 + jit0) * rr, y0, sin(a0 + jit0) * rr), 
				Vector3(cos(a1 + jit1) * rr, y1, sin(a1 + jit1) * rr), 
				h0 if hf > 0.0 else minf(h0, h1)])
		for k in levels.size() - 1:
			var lo: Array = rings[k]
			var hi: Array = rings[k + 1]
			var quad: = [lo[0], hi[0], hi[1], lo[0], hi[1], lo[1]]
			for v in quad:
				var hh: float = lo[2] if (v == lo[0] or v == lo[1]) else hi[2]
				var c: = _ridge_color(v.y, hh, base, snow, snow_line)
				c = c * facet
				c = c.lerp(Color(0.8, 0.78, 0.72), haze)
				st.set_color(c)
				st.add_vertex(v)
	st.generate_normals()
	var mi: = MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	node.add_child(mi)
	return node

func _build_horizon() -> void :
	_build_skirt()
	_build_mountain_rings()
	var fogm: = StandardMaterial3D.new()
	fogm.vertex_color_use_as_albedo = true
	fogm.roughness = 1.0

func _build_mountain_rings() -> void :




	var bands: Array
	var seg: int
	if _quality >= 2:
		bands = [[250.0, 0.0], [330.0, 0.3], [430.0, 0.72], [520.0, 1.0], 
			[610.0, 0.72], [720.0, 0.4], [850.0, 0.16], [1000.0, 0.0]]
		seg = 220
	elif _quality == 1:
		bands = [[200.0, 0.0], [300.0, 0.38], [430.0, 0.88], [520.0, 1.0], 
			[660.0, 0.45], [860.0, 0.14], [980.0, 0.0]]
		seg = 140
	else:
		bands = [[200.0, 0.0], [330.0, 0.55], [500.0, 1.0], [760.0, 0.3], [980.0, 0.0]]
		seg = 80
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for band in bands:
		var row: Array = []
		var r: float = band[0]
		var hf: float = band[1]
		for i in seg + 1:
			var a: = TAU * float(i) / float(seg)


			var rr: = r * (1.0 + 0.045 * sin(3.0 * a + 1.2) + 0.028 * sin(7.0 * a + 4.0)
				+ 0.016 * sin(13.0 * a + 2.3))
			var px: = cos(a) * rr
			var pz: = sin(a) * rr
			var h: = 0.0
			if hf > 0.0:

				var n: = noise_main.get_noise_2d(px * 0.018 + 17.0, pz * 0.018 + 17.0)
				var n2: = noise_detail.get_noise_2d(px * 0.05, pz * 0.05)
				var n3: = noise_detail.get_noise_2d(px * 0.12, pz * 0.12)
				var peak: = 62.0 + (n * 0.5 + 0.5) * 132.0 + n2 * 62.0 + n3 * 20.0
				h = peak * pow(hf, 0.82)
			row.append(Vector3(px, h, pz))

		if hf > 0.0:
			for _pass in 1:
				var ys: Array = []
				for i in row.size():
					var ym: float = row[(i - 1 + seg) % seg].y
					var yp: float = row[(i + 1) % seg].y
					ys.append(row[i].y * 0.5 + ym * 0.25 + yp * 0.25)
				for i in row.size():
					row[i] = Vector3(row[i].x, ys[i], row[i].z)
			row[seg] = Vector3(row[seg].x, row[0].y, row[seg].z)
		rows.append(row)
	for ri in bands.size() - 1:
		for i in seg:
			var a0: Vector3 = rows[ri][i]
			var a1: Vector3 = rows[ri][i + 1]
			var b0: Vector3 = rows[ri + 1][i]
			var b1: Vector3 = rows[ri + 1][i + 1]
			_mtn_tri(st, a0, b0, b1)
			_mtn_tri(st, a0, b1, a1)
	var mi: = MeshInstance3D.new()
	mi.name = "MountainRange"
	mi.mesh = st.commit()
	mi.material_override = _mountain_mat()
	add_child(mi)

func _mtn_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void :
	for p in [a, b, c]:
		var t: = clampf(p.y / 240.0, 0.0, 1.0)
		var col: = Color(0.46, 0.39, 0.32).lerp(Color(0.33, 0.31, 0.31), smoothstep(0.05, 0.42, t))
		col = col.lerp(Color(0.5, 0.5, 0.54), smoothstep(0.5, 0.82, t) * 0.8)


		var band: = sin(p.y * 0.145 + sin(p.x * 0.02 + p.z * 0.02) * 1.9) * 0.5 + 0.5
		var foot: = 1.0 - smoothstep(0.18, 0.52, t)
		col = col.lerp(Color(0.29, 0.25, 0.21), band * foot * 0.42)
		col = col.lerp(Color(0.38, 0.33, 0.28), (1.0 - band) * foot * 0.2)
		col = col.lerp(Color(0.94, 0.96, 0.99), smoothstep(0.86, 0.98, t))
		var mot: = noise_detail.get_noise_2d(p.x * 0.55 + 3.0, p.z * 0.55 - 7.0)
		var streak: = noise_main.get_noise_2d(p.x * 0.11, p.z * 0.11)
		var fine: = noise_detail.get_noise_2d(p.x * 2.3 - 11.0, p.z * 2.3 + 5.0)
		col = col.lerp(Color(0.24, 0.21, 0.19), clampf(0.4 + mot * 0.42 + streak * 0.3, 0.0, 0.72))
		col = col.lerp(Color(0.66, 0.56, 0.42), clampf(mot * 0.26, 0.0, 0.24))
		col = col.lerp(Color(0.34, 0.29, 0.25), clampf(fine * 0.34, 0.0, 0.26))
		col = col.lerp(Color(0.4, 0.34, 0.28), (1.0 - smoothstep(0.04, 0.16, t)) * 0.55)
		st.set_color(col)
		st.add_vertex(p)

func _wall_mat() -> StandardMaterial3D:
	if _wall_m != null:
		return _wall_m
	_wall_m = StandardMaterial3D.new()
	_wall_m.albedo_color = Color(0.74, 0.65, 0.51)
	_wall_m.roughness = 0.96
	_wall_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _wall_m

func _tint_meshes(n: Node, m: Material) -> void :
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_tint_meshes(c, m)

func _masonry_mat() -> ShaderMaterial:
	if _masonry_m != null:
		return _masonry_m
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode cull_back, specular_disabled;\nuniform vec3 base_color : source_color = vec3(0.70, 0.60, 0.45);\nuniform vec3 block_color : source_color = vec3(0.62, 0.52, 0.39);\nuniform vec3 mortar_color : source_color = vec3(0.47, 0.40, 0.31);\nuniform float course_h = 0.62;\nuniform float block_w = 1.35;\nvarying vec3 wpos;\nvoid vertex() {\n\twpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n}\nfloat hash(vec2 p) {\n\treturn fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);\n}\nvoid fragment() {\n\tfloat y = wpos.y;\n\tfloat row = floor(y / course_h);\n\tfloat off = mod(row, 2.0) * block_w * 0.5;\n\tfloat lane = (wpos.x + wpos.z * 0.41 + off) / block_w;\n\tfloat fy = fract(y / course_h);\n\tfloat fx = fract(lane);\n\tfloat my = smoothstep(0.0, 0.055, min(fy, 1.0 - fy));\n\tfloat mx = smoothstep(0.0, 0.05, min(fx, 1.0 - fx));\n\tfloat mortar = 1.0 - my * mx;\n\tvec3 c = mix(base_color, block_color, hash(vec2(floor(lane), row)));\n\tc = mix(c, mortar_color, mortar * 0.85);\n\tfloat ao = mix(0.55, 1.0, clamp(y / 1.6, 0.0, 1.0));\n\tc *= ao;\n\tALBEDO = c;\n\tROUGHNESS = 0.97;\n}\n"
































	_masonry_m = ShaderMaterial.new()
	_masonry_m.shader = sh
	return _masonry_m

func _palm_mat() -> ShaderMaterial:
	if _palm_m != null:
		return _palm_m
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode cull_back, specular_disabled;\nvarying vec3 vnrm;\nvarying vec3 lpos;\nuniform float h0 = 0.0;\nuniform float h1 = 1.0;\nvoid vertex() {\n\tvnrm = NORMAL;\n\tlpos = VERTEX;\n}\nvoid fragment() {\n\t// the palm model has no usable texture in this kit: colour it from the\n\t// surface normal instead of height, so the trunk stays one clean brown from\n\t// base to crown and only the flat fronds read green\n\tfloat up = abs(normalize(vnrm).y);\n\tfloat t = smoothstep(0.30, 0.72, up);\n\t// trunk: one calm gradient, dark at the base to pale tan at the crown\n\tfloat hh = clamp((lpos.y - h0) / max(h1 - h0, 0.001), 0.0, 1.0);\n\tvec3 trunk = mix(vec3(0.44, 0.31, 0.19), vec3(0.72, 0.58, 0.39), hh);\n\tvec3 leaf = vec3(0.30, 0.44, 0.19);\n\tALBEDO = mix(trunk, leaf, t);\n\tROUGHNESS = 0.93;\n}\n"
























	_palm_m = ShaderMaterial.new()
	_palm_m.shader = sh
	return _palm_m

var _water_m: ShaderMaterial = null

func _water_mat() -> ShaderMaterial:
	if _water_m != null:
		return _water_m
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode cull_disabled, specular_schlick_ggx, blend_mix, depth_draw_opaque;\nuniform vec3 deep : source_color = vec3(0.015, 0.085, 0.115);\nuniform vec3 shallow : source_color = vec3(0.045, 0.215, 0.235);\nuniform vec3 sky_ref : source_color = vec3(0.42, 0.50, 0.58);\nvarying vec3 wpos;\nvoid vertex() {\n\twpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n}\n// water surface height: three octaves of animated value noise, each drifting a\n// different way, so no two patches of the pool repeat\nfloat whash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\nfloat vnoise(vec2 p) {\n\tvec2 i = floor(p);\n\tvec2 f = fract(p);\n\tf = f * f * (3.0 - 2.0 * f);\n\tfloat a = whash(i);\n\tfloat b = whash(i + vec2(1.0, 0.0));\n\tfloat c = whash(i + vec2(0.0, 1.0));\n\tfloat d = whash(i + vec2(1.0, 1.0));\n\treturn mix(mix(a, b, f.x), mix(c, d, f.x), f.y);\n}\nfloat ripple(vec2 p, float t) {\n\treturn vnoise(p * 0.42 + vec2(t * 0.10, -t * 0.06)) * 0.52\n\t\t+ vnoise(p * 0.93 + vec2(-t * 0.19, t * 0.14)) * 0.22\n\t\t+ vnoise(p * 2.05 + vec2(t * 0.31, t * 0.24)) * 0.09;\n}\nvoid fragment() {\n\tvec2 p = wpos.xz;\n\t// slow warp so the noise never lines up on a grid\n\tp += vec2(sin(wpos.z * 0.061 + TIME * 0.13), cos(wpos.x * 0.053 - TIME * 0.11)) * 6.0;\n\tfloat h = ripple(p, TIME);\n\tfloat hx = ripple(p + vec2(0.30, 0.0), TIME);\n\tfloat hz = ripple(p + vec2(0.0, 0.30), TIME);\n\tvec3 n = normalize(vec3((h - hx) * 1.25, 1.0, (h - hz) * 1.25));\n\tNORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);\n\tfloat fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8);\n\t// UV.x is 1 at the middle of the pool and 0 at the shore: the water darkens\n\t// as it gets deeper, and the last metre before the sand stays pale\n\tfloat depth_t = clamp(UV.x * 1.45, 0.0, 1.0);\n\tvec3 col = mix(shallow, deep, depth_t);\n\tcol = mix(col, shallow * 1.25, (1.0 - smoothstep(0.0, 0.16, UV.x)) * 0.7);\n\tcol = mix(col, sky_ref, clamp(0.10 + fres * 0.45, 0.0, 0.52));\n\t// sparkle on the crests (no light uniforms available in fragment())\n\tcol += vec3(0.85, 0.92, 1.0) * pow(clamp(h - 0.45, 0.0, 1.0), 2.0) * 0.10;\n\tALBEDO = col;\n\tROUGHNESS = 0.26;\n\tSPECULAR = 0.16;\n}\n"


















































	_water_m = ShaderMaterial.new()
	_water_m.shader = sh
	return _water_m

var _contact_shadow_m: ShaderMaterial = null

func _contact_shadow_mat() -> ShaderMaterial:

	if _contact_shadow_m != null:
		return _contact_shadow_m
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;\nvoid fragment() {\n\tfloat d = length(UV - vec2(0.5)) * 2.0;\n\tALBEDO = vec3(0.22, 0.14, 0.09);\n\tALPHA = smoothstep(1.0, 0.25, d) * 0.50;\n}\n"








	_contact_shadow_m = ShaderMaterial.new()
	_contact_shadow_m.shader = sh
	return _contact_shadow_m

func _contact_shadows(parent: Node3D, xfs: Array, nm: String) -> void :
	if xfs.is_empty():
		return
	var pm: = PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	var mmi: = _multimesh(parent, pm, _contact_shadow_mat(), xfs)
	if mmi != null:
		mmi.name = nm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _metal_mat() -> StandardMaterial3D:
	if _metal_m != null:
		return _metal_m
	_metal_m = StandardMaterial3D.new()
	_metal_m.albedo_color = Color(0.24, 0.2, 0.17)
	_metal_m.metallic = 0.35
	_metal_m.roughness = 0.72
	return _metal_m

func _wood_mat() -> StandardMaterial3D:
	if _wood_m != null:
		return _wood_m
	_wood_m = StandardMaterial3D.new()
	_wood_m.albedo_color = Color(0.42, 0.29, 0.18)
	_wood_m.roughness = 0.94
	_wood_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _wood_m

func _terracotta_mat() -> StandardMaterial3D:
	if _terra_m != null:
		return _terra_m
	_terra_m = StandardMaterial3D.new()
	_terra_m.albedo_color = Color(0.6, 0.33, 0.21)
	_terra_m.roughness = 0.95
	_terra_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _terra_m

func _plaster_mat() -> StandardMaterial3D:
	if _plaster_m != null:
		return _plaster_m
	_plaster_m = StandardMaterial3D.new()
	_plaster_m.albedo_color = Color(0.8, 0.71, 0.57)
	_plaster_m.roughness = 0.97
	_plaster_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _plaster_m

func _roof_mat() -> StandardMaterial3D:
	if _roof_m != null:
		return _roof_m
	_roof_m = StandardMaterial3D.new()
	_roof_m.albedo_color = Color(0.34, 0.24, 0.18)
	_roof_m.roughness = 0.92
	_roof_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _roof_m

func _cloth_mat() -> StandardMaterial3D:
	if _cloth_m != null:
		return _cloth_m
	_cloth_m = StandardMaterial3D.new()
	var tex: Texture2D = load("res://assets/kit/town/Textures/colormap.png")
	if tex != null:
		_cloth_m.albedo_texture = tex
	_cloth_m.albedo_color = Color(0.66, 0.3, 0.22)
	_cloth_m.roughness = 0.95
	_cloth_m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return _cloth_m

func _mountain_mat() -> ShaderMaterial:
	if _mtn_mat != null:
		return _mtn_mat
	var sh: = Shader.new()
	sh.code = "\nshader_type spatial;\nrender_mode cull_back, specular_disabled, diffuse_lambert;\nvarying vec3 wpos;\nvarying vec3 wnrm;\nvoid vertex() {\n\twpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\twnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);\n}\nfloat hash(vec2 p) {\n\treturn fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);\n}\nfloat vnoise(vec2 p) {\n\tvec2 i = floor(p);\n\tvec2 f = fract(p);\n\tf = f * f * (3.0 - 2.0 * f);\n\tfloat a = hash(i);\n\tfloat b = hash(i + vec2(1.0, 0.0));\n\tfloat c = hash(i + vec2(0.0, 1.0));\n\tfloat d = hash(i + vec2(1.0, 1.0));\n\treturn mix(mix(a, b, f.x), mix(c, d, f.x), f.y);\n}\nvoid fragment() {\n\tvec3 base = COLOR.rgb;\n\tfloat n = vnoise(wpos.xz * 0.16) * 0.50 + vnoise(wpos.xz * 0.9) * 0.32 + vnoise(wpos.xz * 4.5) * 0.18;\n\tfloat slope = 1.0 - clamp(wnrm.y, 0.0, 1.0);\n\tvec3 rock = base * (0.94 + n * 0.40);\n\trock = mix(rock, base * 0.76, smoothstep(0.35, 0.90, slope) * 0.55);\n\tfloat strata = vnoise(vec2(wpos.y * 0.55, wpos.x * 0.04 + wpos.z * 0.04));\n\trock *= 0.95 + strata * 0.11;\n\tALBEDO = rock;\n\tROUGHNESS = 1.0;\n}\n"

































	_mtn_mat = ShaderMaterial.new()
	_mtn_mat.shader = sh
	return _mtn_mat

func _tri_c(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void :
	for v in [a, b, c]:
		st.set_normal(Vector3.UP)
		st.set_color(ca if v == a else (cb if v == b else cc))
		st.add_vertex(v)

func _grass_mesh() -> ArrayMesh:

	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_col: = Color(0.44, 0.4, 0.24)
	var mid_col: = Color(0.6, 0.54, 0.32)
	var tip_col: = Color(0.85, 0.78, 0.5)
	for k in 4:
		var a: = float(k) * 1.62 + 0.35
		var dir: = Vector3(cos(a), 0.0, sin(a))
		var side: = Vector3( - dir.z, 0.0, dir.x) * 0.055
		var h: = 0.36 + 0.09 * float(k % 3)
		var lean: = dir * 0.15
		var b0: = - side
		var b1: = side
		var m0: = - side * 0.6 + Vector3(0, h * 0.58, 0) + lean * 0.45
		var m1: = side * 0.6 + Vector3(0, h * 0.58, 0) + lean * 0.45
		var tp: = Vector3(0, h, 0) + lean
		_tri_c(st, b0, base_col, b1, base_col, m1, mid_col)
		_tri_c(st, b0, base_col, m1, mid_col, m0, mid_col)
		_tri_c(st, m0, mid_col, m1, mid_col, tp, tip_col)
	return st.commit()

func _blade_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: = Vector3(0.02, 0, 0)
	var p0: = - side
	var p1: = side
	var p2: = Vector3(0.05, 0.62, 0.0)
	for v in [p0, p1, p2]:
		st.set_normal(Vector3.UP)
		st.set_color(Color(0.46, 0.41, 0.25))
		st.add_vertex(v)
	return st.commit()

func _grass_density(x: float, z: float) -> float:
	var d: = Vector2(x, z).length()
	var patch: = noise_main.get_noise_2d(x * 1.9 + 40.0, z * 1.9 - 20.0) * 0.5 + 0.5

	if d < 9.0:
		return 0.3 * smoothstep(0.4, 0.75, patch)
	if d < TOWN_R + 3.0:
		return 0.0

	var od: = Vector2(x - oasis.x, z - oasis.y).length()
	var g: = 0.0
	if od < 46.0:
		g = clampf(1.0 - od / 46.0, 0.0, 1.0) * smoothstep(0.3, 0.7, patch)
	if height_at(x, z) > 6.0:
		g *= 0.15
	return clampf(g, 0.0, 1.0)

func _build_ground_cover(parent: Node3D) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = 20261220
	var tufts: Array = []
	var cols: Array = []
	var target: = 11000 if _quality >= 2 else (7000 if _quality == 1 else 3000)
	var tries: = 0
	while tufts.size() < target and tries < target * 26:
		tries += 1
		var x: = rng.randf_range(-150.0, 150.0)
		var z: = rng.randf_range(-150.0, 150.0)
		var dens: = _grass_density(x, z)
		if dens <= 0.02 or rng.randf() > dens:
			continue
		var y: = height_at(x, z)
		var s: = rng.randf_range(0.75, 1.55)
		var b: = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.35), s))
		tufts.append(Transform3D(b, Vector3(x, y, z)))
		cols.append(Color(0.42, 0.4, 0.24).lerp(Color(0.64, 0.57, 0.34), rng.randf()))
	var gm: = StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.roughness = 0.95
	gm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED


	var cells: = {}
	for i in tufts.size():
		var tp: Vector3 = (tufts[i] as Transform3D).origin
		var key: = "%d_%d" % [int(floor(tp.x / 85.0)), int(floor(tp.z / 85.0))]
		if not cells.has(key):
			cells[key] = {"t": [], "c": []}
		cells[key]["t"].append(tufts[i])
		cells[key]["c"].append(cols[i])
	var ci: = 0
	for key in cells:
		var mmi: = _multimesh_colored(parent, _grass_mesh(), gm, cells[key]["t"], cells[key]["c"])
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "Grass%d" % ci
		mmi.visibility_range_end = 80.0
		mmi.visibility_range_end_margin = 12.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		ci += 1


	var fl: Array = []
	var fcols: Array = []
	for i in 300:
		var x: = rng.randf_range(-150.0, 150.0)
		var z: = rng.randf_range(-150.0, 150.0)
		if _grass_density(x, z) < 0.25:
			continue
		var y: = height_at(x, z) + rng.randf_range(0.1, 0.3)
		var s: = rng.randf_range(0.5, 1.1)
		fl.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, y, z)))
		fcols.append([Color(0.88, 0.3, 0.24), Color(0.94, 0.72, 0.22), Color(0.62, 0.38, 0.78)][i % 3])
	var fm: = StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fmi: = _multimesh_colored(parent, _blade_mesh(), fm, fl, fcols)
	fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _multimesh_colored(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array, cols: Array) -> MultiMeshInstance3D:
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi: = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi



func _lantern_post(parent: Node3D, p: Vector3, with_light: bool) -> void :
	_box(parent, Vector3(0.14, 2.6, 0.14), p + Vector3(0, 1.3, 0), mat_wood)
	_box(parent, Vector3(0.5, 0.08, 0.5), p + Vector3(0, 2.62, 0), mat_gold)
	var glass: = _box(parent, Vector3(0.34, 0.44, 0.34), p + Vector3(0, 2.34, 0), mat_gold)
	var em: = StandardMaterial3D.new()
	em.albedo_color = Color(1.0, 0.86, 0.55)
	em.emission_enabled = true
	em.emission = Color(1.0, 0.78, 0.42)
	em.emission_energy_multiplier = 2.4
	glass.material_override = em
	if with_light:
		var l: = OmniLight3D.new()
		l.position = p + Vector3(0, 2.3, 0)
		l.light_color = Color(1.0, 0.8, 0.52)
		l.light_energy = 1.6
		l.omni_range = 9.0
		parent.add_child(l)
		lantern_lights.append(l)

func _barrel(parent: Node3D, p: Vector3, r: float) -> void :
	var c: = MeshInstance3D.new()
	var cm: = CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 0.92
	cm.height = r * 2.2
	cm.radial_segments = 12
	c.mesh = cm
	c.material_override = mat_wood
	c.position = p + Vector3(0, r * 1.1, 0)
	parent.add_child(c)
	for k in 2:
		var ring: = MeshInstance3D.new()
		var rm: = CylinderMesh.new()
		rm.top_radius = r * 1.04
		rm.bottom_radius = r * 1.04
		rm.height = 0.09
		rm.radial_segments = 12
		ring.mesh = rm
		ring.material_override = mat_dark
		ring.position = p + Vector3(0, r * (0.6 + float(k) * 1.0), 0)
		parent.add_child(ring)

func _pot(parent: Node3D, p: Vector3, s: float) -> void :
	var m: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = 0.34 * s
	sm.height = 0.62 * s
	sm.radial_segments = 10
	sm.rings = 6
	m.mesh = sm
	m.material_override = _terracotta_mat()
	m.position = p + Vector3(0, 0.3 * s, 0)
	parent.add_child(m)
	_box(parent, Vector3(0.18 * s, 0.16 * s, 0.18 * s), p + Vector3(0, 0.62 * s, 0), _terracotta_mat())

func _crate(parent: Node3D, p: Vector3, s: float, rot: float) -> void :
	_box_rot(parent, Vector3(s, s * 0.82, s), p + Vector3(0, s * 0.41, 0), mat_wood, rot)
	_box_rot(parent, Vector3(s * 1.02, 0.08, 0.08), p + Vector3(0, s * 0.78, 0), mat_dark, rot)
	_box_rot(parent, Vector3(0.08, s * 0.82, s * 1.02), p + Vector3(0, s * 0.41, 0), mat_dark, rot)

func _hay(parent: Node3D, p: Vector3, rot: float) -> void :
	var hay_mat: = _std(Color(0.72, 0.58, 0.24), 0.98)
	_box_rot(parent, Vector3(1.7, 0.85, 1.05), p + Vector3(0, 0.43, 0), hay_mat, rot)
	_box_rot(parent, Vector3(0.09, 0.87, 1.07), p + Vector3(0, 0.43, 0), mat_dark, rot)

func _bench(parent: Node3D, p: Vector3, rot: float) -> void :
	_box_rot(parent, Vector3(2.1, 0.14, 0.55), p + Vector3(0, 0.52, 0), mat_wood, rot)
	for sx in [-0.8, 0.8]:
		_box_rot(parent, Vector3(0.16, 0.52, 0.42), p + Vector3(sx, 0.26, 0), mat_wood, rot)

func _rug(parent: Node3D, p: Vector3, rot: float, red: bool) -> void :
	var c: = mat_cloth_red if red else mat_cloth_blue
	_box_rot(parent, Vector3(2.6, 0.03, 1.7), p + Vector3(0, 0.07, 0), c, rot)
	_box_rot(parent, Vector3(2.7, 0.02, 0.14), p + Vector3(0, 0.08, 0.8), mat_gold, rot)
	_box_rot(parent, Vector3(2.7, 0.02, 0.14), p + Vector3(0, 0.08, -0.8), mat_gold, rot)

func _dress_town(town: Node3D) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = 77113
	for i in 10:
		var a: = TAU * float(i) / 10.0 + 0.2
		_lantern_post(town, Vector3(cos(a) * 19.0, 0.0, sin(a) * 19.0), i % 3 == 0)
	for i in 46:
		var a: = rng.randf() * TAU
		var r: = rng.randf_range(7.0, 30.0)
		var p: = Vector3(cos(a) * r, 0.0, sin(a) * r)

		if absf(p.x) < 6.5 and p.z > 0.0:
			continue
		var kind: = rng.randi() % 9
		match kind:
			0: _barrel(town, p, rng.randf_range(0.34, 0.48))
			1: _crate(town, p, rng.randf_range(0.6, 0.95), rng.randf() * TAU)
			2: pass
			7: _pot(town, p, rng.randf_range(0.7, 1.5))
			8: _crate(town, p, rng.randf_range(0.5, 0.8), rng.randf() * TAU)
			3: _hay(town, p, rng.randf() * TAU)
			4: _bench(town, p, rng.randf() * TAU)
			5: _crate(town, p, 0.9, rng.randf() * TAU)
			6:
				_barrel(town, p, 0.4)
				_crate(town, p + Vector3(0.9, 0, 0.3), 0.7, 0.4)
	for i in 22:
		var side: = rng.randi() % 4
		var t: = rng.randf_range(-34.0, 34.0)
		var p: = Vector3.ZERO
		match side:
			0: p = Vector3(t, 0, -37.0)
			1: p = Vector3(-37.0, 0, t)
			2: p = Vector3(37.0, 0, t)
			_: p = Vector3(t, 0, 37.0)
		if absf(p.x) < 9.0 and p.z > 30.0:
			continue
		if rng.randf() > 0.5:
			_barrel(town, p, rng.randf_range(0.34, 0.46))
		else:
			_crate(town, p, rng.randf_range(0.6, 0.9), rng.randf() * TAU)
	for i in 3:
		var a: = TAU * float(i) / 3.0 + 0.6
		_pot(town, Vector3(cos(a) * 3.4, 0.0, sin(a) * 3.4), [0.78, 1.12, 0.92][i])

func _kit_town(town: Node3D) -> void :

	var rng: = RandomNumberGenerator.new()
	rng.seed = 3311
	var barrels: Array = []
	var crates: Array = []
	var pots: Array = []
	var stalls: Array = []
	var carts: Array = []
	var lanterns: Array = []
	for i in 14:
		var a: = rng.randf() * TAU
		var r: = rng.randf_range(8.0, 30.0)
		var p: = Vector3(cos(a) * r, 0.0, sin(a) * r)
		if absf(p.x) < 6.5 and p.z > 0.0:
			continue
		match i % 3:
			0: barrels.append(KitLib.xform(p, rng.randf() * TAU, Vector3.ONE * 0.9))
			1: crates.append(KitLib.xform(p, rng.randf() * TAU, Vector3.ONE * 0.9))
			_: pots.append(KitLib.xform(p, rng.randf() * TAU, Vector3.ONE * 1.1))
	for p in [Vector3(-13.0, 0, 16.0), Vector3(-6.5, 0, 19.5), Vector3(13.5, 0, 15.0), Vector3(-20.0, 0, -6.0)]:
		stalls.append(KitLib.xform(p, rng.randf_range(-0.4, 0.4), Vector3.ONE * 1.6))
	carts.append(KitLib.xform(Vector3(20.0, 0, 22.0), 1.1, Vector3.ONE * 1.4))
	carts.append(KitLib.xform(Vector3(-22.5, 0, 18.0), -0.7, Vector3.ONE * 1.4))
	for p in [Vector3(-6.0, 0, 26.0), Vector3(6.5, 0, 26.0), Vector3(-26.0, 0, 2.0), Vector3(26.0, 0, -2.0)]:
		lanterns.append(KitLib.xform(p, rng.randf() * TAU, Vector3.ONE * 1.7))
	KitLib.multimesh(town, "barrel", barrels, "KitBarrels", _wood_mat())
	KitLib.multimesh(town, "crate", crates, "KitCrates", _wood_mat())
	KitLib.multimesh(town, "pot_large", pots, "KitPots", _terracotta_mat())
	KitLib.multimesh(town, "stall", stalls, "KitStalls", _cloth_mat())
	KitLib.multimesh(town, "cart", carts, "KitCarts", _wood_mat())
	KitLib.multimesh(town, "lantern", lanterns, "KitLanterns", _metal_mat())
	var palms: Array = []
	for p in [Vector3(-17.0, 0, -4.0), Vector3(17.0, 0, -7.0), Vector3(-27.0, 0, 14.0), Vector3(27.0, 0, -1.0)]:
		palms.append(KitLib.xform(p, rng.randf() * TAU, Vector3.ONE * 3.4))
	var pmi: = KitLib.multimesh(town, "tree_palmTall", palms, "KitPalms", _palm_mat())
	if pmi != null and pmi.multimesh != null and pmi.multimesh.mesh != null:
		var pa: = pmi.multimesh.mesh.get_aabb()
		_palm_mat().set_shader_parameter("h0", pa.position.y)
		_palm_mat().set_shader_parameter("h1", pa.position.y + pa.size.y)

func _dress_wilds(wilds: Node3D) -> void :
	var rng: = RandomNumberGenerator.new()
	rng.seed = 4402
	var rock_mesh: = SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.5
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	var rocks: Array = []
	var sh2: Array = []
	for i in 190:
		var a: = rng.randf() * TAU
		var r: = rng.randf_range(52.0, 150.0)
		var x: = cos(a) * r
		var z: = sin(a) * r
		var s: = rng.randf_range(0.5, 2.6)
		var b: = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.55, 1.0), s))
		rocks.append(Transform3D(b, Vector3(x, height_at(x, z) + s * 0.25, z)))
		sh2.append(Transform3D(Basis().scaled(Vector3(s * 2.1, 1.0, s * 2.1)), 
			Vector3(x, height_at(x, z) + 0.05, z)))
	_multimesh(wilds, rock_mesh, mat_rock, rocks)
	_contact_shadows(wilds, sh2, "RockShadows2")
	var bush_mesh: = SphereMesh.new()
	bush_mesh.radius = 1.0
	bush_mesh.height = 1.1
	bush_mesh.radial_segments = 6
	bush_mesh.rings = 3
	var bushes: Array = []
	var bcols: Array = []
	for i in 320:
		var a: = rng.randf() * TAU
		var r: = rng.randf_range(50.0, 148.0)
		var x: = cos(a) * r
		var z: = sin(a) * r
		if _grass_density(x, z) > 0.2 and rng.randf() < 0.5:
			continue
		var s: = rng.randf_range(0.22, 0.58)
		var b: = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.55, s))
		bushes.append(Transform3D(b, Vector3(x, height_at(x, z) + s * 0.18, z)))
		bcols.append(Color(0.4, 0.34, 0.18).lerp(Color(0.26, 0.28, 0.14), rng.randf()))
	var bm: = StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.roughness = 0.95
	_multimesh_colored(wilds, bush_mesh, bm, bushes, bcols)
	var reeds: Array = []
	var rcols: Array = []
	for i in 260:
		var a: = rng.randf() * TAU
		var r: = rng.randf_range(9.0, 20.0)
		var x: = oasis.x + cos(a) * r
		var z: = oasis.y + sin(a) * r
		var s: = rng.randf_range(0.9, 1.8)
		reeds.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, height_at(x, z), z)))
		rcols.append(Color(0.52, 0.56, 0.32).lerp(Color(0.8, 0.76, 0.5), rng.randf()))
	var gm: = StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var rmi: = _multimesh_colored(wilds, _grass_mesh(), gm, reeds, rcols)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# One small interior the player can actually walk into. It sits far under the
# desert so it never shows up in the open world; the door teleports the player
# in and the same door takes them back out.
func _build_interior() -> void :
	var room: = Node3D.new()
	room.name = "Interior"
	add_child(room)
	var o: = interior_origin
	var plaster: = _plaster_mat()
	var floor_mat: = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.36, 0.28, 0.2)
	floor_mat.roughness = 0.95
	_solid_box(room, Vector3(13.0, 0.5, 13.0), o + Vector3(0, -0.25, 0), floor_mat)
	_solid_box(room, Vector3(0.4, 3.6, 13.0), o + Vector3(-6.3, 1.8, 0), plaster)
	_solid_box(room, Vector3(0.4, 3.6, 13.0), o + Vector3(6.3, 1.8, 0), plaster)
	_solid_box(room, Vector3(13.0, 3.6, 0.4), o + Vector3(0, 1.8, -6.3), plaster)
	_solid_box(room, Vector3(5.2, 3.6, 0.4), o + Vector3(-3.9, 1.8, 6.3), plaster)
	_solid_box(room, Vector3(5.2, 3.6, 0.4), o + Vector3(3.9, 1.8, 6.3), plaster)
	_box_rot(room, Vector3(13.4, 0.4, 13.4), o + Vector3(0, 3.75, 0), mat_roof, 0.0)
	# a wooden frame on the doorway so the way out reads from inside
	for px in [-1.45, 1.45]:
		_box_rot(room, Vector3(0.22, 3.3, 0.55), o + Vector3(px, 1.65, 6.3), mat_wood, 0.0)
	_box_rot(room, Vector3(3.1, 0.3, 0.55), o + Vector3(0, 3.35, 6.3), mat_wood, 0.0)
	_box_rot(room, Vector3(1.6, 0.05, 1.2), o + Vector3(0, 0.03, 5.9), mat_awning, 0.0)
	# beams, a rug, a chest and two jars so the room reads as lived in
	_box_rot(room, Vector3(12.8, 0.16, 0.16), o + Vector3(0, 3.4, -3.0), mat_wood, 0.0)
	_box_rot(room, Vector3(12.8, 0.16, 0.16), o + Vector3(0, 3.4, 3.0), mat_wood, 0.0)
	_box_rot(room, Vector3(5.0, 0.04, 4.0), o + Vector3(-1.4, 0.03, -2.4), mat_awning, 0.0)
	_solid_box(room, Vector3(1.5, 1.0, 1.0), o + Vector3(4.6, 0.5, -4.4), mat_wood)
	for jx in [-4.8, -3.4]:
		var jar: = MeshInstance3D.new()
		var cm: = CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.42
		cm.height = 1.0
		cm.radial_segments = 12
		jar.mesh = cm
		jar.material_override = mat_wood
		jar.position = o + Vector3(jx, 0.5, 4.6)
		room.add_child(jar)
	var lamp: = OmniLight3D.new()
	lamp.position = o + Vector3(0, 3.0, -1.0)
	lamp.light_energy = 2.2
	lamp.omni_range = 11.0
	lamp.light_color = Color(1.0, 0.86, 0.62)
	room.add_child(lamp)
	interior_npc = {
		"pos": o + Vector3(-1.4, 0.0, -3.2), "name": "الشيخ سالم", "yaw": 0.5, 
		"cloth": Color(0.58, 0.54, 0.46), "cloak": Color(0.34, 0.26, 0.2), 
		"line": "أهلًا يا سراج. البيت بيتك. البئر اللي في الساحة حفره جدّي، وأنا اللي نسيت اسم اللي حفره.", 
		"line_en": "Welcome, Siraj. This house is yours. My grandfather dug the well in the square, and I am the one who forgot the name of the man who dug it.", 
	}


func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void :
	var body: = StaticBody3D.new()
	var cs: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.position = pos
	body.add_child(cs)
	parent.add_child(body)
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
