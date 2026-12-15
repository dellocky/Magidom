extends SceneTree

const Ability = preload("res://scripts/rts/ability_definition.gd")


class Caster extends "res://scripts/rts/rts_unit.gd":
	var last_direction := Vector3.ZERO

	func _ready() -> void:
		health = 100
		mana = 50
		set_physics_process(false)

	func _perform_spell(_index: int, _point: Vector3, _target: Node3D, direction: Vector3) -> bool:
		last_direction = direction
		return true


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var caster := Caster.new()
	level.units.add_child(caster)
	var spell := Ability.new()
	spell.mana_cost = 20
	spell.cooldown = 8
	spell.range_units = 100
	spell.target_mode = "vector"
	spell.required_upgrade = &"test_spell"
	caster.spells = [null, spell]
	level.controller.set_selection([caster])
	var button: Button = level.hud._empty_slots[0]
	assert(button.disabled)
	root.get_node("GameState").set_upgrade(0, &"test_spell", true)
	level.hud._refresh()
	assert(not button.disabled)
	button.pressed.emit()
	assert(level.controller.targeting == "vector")
	assert(not caster.cast_spell(1, Vector3.RIGHT * 6, null, Vector3.RIGHT))
	assert(not caster.cast_spell(1, Vector3.RIGHT))
	assert(caster.mana == 50)
	level.controller._fire_spell(Vector3.RIGHT, null, Vector3.LEFT * 3)
	assert(caster.last_direction == Vector3.LEFT and caster.mana == 30)
	assert(level.controller.targeting == "" and not caster.can_use_spell(1))
	caster._tick_spells(8)
	spell.target_mode = "enemy"
	assert(not caster.cast_spell(1, Vector3.ZERO, caster))
	spell.self_cast = true
	level.controller.begin_spell(1)
	assert(caster.mana == 10 and level.controller.targeting == "")
	print("Spell orders passed")
	quit()
