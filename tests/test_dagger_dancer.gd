extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"elementalists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var dancers := [level.spawn_unit(0, 3), level.spawn_unit(0, 3)]
	var foe: Node3D = level.spawn_unit(1)
	foe.position = Vector3(0, 0.5, 0)
	assert(not dancers[0].can_use_spell(0))
	session.set_upgrade(0, &"storm_step", true)
	var trails := []
	for dancer in dancers:
		dancer.position = Vector3(-7, 0.5, 0)
		assert(dancer.cast_spell(0, Vector3(7, 0.5, 0)))
		assert(dancer.mana < dancer.stats.max_mana)
		trails.append(dancer.trail)
		dancer.advance_simulation(0.5)
		assert(dancer.position.x == 7 and dancer.accepts_orders())
	for trail in trails:
		trail._physics_process(0.02)
	var skill: Resource = dancers[0].spells[0]
	assert(foe.health == foe.stats.max_health - skill.damage)
	foe.advance_simulation(skill.interval)
	trails[1]._physics_process(0.02)
	assert(foe.health == foe.stats.max_health - skill.damage * 2)
	print("Dagger Dancer passed")
	quit()
