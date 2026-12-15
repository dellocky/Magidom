extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"fairy_fembois")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var beast: Node3D = level.spawn_unit(0, 2)
	var foe: Node3D = level.spawn_unit(1)
	assert(not beast.stats.infantry and not beast.cast_spell(0, foe.position, foe))
	foe.position = beast.position + Vector3.RIGHT * 7
	assert(beast.cast_spell(0, foe.position, foe))
	assert(beast.position.distance_to(foe.position) < 2)
	beast.advance_simulation(0.9)
	assert(foe.health == foe.stats.max_health - beast.bolt.damage - beast.spells[0].damage)
	print("Mantis passed")
	quit()
