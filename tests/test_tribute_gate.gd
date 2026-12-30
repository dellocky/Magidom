extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"warlocks")
	session.mana = 1000
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var center := Vector3(0, 0.5, 0)
	var screen: Vector2 = level.rig.camera.unproject_position(center)
	level.hud._secondary_global.pressed.emit()
	level.controller._confirm_target(screen)
	var gate := get_first_node_in_group("tribute_gates")
	assert(is_instance_valid(gate) and gate.counter.text == "0/20")
	assert(session.mana == 650 and session.can_cast_global(0))
	center = gate.global_position
	var hero: Node3D = level.spawn_unit(0, 2)
	hero.position = center + Vector3.LEFT * 6
	var enemy: Node3D = level.spawn_unit(1)
	enemy.position = center
	gate._physics_process(0.01)
	assert(enemy.is_alive() and gate.tribute == 0)
	enemy.position = center + Vector3.RIGHT * 8
	assert(hero.cast_spell(0, center + Vector3.RIGHT * 12))
	hero.advance_simulation(1.0)
	assert(not enemy.is_alive() and gate.tribute == 1)
	var volunteer: Node3D = level.spawn_unit(0, 2)
	volunteer.position = center + Vector3.BACK
	level.controller.set_selection([volunteer])
	level.controller.command_at(screen)
	gate._physics_process(0.1)
	assert(not volunteer.is_alive() and gate.tribute == 11)
	var far: Node3D = level.spawn_unit(1)
	far.position = center + Vector3.FORWARD * 16
	far._drain_health(far.health)
	assert(gate.tribute == 11)
	for count in 9:
		var victim: Node3D = level.spawn_unit(1)
		victim.position = center + Vector3.RIGHT * 9
		victim._drain_health(victim.health)
	assert(gate.opened and gate.remaining == 20 and gate.arms.size() == 2)
	gate._physics_process(10.0)
	assert(not gate.preview.visible and gate.mouth.scale.x > 1.1)
	assert(gate.arms[0].visible and gate.arms[1].visible)
	for part in ["Costume", "RightArm", "LeftArm"]:
		var plating: ShaderMaterial = gate.preview.find_child(part, true, false).material_override
		assert(plating.get_shader_parameter("crossing"))
		assert(is_equal_approx(plating.get_shader_parameter("portal_z"), gate.global_position.z))
	var extra: Node3D = level.spawn_unit(0, 0)
	extra.position = center + Vector3.LEFT
	assert(gate.offer(extra))
	gate._physics_process(0.0)
	assert(gate.remaining == 9.0 and not extra.is_alive())
	gate._physics_process(8.8)
	assert(gate.preview.visible and not gate.arms[0].visible and not gate.complete)
	gate._physics_process(0.2)
	var summoned := get_nodes_in_group("rts_units").filter(func(unit): return unit.unit_name == "Abyssal Colossus")
	assert(summoned.size() == 1 and summoned[0].team == 0 and gate.complete)
	assert(summoned[0].accepts_orders() and not gate.visible)
	var armor: ShaderMaterial = summoned[0].find_child("Costume", true, false).material_override
	assert(not armor.get_shader_parameter("crossing"))
	level.free()
	_test_pack(session, false)
	_test_pack(session, true)
	print("Tribute gate passed")
	quit()


func _test_pack(session: Node, offer_imps: bool) -> void:
	session.set_upgrade(0, &"black_fiend_emblem", offer_imps)
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var center := Vector3(16, 0.5, 0)
	level.cast_global_spell(center, session.current_global_spell(1))
	var gate := get_first_node_in_group("tribute_gates")
	var handler: Node3D = level.spawn_unit(0, 1)
	var selection := [handler]
	if offer_imps:
		selection.append_array(handler.imps)
	level.controller.set_selection(selection)
	level.controller.command_at(level.rig.camera.unproject_position(center))
	assert(gate.volunteers.size() == selection.size())
	for step in 300:
		for imp in handler.imps:
			imp.advance_simulation(0.05)
		handler.advance_simulation(0.05)
		gate._physics_process(0.05)
		if gate.volunteers.is_empty():
			break
	assert(not handler.is_alive() and gate.tribute == selection.size())
	var canceled: Node3D = level.spawn_unit(0, 0)
	canceled.position = center
	assert(gate.offer(canceled) and canceled.issue_stop())
	gate._physics_process(0.05)
	assert(canceled.is_alive() and gate.volunteers.is_empty())
	level.free()
