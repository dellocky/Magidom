extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"elementalists")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var bomber: Node3D = level.spawn_unit(0, 1)
	var target: Node3D = level.spawn_unit(1)
	var wingman: Node3D = level.spawn_unit(1)
	var ground: Node3D = level.spawn_unit(1)
	ground.stats.airborne = false
	target.position = Vector3.ZERO
	wingman.position = Vector3.RIGHT
	ground.position = Vector3.LEFT
	assert(bomber._hit(ground) < bomber._hit(target))
	var original: float = ground.health
	assert(bomber.cast_spell(0, bomber.position))
	bomber._hit(target)
	assert(wingman.health < wingman.stats.max_health and ground.health == original)
	assert(bomber.mana == bomber.stats.max_mana - bomber.spells[0].mana_per_attack)
	wingman.position = Vector3.RIGHT * bomber.Units.to_metres(bomber.spells[0].radius_units + 5)
	var before: float = wingman.health
	bomber._hit(target)
	assert(wingman.health == before)
	session.set_upgrade(0, &"firestorm", true)
	bomber._hit(target)
	assert(wingman.health < before)
	bomber.mana = 0
	before = wingman.health
	bomber._hit(target)
	assert(wingman.health == before and bomber.mana == 0)
	print("Fire Bomber passed")
	quit()
