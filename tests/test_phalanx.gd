extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"spiritualists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var phalanx: Node3D = level.spawn_unit(0)
	var start := Vector3(-10, 0.5, 0)
	phalanx.position = start
	var reach: float = phalanx.bolt.range_units
	var speed: float = phalanx.get_effective_move_speed()
	assert(phalanx.cast_spell(0, start))
	assert(phalanx.bolt.range_units == reach * 2 and phalanx.get_effective_move_speed() < speed)
	var finish := start + Vector3.RIGHT * 20
	assert(not phalanx.cast_spell(1, finish))
	session.set_upgrade(0, &"spear_charge", true)
	assert(not phalanx.cast_spell(1, finish + Vector3.RIGHT))
	var victims: Array[Node3D] = []
	for offset in [4, 11, 15]:
		var victim: Node3D = level.spawn_unit(1)
		victim.position = start + Vector3.RIGHT * offset
		victims.append(victim)
	assert(phalanx.cast_spell(1, finish))
	for frame in 10:
		phalanx.advance_simulation(0.12)
	for victim in victims:
		assert(victim.position.is_equal_approx(finish))
	assert(phalanx.position.is_equal_approx(finish))
	session.set_faction(&"warlocks")
	level.cast_global_spell(Vector3.ZERO, session.current_global_spell(1))
	phalanx.position = start
	phalanx.advance_simulation(20)
	victims[0].position = start + Vector3.RIGHT * 5
	assert(phalanx.cast_spell(1, finish))
	phalanx.advance_simulation(1.0)
	assert(not victims[0].is_alive() and get_first_node_in_group("tribute_gates").tribute == 1)
	print("Phalanx passed")
	quit()
