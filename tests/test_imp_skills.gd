extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var handler: Node3D = level.spawn_unit(0, 1)
	var enemy: Node3D = level.spawn_unit(1)
	assert(handler.imps.size() == 3)
	session.set_upgrade(0, &"black_fiend_emblem", true)
	assert(handler.imps.size() == 5 and level.spawn_unit(0, 1).imps.size() == 5)
	var imp: Node3D = handler.imps[0]
	var speed: float = imp.get_effective_move_speed()
	var reach: float = imp.bolt.range_units
	assert(handler.cast_spell(1, Vector3.ZERO))
	assert(handler.issue_attack(enemy))
	var hand: Vector3 = handler._hand_anchor_global()
	handler.advance_simulation(0.18)
	assert(handler.player.current_animation == &"gestures/whip")
	assert(handler._hand_anchor_global().y > hand.y + 0.1)
	handler.advance_simulation(0.82)
	assert(imp.get_effective_move_speed() == 2 * speed and imp.bolt.range_units > reach)
	assert(imp.health < imp.stats.max_health and imp.attack_target == enemy)
	assert(handler.cast_spell(1, Vector3.ZERO))
	assert(imp.get_effective_move_speed() == speed and imp.bolt.range_units == reach)
	session.set_upgrade(0, &"black_fiend_emblem", false)
	assert(handler.imps.size() == 3)
	var point := handler.position + Vector3.FORWARD * 30
	assert(handler.cast_spell(2, point))
	assert(handler.player.current_animation == &"gestures/throw")
	var lantern := get_first_node_in_group("lanterns")
	assert(not level.vision_system.controls(lantern) and not lantern.issue_move(Vector3.ZERO))
	assert(level.vision_system.can_see_point(0, point + Vector3.FORWARD * 10))
	assert(lantern.receive_damage(enemy, 10, &"physical") == 0.0)
	lantern.advance_simulation(1.5)
	assert(lantern.receive_damage(enemy, 10, &"physical") == 10.0)
	lantern.advance_simulation(28.5)
	assert(not lantern.is_alive())
	assert(handler.issue_cast_melter(handler.position))
	print("Imp skills passed")
	quit()
