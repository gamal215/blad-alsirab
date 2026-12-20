extends CharacterBody3D
class_name Horse


signal gallop_step

var ridden: = false
var move_dir: = Vector3.ZERO
var run_amount: = 0.0
var walk_speed: = 6.0
var run_speed: = 13.0
var turn_speed: = 5.0

var _phase: = 0.0
var _legs: Array[Node3D] = []
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _step_timer: = 0.0
var gravity: = 24.0

func build() -> void :
	var hide: = _mat(Color(0.42, 0.28, 0.19), 0.85)
	var dark: = _mat(Color(0.16, 0.12, 0.1), 0.9)
	var cloth: = _mat(Color(0.55, 0.16, 0.14), 0.9)
	var gold: = _mat(Color(0.85, 0.68, 0.34), 0.5, 0.5)

	var col: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(0.95, 1.55, 2.05)
	col.shape = box
	col.position = Vector3(0, 0.82, 0)
	add_child(col)

	_body = Node3D.new()
	_body.position = Vector3(0, 1.25, 0)
	add_child(_body)
	_box(_body, Vector3(0.72, 0.78, 1.75), Vector3(0, 0, 0), hide)
	_box(_body, Vector3(0.6, 0.2, 1.55), Vector3(0, 0.46, 0), cloth)
	_box(_body, Vector3(0.76, 0.12, 0.42), Vector3(0, 0.36, -0.35), gold)


	var neck: = Node3D.new()
	neck.position = Vector3(0, 0.24, -0.85)
	neck.rotation.x = -0.55
	_body.add_child(neck)
	_box(neck, Vector3(0.34, 0.9, 0.4), Vector3(0, 0.4, 0), hide)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.86, -0.02)
	neck.add_child(_head)
	_box(_head, Vector3(0.3, 0.32, 0.66), Vector3(0, 0, -0.22), hide)
	_box(_head, Vector3(0.22, 0.18, 0.18), Vector3(0, -0.08, -0.52), dark)
	_box(_head, Vector3(0.1, 0.22, 0.1), Vector3(0.1, 0.24, 0.02), dark)
	_box(_head, Vector3(0.1, 0.22, 0.1), Vector3(-0.1, 0.24, 0.02), dark)


	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.18, 0.86)
	_body.add_child(_tail)
	_box(_tail, Vector3(0.14, 0.55, 0.14), Vector3(0, -0.25, 0.06), dark)


	for i in 4:
		var x: = -0.28 if i % 2 == 0 else 0.28
		var z: = -0.62 if i < 2 else 0.62
		var leg: = Node3D.new()
		leg.position = Vector3(x, -0.32, z)
		_body.add_child(leg)
		_box(leg, Vector3(0.16, 0.62, 0.16), Vector3(0, -0.31, 0), hide)
		_box(leg, Vector3(0.15, 0.3, 0.15), Vector3(0, -0.74, 0), dark)
		_legs.append(leg)


	var seat: = Node3D.new()
	seat.name = "Seat"
	seat.position = Vector3(0, 1.72, 0.05)
	add_child(seat)


func compact() -> void :
	var buckets: = {}
	var victims: Array = []
	for c in get_children():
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
		add_child(m)
	for v in victims:
		remove_child(v)

func _mat(c: Color, rough: = 0.9, metal: = 0.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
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

func _after_build() -> void :
	compact()

func seat_position() -> Vector3:
	var s: = get_node_or_null("Seat") as Node3D
	if s == null:
		return global_position + Vector3(0, 1.7, 0)
	return s.global_position

func drive(dir: Vector3, want_run: bool, delta: float) -> void :
	move_dir = dir
	if dir.length() > 0.1:
		var target_yaw: = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
		var spd: = run_speed if want_run else walk_speed
		run_amount = lerpf(run_amount, 1.0 if want_run else 0.0, delta * 3.0)
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
	else:
		run_amount = lerpf(run_amount, 0.0, delta * 4.0)
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()

func _process(delta: float) -> void :
	var spd: = Vector2(velocity.x, velocity.z).length()
	if spd > 0.3:
		_phase += delta * (4.0 + spd * 0.7)
		var s: = sin(_phase)
		var s2: = sin(_phase + PI * 0.5)
		for i in _legs.size():
			var leg: = _legs[i]
			var ph: = s if i % 2 == 0 else - s
			if i >= 2:
				ph = s2 if i % 2 == 0 else - s2
			leg.rotation.x = ph * (0.55 if run_amount > 0.5 else 0.35)
		_body.position.y = 1.25 + absf(s) * (0.09 if run_amount > 0.5 else 0.04)
		_head.rotation.x = sin(_phase * 2.0) * 0.06
		_tail.rotation.x = 0.2 + sin(_phase) * 0.25
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.26 if run_amount > 0.5 else 0.42
			gallop_step.emit()
	else:
		_body.position.y = lerpf(_body.position.y, 1.25, delta * 6.0)
		for leg in _legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, delta * 6.0)
		_tail.rotation.x = 0.2 + sin(Time.get_ticks_msec() * 0.0012) * 0.08
