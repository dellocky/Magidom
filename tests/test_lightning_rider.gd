extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"elementalists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var rider: Node3D = level.spawn_unit(0, 4)
	var foe: Node3D = level.spawn_unit(1)
	rider.effects_enabled = false
	assert(not rider.issue_attack(foe) and rider._nearest_enemy_in_aggro() == null)
	assert(rider.issue_cast_melter(foe.position))
	rider.advance_simulation(1.2)
	assert(rider.melter_strike_count > 0 and rider.effective_melter_radius_units(1) > rider.melter.radius_units)
	rider.issue_stop()
	session.set_upgrade(0, &"storm_lance", true)
	foe.health = foe.stats.max_health
	assert(rider.issue_attack(foe))
	rider.advance_simulation(0.01)
	rider.advance_simulation(2.0)
	assert(foe.health == foe.stats.max_health - rider.bolt.damage)
	session.set_upgrade(0, &"storm_lance", false)
	assert(not rider.can_cast_bolt() and rider.stats.attack_damage == 0)
	print("Lightning Rider passed")
	quit()
