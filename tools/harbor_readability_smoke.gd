extends SceneTree
const Harbor = preload("res://scripts/harbor_geometry.gd")
func _initialize() -> void:
	var failures := 0
	for kind in ["boat", "door", "pots"]:
		var mark := Harbor.landmark(kind)
		var expected := 1 if kind == "pots" else 2
		if mark.mesh.get_surface_count() != expected or mark.mesh.get_aabb().size.length() <= 0.0:
			printerr("FAIL landmark ", kind)
			failures += 1
		elif mark.mesh.surface_get_material(0) == null:
			printerr("FAIL landmark material ", kind)
			failures += 1
		else:
			print("PASS landmark ", kind, " surfaces ", expected)
		mark.free()
	var before := Harbor.landmark("pots")
	var after := Harbor.landmark("pots", true)
	if before.mesh.get_surface_count() != after.mesh.get_surface_count():
		printerr("FAIL crate variant")
		failures += 1
	before.free()
	after.free()
	print("HARBOR READABILITY PASS" if failures == 0 else "HARBOR READABILITY FAIL")
	quit(0 if failures == 0 else 1)
