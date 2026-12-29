extends "res://scripts/rts/rts_unit.gd"
## A leashed imp. It fights on its own with a claw auto-attack, reports how far
## it actually moved each physics step so its handler can be dragged, and may
## never stray further than LEASH_RANGE_UNITS from that handler.
##
## Its clips live in imp_animations.tres: the auto-attack alternates between the
## two claw slashes in imp.glb, and state changes drive them through _play_slot(),
## with all animation calls null-safe.

## Used only when detached from a handler that has stats of its own.
const DEFAULT_LEASH_RANGE_UNITS: float = 300.0
## How often an idle imp looks for a new victim.
const AUTO_ACQUIRE_INTERVAL: float = 0.3
## An idle imp notices enemies a little beyond its claw reach.
const AUTO_ACQUIRE_RANGE_UNITS: float = 180.0
const SEPARATION_METRES: float = 1.6
const BUFF_RING_RADIUS: float = 1.0
## The baked walk is paced for a slower gait than the imp actually travels.
const MOVE_ANIMATION_SPEED: float = 3.0

## Set by the handler before this imp enters the tree.
var handler: Node3D = null
## Horizontal world velocity (m/s) from the last physics step; the handler reads it.
var frame_velocity := Vector3.ZERO
var buff_remaining: float = 0.0
var emblem_imp := false
var overseer_speed := 1.0
var normal_range := 0.0
var buff_move_multiplier: float = 1.0
var buff_attack_multiplier: float = 1.0

var _previous_position := Vector3.ZERO
var _acquire_timer: float = 0.0
var _buff_ring: MeshInstance3D
var _skeleton: Skeleton3D
var _neck_bone: int = -1


func _ready() -> void:
	add_to_group("rts_units")
	stats = stats.duplicate() as Stats
	bolt = bolt.duplicate() as Ability
	normal_range = bolt.range_units
	var pick := get_node_or_null("PickBody") as CollisionObject3D
	if pick != null:
		_pick_layer_original = pick.collision_layer
	health = stats.max_health
	mana = stats.max_mana
	player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var team_color := Color(0.18, 0.72, 1.0) if team == 0 else Color(1.0, 0.28, 0.24)
	FX.ring(self, team_color, 1.0).position.y = 0.045
	_selection_ring = FX.ring(self, Color(0.4, 1.0, 0.55), SELECTION_RING_RADIUS * 0.6)
	_selection_ring.position.y = 0.06
	_selection_ring.visible = selected
	_skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	if is_instance_valid(_skeleton):
		_neck_bone = _find_bone("neck")
	_previous_position = global_position
	_acquire_timer = randf() * AUTO_ACQUIRE_INTERVAL
	_play_slot(&"idle")


# ------------------------------------------------------------ leash utilities

## World position of the neck, where the handler's leash is tied.
func leash_anchor_global() -> Vector3:
	if is_instance_valid(_skeleton):
		if _neck_bone < 0:
			_neck_bone = _find_bone("neck")
		if _neck_bone >= 0:
			return _skeleton.global_transform * _skeleton.get_bone_global_pose(_neck_bone).origin
	return global_position + Vector3.UP * 0.55


func _find_bone(fragment: String) -> int:
	if not is_instance_valid(_skeleton):
		return -1
	for index in _skeleton.get_bone_count():
		if String(_skeleton.get_bone_name(index)).to_lower().contains(fragment):
			return index
	return -1


## The handler owns the tether length (set on imp_handler_stats.tres); the
## imp's own stats are only a fallback if it is somehow detached.
func leash_range_metres() -> float:
	var units := float(stats.leash_range_units)
	if is_instance_valid(handler) and handler.has_method("leash_range_units"):
		units = handler.leash_range_units()
	elif units <= 0.0:
		units = DEFAULT_LEASH_RANGE_UNITS
	return Units.to_metres(units)


func _clamp_to_leash() -> void:
	if not is_instance_valid(handler) or not handler.is_alive():
		return
	var offset := global_position - handler.global_position
	offset.y = 0.0
	var limit := leash_range_metres()
	if offset.length_squared() <= limit * limit:
		return
	var direction := offset.normalized()
	global_position = resolve_motion(handler.global_position + direction * limit)


