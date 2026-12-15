extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var watcher: Node3D = level.spawn_unit(0, 4)
	var victim: Node3D = level.spawn_unit(1)
	assert(watcher.cast_spell(0, watcher.position, null, Vector3.RIGHT))
	victim.position = watcher.smash_path[8]
	watcher.advance_simulation(0.3)
	assert(victim.health == victim.stats.max_health)
	watcher.advance_simulation(0.6)
	assert(victim.health == victim.stats.max_health - watcher.spells[0].damage and victim.get_move_slow_fraction() > 0.85)
	victim.advance_simulation(0.31)
	assert(watcher.cast_spell(1, victim.position, victim))
	assert(not victim.accepts_orders() and not watcher.issue_move(Vector3.ZERO))
	watcher.advance_simulation(3.2)
	victim.advance_simulation(0.2)
	assert(watcher.accepts_orders() and victim.accepts_orders())
	assert(watcher.cast_spell(2, victim.position))
	watcher.advance_simulation(0.5)
	var slow: float = victim.get_move_slow_fraction()
	watcher.advance_simulation(0.8)
	assert(victim.get_move_slow_fraction() > slow)
	watcher.advance_simulation(1.2)
	assert(victim.get_effective_move_speed() == 0)
	print("Watcher passed")
	quit()
