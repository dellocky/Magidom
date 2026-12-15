extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var ground: Node3D = level.spawn_unit(0, 0)
	var flyer: Node3D = level.spawn_unit(1)
	var grove := get_first_node_in_group("groves")
	var center: Vector3 = grove.position
	ground.position = center + Vector3.LEFT * 4
	flyer.position = ground.position
	var goal := center + Vector3.RIGHT * 5
	assert(ground.resolve_motion(goal).x < center.x)
	assert(flyer.resolve_motion(goal) == goal)
	ground.issue_move(goal)
	for frame in 100:
		ground.advance_simulation(0.05)
		assert(ground.position.distance_to(center) >= grove.RADIUS)
	assert(ground.position.distance_to(goal) < 0.2)
	print("Grove terrain passed")
	quit()
