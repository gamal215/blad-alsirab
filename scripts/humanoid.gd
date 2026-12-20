extends Node3D
class_name Humanoid




var skin: = Color(0.74, 0.55, 0.4)
var cloth: = Color(0.26, 0.3, 0.42)
var accent: = Color(0.86, 0.7, 0.4)
var cloak_color: = Color(0.42, 0.2, 0.18)
var body_scale: = 1.0
var has_sword: = true
var has_cloak: = true

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var shin_l: Node3D
var shin_r: Node3D
var sword: Node3D

var walk_amount: = 0.0
var swing_time: = -1.0
var dead: = false
var hurt_flash: = 0.0

var _phase: = 0.0
var _idle: = 0.0
var _mats: Array[StandardMaterial3D] = []
var _body_mat: StandardMaterial3D
var _cloth_mat: StandardMaterial3D
var _skin_mat: StandardMaterial3D

# Rig layout is fixed: the animation in _process drives these pivots, so the meshes
# below only hang off them. Never move a pivot without changing the animation too.
func build() -> void :
	_body_mat = _mat(cloth, 0.85)
	_cloth_mat = _mat(cloak_color, 0.9)
	_skin_mat = _mat(skin, 0.72)
	var dark: = _mat(cloth.darkened(0.4), 0.9)
	var accent_mat: = _mat(accent, 0.55, 0.35)
	var leather: = _mat(Color(0.3, 0.2, 0.14), 0.85)
	var boot_mat: = _mat(Color(0.24, 0.17, 0.13), 0.88)
	var hair_mat: = _mat(Color(0.1, 0.08, 0.07), 0.92)
	var eye_mat: = _mat(Color(0.06, 0.05, 0.05), 0.35)
	var trim: = _mat(accent.darkened(0.2), 0.6, 0.3)

	hips = Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.92 * body_scale, 0)
	add_child(hips)

	# --- torso: tapered chest, sash, belt, pauldrons -------------------------
	torso = Node3D.new()
	torso.name = "Torso"
	hips.add_child(torso)
	_box(torso, Vector3(0.42, 0.34, 0.26), Vector3(0, 0.36, 0), _body_mat)
	_box(torso, Vector3(0.36, 0.24, 0.23), Vector3(0, 0.1, 0), _body_mat)
	# chest cloth wrap, slightly proud of the body so it reads at a distance
	_box(torso, Vector3(0.44, 0.2, 0.275), Vector3(0, 0.42, 0), _mat(cloth.lightened(0.08), 0.9))
	# belt + buckle
	_box(torso, Vector3(0.46, 0.09, 0.29), Vector3(0, 0.02, 0), leather)
	_box(torso, Vector3(0.09, 0.07, 0.03), Vector3(0, 0.02, 0.145), trim)
	# diagonal sash across the chest
	var sash: = _box(torso, Vector3(0.09, 0.52, 0.29), Vector3(0.02, 0.28, 0.0), _mat(cloak_color.lightened(0.06), 0.9))
	sash.rotation.z = 0.36
	# shoulder pauldrons
	var pl: = _box(torso, Vector3(0.19, 0.12, 0.28), Vector3(-0.28, 0.5, 0), _mat(cloth.darkened(0.15), 0.85))
	pl.rotation.z = 0.18
	var pr: = _box(torso, Vector3(0.19, 0.12, 0.28), Vector3(0.28, 0.5, 0), _mat(cloth.darkened(0.15), 0.85))
	pr.rotation.z = -0.18
	# collar
	_box(torso, Vector3(0.5, 0.07, 0.27), Vector3(0, 0.53, 0), _mat(cloth.darkened(0.3), 0.9))

	# --- head: face, turban with band and tail ------------------------------
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.62, 0)
	torso.add_child(head)
	var skull: = _sphere(head, 0.135, Vector3(0, 0.09, 0), _skin_mat)
	skull.scale = Vector3(1.0, 1.1, 1.02)
	# jaw / chin
	_box(head, Vector3(0.17, 0.1, 0.16), Vector3(0, -0.005, -0.01), _skin_mat)
	# nose
	_box(head, Vector3(0.045, 0.06, 0.05), Vector3(0, 0.07, -0.125), _skin_mat)
	# eyes
	_sphere(head, 0.021, Vector3(-0.052, 0.1, -0.115), eye_mat)
	_sphere(head, 0.021, Vector3(0.052, 0.1, -0.115), eye_mat)
	# beard along the jaw
	_box(head, Vector3(0.15, 0.075, 0.14), Vector3(0, -0.035, -0.03), hair_mat)
	# turban: squashed sphere wrap + band + neck tail
	var wrap: = _sphere(head, 0.165, Vector3(0, 0.175, 0.005), _mat(Color(0.9, 0.87, 0.8), 0.88))
	wrap.scale = Vector3(1.02, 0.72, 1.02)
	_box(head, Vector3(0.35, 0.055, 0.35), Vector3(0, 0.135, 0.005), trim)
	var tail: = _box(head, Vector3(0.11, 0.26, 0.05), Vector3(0.07, 0.0, 0.15), _mat(Color(0.88, 0.85, 0.78), 0.9))
	tail.rotation.x = 0.18

	# --- cloak -------------------------------------------------------------
	if has_cloak:
		var cl: = _box(torso, Vector3(0.5, 0.8, 0.04), Vector3(0, 0.2, -0.17), _cloth_mat)
		cl.rotation.x = -0.05
		var cl2: = _box(torso, Vector3(0.54, 0.3, 0.03), Vector3(0, -0.16, -0.2), _mat(cloak_color.darkened(0.12), 0.92))
		cl2.rotation.x = 0.12

	# --- arms --------------------------------------------------------------
	arm_l = _limb_root(torso, Vector3(-0.29, 0.5, 0), "ArmL")
	arm_r = _limb_root(torso, Vector3(0.29, 0.5, 0), "ArmR")
	_box(arm_l, Vector3(0.115, 0.34, 0.115), Vector3(0, -0.17, 0), _body_mat)
	_box(arm_r, Vector3(0.115, 0.34, 0.115), Vector3(0, -0.17, 0), _body_mat)
	# sleeve cuffs
	_box(arm_l, Vector3(0.13, 0.07, 0.13), Vector3(0, -0.31, 0), _mat(cloth.lightened(0.06), 0.9))
	_box(arm_r, Vector3(0.13, 0.07, 0.13), Vector3(0, -0.31, 0), _mat(cloth.lightened(0.06), 0.9))
	fore_l = _limb_root(arm_l, Vector3(0, -0.34, 0), "ForeL")
	fore_r = _limb_root(arm_r, Vector3(0, -0.34, 0), "ForeR")
	_box(fore_l, Vector3(0.1, 0.3, 0.1), Vector3(0, -0.15, 0), _skin_mat)
	_box(fore_r, Vector3(0.1, 0.3, 0.1), Vector3(0, -0.15, 0), _skin_mat)
	# wrist wraps
	_box(fore_l, Vector3(0.115, 0.08, 0.115), Vector3(0, -0.26, 0), _mat(accent.darkened(0.1), 0.85))
	_box(fore_r, Vector3(0.115, 0.08, 0.115), Vector3(0, -0.26, 0), _mat(accent.darkened(0.1), 0.85))
	_sphere(fore_l, 0.055, Vector3(0, -0.315, 0), _skin_mat)
	_sphere(fore_r, 0.055, Vector3(0, -0.315, 0), _skin_mat)

	# --- sword -------------------------------------------------------------
	if has_sword:
		sword = Node3D.new()
		sword.name = "Sword"
		sword.position = Vector3(0, -0.31, 0)
		sword.rotation = Vector3(PI * 0.5, 0, 0)
		fore_r.add_child(sword)
		var blade_mat: = _mat(Color(0.82, 0.84, 0.88), 0.22, 0.92)
		_box(sword, Vector3(0.06, 0.72, 0.014), Vector3(0, 0.52, 0), blade_mat)
		var tip: = _box(sword, Vector3(0.06, 0.16, 0.014), Vector3(0, 0.9, 0), blade_mat)
		tip.rotation.z = PI * 0.25
		tip.scale = Vector3(0.7, 1.0, 1.0)
		# fuller groove, a thin darker line down the blade
		_box(sword, Vector3(0.014, 0.66, 0.016), Vector3(0, 0.5, 0), _mat(Color(0.55, 0.57, 0.62), 0.3, 0.8))
		_box(sword, Vector3(0.05, 0.12, 0.05), Vector3(0, 0.11, 0), leather)
		_box(sword, Vector3(0.2, 0.04, 0.045), Vector3(0, 0.17, 0), trim)
		_sphere(sword, 0.032, Vector3(0, 0.035, 0), trim)

	# --- legs --------------------------------------------------------------
	leg_l = _limb_root(hips, Vector3(-0.13, 0, 0), "LegL")
	leg_r = _limb_root(hips, Vector3(0.13, 0, 0), "LegR")
	_box(leg_l, Vector3(0.15, 0.42, 0.15), Vector3(0, -0.21, 0), dark)
	_box(leg_r, Vector3(0.15, 0.42, 0.15), Vector3(0, -0.21, 0), dark)
	shin_l = _limb_root(leg_l, Vector3(0, -0.42, 0), "ShinL")
	shin_r = _limb_root(leg_r, Vector3(0, -0.42, 0), "ShinR")
	_box(shin_l, Vector3(0.125, 0.4, 0.125), Vector3(0, -0.2, 0), _body_mat)
	_box(shin_r, Vector3(0.125, 0.4, 0.125), Vector3(0, -0.2, 0), _body_mat)
	# boot cuffs + boots
	_box(shin_l, Vector3(0.145, 0.06, 0.145), Vector3(0, -0.03, 0), boot_mat)
	_box(shin_r, Vector3(0.145, 0.06, 0.145), Vector3(0, -0.03, 0), boot_mat)
	_box(shin_l, Vector3(0.14, 0.1, 0.25), Vector3(0, -0.39, -0.055), boot_mat)
	_box(shin_r, Vector3(0.14, 0.1, 0.25), Vector3(0, -0.39, -0.055), boot_mat)
	compact()



