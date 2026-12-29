extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"spiritualists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var bearer: Node3D = level.spawn_unit(0, 1)
	var ally: Node3D = level.spawn_unit(0, 0)
	var enemy: Node3D = level.spawn_unit(1)
	var center := Vector3(0, 0.5, 0)
	ally.position = center + Vector3.RIGHT * 3
	enemy.position = center + Vector3.LEFT * 3
	assert(bearer.cast_spell(0, center, null, Vector3.FORWARD))
	assert(ally.resolve_motion(enemy.position) == enemy.position)
	assert(ally.receive_damage(enemy, 100, &"physical", {"ranged": true}) == 75)
	assert(enemy.receive_damage(ally, 100, &"BAM", {"projectile": true}) == 75)
	assert(ally.receive_damage(enemy, 100, &"physical") == 100)
	get_first_node_in_group("ranged_shields")._physics_process(20)
	assert(ally.receive_damage(enemy, 100, &"physical", {"ranged": true}) == 100)
	ally.position = center + Vector3.RIGHT * 0.25
	enemy.position = center + Vector3.LEFT * 0.25
	assert(bearer.cast_spell(1, center, null, Vector3.FORWARD))
	assert(bearer.mana == bearer.stats.max_mana - bearer.spells[0].mana_cost - bearer.spells[1].mana_cost)
	assert(ally.position.x > 1 and enemy.position.x < -1)
	assert(ally.resolve_motion(enemy.position).x > 0 and enemy.resolve_motion(ally.position).x < 0)
	assert(ally.cast_spell(0, center))
	assert(ally.bolt.range_units > ally.position.distance_to(enemy.position) * 20)
	get_first_node_in_group("movement_fields")._physics_process(20)
	assert(ally.resolve_motion(enemy.position) == enemy.position)
	level.free()
	_test_corridor()
	print("Shield Bearer passed")
	quit()


func _test_corridor() -> void:
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	for side in [-1, 1]:
		var bearer: Node3D = level.spawn_unit(0, 1)
		bearer.position = Vector3(8 * side, 0.5, -5)
		level.controller.set_selection([bearer])
		level.controller.begin_spell(1)
		var origin := Vector3(3.7 * side, 0.5, 0)
		level.controller._confirm_target(level.rig.camera.unproject_position(origin))
		level.controller._confirm_target(level.rig.camera.unproject_position(origin + Vector3.FORWARD * 5))
		assert(level.controller.targeting.is_empty())
	var guard: Node3D = level.spawn_unit(0)
	var opponent := preload("res://units/elementalist/daggerDancer/dagger_dancer_unit.tscn").instantiate()
	opponent.team = 1
	level.units.add_child(opponent)
	guard.position = Vector3(7.4, 0.5, 0)
	opponent.position = Vector3(0, 0.5, 0)
	assert(opponent.resolve_motion(Vector3(-8, 0.5, 0)).x > -2)
	assert(guard.cast_spell(0, guard.position))
	assert(guard.issue_attack(opponent) and opponent.issue_attack(guard))
	guard.advance_simulation(guard.bolt.release_time)
	var tip: Vector3 = guard.spear.global_transform * (Vector3.FORWARD * guard.blade_distance)
	assert(tip.distance_to(opponent.global_position + Vector3.UP * 1.2) < 0.1)
	for frame in 60:
		opponent.advance_simulation(0.05)
		guard.advance_simulation(0.05)
	assert(opponent.position.x < 2 and opponent.health < opponent.stats.max_health)
	assert(guard.health == guard.stats.max_health and guard.release_count >= 2)
	level.free()
