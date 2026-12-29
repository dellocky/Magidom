extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"elementalists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var rider: Node3D = level.spawn_unit(0, 2)
	_check_head_rig(rider.get_node("Visual"))
	var ally: Node3D = level.spawn_unit(0)
	var foe: Node3D = level.spawn_unit(1)
	assert(not rider.stats.airborne)
	session.set_upgrade(0, &"whiteout", true)
	assert(rider.cast_spell(0, rider.position))
	rider.advance_simulation(0.6)
	assert(rider.mana < rider.stats.max_mana and rider.stats.airborne)
	assert(rider.get_effective_move_speed() > rider.stats.move_speed)
	assert(not foe.can_target(rider))
	foe.stats.airborne = false
	foe.stats.light = true
	assert(rider._hit(foe) > rider.bolt.damage and foe.get_move_slow_fraction() > 0)
	assert(foe.can_target(rider))
	foe.position.x = 46
	ally.stats.vision_range = 100
	assert(not rider.can_target(foe))
	assert(rider.cast_spell(1, foe.position) and rider.can_target(foe))
	ally.health -= 200
	var before: float = ally.health
	assert(rider.cast_spell(2, ally.position, ally))
	assert(not ally.issue_move(Vector3.ZERO) and ally.receive_damage(foe, 10, &"physical") == 0)
	var martyr := preload("res://units/warlock/martyr/martyr_unit.tscn").instantiate()
	var imp := preload("res://units/warlock/impHandler/imp_unit.tscn").instantiate()
	for attacker in [martyr, imp]:
		attacker.team = 1
		attacker.position = ally.position + Vector3.RIGHT
		level.units.add_child(attacker)
		assert(attacker.can_target(ally))
		attacker.attack_target = ally
	martyr._release_whack()
	imp._release_claw()
	assert(ally.health == before)
	assert(ally.receive_damage(foe, 10, &"fire") == 10)
	ally.get_child(-1)._physics_process(2.0)
	assert(ally.health > before)
	ally.advance_simulation(5)
	assert(ally.accepts_orders())
	before = ally.health
	martyr._release_whack()
	imp._release_claw()
	assert(ally.health == before - martyr.bolt.damage - imp.bolt.damage)
	rider.advance_simulation(30)
	assert(not rider.stats.airborne and rider.mana == 0)
	print("Chill Wyvern passed")
	quit()


func _check_head_rig(visual: Node3D) -> void:
	# The muzzle projects past both wings. It should face down local -Z and
	# remain rigidly attached to the skull throughout the wingbeat.
	var mesh := visual.find_child("Costume", true, false) as MeshInstance3D
	assert(mesh != null and mesh.skin != null)
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := int(float(binds.size()) / points.size())
	var tip := Vector3.ZERO
	for i in points.size():
		if points[i].z > -2.7:
			continue
		if points[i].z < tip.z:
			tip = points[i]
		for j in stride:
			var slot := i * stride + j
			if weights[slot] > 0.001:
				assert(mesh.skin.get_bind_name(binds[slot]) == &"Skull")
	assert(tip.z < -3.0 and absf(tip.x) < 0.25)
