extends "res://scripts/rts/rts_unit.gd"
## The Imp Handler: a support unit with no auto-attack. On spawn he brings three
## imps, each tied by a leash from his right hand to its neck.
##
## Movement model:
##  - The imps drag him along at their average velocity (so an imp pulling the
##    opposite way subtracts from the other two instead of adding).
##  - Any imp may roam up to LEASH_RANGE_UNITS from him; he may never move to a
##    spot that would put him further than that from a living imp. Blocked
##    orders leave him in MOVING, pushing in place, until the imps relent.
##

const ImpScene: PackedScene = preload("res://units/warlock/impHandler/imp_unit.tscn")
const LanternScene = preload("res://units/warlock/impHandler/lantern_unit.tscn")

const IMP_COUNT: int = 3
## Used when stats.leash_range_units is left at 0.
const DEFAULT_LEASH_RANGE_UNITS: float = 300.0
const IMP_SPAWN_RADIUS_M: float = 2.4
const LEASH_SEGMENTS: int = 10
const LEASH_RADIUS_M: float = 0.045
## Imps run at the default priority (0); the handler reads their velocities, so
## he must be processed after them.
const PHYSICS_PRIORITY: int = 100

var imps: Array[Node3D] = []
var overseeing := false
var whip_left := 0.0

var _leashes: Node3D
## One Array[MeshInstance3D] of rope segments per leash slot.
var _rope_parts: Array = []
var _leash_material: StandardMaterial3D
var _skeleton: Skeleton3D
var _hand_bone: int = -1
## Seconds left on a one-shot gesture before locomotion resumes.
var _spell_animation_remaining: float = 0.0


func _ready() -> void:
	add_to_group("rts_units")
	stats = stats.duplicate() as Stats
	var pick := get_node_or_null("PickBody") as CollisionObject3D
	if pick != null:
		_pick_layer_original = pick.collision_layer
	health = stats.max_health
	mana = stats.max_mana
	# The handler never attacks; he leads.
	bolt = null
	player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	process_physics_priority = PHYSICS_PRIORITY
	var team_color := Color(0.18, 0.72, 1.0) if team == 0 else Color(1.0, 0.28, 0.24)
	FX.ring(self, team_color, 1.8).position.y = 0.045
	_selection_ring = FX.ring(self, Color(0.4, 1.0, 0.55), SELECTION_RING_RADIUS)
	_selection_ring.position.y = 0.06
	_selection_ring.visible = selected
	_skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	if is_instance_valid(_skeleton):
		_hand_bone = _find_bone("righthand")
	_build_leashes()
	_spawn_imps()
	var session := get_node_or_null("/root/GameState")
	if session != null:
		session.upgrade_changed.connect(_research_changed)
		if has_upgrade(&"black_fiend_emblem"):
			_spawn_imps(true)
	_play(&"idle")


func _exit_tree() -> void:
	for imp in imps:
		if is_instance_valid(imp) and not imp.is_queued_for_deletion():
			imp.queue_free()
	imps.clear()
	super._exit_tree()


# -------------------------------------------------------------------- spawn

func _research_changed(side: int, upgrade: StringName, enabled: bool) -> void:
	if side != team or upgrade != &"black_fiend_emblem" or not is_alive():
		return
	if enabled:
		_spawn_imps(true)
	else:
		for imp in _living_imps():
			if imp.emblem_imp:
				imps.erase(imp)
				imp.remove_from_group("rts_units")
				imp.queue_free()
	_update_leashes()


func _spawn_imps(emblem := false) -> void:
	var host := get_parent()
	if host == null:
		return
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.001 else Vector3.FORWARD
	var side := forward.cross(Vector3.UP).normalized()
	for index in (2 if emblem else IMP_COUNT):
		var imp: Node3D = ImpScene.instantiate()
		var spread := lerpf(-0.55, 0.55, float(index) / float(maxi(IMP_COUNT - 1, 1)))
		if emblem:
			spread = -1.1 if index == 0 else 1.1
		imp.emblem_imp = emblem
		var offset := (forward * cos(spread) + side * sin(spread)) * IMP_SPAWN_RADIUS_M
		imp.set("team", team)
		imp.set("vision_system", vision_system)
		imp.set("handler", self)
		imp.name = "%sImp%d" % [name, index + 1 + (IMP_COUNT if emblem else 0)]
		imp.position = Units.clamp_to_arena(global_position + offset)
		imp.rotation.y = rotation.y
		host.add_child(imp)
		imp.set_overseer(spells[1] if overseeing else null)
		imps.append(imp)
		if is_instance_valid(vision_system) and vision_system.has_method("register_unit"):
			vision_system.register_unit(imp)


