extends RefCounted
# Generador de la ciudad: calles, aceras, edificios con fachadas, farolas, árboles, colinas.

const Cfg = preload("res://cfg.gd")
const Models = preload("res://models.gd")


static func tex_from(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- TEXTURAS
static func facade(wall: Color, glass: Color, win: Vector2, sd: int, lit_p: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var S := 256
	var cell := 64
	var a := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var e := Image.create(S, S, false, Image.FORMAT_RGBA8)
	a.fill(wall)
	e.fill(Color(0, 0, 0, 1))
	for cy in 4:
		for cx in 4:
			var x0 := cx * cell
			var y0 := cy * cell
			var ww := int(cell * win.x)
			var wh := int(cell * win.y)
			var wx := x0 + (cell - ww) / 2
			var wy := y0 + int(cell * 0.14)
			a.fill_rect(Rect2i(wx - 2, wy - 2, ww + 4, wh + 4), wall.darkened(0.4))
			var lit := rng.randf() < lit_p
			var gc := glass
			if lit:
				gc = Color(0.95, 0.82, 0.5)
			a.fill_rect(Rect2i(wx, wy, ww, wh), gc)
			if lit:
				e.fill_rect(Rect2i(wx, wy, ww, wh), Color(1.0, 0.75, 0.38))
			else:
				a.fill_rect(Rect2i(wx, wy, ww, wh / 3), glass.lightened(0.3))
			a.fill_rect(Rect2i(wx + ww / 2 - 1, wy, 2, wh), wall.darkened(0.4))
			a.fill_rect(Rect2i(x0, y0 + cell - 6, cell, 6), wall.darkened(0.18))
	return [tex_from(a), tex_from(e)]


static func shopfront(sd: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var a := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	var e := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	a.fill(Color(0.13, 0.13, 0.15))
	e.fill(Color(0, 0, 0, 1))
	for k in 4:
		var x0 := k * 64
		var sc := Color.from_hsv(rng.randf(), 0.75, 0.95)
		a.fill_rect(Rect2i(x0 + 3, 3, 58, 12), sc)
		e.fill_rect(Rect2i(x0 + 3, 3, 58, 12), sc)
		var wc := Color(0.95, 0.85, 0.6)
		if rng.randf() < 0.3:
			wc = Color(0.5, 0.7, 0.9)
		a.fill_rect(Rect2i(x0 + 5, 20, 54, 40), wc)
		e.fill_rect(Rect2i(x0 + 5, 20, 54, 40), wc.darkened(0.35))
		a.fill_rect(Rect2i(x0 + 31, 20, 2, 40), Color(0.1, 0.1, 0.1))
	return [tex_from(a), tex_from(e)]


static func road_tex(lines: bool) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 128:
		for x in 128:
			var g := 0.17 + rng.randf() * 0.035
			img.set_pixel(x, y, Color(g, g, g * 1.04))
	if lines:
		for x in 64:
			for y in range(62, 66):
				img.set_pixel(x, y, Color(0.92, 0.75, 0.15))
		for x in 128:
			for y in range(4, 7):
				img.set_pixel(x, y, Color(0.85, 0.85, 0.85))
			for y in range(121, 124):
				img.set_pixel(x, y, Color(0.85, 0.85, 0.85))
	return tex_from(img)


static func zebra_tex() -> ImageTexture:
	var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.18, 0.18, 0.19))
	img.fill_rect(Rect2i(0, 0, 16, 32), Color(0.88, 0.88, 0.88))
	return tex_from(img)


static func tile_tex(base: Color, line: Color, vary: float, sd: int) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for y in 64:
		for x in 64:
			var v := rng.randf_range(-vary, vary)
			img.set_pixel(x, y, Color(base.r + v, base.g + v, base.b + v))
	for i in 64:
		img.set_pixel(i, 0, line)
		img.set_pixel(0, i, line)
	return tex_from(img)


static func tex_mat(tex: Texture2D, scale: Vector2, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(scale.x, scale.y, 1.0)
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


# ---------------------------------------------------------------- GEOMETRÍA
static func vtx(st: SurfaceTool, n: Vector3, u: float, v: float, pos: Vector3) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(u, v))
	st.add_vertex(pos)


static func wall_quad(st: SurfaceTool, c: Vector3, n: Vector3, hw: float, y0: float, y1: float, tu: float, tv: float, vtop: float, uoff: float) -> void:
	var r := Vector3.UP.cross(n)
	var a := c - r * hw + Vector3(0, y0, 0)
	var b := c - r * hw + Vector3(0, y1, 0)
	var cc := c + r * hw + Vector3(0, y1, 0)
	var d := c + r * hw + Vector3(0, y0, 0)
	var u0 := uoff / tu
	var u1 := (uoff + 2.0 * hw) / tu
	var v0 := (vtop - y0) / tv
	var v1 := (vtop - y1) / tv
	vtx(st, n, u0, v0, a)
	vtx(st, n, u0, v1, b)
	vtx(st, n, u1, v1, cc)
	vtx(st, n, u0, v0, a)
	vtx(st, n, u1, v1, cc)
	vtx(st, n, u1, v0, d)


static func cyl_walls(st: SurfaceTool, R: float, y0: float, y1: float, vtop: float, uo: float, tu: float = 14.4, tv: float = 14.4) -> void:
	var seg := 24
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var n0 := Vector3(cos(a0), 0, sin(a0))
		var n1 := Vector3(cos(a1), 0, sin(a1))
		var p0 := n0 * R
		var p1 := n1 * R
		var uL := (uo + (TAU - a1) * R) / tu
		var uR := (uo + (TAU - a0) * R) / tu
		var v0 := (vtop - y0) / tv
		var v1 := (vtop - y1) / tv
		vtx(st, n1, uL, v0, p1 + Vector3(0, y0, 0))
		vtx(st, n1, uL, v1, p1 + Vector3(0, y1, 0))
		vtx(st, n0, uR, v1, p0 + Vector3(0, y1, 0))
		vtx(st, n1, uL, v0, p1 + Vector3(0, y0, 0))
		vtx(st, n0, uR, v1, p0 + Vector3(0, y1, 0))
		vtx(st, n0, uR, v0, p0 + Vector3(0, y0, 0))


static func plane(root: Node3D, size: Vector2, pos: Vector3, mat: Material, rot_y: float = 0.0, shadow: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func multi(root: Node3D, mesh: Mesh, mat: Material, xfs: Array, colors: Array = []) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if colors.size() > 0:
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	root.add_child(mi)


# ---------------------------------------------------------------- EDIFICIOS
static func tier(root: Node3D, ctx: Dictionary, cx: float, cz: float, w: float, d: float, y0: float, floors: int, vi: int, cyl: bool, shop: bool, collide: bool, slab: bool) -> float:
	var rng: RandomNumberGenerator = ctx.rng
	var fm: Array = ctx.fm
	var base := 4.0 if shop else 0.0
	var h := base + floors * 3.6
	var hx := w * 0.5
	var hz := d * 0.5
	var uo := rng.randf_range(0.0, 14.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(fm[vi])
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.set_material(ctx.shop_mat)
	if cyl:
		var R := minf(hx, hz)
		cyl_walls(st, R, base, h, h, uo)
		if shop:
			cyl_walls(st2, R, 0.0, base, base, uo, 16.0, 4.0)
	else:
		for n in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var hw := hx if absf(n.z) > 0.5 else hz
			var c: Vector3 = Vector3(n.x * hx, 0.0, n.z * hz)
			wall_quad(st, c, n, hw, base, h, 14.4, 14.4, h, uo)
			if shop:
				wall_quad(st2, c, n, hw, 0.0, base, 16.0, 4.0, base, uo)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	if shop:
		st2.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(cx, y0, cz)
	root.add_child(mi)
	if slab:
		var sm := MeshInstance3D.new()
		if cyl:
			var cm := CylinderMesh.new()
			cm.top_radius = minf(hx, hz) + 0.3
			cm.bottom_radius = cm.top_radius
			cm.height = 0.5
			cm.radial_segments = 24
			sm.mesh = cm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(w + 0.5, 0.5, d + 0.5)
			sm.mesh = bm
		sm.material_override = ctx.roof_mat
		sm.position = Vector3(cx, y0 + h + 0.1, cz)
		root.add_child(sm)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		if cyl:
			var sh := CylinderShape3D.new()
			sh.radius = minf(hx, hz)
			sh.height = h
			cs.shape = sh
		else:
			var bs := BoxShape3D.new()
			bs.size = Vector3(w, h, d)
			cs.shape = bs
		cs.position = Vector3(0, h * 0.5, 0)
		sb.add_child(cs)
		sb.position = Vector3(cx, y0, cz)
		root.add_child(sb)
	return y0 + h


static func rooftop(root: Node3D, ctx: Dictionary, cx: float, cz: float, hx: float, hz: float, y: float, floors: int) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var gm: Material = ctx.gray_mat
	for i in rng.randi_range(1, 3):
		var s := Vector3(rng.randf_range(1.5, 3.2), rng.randf_range(0.8, 1.6), rng.randf_range(1.5, 3.2))
		var ox := rng.randf_range(-hx * 0.6, hx * 0.6)
		var oz := rng.randf_range(-hz * 0.6, hz * 0.6)
		root.add_child(Models.box(s, Vector3(cx + ox, y + 0.35 + s.y * 0.5, cz + oz), gm))
	if floors >= 18:
		var am := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 0.18
		cm.height = 16.0
		cm.radial_segments = 6
		am.mesh = cm
		am.material_override = gm
		am.position = Vector3(cx, y + 8.3, cz)
		root.add_child(am)
		var bl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.4
		sm.height = 0.8
		sm.radial_segments = 8
		sm.rings = 4
		bl.mesh = sm
		bl.material_override = ctx.blink_mat
		bl.position = Vector3(cx, y + 16.4, cz)
		root.add_child(bl)


static func building(root: Node3D, ctx: Dictionary, cx: float, cz: float, w: float, d: float, floors: int, vi: int, shape: int, shop: bool) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var y := 0.0
	if shape == 3:
		y = tier(root, ctx, cx, cz, w, d, 0.0, floors, vi, false, false, true, false)
		var pm := PrismMesh.new()
		var mi := MeshInstance3D.new()
		if w > d:
			pm.size = Vector3(d + 1.0, 2.8, w + 1.0)
			mi.rotation_degrees.y = 90.0
		else:
			pm.size = Vector3(w + 1.0, 2.8, d + 1.0)
		mi.mesh = pm
		mi.material_override = ctx.tile_roof_mat
		mi.position = Vector3(cx, y + 1.4, cz)
		root.add_child(mi)
		return
	if shape == 1 and floors >= 10:
		var f1 := int(floors * 0.6)
		y = tier(root, ctx, cx, cz, w, d, 0.0, f1, vi, false, shop, true, true)
		var f2 := int((floors - f1) * 0.6)
		y = tier(root, ctx, cx, cz, w * 0.72, d * 0.72, y + 0.1, f2, vi, false, false, false, true)
		var f3 := floors - f1 - f2
		if f3 > 1:
			y = tier(root, ctx, cx, cz, w * 0.45, d * 0.45, y + 0.1, f3, vi, false, false, false, true)
	elif shape == 2:
		y = tier(root, ctx, cx, cz, w, d, 0.0, floors, vi, true, shop, true, true)
	else:
		y = tier(root, ctx, cx, cz, w, d, 0.0, floors, vi, false, shop, true, true)
	rooftop(root, ctx, cx, cz, w * 0.5, d * 0.5, y + 0.4, floors)
	if floors >= 26 and ctx.signs < 4 and rng.randf() < 0.35 and shape != 2:
		ctx.signs += 1
		var lb := Label3D.new()
		lb.text = "MIGUELASGO"
		lb.font_size = 128
		lb.pixel_size = 0.028
		lb.shaded = false
		lb.modulate = Color(1.0, 0.25, 0.6)
		lb.outline_size = 12
		lb.outline_modulate = Color(0.2, 0.0, 0.1)
		var wsz := w
		if shape == 1:
			wsz = w
		lb.position = Vector3(cx, floors * 3.6 * 0.72, cz + d * 0.5 + 0.25)
		root.add_child(lb)


static func block(root: Node3D, ctx: Dictionary, i: int, j: int) -> void:
	var rng: RandomNumberGenerator = ctx.rng
	var cx := (i - 3.5) * Cfg.B
	var cz := (j - 3.5) * Cfg.B
	var dist := maxf(absf(i - 3.5), absf(j - 3.5))
	var side := Cfg.B - Cfg.RW
	var park := dist >= 1.5 and rng.randf() < 0.13
	# bordillo
	var curb := Models.box(Vector3(side, 0.11, side), Vector3(cx, 0.0, cz), ctx.curb_mat)
	curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curb)
	plane(root, Vector2(side, side), Vector3(cx, 0.065, cz), ctx.grass_mat if park else ctx.side_mat)
	if park:
		ctx.info.parks.append(Vector2(cx, cz))
		for k in 22:
			var tp := Vector3(cx + rng.randf_range(-24, 24), 0.0, cz + rng.randf_range(-24, 24))
			ctx.trees.append([tp, rng.randf_range(0.9, 1.6)])
		return
	var lot := side - 2.0 * Cfg.SW
	var fmin := 2
	var fmax := 5
	var vars := [0, 2, 4]
	var shapes := [0, 3, 3]
	var shop := false
	if dist <= 0.5:
		fmin = 24
		fmax = 44
		vars = [3, 5, 1, 3]
		shapes = [0, 1, 1, 2]
		shop = true
	elif dist <= 1.5:
		fmin = 14
		fmax = 28
		vars = [3, 5, 1, 4]
		shapes = [0, 1, 2]
		shop = true
	elif dist <= 2.5:
		fmin = 6
		fmax = 13
		vars = [1, 0, 4, 2]
		shapes = [0, 0, 1]
		shop = true
	var nx := 1 + (1 if rng.randf() < 0.6 else 0)
	var nz := 1 + (1 if rng.randf() < 0.6 else 0)
	var sx := rng.randf_range(0.4, 0.6)
	var sz := rng.randf_range(0.4, 0.6)
	var xs: Array = []
	var zs: Array = []
	if nx == 1:
		xs = [[0.0, lot]]
	else:
		xs = [[-lot * 0.5 + lot * sx * 0.5, lot * sx], [lot * 0.5 - lot * (1.0 - sx) * 0.5, lot * (1.0 - sx)]]
	if nz == 1:
		zs = [[0.0, lot]]
	else:
		zs = [[-lot * 0.5 + lot * sz * 0.5, lot * sz], [lot * 0.5 - lot * (1.0 - sz) * 0.5, lot * (1.0 - sz)]]
	for xa in xs:
		for za in zs:
			var w: float = xa[1] - 3.0
			var d: float = za[1] - 3.0
			var fl := rng.randi_range(fmin, fmax)
			var vi: int = vars[rng.randi() % vars.size()]
			var sh: int = shapes[rng.randi() % shapes.size()]
			var sp := shop
			if sh == 3:
				sp = false
				fl = rng.randi_range(1, 3)
			building(root, ctx, cx + xa[0], cz + za[0], w, d, fl, vi, sh, sp)


# ---------------------------------------------------------------- CONSTRUCCIÓN
static func build(root: Node3D) -> Dictionary:
	var info := {"parks": [], "facade_mats": [], "shop_mat": null, "lamp_mat": null, "blink_mat": null}
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241

	# materiales de fachada
	var defs := [
		[Color(0.80, 0.72, 0.58), Color(0.18, 0.26, 0.36), Vector2(0.55, 0.55), 0.30],
		[Color(0.52, 0.54, 0.58), Color(0.12, 0.20, 0.30), Vector2(0.65, 0.60), 0.45],
		[Color(0.55, 0.27, 0.22), Color(0.15, 0.20, 0.28), Vector2(0.50, 0.55), 0.30],
		[Color(0.10, 0.18, 0.28), Color(0.35, 0.55, 0.75), Vector2(0.92, 0.80), 0.35],
		[Color(0.86, 0.85, 0.80), Color(0.20, 0.30, 0.40), Vector2(0.50, 0.60), 0.30],
		[Color(0.20, 0.22, 0.26), Color(0.10, 0.15, 0.22), Vector2(0.80, 0.70), 0.50],
	]
	var fm: Array = []
	for i in defs.size():
		var dd: Array = defs[i]
		var tx := facade(dd[0], dd[1], dd[2], 100 + i, dd[3])
		var m := StandardMaterial3D.new()
		m.albedo_texture = tx[0]
		m.emission_enabled = true
		m.emission_texture = tx[1]
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 0.0
		m.roughness = 0.2 if i == 3 else 0.85
		m.metallic = 0.5 if i == 3 else 0.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		fm.append(m)
	info["facade_mats"] = fm

	var sf := shopfront(555)
	var shop_mat := StandardMaterial3D.new()
	shop_mat.albedo_texture = sf[0]
	shop_mat.emission_enabled = true
	shop_mat.emission_texture = sf[1]
	shop_mat.emission = Color.WHITE
	shop_mat.emission_energy_multiplier = 0.5
	shop_mat.roughness = 0.6
	info["shop_mat"] = shop_mat

	var lamp_mat := Models.mat(Color(1, 0.9, 0.6), 0.5, 0.0, Color(1, 0.85, 0.5), 0.0)
	lamp_mat.emission_enabled = true
	info["lamp_mat"] = lamp_mat
	var blink_mat := Models.mat(Color(1, 0, 0), 0.5, 0.0, Color(1, 0.1, 0.1), 4.0)
	info["blink_mat"] = blink_mat

	var ctx := {
		"rng": rng, "fm": fm, "shop_mat": shop_mat, "info": info,
		"roof_mat": Models.mat(Color(0.3, 0.3, 0.32), 0.95),
		"gray_mat": Models.mat(Color(0.5, 0.52, 0.55), 0.7, 0.3),
		"tile_roof_mat": Models.mat(Color(0.55, 0.22, 0.15), 0.9),
		"curb_mat": Models.mat(Color(0.6, 0.6, 0.62), 0.9),
		"side_mat": tex_mat(tile_tex(Color(0.58, 0.58, 0.6), Color(0.42, 0.42, 0.45), 0.03, 3), Vector2(side_tiles(), side_tiles())),
		"grass_mat": tex_mat(tile_tex(Color(0.2, 0.42, 0.16), Color(0.2, 0.42, 0.16), 0.05, 4), Vector2(14, 14)),
		"blink_mat": blink_mat, "trees": [], "signs": 0,
	}

	# suelo y límites
	var ground_mat := tex_mat(tile_tex(Color(0.2, 0.34, 0.16), Color(0.2, 0.34, 0.16), 0.05, 9), Vector2(400, 400))
	plane(root, Vector2(2400, 2400), Vector3(0, 0, 0), ground_mat)
	var gb := StaticBody3D.new()
	var gs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(2400, 2, 2400)
	gs.shape = gsh
	gs.position = Vector3(0, -1.0, 0)
	gb.add_child(gs)
	root.add_child(gb)
	var lim := Cfg.HALF + Cfg.RW * 0.5 + 8.0
	for wall in [[Vector3(0, 15, lim), Vector3(640, 30, 10)], [Vector3(0, 15, -lim), Vector3(640, 30, 10)], [Vector3(lim, 15, 0), Vector3(10, 30, 640)], [Vector3(-lim, 15, 0), Vector3(10, 30, 640)]]:
		var wb := StaticBody3D.new()
		var ws := CollisionShape3D.new()
		var wsh := BoxShape3D.new()
		wsh.size = wall[1]
		ws.shape = wsh
		wb.add_child(ws)
		wb.position = wall[0]
		root.add_child(wb)

	# calles
	var road_mat := tex_mat(road_tex(true), Vector2((Cfg.N * Cfg.B + Cfg.RW) / 8.0, 1.0), 0.85)
	var plain_mat := tex_mat(road_tex(false), Vector2(2, 2), 0.85)
	var zebra_mat := tex_mat(zebra_tex(), Vector2(1, Cfg.RW / 1.2), 0.8)
	var span := Cfg.N * Cfg.B + Cfg.RW
	for k in Cfg.N + 1:
		var line := (k - Cfg.N * 0.5) * Cfg.B
		plane(root, Vector2(span, Cfg.RW), Vector3(0, 0.02, line), road_mat)
		plane(root, Vector2(span, Cfg.RW), Vector3(line, 0.021, 0), road_mat, 90.0)
	for a in Cfg.N + 1:
		for b in Cfg.N + 1:
			var ix := (a - Cfg.N * 0.5) * Cfg.B
			var iz := (b - Cfg.N * 0.5) * Cfg.B
			plane(root, Vector2(Cfg.RW, Cfg.RW), Vector3(ix, 0.04, iz), plain_mat)
			var off := Cfg.RW * 0.5 + 2.0
			plane(root, Vector2(3.0, Cfg.RW), Vector3(ix - off, 0.05, iz), zebra_mat, 90.0)
			plane(root, Vector2(3.0, Cfg.RW), Vector3(ix + off, 0.05, iz), zebra_mat, 90.0)
			plane(root, Vector2(3.0, Cfg.RW), Vector3(ix, 0.05, iz - off), zebra_mat, 0.0)
			plane(root, Vector2(3.0, Cfg.RW), Vector3(ix, 0.05, iz + off), zebra_mat, 0.0)

	# bloques y edificios
	for i in Cfg.N:
		for j in Cfg.N:
			block(root, ctx, i, j)

	# farolas y árboles de calle
	var pole_x: Array = []
	var head_x: Array = []
	var tree_pos: Array = []
	for k in Cfg.N + 1:
		var line := (k - Cfg.N * 0.5) * Cfg.B
		for sgn in [-1.0, 1.0]:
			var along := -Cfg.HALF + 12.0
			while along < Cfg.HALF - 6.0:
				if not Cfg.near_inter(along, 12.0):
					for axis_x in [true, false]:
						var pos := Vector3(along, 0, line + sgn * 7.6) if axis_x else Vector3(line + sgn * 7.6, 0, along)
						var toward := Vector3(0, 0, -sgn) if axis_x else Vector3(-sgn, 0, 0)
						pole_x.append(Transform3D(Basis(), pos + Vector3(0, 3.75, 0)))
						head_x.append(Transform3D(Basis(), pos + Vector3(0, 7.5, 0) + toward * 0.9))
				along += 24.0
			along = -Cfg.HALF + 20.0
			while along < Cfg.HALF - 6.0:
				if not Cfg.near_inter(along, 13.0):
					var tpos := Vector3(along, 0, line + sgn * 9.7)
					tree_pos.append([tpos, rng.randf_range(0.8, 1.2)])
					var tpos2 := Vector3(line + sgn * 9.7, 0, along)
					tree_pos.append([tpos2, rng.randf_range(0.8, 1.2)])
				along += 18.0
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.06
	pole_mesh.bottom_radius = 0.1
	pole_mesh.height = 7.5
	pole_mesh.radial_segments = 6
	multi(root, pole_mesh, Models.mat(Color(0.2, 0.22, 0.25), 0.6, 0.5), pole_x)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.35
	head_mesh.height = 0.7
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	multi(root, head_mesh, lamp_mat, head_x)

	for tp in ctx.trees:
		tree_pos.append(tp)
	var trunk_x: Array = []
	var leaf_x: Array = []
	var leaf_c: Array = []
	for tp in tree_pos:
		var p: Vector3 = tp[0]
		var s: float = tp[1]
		var bs := Basis().scaled(Vector3(s, s, s))
		trunk_x.append(Transform3D(bs, p + Vector3(0, 1.25 * s, 0)))
		leaf_x.append(Transform3D(bs, p + Vector3(0, 3.9 * s, 0)))
		leaf_c.append(Color.from_hsv(rng.randf_range(0.25, 0.36), rng.randf_range(0.5, 0.8), rng.randf_range(0.35, 0.6)))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.15
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 2.5
	trunk_mesh.radial_segments = 7
	multi(root, trunk_mesh, Models.mat(Color(0.3, 0.2, 0.12), 0.95), trunk_x)
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.8
	leaf_mesh.height = 3.6
	leaf_mesh.radial_segments = 10
	leaf_mesh.rings = 6
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.vertex_color_use_as_albedo = true
	leaf_mat.roughness = 0.9
	multi(root, leaf_mesh, leaf_mat, leaf_x, leaf_c)

	# colinas lejanas
	var hill_mat := Models.mat(Color(0.2, 0.3, 0.25), 1.0)
	for i in 28:
		var ang := TAU * float(i) / 28.0 + rng.randf_range(-0.1, 0.1)
		var rad := rng.randf_range(620.0, 820.0)
		var hm := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = rng.randf_range(120.0, 220.0)
		cm.height = rng.randf_range(70.0, 170.0)
		cm.radial_segments = 8
		hm.mesh = cm
		hm.material_override = hill_mat
		hm.position = Vector3(cos(ang) * rad, cm.height * 0.5 - 2.0, sin(ang) * rad)
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hm)
	return info


static func side_tiles() -> float:
	return (Cfg.B - Cfg.RW) / 3.0
