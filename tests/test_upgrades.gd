extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var state := root.get_node("GameState")
	var menu := preload("res://ui/pause_menu.gd").new()
	root.add_child(menu)
	menu.open()
	menu._on_faction_selected(0)
	var toggle: CheckButton = menu._upgrades.get_child(0)
	assert(not toggle.button_pressed)
	toggle.button_pressed = true
	assert(state.has_upgrade(0, &"black_fiend_emblem"))
	assert(not state.has_upgrade(1, &"black_fiend_emblem"))
	menu._on_faction_selected(1)
	menu._on_faction_selected(0)
	toggle = menu._upgrades.get_child(0)
	assert(toggle.button_pressed)
	toggle.button_pressed = false
	assert(not state.has_upgrade(0, &"black_fiend_emblem"))
	menu.close()
	assert(not paused)
	print("Upgrade tab passed")
	quit()