# -------------------------------------------------------------------- leash

func _build_leashes() -> void:
	_leashes = Node3D.new()
	_leashes.name = "Leashes"
	_leashes.top_level = true
	add_child(_leashes)
	_leash_material = StandardMaterial3D.new()
	_leash_material.albedo_color = Color(0.16, 0.09, 0.06)
	_leash_material.roughness = 0.95
	_leash_material.emission_enabled = true
	_leash_material.emission = Color(0.45, 0.10, 0.04)
	_leash_material.emission_energy_multiplier = 0.8


func _ensure_rope(index: int) -> Array:
	while _rope_parts.size() <= index:
		var parts: Array[MeshInstance3D] = []
		for i in LEASH_SEGMENTS:
			var segment := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = LEASH_RADIUS_M
			mesh.bottom_radius = LEASH_RADIUS_M
			mesh.height = 1.0
			mesh.radial_segments = 6
			mesh.rings = 1
			mesh.cap_top = false
			mesh.cap_bottom = false
			segment.mesh = mesh
			segment.material_override = _leash_material
			segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_leashes.add_child(segment)
			parts.append(segment)
		_rope_parts.append(parts)
	return _rope_parts[index]


func _update_leashes() -> void:
	if not is_instance_valid(_leashes):
		return
	var hand := _hand_anchor_global()
	var living := _living_imps()
	for index in living.size():
		var imp: Node3D = living[index]
		_place_rope(_ensure_rope(index), hand, imp.leash_anchor_global())
	for index in range(living.size(), _rope_parts.size()):
		for segment: MeshInstance3D in _rope_parts[index]:
			segment.visible = false


## Chain of short cylinders following a sagging line between the two anchors.
func _place_rope(parts: Array, hand: Vector3, neck: Vector3) -> void:
	var count := parts.size()
	if count <= 0:
		return
	var span := hand.distance_to(neck)
	# A deep sag used to bury the middle of a long leash in the floor, which
	# made it look like the rope vanished at range. Keep it shallow and above
	# the floor instead.
	var sag := minf(span * 0.10, 0.30)
	var floor_y := Units.FLOOR_Y + 0.04
	var previous := hand
	previous.y = maxf(previous.y, floor_y)
	for i in count:
		var t := float(i + 1) / float(count)
		var point := hand.lerp(neck, t)
		point.y -= sag * 4.0 * t * (1.0 - t)
		if overseeing and whip_left > 0.0:
			var wave: float = (spells[1].whip_interval - whip_left - 0.18) / 0.30
			point.y += sin(PI * t) * maxf(0, 1.0 - absf(t - wave) * 4.0) * 0.8
		point.y = maxf(point.y, floor_y)
		var segment: MeshInstance3D = parts[i]
		var offset := point - previous
		var length := offset.length()
		segment.visible = length > 0.001
		if segment.visible:
			var y := offset / length
			var reference := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
			var x := reference.cross(y).normalized()
			var z := x.cross(y)
			# Slight overlap hides the joints between straight segments.
			segment.global_transform = Transform3D(Basis(x, y, z), (previous + point) * 0.5)
			segment.scale = Vector3(1.0, length * 1.03, 1.0)
		previous = point


func _hand_anchor_global() -> Vector3:
	if is_instance_valid(_skeleton):
		if _hand_bone < 0:
			_hand_bone = _find_bone("righthand")
		if _hand_bone >= 0:
			return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand_bone).origin
	return global_position + Vector3.UP * 0.8


func _find_bone(fragment: String) -> int:
	if not is_instance_valid(_skeleton):
		return -1
	for index in _skeleton.get_bone_count():
		if String(_skeleton.get_bone_name(index)).to_lower().contains(fragment):
			return index
	return -1


