extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var mech := preload("res://units/warlock/abyssalColossus/abyssal_colossus_unit.tscn").instantiate()
	var foe := preload("res://units/elementalist/hawkRider/hawk_rider_unit.tscn").instantiate()
	foe.team = 1
	var arena := Node3D.new()
	root.add_child(arena)
	arena.add_child(mech)
	arena.add_child(foe)
	foe.position.x = 3.0
	assert(mech.issue_attack(foe))
	mech.advance_simulation(0.9)
	assert(foe.health == foe.stats.max_health - mech.bolt.damage)
	assert(mech.cast_spell(0, mech.position))
	assert(foe.get_move_slow_fraction() > 0.4)
	assert(mech.player.has_animation("emerge"))
	print("Colossus passed")
	quit()
