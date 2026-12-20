extends SceneTree

func _find_mi(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r: = _find_mi(c)
		if r:
			return r
	return null

func _init() -> void :
	for d in ["town", "castle", "nature", "props"]:
		var da: = DirAccess.open("res://assets/kit/" + d)
		if da == null:
			continue
		for f in da.get_files():
			if not f.ends_with(".glb"):
				continue
			var ps: PackedScene = load("res://assets/kit/%s/%s" % [d, f])
			if ps == null:
				print("LOADFAIL ", d, "/", f)
				continue
			var n: Node = ps.instantiate()
			var mi: = _find_mi(n)
			if mi == null:
				print("NOMESH ", d, "/", f)
			else:
				var a: = mi.get_aabb()
				print("DIM %s/%s size=%.2f,%.2f,%.2f" % [d, f.replace(".glb", ""), a.size.x, a.size.y, a.size.z])
			n.free()
	quit()
