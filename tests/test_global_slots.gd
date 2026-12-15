extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var session := root.get_node("GameState")
	session.set_faction(&"warlocks")
	session.faction = session.faction.duplicate()
	session.faction.secondary_global_spell = session.faction.global_spell.duplicate()
	session.mana = 1000
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	level.hud._secondary_global.pressed.emit()
	assert(level.controller.global_spell == session.current_global_spell(1))
	assert(level.hud._secondary_global.button_pressed and not level.hud._global_btn.button_pressed)
	level.controller.cancel_targeting()
	assert(not level.hud._secondary_global.button_pressed)
	assert(session.cast_global(1) and not session.can_cast_global(1))
	assert(session.can_cast_global() and session.cast_global())
	assert(session.mana == 700)
	session._process(20)
	assert(session.can_cast_global(1) and session.can_cast_global())
	print("Global slots passed")
	quit()
