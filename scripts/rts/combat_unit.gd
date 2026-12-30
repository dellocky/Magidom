extends "res://scripts/rts/rts_unit.gd"

@export var ranged_attack := false
var spell_animation := 0.0


static func energy_strand(parent: Node3D, color: Color, width: float) -> MeshInstance3D:
	const Energy = preload("res://effects/unit_energy.gd")
	var line := Energy.beam_mesh(width * 5.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = Energy.BEAM
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("tapered", false)
	line.material_override = mat
	parent.add_child(line)
	line.top_level = true
	return line


static func strand(parent: Node3D, color: Color, width: float) -> MeshInstance3D:
	var line := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, 1)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	line.mesh = mesh
	parent.add_child(line)
	line.top_level = true
	return line


static func stretch(line: Node3D, start: Vector3, finish: Vector3) -> void:
	var offset := finish - start
	line.visible = offset.length_squared() > 0.0001
	if line.visible:
		line.global_position = (start + finish) * 0.5
		line.look_at(finish, Vector3.RIGHT if absf(offset.normalized().y) > 0.99 else Vector3.UP)
		line.scale.z = offset.length()


func _ready() -> void:
	add_to_group("rts_units")
	stats = stats.duplicate() as Stats
	bolt = bolt.duplicate() as Ability
	health = stats.max_health
	mana = stats.max_mana
	_pick_layer_original = $PickBody.collision_layer
	player = $Visual.find_child("AnimationPlayer", true, false)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for slot in [&"idle", &"move"]:
		player.get_animation(_slot_peek(slot)).loop_mode = Animation.LOOP_LINEAR
	var color := Color(0.18, 0.72, 1.0) if team == 0 else Color(1.0, 0.28, 0.24)
	FX.ring(self, color, 1.45).position.y = 0.045
	_selection_ring = FX.ring(self, Color(0.4, 1, 0.55), SELECTION_RING_RADIUS)
	_selection_ring.position.y = 0.06
	_selection_ring.visible = selected
	_set_state(State.IDLE)


func _set_state(next: State) -> void:
	state = next
	cast_elapsed = 0.0
	_released = false
	spell_animation = 0.0
	match next:
		State.IDLE: _play_slot(&"idle")
		State.MOVING, State.CHASING: _play_slot(&"move")
		State.BOLT: _play_slot(&"auto_attack", bolt.animation)
		State.DEAD: _play(&"death")


func issue_attack(target: Node3D) -> bool:
	if not accepts_orders() or not can_target(target):
		return false
	attack_move_active = false
	attack_target = target
	_set_state(State.CHASING)
	return true


func cast_spell(index: int, point: Vector3, target: Node3D = null, direction := Vector3.ZERO) -> bool:
	if not super.cast_spell(index, point, target, direction):
		return false
	_play_slot(StringName("spell%d" % (index + 1)), spells[index].animation)
	spell_animation = player.current_animation_length
	return true


func advance_simulation(delta: float) -> void:
	if not is_alive():
		player.advance(delta)
		return
	if spell_animation > 0.0 and not incapacitated():
		spell_animation -= delta
		if spell_animation <= 0.0:
			_play_slot(&"idle" if state == State.IDLE else &"move")
	super.advance_simulation(delta)


func _release_bolt() -> void:
	_released = true
	release_count += 1
	if can_target(attack_target):
		_hit(attack_target)
	bolt_released.emit()


func _hit(target: Node3D) -> float:
	return target.receive_damage(self, bolt.damage, bolt.damage_type, {"attack": true, "ranged": ranged_attack})


func nearby(point: Vector3, radius_units: float, enemies_only := true) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var radius := Units.to_metres(radius_units)
	for unit in get_tree().get_nodes_in_group("rts_units"):
		if unit.is_alive() and (not enemies_only or is_opponent(unit)) and _horizontal_distance(unit.global_position, point) <= radius:
			found.append(unit)
	return found
