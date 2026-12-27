extends SceneTree
## Prints what a mesh resource holds (formats, bounds). A look-up tool, not a test.
## "$G" --headless --path . -s res://tools/inspect_mesh.gd -- res://path/to/mesh.res

func _initialize() -> void:
	for p in OS.get_cmdline_user_args():
		var r = load(p)
		print(p, " -> ", r)
		var mesh: Mesh = r as Mesh
		if mesh == null and r is PackedScene:
			var n: Node = r.instantiate()
			for c in n.find_children("*", "MeshInstance3D", true, false):
				print("  node ", c.name, " ", c.mesh)
				mesh = c.mesh
		if mesh == null:
			continue
		print("  aabb ", mesh.get_aabb(), " surfaces ", mesh.get_surface_count())
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var parts := []
			for k in a.size():
				if a[k] != null:
					parts.append("%d:%d" % [k, (a[k] as Array).size() if a[k] is Array else a[k].size()])
			print("  surface ", s, " fmt ", mesh.surface_get_format(s), " ", parts, " mat ", mesh.surface_get_material(s))
	quit()