func compact() -> void :
	for limb in [hips, torso, head, arm_l, arm_r, fore_l, fore_r, leg_l, leg_r, shin_l, shin_r, sword]:
		if limb == null:
			continue
		var buckets: = {}
		var victims: Array = []
		for c in limb.get_children():
			if c is MeshInstance3D:
				var mi: = c as MeshInstance3D
				if mi.mesh == null or mi.material_override == null:
					continue
				var key: = str(mi.material_override.get_instance_id())
				if not buckets.has(key):
					buckets[key] = {"mat": mi.material_override, "items": []}
				buckets[key]["items"].append([mi.mesh, mi.transform])
				victims.append(mi)
		for k in buckets:
			var b: Dictionary = buckets[k]
			var st: = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for it in b["items"]:
				st.append_from(it[0], 0, it[1])
			var m: = MeshInstance3D.new()
			m.name = "Merged"
			m.mesh = st.commit()
			m.material_override = b["mat"]
			limb.add_child(m)
		for v in victims:
			limb.remove_child(v)

func _limb_root(parent: Node3D, pos: Vector3, nm: String) -> Node3D:
	var n: = Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n

static var _mat_cache: Dictionary = {}

func _mat(c: Color, rough: = 0.9, metal: = 0.0) -> StandardMaterial3D:


	var key: = "%.3f_%.3f_%.3f_%.2f_%.2f" % [c.r, c.g, c.b, rough, metal]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats.append(m)
	_mat_cache[key] = m
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _sphere(parent: Node3D, r: float, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func play_attack() -> void :
	swing_time = 0.0

func set_dead(v: bool) -> void :
	dead = v
	if dead:
		rotation.z = 0.0
		var tw: = create_tween()
		tw.tween_property(self, "rotation:z", PI * 0.5, 0.35)
		tw.parallel().tween_property(self, "position:y", -0.55, 0.35)

func flash() -> void :
	hurt_flash = 0.18

func _process(delta: float) -> void :
	if dead:
		return
	_idle += delta
	if walk_amount > 0.02:
		_phase += delta * (6.5 + walk_amount * 5.5)
		var s: = sin(_phase)
		var c: = cos(_phase)
		leg_l.rotation.x = s * 0.62 * walk_amount
		leg_r.rotation.x = - s * 0.62 * walk_amount
		shin_l.rotation.x = maxf(0.0, - c) * 0.75 * walk_amount
		shin_r.rotation.x = maxf(0.0, c) * 0.75 * walk_amount
		arm_l.rotation.x = - s * 0.5 * walk_amount
		arm_r.rotation.x = s * 0.5 * walk_amount
		fore_l.rotation.x = -0.25 - maxf(0.0, s) * 0.3 * walk_amount
		hips.position.y = 0.92 * body_scale + absf(s) * 0.045 * walk_amount
		torso.rotation.y = sin(_phase * 0.5) * 0.05 * walk_amount
	else:
		var b: = sin(_idle * 1.6) * 0.03
		leg_l.rotation.x = 0.0
		leg_r.rotation.x = 0.0
		shin_l.rotation.x = 0.0
		shin_r.rotation.x = 0.0
		arm_l.rotation.x = b
		arm_r.rotation.x = - b
		fore_l.rotation.x = -0.18
		hips.position.y = 0.92 * body_scale + b * 0.5
		torso.rotation.y = sin(_idle * 0.7) * 0.03

	if swing_time >= 0.0:
		swing_time += delta
		var t: = swing_time / 0.42
		if t >= 1.0:
			swing_time = -1.0
			arm_r.rotation = Vector3(0, 0, 0)
			fore_r.rotation = Vector3(0, 0, 0)
		else:
			var up: = sin(clampf(t * 1.5, 0.0, 1.0) * PI * 0.5)
			var down: = smoothstep(0.35, 0.75, t)
			arm_r.rotation.x = lerpf(-2.5 * up, 1.1, down)
			arm_r.rotation.z = lerpf(-0.5, 0.35, down)
			fore_r.rotation.x = lerpf(-0.6, 0.25, down)
			torso.rotation.y = lerpf(0.0, -0.45, down) + lerpf(0.0, 0.2, up) * (1.0 - down)

	if hurt_flash > 0.0:
		hurt_flash -= delta
		var on: = hurt_flash > 0.0
		for m in _mats:
			m.emission_enabled = on
			m.emission = Color(0.9, 0.15, 0.1)
			m.emission_energy_multiplier = 0.9 if on else 0.0