func tribute_escorts() -> Array[Node3D]:
	return _living_imps()


func _living_imps() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for imp in imps:
		if is_instance_valid(imp) and imp.is_alive():
			out.append(imp)
	return out


func _prune_imps() -> void:
	var kept: Array[Node3D] = []
	for imp in imps:
		if is_instance_valid(imp):
			kept.append(imp)
	imps = kept


# ------------------------------------------------------------------- movement

func advance_simulation(delta: float) -> void:
	if not is_alive() or delta <= 0.0:
		return
	melter_cooldown_remaining = maxf(0.0, melter_cooldown_remaining - delta)
	_tick_frenzy(delta)
	_tick_effects(delta)
	if incapacitated() or not is_alive():
		return
	_prune_imps()
	if overseeing:
		whip_left -= delta
		for imp in _living_imps():
			imp._drain_health(imp.stats.max_health * spells[1].imp_drain_per_second * delta)
		if whip_left <= 0 and _spell_animation_remaining <= 0 and not _living_imps().is_empty():
			whip_left = spells[1].whip_interval
			_play_spell_animation(&"spell2")
			_leash_material.emission_energy_multiplier = 3.0
			create_tween().tween_property(_leash_material, "emission_energy_multiplier", 0.8, 0.35)
	# Imps have already run this physics step (see PHYSICS_PRIORITY).
	var drag := _imp_average_velocity()
	if state == State.MOVING:
		if _handler_move_toward(destination, delta):
			attack_move_active = false
			_set_state(State.IDLE)
	elif state in [State.CHASING, State.BOLT, State.CHANNEL]:
		# No auto-attack and no ground channel; quietly return to leading.
		attack_move_active = false
		_set_state(State.IDLE)
	if drag.length_squared() > 1e-6:
		_apply_drag(drag * delta)
		if state == State.IDLE:
			_face(global_position + drag, minf(delta * 5.0, 1.0))
	if is_instance_valid(player):
		player.advance(delta)
		if _spell_animation_remaining > 0.0:
			_spell_animation_remaining = maxf(0.0, _spell_animation_remaining - delta)
			if _spell_animation_remaining <= 0.0:
				_play_slot(&"move" if state == State.MOVING else &"idle")
	_update_leashes()


func _tick_frenzy(delta: float) -> void:
	if frenzy_remaining <= 0.0:
		return
	frenzy_remaining = maxf(0.0, frenzy_remaining - delta)
	if frenzy_drain_fraction > 0.0:
		_drain_health(stats.max_health * frenzy_drain_fraction * delta)
	if frenzy_remaining <= 0.0:
		frenzy_move_bonus = 0.0
		frenzy_drain_fraction = 0.0


func _imp_average_velocity() -> Vector3:
	var living := _living_imps()
	if living.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for imp in living:
		sum += imp.frame_velocity
	return sum / float(living.size())


## The imps pull him directly. Their own leash clamps tow any imp that falls
## behind, so the pack stays within range even when the tether would block the
## handler's own ordered movement.
func _apply_drag(motion: Vector3) -> void:
	motion.y = 0.0
	if motion.length_squared() < 1e-10:
		return
	global_position = resolve_motion(global_position + motion)


## The handler's own speed; drag is applied separately at the imps' speed.
func _handler_move_toward(point: Vector3, delta: float) -> bool:
	point = Units.clamp_to_arena(point)
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.12:
		return true
	var direction := offset.normalized()
	_face(global_position + direction, minf(delta * 10.0, 1.0))
	var travel := direction * minf(Units.to_metres(get_effective_move_speed()) * delta, offset.length())
	_try_translate(travel)
	# Blocked by a taut leash: stay in MOVING and keep pushing.
	return false


func _try_translate(travel: Vector3) -> bool:
	travel.y = 0.0
	if travel.length_squared() < 1e-10:
		return false
	var candidate := Units.clamp_to_arena(global_position + travel)
	if not _leash_allows(candidate):
		return false
	global_position = resolve_motion(candidate)
	return true


