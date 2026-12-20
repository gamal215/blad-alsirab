class_name Kit
extends RefCounted



const DIRS: = ["town", "castle", "nature", "props"]

static var _meshes: Dictionary = {}

static func mesh(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	for d in DIRS:
		var path: = "res://assets/kit/%s/%s.glb" % [d, key]
		if not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path)
		if ps == null:
			continue
		var n: Node = ps.instantiate()
		var mi: = _find_mesh(n)
		var m: Mesh = null
		if mi != null:
			m = mi.mesh
		n.free()
		if m != null:
			_meshes[key] = m
			return m
	push_warning("kit model missing: " + key)
	return null

static func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r: = _find_mesh(c)
		if r != null:
			return r
	return null

static func multimesh(parent: Node3D, key: String, xforms: Array, name_hint: = "", mat: Material = null) -> MultiMeshInstance3D:
	var m: = mesh(key)
	if m == null or xforms.is_empty():
		return null
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi: = MultiMeshInstance3D.new()
	mmi.name = name_hint if name_hint != "" else ("MM_" + key)
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	parent.add_child(mmi)
	return mmi

static func place(parent: Node3D, key: String, pos: Vector3, yaw: = 0.0, scl: = 1.0) -> Node3D:
	var ps_path: = ""
	for d in DIRS:
		var p: = "res://assets/kit/%s/%s.glb" % [d, key]
		if ResourceLoader.exists(p):
			ps_path = p
			break
	if ps_path == "":
		return null
	var ps: PackedScene = load(ps_path)
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3(scl, scl, scl)
	parent.add_child(n)
	return n

static func xform(pos: Vector3, yaw: float, scl: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(scl), pos)