# ----------------------------------------------------------------- power-ups

## Called by the handler: temporary move/attack speed buff.
func apply_handler_buff(move_bonus: float, attack_bonus: float, duration: float) -> void:
	if not is_alive() or duration <= 0.0:
		return
	buff_move_multiplier = 1.0 + move_bonus
	buff_attack_multiplier = 1.0 + attack_bonus
	buff_remaining = maxf(buff_remaining, duration)
	if not is_instance_valid(_buff_ring):
		_buff_ring = FX.ring(self, Color(0.85, 0.35, 1.0), BUFF_RING_RADIUS)
		_buff_ring.position.y = 0.08


func get_attack_speed_multiplier() -> float:
	return maxf(buff_attack_multiplier, 0.01)


func get_effective_move_speed() -> float:
	return super.get_effective_move_speed() * buff_move_multiplier * overseer_speed


func set_overseer(skill: Resource) -> void:
	overseer_speed = 1.0 + skill.move_speed_bonus_fraction if skill else 1.0
	bolt.range_units = normal_range + (skill.attack_reach_bonus_units if skill else 0.0)


func _tick_buff(delta: float) -> void:
	if buff_remaining <= 0.0:
		return
	buff_remaining = maxf(0.0, buff_remaining - delta)
	if buff_remaining > 0.0:
		return
	buff_move_multiplier = 1.0
	buff_attack_multiplier = 1.0
	if is_instance_valid(_buff_ring):
		_buff_ring.queue_free()
	_buff_ring = null


# ------------------------------------------------------------------ simulation

func _physics_process(delta: float) -> void:
	advance_simulation(delta)


func advance_simulation(delta: float) -> void:
	if not is_alive() or delta <= 0.0:
		frame_velocity = Vector3.ZERO
		return
	var before := global_position
	bolt_cooldown_remaining = maxf(0.0, bolt_cooldown_remaining - delta)
	_tick_buff(delta)
	_tick_frenzy(delta)
	_tick_effects(delta)
	if incapacitated() or not is_alive():
		frame_velocity = Vector3.ZERO
		return
	match state:
		State.IDLE:
			_acquire_timer -= delta
			if _acquire_timer <= 0.0:
				_acquire_timer = AUTO_ACQUIRE_INTERVAL
				_try_auto_acquire()
		State.MOVING:
			var engaged := false
			if attack_move_active:
				var target := _nearest_enemy(maxf(auto_attack_range_units(), AUTO_ACQUIRE_RANGE_UNITS))
				if target != null:
					attack_target = target
					_set_state(State.CHASING)
					engaged = true
			if not engaged and _move_toward(destination, delta):
				attack_move_active = false
				_set_state(State.IDLE)
		State.CHASING:
			if bolt == null or not can_target(attack_target):
				attack_target = null
				_resume_after_combat()
			elif _horizontal_distance(global_position, attack_target.global_position) <= Units.to_metres(bolt.range_units):
				if can_cast_bolt():
					mana -= bolt.mana_cost
					bolt_cooldown_remaining = bolt.cooldown / get_attack_speed_multiplier()
					_face(attack_target.global_position, 1.0)
					_set_state(State.BOLT)
			else:
				_move_toward(attack_target.global_position, delta)
	if is_instance_valid(player):
		var animation_delta := _movement_animation_delta(delta)
		if state in [State.MOVING, State.CHASING]:
			animation_delta *= MOVE_ANIMATION_SPEED
		elif state == State.BOLT:
			animation_delta *= get_attack_speed_multiplier()
		player.advance(animation_delta)
	if state == State.BOLT:
		_advance_claw(delta)
	# Report intended locomotion before the leash correction. If the correction
	# were included, a clamped imp would feed its snap-back into the handler's
	# drag and make the pack lock up.
	frame_velocity = (global_position - before) / delta
	frame_velocity.y = 0.0
	_clamp_to_leash()


