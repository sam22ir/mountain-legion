extends SceneTree
## Writes what the map sheets are drawn from: heights, trees, walls and houses of the three lands, to /tmp/maps/.
##   godot --headless -s tools/godot/dump_maps.gd     then: python3 tools/make_maps.py
func _init() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/maps")
	for w: String in ["valley", "mountain", "land"]:
		var d: Resource = load("res://world/%s_data.res" % w)
		var h: PackedFloat32Array = d.get("heights")
		var f := FileAccess.open("/tmp/maps/%s.raw" % w, FileAccess.WRITE)
		f.store_buffer(h.to_byte_array())
		var out := {"origin": [d.origin.x, d.origin.y], "size": [d.size.x, d.size.y], "count": h.size(), "things": [], "trees": []}
		if w == "land":
			out["houses"] = d.houses
			out["roads"] = {}
			for r: Variant in d.roads:
				out.roads[str(r)] = []
				for p: Variant in d.roads[r]:
					out.roads[str(r)].append([p.x, p.y])
			out["bridges"] = str(d.bridges)
			out["river"] = []
			for i in d.river_x.size():
				out.river.append([d.river_x[i], d.origin.y + i * float(d.size.y - 1) / (d.river_x.size() - 1)])
			for k: Variant in d.trunks:
				for t: Variant in d.trunks[k]:
					out.trees.append([t.x, t.y] if t is Vector2 else ([t.x, t.z] if t is Vector3 else [t[0], t[2] if t.size() > 2 else t[1]]))
				if out.trees.size() < 3:
					print("LOG trunk ", d.trunks[k][0])
			var kinds := {}
			for k: Variant in d.things:
				for t: Variant in d.things[k]:
					kinds[t[0]] = int(kinds.get(t[0], 0)) + 1
					if t[0] in ["mast", "plane", "fuel", "tower", "pier"]:
						out.things.append([t[0], t[1], t[3], 0.0, 4.0, 4.0])
					elif t[0] in ["cliff_a", "wall_a", "wall_b", "fort_wall", "fort_tower", "lighthouse", "kiln"]:
						out.things.append([t[0], t[1], t[3], t[4], 4.0, 4.0])
			print("LOG land kinds ", kinds)
		else:
			var s: Node3D = load("res://world/%s.scn" % w).instantiate()
			get_root().add_child(s)
			var names := {}
			for m: Node in s.find_children("*", "", true, false):
				if m is MeshInstance3D and m.mesh:
					var b: AABB = m.mesh.get_aabb()
					var t: Transform3D = m.global_transform if m.is_inside_tree() else m.transform
					out.things.append([str(m.name), t.origin.x, t.origin.z, t.basis.get_euler().y, b.size.x * t.basis.get_scale().x, b.size.z * t.basis.get_scale().z, m.mesh.resource_path.get_file()])
					names[m.mesh.resource_path.get_file()] = int(names.get(m.mesh.resource_path.get_file(), 0)) + 1
				elif m is MultiMeshInstance3D:
					var mm: MultiMesh = m.multimesh
					var n := mm.mesh.resource_path.get_file() if mm.mesh else ""
					names["MM " + n] = int(names.get("MM " + n, 0)) + mm.instance_count
					if "pine" in n or "olive" in n or "tree" in n or "oak" in n or "cedar" in n:
						for i in mm.instance_count:
							var p: Vector3 = (m as Node3D).global_transform * mm.get_instance_transform(i).origin
							out.trees.append([p.x, p.z])
			print("LOG ", w, " ", names)
		FileAccess.open("/tmp/maps/%s.json" % w, FileAccess.WRITE).store_string(JSON.stringify(out))
		print("LOG ", w, " ", out.size, " ", h.size(), " trees ", out.trees.size(), " things ", out.things.size())
	quit()
