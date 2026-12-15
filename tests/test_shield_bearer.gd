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
	print("Shield Bearer passed")
	quit()