func _tick_frenzy(delta: float) -> void:
	if frenzy_remaining <= 0.0:
		return
	frenzy_remaining = maxf(0.0, frenzy_remaining - delta)
	if frenzy_drain_fraction > 0.0:
		_drain_health(stats.max_health * frenzy_drain_fraction * delta)
	if frenzy_remaining <= 0.0:
		frenzy_move_bonus = 0.0
		frenzy_drain_fraction = 0.0


func _try_auto_acquire() -> void:
	if bolt == null:
		return
	var target := _nearest_enemy(maxf(bolt.range_units, AUTO_ACQUIRE_RANGE_UNITS))
	if target != null:
		attack_target = target
		_set_state(State.CHASING)


func _nearest_enemy(max_units: float) -> Node3D:
	var best: Node3D
	var best_distance := max_units
	for other: Node3D in get_tree().get_nodes_in_group("rts_units"):
		if not can_target(other):
			continue
		var d := Units.to_units(_horizontal_distance(global_position, other.global_position))
		if d <= best_distance:
			best_distance = d
			best = other
	return best


func _advance_claw(delta: float) -> void:
	if bolt == null:
		_set_state(State.IDLE)
		return
	cast_elapsed += delta * get_attack_speed_multiplier()
	if not _released and cast_elapsed >= bolt.release_time:
		_release_claw()
	# The new claw clips are longer than the old baked one: let a swing play out
	# rather than cutting it short at the ability's legacy duration.
	if cast_elapsed >= maxf(_claw_duration(), 0.05):
		if can_target(attack_target):
			_set_state(State.CHASING)
		else:
			attack_target = null
			_resume_after_combat()


## How long the current swing should last. Uses the playing clip's length when
## that clip really belongs to the auto-attack category; otherwise stays with
## the ability's configured duration.
func _claw_duration() -> float:
	var duration := bolt.duration
	if not is_instance_valid(player) or player.current_animation == &"":
		return duration
	var clip := player.current_animation
	if animations != null:
		var choice := animations.choice_for(&"auto_attack")
		if choice != null and choice.is_configured() \
				and clip != choice.animation and clip != choice.alternate_animation:
			return duration
	return maxf(duration, player.current_animation_length)


func _release_claw() -> void:
	_released = true
	release_count += 1
	if can_target(attack_target):
		attack_target.receive_damage(self, bolt.damage, bolt.damage_type,
			{"canDamageBuildings": bolt.canDamageBuildings, "attack": true})
	bolt_released.emit()


## Smaller separation radius than the Hawk Rider baseline: imps are little.
func _move_toward(point: Vector3, delta: float) -> bool:
	point = Units.clamp_to_arena(point)
	var offset := point - global_position
	offset.y = 0.0
	if offset.length() < 0.12:
		return true
	var direction := offset.normalized()
	var avoidance := Vector3.ZERO
	for other: Node3D in get_tree().get_nodes_in_group("rts_units"):
		if other == self or not is_instance_valid(other):
			continue
		var away := global_position - other.global_position
		away.y = 0.0
		var separation := away.length()
		if separation > 0.001 and separation < SEPARATION_METRES:
			avoidance += away / separation * (1.0 - separation / SEPARATION_METRES)
	var travel := (direction + avoidance * 0.8).normalized()
	var speed := Units.to_metres(get_effective_move_speed())
	global_position = resolve_motion(
		global_position + travel * minf(speed * delta, offset.length()))
	_face(global_position + travel, minf(delta * 10.0, 1.0))
	return false


# --------------------------------------------------------------- state / fx

## Imps can be retargeted mid-swing; claws are cheap.
func accepts_orders() -> bool:
	return is_alive() and not incapacitated()


func issue_attack(target: Node3D) -> bool:
	if not accepts_orders() or not can_target(target):
		return false
	if bolt == null or mana < bolt.mana_cost:
		return false
	attack_move_active = false
	attack_target = target
	_set_state(State.CHASING)
	return true


func _set_state(next: State) -> void:
	state = next
	cast_elapsed = 0.0
	_released = false
	match next:
		State.IDLE:
			_acquire_timer = AUTO_ACQUIRE_INTERVAL
			_play_slot(&"idle")
		State.MOVING, State.CHASING:
			_play_slot(&"move")
		State.BOLT:
			_play_slot(&"auto_attack", bolt.animation if bolt != null else &"")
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
