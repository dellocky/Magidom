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
	assert(gate.preview.visible and gate.mouth.scale.x > 1.1)
	var extra: Node3D = level.spawn_unit(0, 0)
	extra.position = center + Vector3.LEFT
	assert(gate.offer(extra))
	gate._physics_process(0.0)
	assert(gate.remaining == 9.0 and not extra.is_alive())
	gate._physics_process(9.0)
	var summoned := get_nodes_in_group("rts_units").filter(func(unit): return unit.unit_name == "Abyssal Colossus")
	assert(summoned.size() == 1 and summoned[0].team == 0 and gate.complete)
	print("Tribute gate passed")
	quit()
