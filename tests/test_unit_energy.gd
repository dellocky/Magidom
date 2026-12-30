extends SceneTree

const RIDER = preload("res://units/spiritualist/lancer/lancer_unit.tscn")
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error("FAIL: " + message)
		failures += 1


func run() -> void:
	var scenes: Array[PackedScene] = [
		preload("res://units/warlock/impHandler/imp_unit.tscn"),
		preload("res://units/warlock/impHandler/lantern_unit.tscn"),
		preload("res://units/warlock/abyssalColossus/abyssal_colossus_unit.tscn"),
	]
	for entry in root.get_node("GameState").opponents:
		scenes.append(entry.unit_scene)
	for scene in scenes:
		var unit := scene.instantiate()
		unit.team = 1 # Skip local spawn audio on these short-lived previews.
		root.add_child(unit)
		var glow := unit.get_node("Visual").find_child("Radiance", true, false) as MeshInstance3D
		if scene.resource_path.get_file() in ["raptor_mantis_unit.tscn", "spider_queen_unit.tscn",
				"skirmisher_unit.tscn", "martyr_unit.tscn"]:
			check(glow == null and not unit.has_node("Energy"), scene.resource_path + " has no ambient magic")
		elif unit.has_node("Energy"):
			check(glow != null and glow.material_override is ShaderMaterial and not glow.cast_shadow,
				scene.resource_path + " has an unshadowed energy shader")
		for socket in unit.find_children("*Emitter", "BoneAttachment3D", true, false):
			check(socket.get_parent().find_bone(socket.bone_name) >= 0, scene.resource_path + "/" + socket.name)
		unit.free()
	test_charge()
	print("Energy: %d scenes, %d failures" % [scenes.size(), failures])
	quit(1 if failures else 0)


func test_charge() -> void:
	var rider := RIDER.instantiate()
	var twin := RIDER.instantiate()
	root.add_child(rider)
	root.add_child(twin)
	twin.position.x = 10
	rider.position.y = 0.5
	var grip := rider.find_child("Grip", true, false)
	var energy := rider.get_node("Energy")
	var trail := grip.get_node("IonWake") as GPUParticles3D
	check(not grip.get_node("Dawn").visible and not grip.get_node("Core").visible, "opaque core hidden")
	var tip := false
	for child in grip.get_children():
		if child is MeshInstance3D and child.mesh is QuadMesh:
			tip = tip or is_equal_approx(child.position.z - child.mesh.size.x * 0.5, -3.95)
	check(tip, "beam reaches lance tip")
	check(rider.cast_spell(0, Vector3(0, 0.5, -9)), "cast")
	energy._process(0.12)
	check(trail.emitting and energy._power > 0.5 and twin.get_node("Energy")._power == 0, "charge reacts independently")
	rider.set_fog_hidden(true)
	energy._process(0.1)
	check(not trail.emitting and not grip.is_visible_in_tree(), "hidden in fog")
	rider.set_fog_hidden(false)
	rider.advance_simulation(2.0)
	energy._process(0.5)
	check(not trail.emitting and energy._power == 0, "charge settles on arrival")
	rider.free()
	twin.free()
