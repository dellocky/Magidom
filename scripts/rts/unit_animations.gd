@tool
extends Resource
class_name UnitAnimations
## Every animation a unit can play, split by action category. Each category is a
## UnitAnimationChoice, so it can alternate between two clips or roll a chance
## between them.
##
## Units reference one of these from their unit scene (`animations`). Empty
## categories fall back to the unit's legacy clip names.

const Choice = preload("res://scripts/rts/unit_animation_choice.gd")
## The unit's visual scene (for example imp.tscn). Only used by the scan button
## to fill the dropdowns; the game never loads it from here.
@export var animation_source: PackedScene

## Reads every clip name from `animation_source` into all categories below.
@export_tool_button("Scan animation clips", "Reload") var scan_clips_action: Callable = _scan_clip_names

@export_group("Spells")
@export var spell1: Choice
@export var spell2: Choice
@export var spell3: Choice
@export var spell4: Choice
@export var spell5: Choice

@export_group("Combat")
## The basic attack, played whenever the unit enters its attack state.
@export var auto_attack: Choice

@export_group("Locomotion")
@export var move: Choice
@export var idle: Choice


## Editor helper: refresh the clip dropdowns from the unit's model.
func _scan_clip_names() -> void:
	var names := PackedStringArray()
	if animation_source != null:
		var instance := animation_source.instantiate()
		if instance != null:
			var player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if player != null:
				names = player.get_animation_list()
			instance.free()
	for choice: Choice in all_choices():
		if choice == null:
			continue
		choice.clip_names = names
		choice.notify_property_list_changed()
	notify_property_list_changed()


## Every category, in inspector order.
func all_choices() -> Array:
	return [spell1, spell2, spell3, spell4, spell5, auto_attack, move, idle]


## The category resource for a slot name such as &"spell1" or &"idle".
func choice_for(slot: StringName) -> Choice:
	match slot:
		&"spell1":
			return spell1
		&"spell2":
			return spell2
		&"spell3":
			return spell3
		&"spell4":
			return spell4
		&"spell5":
			return spell5
		&"auto_attack":
			return auto_attack
		&"move":
			return move
		&"idle":
			return idle
	return null


## Clip for the next action in `slot`, advancing any alternation counter.
## Returns &"" when the category is not configured.
func clip_for(slot: StringName) -> StringName:
	var choice := choice_for(slot)
	return choice.pick() if choice != null else &""


## Clip the category starts with, without advancing its alternation counter.
func peek_clip(slot: StringName) -> StringName:
	var choice := choice_for(slot)
	return choice.peek() if choice != null else &""


## True when the category names a clip.
func has_clip(slot: StringName) -> bool:
	var choice := choice_for(slot)
	return choice != null and choice.is_configured()


## All clip names known to any category (after a scan).
func known_clips() -> PackedStringArray:
	var names := PackedStringArray()
	for choice: Choice in all_choices():
		if choice == null:
			continue
		for clip in choice.clip_names:
			if not names.has(clip):
				names.append(clip)
	return names
