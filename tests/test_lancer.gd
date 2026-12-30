extends SceneTree

const Units = preload("res://scripts/rts/game_units.gd")


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"spiritualists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var rider: Node3D = level.spawn_unit(0, 2)
	assert(rider.unit_name == "Lancer")
	var origin := Vector3(-10, Units.FLOOR_Y, 0)
	var goal := origin + Vector3.RIGHT * 20
	rider.position = origin
	var allies: Node3D = level.spawn_unit(0)
	allies.position = origin + Vector3.RIGHT * 6
	var targets: Array[Node3D] = []
	for offset in [Vector3(3, 0, -0.8), Vector3(6, 0, 1), Vector3(10, 0, 0),
			Vector3(13, 0, 0), Vector3(16, 0, 5), Vector3(18, 0, 0)]:
		var target: Node3D = level.spawn_unit(1)
		target.stats.airborne = false
		target.position = origin + offset
		targets.append(target)
	targets.back().stats.airborne = true
	var normal: float = rider.get_effective_move_speed()
	assert(normal > allies.get_effective_move_speed())
	assert(not rider.cast_spell(0, origin))
	assert(not rider.cast_spell(0, goal + Vector3.RIGHT * 20))
	rider.apply_status(&"root", 1)
	assert(not rider.cast_spell(0, goal))
	rider.clear_status(&"root")
	assert(rider.cast_spell(0, goal))
	assert(rider.charging and rider.player.current_animation == "charge")
	assert(not rider.issue_stop() and not rider.issue_move(origin))
	assert(not rider.issue_attack(targets[0]) and not rider.cast_spell(0, goal))
	assert(not rider.apply_forced_movement(targets[0], goal))
	for kind in [&"stun", &"root", &"sleep", &"slow", &"encased"]:
		rider.apply_status(kind, 10)
		assert(not rider.status_time.has(kind))
	assert(rider.receive_damage(targets[0], 12, &"physical") == 12)
	assert(is_equal_approx(rider.get_effective_move_speed(), normal))
	rider.advance_simulation(0.25)
	assert(is_equal_approx(rider.position.x, origin.x + Units.to_metres(normal) * 0.25))
	# The lowered lance should make contact ahead of the horse.
	assert(targets[1].health < targets[1].stats.max_health)
	rider.advance_simulation(1.4)
	assert(rider.charging and rider.player.current_animation == "charge")
	rider.advance_simulation(1.0)
	assert(rider.position.is_equal_approx(goal) and not rider.charging)
	assert(rider.accepts_orders() and not rider.can_use_spell(0))
	assert(allies.position == origin + Vector3.RIGHT * 6 and allies.health == allies.stats.max_health)
	for i in targets.size():
		var unit := targets[i]
		if i < 4:
			assert(unit.stats.max_health - unit.health == rider.spells[0].damage)
			assert(absf(unit.position.z) >= Units.to_metres(rider.spells[0].radius_units))
		else:
			assert(unit.health == unit.stats.max_health)
	assert(targets[0].position.z < 0 and targets[1].position.z > 0)
	assert(targets[2].position.z * targets[3].position.z < 0)
	rider.advance_simulation(15)
	rider.spells[0] = rider.spells[0].duplicate()
	rider.spells[0].move_speed_bonus_fraction = 0.25
	assert(rider.cast_spell(0, origin))
	assert(is_equal_approx(rider.get_effective_move_speed(), normal * 1.25))
	rider.advance_simulation(3)
	assert(rider.position.is_equal_approx(origin) and rider.get_effective_move_speed() == normal)
	rider.apply_status(&"stun", 1)
	assert(rider.incapacitated())
	rider.advance_simulation(15)
	var front := targets[0]
	front.position = origin + Vector3.RIGHT * 2.2
	var before: float = front.health
	assert(rider.cast_spell(0, goal))
	rider.advance_simulation(0.03)
	assert(absf(front.position.z) > 0 and absf(front.position.z) < 3.4)
	for i in 100:
		rider.advance_simulation(0.03)
	assert(is_equal_approx(absf(front.position.z), 3.4))
	assert(before - front.health == rider.spells[0].damage)
	assert(not rider.charging and rider.player.current_animation == "idle")
	front.position = goal + Vector3.RIGHT * 4
	assert(rider.issue_attack(front))
	rider.advance_simulation(0.05)
	before = front.health
	rider.advance_simulation(0.3)
	assert(before - front.health == rider.bolt.damage)
	rider.advance_simulation(1)
	rider.issue_stop()
	rider.advance_simulation(15)
	assert(rider.cast_spell(0, origin))
	rider.receive_damage(front, rider.health, &"physical")
	assert(not rider.is_alive() and not rider.charging)
	print("Lancer passed")
	quit()
