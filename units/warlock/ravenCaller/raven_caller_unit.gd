extends "res://scripts/rts/combat_unit.gd"

const Flock = preload("res://units/warlock/ravenCaller/raven_flock.gd")

const VoiceSet = preload("res://units/warlock/ravenCaller/raven_caller_voices.gd")

@export var voices: VoiceSet

var _voice := AudioStreamPlayer.new()
var _voice_rng := RandomNumberGenerator.new()
var _last_lines := {}

var feeding: Dictionary = {}
var marks: Dictionary = {}
var banked := 0
var bank_left := 0.0
var calling := false
var call_left := 0.0
var flight_left := 0.0
var flock: Flock
var hook_left := 0.0
var hook_origin: Vector3
var hook_tip: Vector3
var hooked: Dictionary = {}
var chain: MeshInstance3D


func _ready() -> void:
	super._ready()
	_set_flight(false)
	add_to_group("death_observers")
	add_child(_voice)
	_speak(&"spawn")


func get_effective_move_speed() -> float:
	return super.get_effective_move_speed() * (1.15 if stats.airborne else 1.0)


func command_voice(pool: StringName) -> void:
	var settings := get_node("/root/GameState")
	if _voice_rng.randi_range(1, 100) <= settings.command_voice_percent:
		_speak(pool)


func _speak(pool: StringName) -> void:
	var listener_team: int = vision_system.player_team if is_instance_valid(vision_system) else 0
	if team != listener_team or voices == null:
		return
	var clip := voices.choose(pool, _last_lines.get(pool), _voice_rng)
	if clip == null:
		return
	_last_lines[pool] = clip
	_voice.stream = clip
	_voice.play()


func _play_caw() -> void:
	# The warning reaches both teams, even outside vision or if the caster dies.
	if voices == null or voices.caw == null:
		return
	var cry := AudioStreamPlayer.new()
	cry.stream = voices.caw
	get_parent().add_child(cry)
	cry.finished.connect(cry.queue_free)
	cry.play()


func _set_flight(enabled: bool) -> void:
	stats.airborne = enabled
	for wing in $Visual.find_children("*Wing", "Node3D", true, false):
		wing.visible = not enabled if wing.name == &"BrokenWing" else enabled
	$Visual.position.y = 2.8 if enabled else 0.0
	$PickBody.position.y = $Visual.position.y


func mark(target: Node3D, amount: int) -> void:
	if not is_opponent(target) or target.status_time.has(&"invulnerable"):
		return
	feeding[target] = feeding.get(target, 0) + amount + banked
	banked = 0
	if not marks.has(target):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color("dbb2ff")
		label.pixel_size = 0.022
		label.position.y = 4.4
		target.add_child(label)
		marks[target] = label
	marks[target].text = str(feeding[target])


func unit_died(unit: Node3D) -> void:
	_clear_feeding(unit)


func _clear_feeding(unit: Node3D) -> void:
	if marks.has(unit) and is_instance_valid(marks[unit]):
		marks[unit].queue_free()
	marks.erase(unit)
	feeding.erase(unit)


func total_feeding() -> int:
	var total := 0
	for victim in feeding.keys():
		if is_instance_valid(victim) and victim.is_alive():
			total += feeding[victim]
	return total


func _hit(target: Node3D) -> float:
	var dealt := super._hit(target)
	if dealt > 0:
		mark(target, bolt.get("feeding"))
	return dealt


func _can_pursue() -> bool:
	return stats.airborne and is_instance_valid(flock) and not flock.following and not flock.pursuing


func accepts_orders() -> bool:
	return super.accepts_orders() and not (is_instance_valid(flock) and flock.pursuing)


func spell_mode(index: int) -> String:
	if index == 1 and stats.airborne:
		return "ground"
	if index == 2 and _can_pursue():
		return "self"
	return super.spell_mode(index)


func spell_active(index: int) -> bool:
	return (index == 4 and calling) or (index == 3 and stats.airborne) or (index == 2 and _can_pursue())


func can_use_spell(index: int) -> bool:
	if index == 2 and _can_pursue():
		return accepts_orders()
	return super.can_use_spell(index)


func cast_spell(index: int, point: Vector3, target: Node3D = null, direction := Vector3.ZERO) -> bool:
	if index == 2 and _can_pursue() and accepts_orders():
		issue_stop()
		flock.pursuing = true
		return true
	return super.cast_spell(index, point, target, direction)


