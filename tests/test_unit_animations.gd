extends SceneTree
## Unit animation configuration: each unit's .tres categories resolve to clips
## the model actually carries, alternation works A,B,A, chance mode honours its
## percentage, and the imp's auto-attack swaps between its two claw clips.

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)


func run() -> void:
	# Config alternation: first action uses clip 1, second clip 2, third clip 1.
	var cfg: UnitAnimations = load("res://units/warlock/impHandler/imp_animations.tres")
	check(cfg.auto_attack.alternate, "imp auto attack alternates")
	var a := cfg.auto_attack.pick()
	var b := cfg.auto_attack.pick()
	var c := cfg.auto_attack.pick()
	check(a != b and a == c, "imp alternation is A,B,A")
	cfg.auto_attack.reset_sequence()

	# Chance mode.
	cfg.auto_attack.random_chance = true
	cfg.auto_attack.chance = 1.0
	check(cfg.auto_attack.pick() == cfg.auto_attack.alternate_animation, "chance 1.0 always second")
	cfg.auto_attack.chance = 0.0
	check(cfg.auto_attack.pick() == cfg.auto_attack.animation, "chance 0.0 always first")
	cfg.auto_attack.random_chance = false
	cfg.auto_attack.reset_sequence()

	# Every unit carries a config whose clips exist in its model.
	var scenes: Array[PackedScene] = [preload("res://units/warlock/impHandler/imp_unit.tscn")]
	for faction in root.get_node("GameState").factions:
		for entry in faction.units:
			scenes.append(entry.unit_scene)
		for global_spell in [faction.global_spell, faction.secondary_global_spell]:
			if global_spell != null:
				check(not global_spell.lore.is_empty(), global_spell.display_name + " has flavor text")
				if global_spell.get("summon") != null:
					scenes.append(global_spell.summon)
	for scene in scenes:
		var scene_path := scene.resource_path
		var unit = scene.instantiate()
		unit.effects_enabled = false
		root.add_child(unit)
		var config: UnitAnimations = unit.animations
		check(config != null, scene_path + " has animations")
		if config == null:
			unit.free()
			continue
		var player: AnimationPlayer = unit.player
		for skill in [unit.bolt, unit.melter] + unit.spells:
			if skill != null:
				check(not skill.lore.is_empty(), skill.display_name + " has flavor text")
		for index in unit.spells.size():
			if unit.spells[index] != null:
				var clip := config.peek_clip(StringName("spell%d" % (index + 1)))
				check(player.has_animation(clip), unit.spells[index].display_name + " has a cast clip")
		for slot in [&"spell1", &"spell2", &"spell3", &"spell4", &"auto_attack", &"move", &"idle"]:
			var choice: UnitAnimationChoice = config.choice_for(slot)
			check(choice != null, "%s: %s category exists" % [scene_path, slot])
			if choice == null:
				continue
			for clip in [choice.animation, choice.alternate_animation]:
				if clip == &"":
					continue
				check(player != null and player.has_animation(clip),
					"%s: %s clip '%s' exists" % [scene_path, slot, clip])
				if player != null and player.has_animation(clip):
					var loop := player.get_animation(clip).loop_mode
					if slot in [&"idle", &"move"]:
						check(loop == Animation.LOOP_LINEAR, "%s: %s loops" % [scene_path, slot])
					elif slot == &"auto_attack":
						check(loop == Animation.LOOP_NONE, "%s: auto attack is one-shot" % scene_path)
		# The configured clips actually drive the unit's states.
		if config.has_clip(&"idle"):
			check(player.current_animation == config.choice_for(&"idle").animation,
				scene_path + ": starts in its configured idle")
		if config.has_clip(&"move"):
			unit._set_state(unit.State.MOVING)
			check(player.current_animation == config.choice_for(&"move").animation,
				scene_path + ": moving plays its configured move")
		unit.free()

	# The imp alternates at runtime, and a swing plays out for the clip length.
	var imp_scene: PackedScene = load("res://units/warlock/impHandler/imp_unit.tscn")
	var imp = imp_scene.instantiate()
	imp.effects_enabled = false
	root.add_child(imp)
	imp.set_physics_process(false)
	var attack_clips: Array = []
	for i in 3:
		imp._set_state(imp.State.BOLT)
		attack_clips.append(String(imp.player.current_animation))
	check(attack_clips[0] != attack_clips[1] and attack_clips[0] == attack_clips[2],
		"imp runtime alternates")
	imp._set_state(imp.State.BOLT)
	var clip_length: float = imp.player.current_animation_length
	check(clip_length > 0.5, "imp attack clip has real length")
	var elapsed := 0.0
	while imp.state == imp.State.BOLT and elapsed < 10.0:
		imp._advance_claw(0.05)
		elapsed += 0.05
	check(imp.state != imp.State.BOLT, "imp attack returns to a non-attack state")
	check(elapsed >= clip_length - 0.1, "imp swing plays to the end of its clip")
	check(imp.release_count == 1, "imp swing releases once")
	imp.free()

	print("Unit animations: ", failures, " failures")
	quit(0 if failures == 0 else 1)
