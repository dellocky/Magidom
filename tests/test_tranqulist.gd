extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"fairy_fembois")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var healer: Node3D = level.spawn_unit(0, 1)
	var archer: Node3D = level.spawn_unit(0)
	var foe: Node3D = level.spawn_unit(1)
	foe.position = archer.position
	archer.health = 100
	foe.health = 100
	assert(healer.cast_spell(0, archer.position))
	healer.advance_simulation(1.8)
	assert(archer.health == 100)
	healer.advance_simulation(0.4)
	assert(archer.health > 100 and foe.health == 100)
	assert(not healer.can_use_spell(1))
	session.set_upgrade(0, &"sleep_dart", true)
	assert(healer.cast_spell(1, foe.position, foe))
	assert(not foe.issue_move(Vector3.ZERO))
	foe.receive_damage(healer, 1, &"physical")
	assert(foe.accepts_orders())
	print("Tranqulist passed")
	quit()