func _perform_spell(index: int, point: Vector3, target: Node3D, _direction: Vector3) -> bool:
	var skill: Resource = spells[index]
	match index:
		0:
			if _horizontal_distance(point, global_position) < 0.1:
				return false
			_face(point, 1.0)
			_speak(&"reap")
			hook_left = skill.duration
			hook_origin = global_position
			hook_tip = point
			hooked.clear()
			chain = MeshInstance3D.new()
			chain.mesh = ImmediateMesh.new()
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color("edcfa4")
			chain.material_override = material
			add_child(chain)
		1:
			_speak(&"feast")
			if stats.airborne:
				for victim in nearby(point, skill.radius_units):
					_feast(victim, skill)
			else:
				_feast(target, skill)
		2:
			if is_instance_valid(flock):
				flock.finish()
			flock = Flock.new()
			get_parent().add_child(flock)
			flock.setup(self, skill, point)
			_speak(&"swarm")
		3:
			flight_left = skill.duration
			_set_flight(true)
			_speak(&"flight")
			_play_caw()
		4:
			calling = not calling
			if calling:
				_speak(&"call_start")
			call_left = 0.0
	return true


func _feast(victim: Node3D, skill: Resource) -> void:
	var count: int = feeding.get(victim, 0)
	_clear_feeding(victim)
	_send_bird(victim)
	var dealt: float = victim.receive_damage(self, skill.damage + count * skill.per_stack, skill.damage_type)
	heal(dealt * skill.heal_fraction)
	if not victim.is_alive() and count > 0:
		for enemy in nearby(victim.global_position, skill.spread_radius):
			mark(enemy, count)


func _send_bird(victim: Node3D) -> void:
	if not effects_enabled or victim.is_fog_hidden():
		return
	var bird := Flock.bird()
	get_parent().add_child(bird)
	bird.global_position = $Visual.global_position + Vector3.UP * 3.5
	var end := victim.global_position + Vector3.UP * 1.2
	bird.look_at(end, Vector3.RIGHT if _horizontal_distance(bird.global_position, end) < 0.01 else Vector3.UP)
	var flight := bird.create_tween()
	flight.tween_property(bird, "global_position", end, 0.28)
	flight.tween_callback(bird.queue_free)


func _advance_hook(delta: float) -> void:
	var skill: Resource = spells[0]
	var previous := hook_left
	hook_left = maxf(0, hook_left - delta)
	var half: float = skill.duration * 0.5
	var tip := hook_origin.lerp(hook_tip, (skill.duration - hook_left) / half)
	if hook_left <= half:
		var start := hook_tip.lerp(global_position, 1.0 - minf(previous / half, 1.0))
		tip = hook_tip.lerp(global_position, 1.0 - hook_left / half)
		for victim in get_tree().get_nodes_in_group("rts_units"):
			if not is_opponent(victim) or hooked.has(victim) or victim.status_time.has(&"invulnerable"):
				continue
			var nearest := Geometry3D.get_closest_point_to_segment(victim.global_position, start, tip)
			if nearest.distance_to(victim.global_position) <= Units.to_metres(skill.radius_units):
				hooked[victim] = true
				victim.receive_damage(self, skill.damage, skill.damage_type, {"projectile": true})
				mark(victim, skill.feeding)
		for victim in hooked.keys():
			if not is_instance_valid(victim) or not victim.is_alive():
				continue
			victim.apply_forced_movement(self, tip)
			if not victim.is_alive():
				continue
			victim.apply_status(&"stun", hook_left)
			if hook_left == 0 and stats.airborne and calling:
				var duration := spells[3].buff_duration
				victim.apply_status(&"stun", duration)
				var visual: Node3D = victim.get_node("Visual")
				var lift := visual.create_tween()
				lift.tween_property(visual, "position:y", visual.position.y + 2.0, 0.14)
				lift.tween_interval(maxf(0, duration - 0.28))
				lift.tween_property(visual, "position:y", visual.position.y, 0.14)
	var mesh := chain.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	mesh.surface_add_vertex(Vector3.UP * 1.8 + $Visual.position)
	for step in 9:
		var angle := step * 0.52
		mesh.surface_add_vertex(to_local(tip) + Vector3(cos(angle), 1.5, sin(angle)) * 0.85)
	mesh.surface_end()
	if hook_left == 0.0:
		chain.queue_free()
		hooked.clear()


func advance_simulation(delta: float) -> void:
	super.advance_simulation(delta)
	if not is_alive():
		return
	if flight_left > 0.0:
		flight_left -= delta
		if flight_left <= 0.0:
			_set_flight(false)
	bank_left -= delta
	if bank_left <= 0.0:
		banked = 0
	if hook_left > 0:
		_advance_hook(delta)
	if is_instance_valid(flock):
		flock.advance(delta)
	if calling and not incapacitated():
		call_left -= delta
		var skill: Resource = spells[4]
		while call_left <= 0.0:
			call_left += maxf(skill.interval, 0.05)
			for enemy in nearby(global_position, skill.radius_units):
				if feeding.has(enemy):
					_send_bird(enemy)
					enemy.receive_damage(self, skill.damage, skill.damage_type, {"ranged": true})


func _die() -> void:
	_clear_flock()
	remove_from_group("death_observers")
	super._die()


func _exit_tree() -> void:
	_clear_flock()
	super._exit_tree()


func _clear_flock() -> void:
	if is_instance_valid(flock):
		flock.finish()
	for label in marks.values():
		if is_instance_valid(label):
			label.queue_free()
	marks.clear()