## Leash length in game units, configured on this unit's stats resource.
func leash_range_units() -> float:
	var configured := float(stats.leash_range_units)
	var distance := configured if configured > 0.0 else DEFAULT_LEASH_RANGE_UNITS
	return distance + (spells[1].tether_bonus_units if overseeing else 0.0)


func leash_range_metres() -> float:
	return Units.to_metres(leash_range_units())


## True when every living imp is within one leash length of `point`.
func _leash_allows(point: Vector3) -> bool:
	var limit := leash_range_metres()
	for imp in _living_imps():
		if _horizontal_distance(point, imp.global_position) > limit + 0.001:
			return false
	return true


# ------------------------------------------------------------------ abilities

func issue_attack(target: Node3D) -> bool:
	if not accepts_orders() or not can_target(target):
		return false
	var accepted := false
	for imp in _living_imps():
		if imp.issue_attack(target):
			accepted = true
	return accepted


func spell_active(index: int) -> bool:
	return index == 1 and overseeing


func _perform_spell(index: int, point: Vector3, _target: Node3D, _direction: Vector3) -> bool:
	if index == 1:
		overseeing = not overseeing
		whip_left = 0.0
		for imp in _living_imps():
			imp.set_overseer(spells[1] if overseeing else null)
		return true
	if index != 2:
		return false
	var lantern := LanternScene.instantiate()
	lantern.team = team
	lantern.vision_system = vision_system
	lantern.position = point
	get_parent().add_child(lantern)
	lantern.launch(_hand_anchor_global(), spells[2])
	if is_instance_valid(vision_system):
		vision_system.register_unit(lantern)
	_play_spell_animation(&"spell3")
	return true

func can_cast_melter() -> bool:
	if not super.can_cast_melter():
		return false
	return health > stats.max_health * melter.health_cost_fraction


## "Blood Pact": pay health, then buff every imp still on the leash.
func issue_cast_melter(_point: Vector3) -> bool:
	if not can_cast_melter():
		return false
	var cost := stats.max_health * melter.health_cost_fraction
	melter_cooldown_remaining = melter.cooldown
	mana -= melter.mana_cost
	_drain_health(cost)
	if not is_alive():
		return true
	for imp in _living_imps():
		imp.apply_handler_buff(melter.move_speed_bonus_fraction,
			melter.attack_speed_bonus_fraction, melter.buff_duration)
	_cast_burst_fx()
	_play_spell_animation()
	melter_strike_count += 1
	return true


func _play_spell_animation(slot := &"spell1") -> void:
	if not is_instance_valid(player):
		return
	var clip := _slot_clip(slot, melter.animation if slot == &"spell1" else &"")
	if clip == &"" or not player.has_animation(clip):
		return
	_play(clip)
	_spell_animation_remaining = maxf(player.current_animation_length, 0.05)


func _cast_burst_fx() -> void:
	if not effects_enabled or get_parent() == null:
		return
	var ring := FX.ring(get_parent(), Color(0.85, 0.35, 1.0), 2.4)
	ring.position = global_position + Vector3.UP * 0.06
	var fade := func(value: float) -> void:
		if is_instance_valid(ring):
			(ring.material_override as ShaderMaterial).set_shader_parameter("fade", value)
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 2.6, 0.45)
	tween.parallel().tween_method(fade, 1.0, 0.0, 0.45)
	tween.tween_callback(ring.queue_free)


# ---------------------------------------------------------------------- state

func _set_state(next: State) -> void:
	state = next
	cast_elapsed = 0.0
	_released = false
	match next:
		State.IDLE:
			_play_slot(&"idle")
		State.MOVING:
			_play_slot(&"move")
		State.DEAD:
			if is_instance_valid(player):
				player.stop()


func _play(clip: StringName) -> void:
	if not is_instance_valid(player):
		return
	if clip == &"" or not player.has_animation(clip):
		return
	player.play(clip, 0.12 if clip in [&"idle", &"move"] else 0.0)
	player.advance(0.0)
	_flap_phase = 0.0


func _die() -> void:
	for imp in imps:
		if is_instance_valid(imp):
			imp.queue_free()
	imps.clear()
	if is_instance_valid(_leashes):
		_leashes.queue_free()
		_leashes = null
	_rope_parts.clear()
	super._die()
