@tool
extends Resource
class_name UnitAnimationChoice
## One action's animation rule for a unit.
##
## A choice names the clip to play and, optionally, a second clip. The second
## clip is either alternated with the first (A, B, A, B, ... for successive
## actions) or picked at random at the configured percentage.
##
## `clip_names` feeds the inspector's dropdown menus. UnitAnimations' "Scan
## animation clips" button fills it from the unit's model; it is also written
## into the saved .tres so the dropdowns work without rescanning.

## Clip names offered by the two dropdowns. Empty falls back to plain text.
@export var clip_names: PackedStringArray = PackedStringArray()

## The clip played on the first action.
@export var animation: StringName = &""

@export_group("Alternate Animation")
## Play `animation` then `alternate_animation`, alternating every action.
@export var alternate: bool = false:
	set(value):
		alternate = value
		notify_property_list_changed()
## The clip used for every second action (or the dice roll in chance mode).
@export var alternate_animation: StringName = &""

@export_group("Random Chance")
## Replace strict alternation with a percentage roll.
@export var random_chance: bool = false:
	set(value):
		random_chance = value
		notify_property_list_changed()
## Chance (0.0 .. 1.0) of playing `alternate_animation` instead of `animation`.
@export_range(0.0, 1.0, 0.01) var chance: float = 0.5

var _next_is_first: bool = true
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Keeps the editor's dropdowns and the conditional fields in sync.
func _validate_property(property: Dictionary) -> void:
	var property_name := String(property.name)
	var is_clip := property_name == "animation" or property_name == "alternate_animation"
	if is_clip and not clip_names.is_empty():
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = _enum_hint_string()
	if property_name == "alternate" and random_chance:
		# Chance mode replaces alternation; the checkbox would be a no-op.
		property.usage &= ~PROPERTY_USAGE_EDITOR
	if property_name == "alternate_animation" and not (alternate or random_chance):
		property.usage &= ~PROPERTY_USAGE_EDITOR
	if property_name == "chance" and not random_chance:
		property.usage &= ~PROPERTY_USAGE_EDITOR


## Names with commas cannot be expressed as an enum hint; skip them rather than
## corrupting the list.
func _enum_hint_string() -> String:
	var safe := PackedStringArray()
	for clip in clip_names:
		var text := String(clip)
		if not text.contains(","):
			safe.append(text)
	return ",".join(safe)


## True when this category names a clip at all.
func is_configured() -> bool:
	return animation != &""


## The clip used by the next action, advancing the alternation counter.
func pick() -> StringName:
	if not is_configured():
		return &""
	if alternate_animation == &"" or not (alternate or random_chance):
		return animation
	if random_chance:
		return alternate_animation if _rng.randf() < clampf(chance, 0.0, 1.0) else animation
	var result := animation if _next_is_first else alternate_animation
	_next_is_first = not _next_is_first
	return result


## The clip without advancing the alternation counter (useful for comparisons).
func peek() -> StringName:
	return animation


## Restart alternation at the first clip.
func reset_sequence() -> void:
	_next_is_first = true
