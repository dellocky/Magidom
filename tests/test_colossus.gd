extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var mech := preload("res://units/warlock/abyssalColossus/abyssal_colossus_unit.tscn").instantiate()
	var foe := preload("res://units/elementalist/hawkRider/hawk_rider_unit.tscn").instantiate()
	foe.team = 1
	var arena := Node3D.new()
	root.add_child(arena)
	arena.add_child(mech)
	arena.add_child(foe)
	foe.position.x = 3.0
	var targets: Array[Node3D] = []
	for offset in [Vector3(4, 0, 4), Vector3(4, 0, -4), Vector3(-3, 0, 0),
			Vector3(2, 0, 5), Vector3(10, 0, 0), Vector3(2, 0, 1)]:
		var other := preload("res://units/elementalist/hawkRider/hawk_rider_unit.tscn").instantiate()
		other.team = 0 if targets.size() == 5 else 1
		other.position = offset
		arena.add_child(other)
		targets.append(other)
	assert(mech.issue_attack(foe))
	mech.advance_simulation(0.21)
	assert(targets[0].health == targets[0].stats.max_health)
	mech.advance_simulation(0.06)
	assert(targets[0].health == targets[0].stats.max_health - mech.bolt.damage)
	assert(foe.health == foe.stats.max_health)
	mech.advance_simulation(0.06)
	assert(foe.health == foe.stats.max_health - mech.bolt.damage)
	assert(targets[1].health == targets[1].stats.max_health)
	mech.advance_simulation(0.8)
	for i in targets.size():
		assert(targets[i].health == targets[i].stats.max_health - (mech.bolt.damage if i < 2 else 0.0))
	assert(mech.release_count == 1)
	assert(mech.cast_spell(0, mech.position))
	assert(foe.get_move_slow_fraction() > 0.4)
	assert(mech.player.has_animation("emerge"))
	check_chassis(mech)
	print("Colossus passed")
	quit()


func check_chassis(mech: Node3D) -> void:
	var body := mech.find_child("Costume", true, false) as MeshInstance3D
	assert(body.material_override is ShaderMaterial)
	var rig := body.get_node(body.skeleton) as Skeleton3D
	for side in [0, 2]:
		for arm in 3:
			var parent := rig.find_bone("Spine01")
			for segment in 6:
				var bone := rig.find_bone("Frond%d_%d_%d" % [side, arm, segment])
				assert(bone >= 0 and rig.get_bone_parent(bone) == parent)
				parent = bone
	var hand := rig.find_bone("R_Hand")
	var elbow := rig.find_bone("R_Forearm")
	var socket := rig.get_bone_global_rest(hand).origin
	var axis := (socket - rig.get_bone_global_rest(elbow).origin).normalized()
	var arm := mech.find_child("RightArm", true, false) as MeshInstance3D
	var tip := socket
	for point: Vector3 in arm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if axis.dot(point - tip) > 0.0:
			tip = point
	assert(socket.distance_to(tip) > 1.45 and axis.cross(tip - socket).length() < 0.01)
	var local_tip := rig.get_bone_global_rest(elbow).affine_inverse() * tip
	var player: AnimationPlayer = mech.player
	player.play("attack", 0.0)
	player.seek(mech.bolt.release_time, true)
	var contact := rig.get_bone_global_pose(elbow) * local_tip
	assert(contact.z < -3.4 and absf(contact.x) < 0.15)
	for fraction in [-1.0, -0.5, 0.5, 1.0]:
		player.seek(mech.bolt.release_time + fraction * mech.bolt.duration * 0.5, true)
		var edge := rig.get_bone_global_pose(elbow) * local_tip
		var angle := rad_to_deg(atan2(edge.x, -edge.z))
		assert(absf(angle + fraction * mech.bolt.cone_degrees * 0.5) < 4.0)
	for clip in player.get_animation_list():
		player.play(clip, 0.0)
		for frame in 41:
			player.seek(player.current_animation_length * frame / 40.0, true)
			var point := rig.get_bone_global_pose(elbow) * local_tip
			assert(point.y > 0.0, clip + " blade clears the floor")
			if clip == "attack":
				assert(point.z >= contact.z - 0.04)
