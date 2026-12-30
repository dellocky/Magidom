extends MeshInstance3D
## A victim owns the wraps, so spread stuns survive the Watcher's death.
const SIDES := 12
const SKIN = preload("res://units/warlock/watcher/binding.gdshader")
var kind: StringName
var remaining: float
var center_height: float


func bind(victim: Node3D, status: StringName, duration: float) -> void:
	kind = status
	remaining = duration
	var root := kind == &"root"
	name = "PitTendrils" if root else "TongueCoil"
	var pick := victim.get_node("PickBody/CollisionShape3D") as CollisionShape3D
	var center: float = pick.position.y + pick.get_parent().position.y
	var radius: float = pick.shape.radius * 0.68 if pick.shape is SphereShape3D or pick.shape is CapsuleShape3D else center * 0.6
	# The selection sphere includes empty space around small units.
	if victim.unit_name == "Martyr":
		center = 0.52
		radius = 0.225
	elif victim.unit_name == "Abyssal Colossus":
		radius = 2.12
	elif victim.unit_name == "Lancer":
		radius = 1.54
	center_height = maxf(0.3, center)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for arm in (4 if root else 1):
		var points := PackedVector3Array()
		var widths := PackedFloat32Array()
		var steps := 22 if root else 72
		for k in steps + 1:
			var t := float(k) / steps
			var angle := arm * PI * 0.5 + t * 2.12 if root else t * TAU * 2.25
			var reach := radius * (1.51 - 0.88 * t + 0.12 * sin(PI * 2.0 * t)) if root else radius * (0.91 + 0.06 * sin(3.0 * angle))
			var y := center_height * (t * (0.97 + 0.16 * sin(arm * 7.0)) - 0.1) if root else center_height * (0.62 + 0.82 * t)
			points.append(Vector3(cos(angle) * reach, y, sin(angle) * reach))
			widths.append(radius * (0.225 if root else 0.165) * (1.0 - 0.97 * pow(t, 3.0 if root else 9.0)))
		_tube(st, points, widths, arm * (steps + 1) * SIDES)
	mesh = st.commit()
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	skin.set_shader_parameter("pit", root)
	material_override = skin
	victim.add_child(self)
	scale = Vector3(1, 0.02, 1) if root else Vector3.ONE * 0.1
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tube(st: SurfaceTool, path: PackedVector3Array, radii: PackedFloat32Array, base: int) -> void:
	var across := Vector3.RIGHT
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		across = across.slide(axis).normalized()
		var around := axis.cross(across)
		for j in SIDES:
			var angle := TAU * j / SIDES
			var normal := across * cos(angle) + around * sin(angle)
			st.set_normal(normal)
			st.set_uv(Vector2(float(i) / (path.size() - 1), normal.y))
			st.add_vertex(path[i] + normal * radii[i])
			if i > 0:
				var a := base + (i - 1) * SIDES + j
				var b := base + (i - 1) * SIDES + (j + 1) % SIDES
				for index in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
					st.add_index(index)


func _process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0 or not get_parent().is_alive() or not get_parent().status_time.has(kind):
		queue_free()
