extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.get_node("GameState").set_faction(&"warlocks")
	var level := preload("res://scenes/testLevel.tscn").instantiate()
	root.add_child(level)
	var hero: Node3D = level.spawn_unit(0, 2)
	var first: Node3D = level.spawn_unit(1)
	var second: Node3D = level.spawn_unit(1)
	var ally: Node3D = level.spawn_unit(0, 0)
	var origin := Vector3(0, 0.5, 0)
	hero.position = origin
	first.position = origin + Vector3.RIGHT * 4
	second.position = origin + Vector3.RIGHT * 9
	ally.position = origin + Vector3.LEFT * 6
	assert(hero.stats.hero and not hero.stats.airborne and first.stats.airborne)
	var ground_speed: float = hero.get_effective_move_speed()
	var broken := hero.find_child("BrokenWing", true, false) as Node3D
	var left := hero.find_child("LeftWing", true, false) as Node3D
	var right := hero.find_child("RightWing", true, false) as Node3D
	assert(broken.visible and not left.visible and not right.visible)
	assert(hero._voice.stream in hero.voices.spawn)
	_check_voice_assignment(hero)
	var settings := root.get_node("GameState")
	var previous_chance: int = settings.command_voice_percent
	settings.command_voice_percent = 100
	hero.command_voice(&"move")
	var response: AudioStream = hero._voice.stream
	assert(response in hero.voices.move)
	hero.command_voice(&"move")
	assert(hero._voice.stream != response)
	settings.command_voice_percent = previous_chance
	for clip in ["idle", "move", "attack", "reap", "feast", "summon", "ascend", "death"]:
		assert(hero.player.has_animation(clip))
	_check_grip(hero)
	assert(hero.issue_attack(first))
	hero.advance_simulation(0.1)
	assert(not hero.cast_spell(4, origin) and hero.player.current_animation == &"attack")
	for frame in 9:
		hero.advance_simulation(0.1)
	assert(hero.total_feeding() == 1 and first.health < first.stats.max_health)
	hero.issue_stop()
	level.controller.set_selection([hero])
	level.controller.begin_spell(0)
	assert(level.controller.targeting == "ground")
	level.controller._fire_spell(origin + Vector3.RIGHT * 16, null)
	hero.advance_simulation(0.4)
	assert(first.position.x == 4 and second.position.x == 9)
	hero.advance_simulation(0.6)
	assert(hero.total_feeding() == 5 and first.position == origin and second.position == origin)
	level.controller.begin_spell(4)
	assert(hero.player.current_animation == &"summon")
	var before: float = second.health
	hero.advance_simulation(0.1)
	assert(second.health < before and hero.calling)
	first.health = 20
	hero.health -= 100
	assert(hero.cast_spell(1, origin, first))
	assert(not first.is_alive() and hero.health == hero.stats.max_health - 90)
	assert(hero.feeding[second] == 5)
	var center := origin + Vector3.RIGHT * 12
	ally.position = center
	assert(hero.cast_spell(2, center))
	assert(hero._voice.stream in hero.voices.swarm)
	assert(hero.flock.radius > 5.7)
	assert(not level.vision_system.can_see_point(1, center))
	second.position = center
	assert(level.vision_system.can_see_point(1, center))
	assert(not level.vision_system.can_see_point(1, center + Vector3.RIGHT * 4))
	ally._drain_health(ally.health)
	assert(hero.banked == 1 and hero.flock.remaining > 7)
	hero.advance_simulation(1.01)
	assert(hero.feeding[second] == 7 and hero.banked == 0 and second.status_time.has(&"miss"))
	assert(hero.cast_spell(3, origin) and hero.stats.airborne)
	assert(is_equal_approx(hero.get_effective_move_speed(), ground_speed * 1.15))
	assert(not broken.visible and left.visible and right.visible)
	var cry := hero.get_parent().get_child(-1)
	assert(cry is AudioStreamPlayer and cry.stream == hero.voices.caw and cry.playing)
	var body: Node3D = hero.get_node("PickBody/CollisionShape3D")
	hero.set_physics_process(false)
	await physics_frame
	await physics_frame
	var screen: Vector2 = level.rig.camera.unproject_position(body.global_position)
	assert(level.controller.pick_unit(screen) == hero)
	assert(hero.spell_mode(1) == "ground" and hero.spell_mode(2) == "self")
	var prior_mana: float = hero.mana
	assert(hero.cast_spell(2, origin) and hero.mana == prior_mana)
	hero.advance_simulation(0.4)
	assert(hero.position == center and hero.flock.following)
	assert(second.resolve_motion(origin).distance_to(center) <= hero.flock.radius + 0.001)
	hero.advance_simulation(6.8)
	second.position = center + Vector3.RIGHT * 4
	assert(hero.cast_spell(0, center + Vector3.RIGHT * 10))
	hero.advance_simulation(1.0)
	assert(second.incapacitated() and second.position == center)
	assert(hero.cast_spell(1, center))
	assert(not hero.feeding.has(second))
	hero.advance_simulation(9.0)
	assert(not hero.stats.airborne and hero.flock == null)
	assert(is_equal_approx(hero.get_effective_move_speed(), ground_speed))
	assert(broken.visible and not left.visible and not right.visible)
	await create_timer(0.15).timeout
	level.queue_free()
	await process_frame
	# Allow the audio mixer to release stopped voice streams before shutdown.
	await create_timer(0.2).timeout
	print("Raven Caller passed")
	quit()


func _check_voice_assignment(hero: Node3D) -> void:
	# Exercise Inspector-style edits without modifying the shared unit resource.
	var bank: Resource = hero.voices.duplicate(true)
	var rng := RandomNumberGenerator.new()
	var line: AudioStream = bank.spawn.pop_back()
	bank.flight.clear()
	bank.flight.append(null)
	assert(bank.choose(&"flight", null, rng) == null)
	bank.flight.append(line)
	assert(bank.choose(&"flight", line, rng) == line)
	bank.flight.append(bank.swarm[0])
	assert(bank.choose(&"flight", line, rng) == bank.swarm[0])
	assert(line in hero.voices.spawn)


func _check_grip(hero: Node3D) -> void:
	var rig := hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var scythe := hero.find_child("Scythe", true, false) as Node3D
	var left := rig.find_bone("L_Hand")
	var right := rig.find_bone("R_Hand")
	for clip in [&"move", &"attack", &"reap"]:
		hero.player.play(clip)
		for frame in range(7, 30):
			var time := frame / 50.0
			hero.player.seek(time, true)
			var front := scythe.to_local(rig.to_global(rig.get_bone_global_pose(left).origin))
			var rear := scythe.to_local(rig.to_global(rig.get_bone_global_pose(right).origin))
			# The shaft runs along the scythe's local Y axis.
			assert(front.length() < 0.01)
			if clip == &"move":
				assert(Vector2(rear.x, rear.z).length() > 0.1)
			else:
				assert(rear.distance_to(Vector3(0, -0.204, 0)) < 0.01)
	hero.player.play(&"idle")
	hero.player.advance(0.0)
