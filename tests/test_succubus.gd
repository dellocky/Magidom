extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var caster: Node3D = level.spawn_unit(0, 3)
	var victim: Node3D = level.spawn_unit(1)
	victim.position = caster.position + Vector3.RIGHT
	assert(caster.issue_attack(victim))
	caster.advance_simulation(0.9)
	assert(victim.health == victim.stats.max_health - caster.bolt.damage)
	caster.health = 200
	victim.health = 43
	assert(caster.cast_spell(0, victim.position, victim))
	assert(caster.health == 243 and not victim.is_alive())
	assert(not caster.can_use_spell(0))
	print("Succubus passed")
	quit()
