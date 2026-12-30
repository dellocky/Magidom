extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var gs := root.get_node("GameState")
	gs.set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var menu: OptionButton = level.hud._enemy_choice
	assert(menu.get_item_text(0) == "Hawk Rider")
	var expected := 0
	for faction in gs.factions:
		expected += faction.units.size()
	assert(menu.item_count == expected)
	var found_lancer := false
	for index in menu.item_count:
		menu.select(index)
		menu.item_selected.emit(index)
		level.hud._enemy_spawn.pressed.emit()
		var unit: Node3D = level.units.get_child(0)
		assert(unit.team == 1 and unit.unit_name == menu.get_item_text(index))
		if unit.unit_name == "Lancer":
			found_lancer = true
		unit.free()
		await process_frame
	assert(gs.faction.id == &"warlocks" and found_lancer)
	print("Opponent roster passed")
	quit()
