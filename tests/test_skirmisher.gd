extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"fairy_fembois")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var archer: Node3D = level.spawn_unit(0)
	var trees := get_nodes_in_group("groves")
	var first: Vector3 = trees[0].position
	var last: Vector3 = trees[1].position
	archer.position = first + Vector3.BACK * 2
	assert(not archer.cast_spell(0, archer.position + Vector3.BACK * 8))
	assert(archer.cast_spell(0, first))
	archer.advance_simulation(5)
	assert(archer.cast_spell(0, last))
	var exit: Node = get_nodes_in_group("tree_passages")[1]
	level.controller.set_selection([archer])
	level.controller.command_at(level.rig.camera.unproject_position(last))
	exit._physics_process(0.1)
	assert(archer.position.distance_to(last) < 3)
	var foe: Node3D = level.spawn_unit(1)
	foe.stats.airborne = false
	foe.position = archer.position
	assert(not archer.can_use_spell(1) and not archer.can_use_spell(2))
	session.set_upgrade(0, &"briar_snare", true)
	session.set_upgrade(0, &"feylined_boots", true)
	assert(archer.cast_spell(1, foe.position))
	var trap := get_first_node_in_group("briar_snares")
	trap._physics_process(0.1)
	trap._physics_process(1.0)
	assert(foe.status_time.has(&"root") and foe.status_time.has(&"revealed") and foe.health < foe.stats.max_health)
	assert(archer.cast_spell(2, archer.position) and archer.get_effective_move_speed() > archer.stats.move_speed)
	assert(archer.receive_damage(foe, 42, &"physical", {"attack": true, "projectile": true}) == 0)
	print("Skirmisher passed")
	quit()
