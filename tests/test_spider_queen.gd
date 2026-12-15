extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"fairy_fembois")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var queen: Node3D = level.spawn_unit(0, 3)
	var foe: Node3D = level.spawn_unit(1)
	foe.stats.airborne = false
	var trees := get_nodes_in_group("groves")
	var start: Vector3 = trees[0].position
	var end: Vector3 = trees[1].position
	queen.position = start + Vector3.BACK * 3
	var goal := start + Vector3.FORWARD * 3
	assert(queen.resolve_motion(goal) != goal)
	assert(queen.cast_spell(0, start) and queen.resolve_motion(goal) == goal)
	foe.position = queen.position
	assert(foe.resolve_motion(goal) != goal)
	queen._hit(foe)
	var before: float = foe.health
	queen.advance_simulation(1.0)
	assert(foe.health < before)
	foe.position = start.lerp(end, 0.5) + Vector3.BACK * 3
	assert(not queen.can_use_spell(1))
	session.set_upgrade(0, &"web_trap", true)
	assert(queen.cast_spell(1, start, null, end - start))
	foe.position.z -= 6
	get_first_node_in_group("web_traps")._physics_process(0.02)
	assert(foe.status_time.has(&"root"))
	print("Spider Queen passed")
	quit()
