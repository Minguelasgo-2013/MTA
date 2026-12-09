extends RefCounted
# Modelos 3D procedurales: coches (carrocería extruida de un perfil) y personas articuladas.


static func mat(col: Color, rough: float = 0.7, metal: float = 0.0, emis: Color = Color.BLACK, ee: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ee > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = ee
	return m


static func box(size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.position = pos
	return mi


# Extruye un perfil lateral (u = longitud, y = altura) a lo ancho del coche
static func extrude(poly: PackedVector2Array, hw: float, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var n := poly.size()
	for i in n:
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % n]
		var e: Vector2 = p1 - p0
		var nv: Vector2 = Vector2(e.y, -e.x).normalized()
		var n3 := Vector3(0.0, nv.y, -nv.x)
		var a := Vector3(-hw, p0.y, -p0.x)
		var b := Vector3(hw, p0.y, -p0.x)
		var c := Vector3(hw, p1.y, -p1.x)
		var d := Vector3(-hw, p1.y, -p1.x)
		for v in [a, b, c, a, c, d]:
			st.set_normal(n3)
			st.add_vertex(v)
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		for s in [1.0, -1.0]:
			for q in 3:
				var p: Vector2 = poly[idx[k + q]]
				st.set_normal(Vector3(s, 0.0, 0.0))
				st.add_vertex(Vector3(hw * s, p.y, -p.x))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	return mi


static func make_car(kind: int, col: Color, police: bool = false, taxi: bool = false) -> Node3D:
	var root := Node3D.new()
	var body_col := col
	if police:
		body_col = Color(0.04, 0.05, 0.08)
	elif taxi:
		body_col = Color(0.95, 0.75, 0.05)
	var body_mat := mat(body_col, 0.28, 0.65)
	var glass_mat := mat(Color(0.03, 0.06, 0.1), 0.05, 0.9)
	var dark := mat(Color(0.02, 0.02, 0.025), 0.6, 0.2)
	var prof := PackedVector2Array()
	var cab := PackedVector2Array()
	var front_z := 2.16
	var rear_z := 2.1
	if kind == 1:
		prof = PackedVector2Array([Vector2(-2.1, 0.28), Vector2(2.15, 0.28), Vector2(2.32, 0.5), Vector2(2.25, 0.64), Vector2(1.4, 0.76), Vector2(0.7, 0.84), Vector2(-0.9, 0.86), Vector2(-1.8, 0.84), Vector2(-2.18, 0.7)])
		cab = PackedVector2Array([Vector2(-1.0, 0.86), Vector2(0.75, 0.86), Vector2(0.25, 1.24), Vector2(-0.65, 1.24)])
		front_z = 2.3
		rear_z = 2.14
	elif kind == 2:
		prof = PackedVector2Array([Vector2(-2.15, 0.38), Vector2(2.15, 0.38), Vector2(2.27, 0.62), Vector2(2.18, 0.9), Vector2(1.55, 1.04), Vector2(1.0, 1.08), Vector2(-2.05, 1.08), Vector2(-2.2, 0.95)])
		cab = PackedVector2Array([Vector2(-2.0, 1.08), Vector2(1.0, 1.08), Vector2(0.6, 1.72), Vector2(-1.9, 1.72)])
		front_z = 2.22
		rear_z = 2.16
	else:
		prof = PackedVector2Array([Vector2(-2.1, 0.32), Vector2(2.1, 0.32), Vector2(2.22, 0.56), Vector2(2.15, 0.78), Vector2(1.7, 0.88), Vector2(0.95, 0.98), Vector2(-1.05, 0.98), Vector2(-1.85, 0.93), Vector2(-2.17, 0.82)])
		cab = PackedVector2Array([Vector2(-1.2, 0.98), Vector2(0.98, 0.98), Vector2(0.5, 1.5), Vector2(-0.8, 1.5)])
	root.add_child(extrude(prof, 0.95, body_mat))
	root.add_child(extrude(cab, 0.88, glass_mat))
	var rt: Vector2 = cab[3]
	var rf: Vector2 = cab[2]
	var roof := PackedVector2Array([Vector2(rt.x - 0.05, rt.y - 0.03), Vector2(rf.x + 0.05, rf.y - 0.03), Vector2(rf.x + 0.05, rf.y + 0.04), Vector2(rt.x - 0.05, rt.y + 0.04)])
	root.add_child(extrude(roof, 0.86, body_mat))

	var head := mat(Color(1, 0.95, 0.8), 0.2, 0.0, Color(1, 0.95, 0.8), 2.5)
	var tail := mat(Color(0.8, 0.02, 0.02), 0.3, 0.0, Color(1, 0.05, 0.05), 2.0)
	for sx in [-1.0, 1.0]:
		root.add_child(box(Vector3(0.4, 0.13, 0.08), Vector3(0.62 * sx, 0.68, -front_z + 0.02), head))
		root.add_child(box(Vector3(0.4, 0.12, 0.08), Vector3(0.62 * sx, 0.74, rear_z - 0.02), tail))
	root.add_child(box(Vector3(1.5, 0.1, 0.08), Vector3(0, 0.44, -front_z + 0.02), dark))
	root.add_child(box(Vector3(1.6, 0.12, 0.08), Vector3(0, 0.42, rear_z), dark))

	var tire_mat := mat(Color(0.03, 0.03, 0.03), 0.9)
	var rim_mat := mat(Color(0.7, 0.72, 0.78), 0.25, 0.9)
	var wheels: Array = []
	var fronts: Array = []
	for wx in [-0.93, 0.93]:
		for wz in [-1.35, 1.32]:
			var pivot := Node3D.new()
			pivot.position = Vector3(wx, 0.36, wz)
			root.add_child(pivot)
			var spin := Node3D.new()
			pivot.add_child(spin)
			var tire := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.36
			cm.height = 0.28
			cm.radial_segments = 18
			tire.mesh = cm
			tire.material_override = tire_mat
			tire.rotation_degrees = Vector3(0, 0, 90)
			spin.add_child(tire)
			var rim := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.22
			rm.bottom_radius = 0.22
			rm.height = 0.3
			rm.radial_segments = 10
			rim.mesh = rm
			rim.material_override = rim_mat
			tire.add_child(rim)
			wheels.append(spin)
			if wz < 0.0:
				fronts.append(pivot)
	root.set_meta("wheels", wheels)
	root.set_meta("fronts", fronts)

	var flash: Array = []
	if police:
		var white := mat(Color(0.92, 0.92, 0.95), 0.4, 0.3)
		for sx in [-1.0, 1.0]:
			root.add_child(box(Vector3(0.03, 0.42, 1.5), Vector3(0.955 * sx, 0.66, 0.1), white))
		root.add_child(box(Vector3(0.9, 0.1, 0.28), Vector3(0, 1.55, -0.1), dark))
		var red := mat(Color(0.8, 0, 0), 0.3, 0.0, Color(1, 0, 0), 5.0)
		var blue := mat(Color(0, 0.1, 0.9), 0.3, 0.0, Color(0, 0.2, 1), 0.2)
		root.add_child(box(Vector3(0.42, 0.13, 0.24), Vector3(-0.26, 1.62, -0.1), red))
		root.add_child(box(Vector3(0.42, 0.13, 0.24), Vector3(0.26, 1.62, -0.1), blue))
		flash = [red, blue]
	elif taxi:
		var sign_mat := mat(Color(1, 1, 0.8), 0.3, 0.0, Color(1, 0.95, 0.6), 2.0)
		root.add_child(box(Vector3(0.5, 0.18, 0.22), Vector3(0, rf.y + 0.15, -0.1), sign_mat))
	root.set_meta("flash", flash)
	return root


static func capsule(r: float, h: float, material: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = material
	mi.position = pos
	return mi


static func ball(r: float, material: Material, pos: Vector3, sy: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = material
	mi.position = pos
	mi.scale = Vector3(1, sy, 1)
	return mi


static func make_person(shirt: Color, pants: Color, skin: Color, hair: Color, gun: bool = false) -> Node3D:
	var root := Node3D.new()
	var ms := mat(shirt, 0.8)
	var mp := mat(pants, 0.85)
	var mk := mat(skin, 0.6)
	var mh := mat(hair, 0.9)
	var shoe := mat(Color(0.08, 0.08, 0.09), 0.7)
	root.add_child(capsule(0.2, 0.72, ms, Vector3(0, 1.17, 0)))
	root.add_child(ball(0.14, mk, Vector3(0, 1.62, 0)))
	root.add_child(ball(0.15, mh, Vector3(0, 1.68, 0.02), 0.65))
	var legs: Array = []
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(0.1 * sx, 0.88, 0)
		root.add_child(pv)
		pv.add_child(capsule(0.085, 0.9, mp, Vector3(0, -0.4, 0)))
		pv.add_child(ball(0.09, shoe, Vector3(0, -0.86, -0.04), 0.7))
		legs.append(pv)
	var arms: Array = []
	var gun_node: Node3D = null
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(0.28 * sx, 1.43, 0)
		root.add_child(pv)
		pv.add_child(capsule(0.062, 0.64, ms, Vector3(0, -0.26, 0)))
		pv.add_child(ball(0.06, mk, Vector3(0, -0.58, 0)))
		arms.append(pv)
		if gun and sx > 0.0:
			gun_node = box(Vector3(0.06, 0.12, 0.26), Vector3(0, -0.6, -0.08), mat(Color(0.1, 0.1, 0.12), 0.4, 0.6))
			pv.add_child(gun_node)
	root.set_meta("legs", legs)
	root.set_meta("arms", arms)
	root.set_meta("gun", gun_node)
	return root


static func animate_person(root: Node3D, phase: float, amp: float, aim: bool) -> void:
	var legs: Array = root.get_meta("legs")
	var arms: Array = root.get_meta("arms")
	legs[0].rotation.x = sin(phase) * amp
	legs[1].rotation.x = -sin(phase) * amp
	arms[0].rotation.x = -sin(phase) * amp * 0.8
	arms[1].rotation.x = sin(phase) * amp * 0.8
	if aim:
		arms[1].rotation.x = -1.45
