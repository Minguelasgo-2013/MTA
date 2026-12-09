extends Control
# HUD estilo GTA: minimapa, dinero, estrellas, vida, velocímetro, misión, mensajes.

const Cfg = preload("res://cfg.gd")

var g
var flash := 0.0
var mini: Control


class MiniMap extends Control:
	const Cfg = preload("res://cfg.gd")
	var g

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if g == null or g.player == null:
			return
		var s := 0.7
		var c := size * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.11, 0.13))
		var pp: Vector3 = g.player.global_position
		draw_set_transform(c, g.cam_yaw, Vector2(s, s))
		var ox := -pp.x
		var oz := -pp.z
		var span := Cfg.HALF * 2.0 + Cfg.RW
		for k in Cfg.N + 1:
			var line := (k - Cfg.N * 0.5) * Cfg.B
			draw_rect(Rect2(Vector2(-span * 0.5 + ox, line - Cfg.RW * 0.5 + oz), Vector2(span, Cfg.RW)), Color(0.36, 0.38, 0.42))
			draw_rect(Rect2(Vector2(line - Cfg.RW * 0.5 + ox, -span * 0.5 + oz), Vector2(Cfg.RW, span)), Color(0.36, 0.38, 0.42))
		for pk in g.info.parks:
			draw_rect(Rect2(Vector2(pk.x - 29.0 + ox, pk.y - 29.0 + oz), Vector2(58, 58)), Color(0.18, 0.4, 0.2))
		for car in g.cars:
			if car.is_police and car.mode != Cfg.WRECK:
				var cp: Vector3 = car.global_position
				var col := Color(0.2, 0.4, 1.0) if int(g.t * 4.0) % 2 == 0 else Color(1.0, 0.2, 0.2)
				draw_circle(Vector2(cp.x + ox, cp.z + oz), 6.0 / s, col)
		draw_set_transform(Vector2.ZERO)
		if g.m_active:
			var rel := Vector2(g.m_pos.x - pp.x, g.m_pos.z - pp.z) * s
			rel = rel.rotated(g.cam_yaw)
			var lim := size * 0.5 - Vector2(14, 14)
			var k2 := 1.0
			if absf(rel.x) > lim.x or absf(rel.y) > lim.y:
				k2 = minf(lim.x / maxf(absf(rel.x), 0.001), lim.y / maxf(absf(rel.y), 0.001))
			var mp := c + rel * k2
			draw_circle(mp, 8.0, Color(0, 0, 0))
			draw_circle(mp, 6.0, Color(1.0, 0.85, 0.1))
		var tri := PackedVector2Array([c + Vector2(0, -10), c + Vector2(7, 8), c + Vector2(0, 4), c + Vector2(-7, 8)])
		draw_colored_polygon(tri, Color(1, 1, 1))


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini = MiniMap.new()
	mini.g = g
	mini.clip_contents = true
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini)


func _process(dt: float) -> void:
	flash = maxf(0.0, flash - dt * 2.0)
	mini.position = Vector2(24, size.y - 254)
	mini.size = Vector2(230, 230)
	mini.visible = g.st != 0
	queue_redraw()


func txt(s: String, pos: Vector2, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, s, align, w, fs, 6, Color(0, 0, 0, 0.85))
	draw_string(f, pos, s, align, w, fs, col)


func star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2.0 + float(i) * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var s := size
	if g.st == 0:
		draw_title(s)
		return
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, flash * 0.25))
	draw_hud(s)
	if g.st == 2:
		draw_dead(s)


func draw_hud(s: Vector2) -> void:
	var cx := s.x * 0.5
	if g.in_car == null and (g.aiming or g.weapon == 1):
		var cc := Color(1, 1, 1, 0.9 if g.aiming else 0.45)
		draw_arc(Vector2(cx, s.y * 0.5), 9.0, 0.0, TAU, 20, cc, 2.0)
		draw_circle(Vector2(cx, s.y * 0.5), 1.8, cc)
	# dinero, estrellas, hora
	txt("$%d" % g.money, Vector2(s.x - 330, 66), 46, Color(0.5, 0.95, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 300.0)
	for i in 5:
		var on: bool = i < g.wanted
		var col := Color(0.35, 0.35, 0.4, 0.7)
		if on:
			col = Color(1, 0.9, 0.2) if int(g.t * 4.0) % 2 == 0 or g.evade_t > 2.0 else Color(0.4, 0.6, 1.0)
		star(Vector2(s.x - 50 - i * 40, 100), 16.0, col)
	var hh := int(g.tod)
	var mm := int((g.tod - float(hh)) * 60.0)
	txt("%02d:%02d" % [hh, mm], Vector2(s.x - 330, 150), 24, Color(0.9, 0.9, 1), HORIZONTAL_ALIGNMENT_RIGHT, 300.0)
	# vida, armadura, arma
	var bx := 270.0
	var by := s.y - 58.0
	draw_rect(Rect2(bx, by, 240, 18), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bx, by, 240.0 * clampf(g.health / 100.0, 0.0, 1.0), 18), Color(0.9, 0.2, 0.25))
	if g.armor > 0.0:
		draw_rect(Rect2(bx, by - 24, 240, 14), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bx, by - 24, 240.0 * clampf(g.armor / 100.0, 0.0, 1.0), 14), Color(0.3, 0.6, 1.0))
	var wtxt := "PUÑOS" if g.weapon == 0 else "PISTOLA  %d" % g.ammo
	txt(wtxt, Vector2(bx, by + 44), 22, Color(1, 1, 1))
	# velocímetro
	if g.in_car != null:
		var kmh := int(absf(g.in_car.speed) * 3.6)
		txt("%d" % kmh, Vector2(s.x - 280, s.y - 60), 64, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
		txt("km/h", Vector2(s.x - 70, s.y - 60), 22, Color(0.8, 0.8, 0.9))
		var chp := clampf(g.in_car.health / 100.0, 0.0, 1.0)
		draw_rect(Rect2(s.x - 280, s.y - 44, 200, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(s.x - 280, s.y - 44, 200.0 * chp, 10), Color(1.0 - chp, chp, 0.2))
	# misión
	if g.m_active:
		var dist: float = Vector2(g.player.global_position.x - g.m_pos.x, g.player.global_position.z - g.m_pos.z).length()
		draw_rect(Rect2(cx - 300, 14, 600, 82), Color(0, 0, 0, 0.5))
		txt(g.m_title, Vector2(cx - 290, 40), 22, Color(1.0, 0.85, 0.2))
		txt(g.m_text, Vector2(cx - 290, 68), 18, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, 580.0)
		var info := "%d m" % int(dist)
		if g.m_timer > 0.0:
			info += "   ·   %d s" % int(g.m_timer)
		txt(info, Vector2(cx - 290, 90), 16, Color(0.7, 0.9, 1))
	# pistas
	if g.hint != "":
		txt(g.hint, Vector2(0, s.y - 190), 24, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	# radio
	if g.radio_toast > 0.0:
		txt("♪ " + g.audio.STATION_NAMES[g.radio_idx], Vector2(30, 44), 26, Color(1, 0.7, 0.9, clampf(g.radio_toast, 0.0, 1.0)))
	# mensajes
	var y := s.y - 120.0
	for i in range(g.msgs.size() - 1, maxi(-1, g.msgs.size() - 4), -1):
		var m: Dictionary = g.msgs[i]
		var c: Color = m.c
		c.a = clampf(m.t, 0.0, 1.0)
		txt(m.s, Vector2(0, y), 24, c, HORIZONTAL_ALIGNMENT_CENTER, s.x)
		y -= 30.0
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		txt("Haz clic para capturar el ratón (ESC lo libera)", Vector2(0, 40), 20, Color(1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, s.x)


func draw_dead(s: Vector2) -> void:
	var a := clampf(g.dead_t * 1.5, 0.0, 0.7)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, a))
	if g.dead_t > 0.3:
		txt(g.dead_text, Vector2(0, s.y * 0.5 + 30), 120, g.dead_color, HORIZONTAL_ALIGNMENT_CENTER, s.x)


func draw_title(s: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.5))
	var pulse := 0.5 + 0.5 * sin(g.t * 3.0)
	txt("MIGUELASGO", Vector2(0, 190), 120, Color(1.0, 0.82, 0.2), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	txt("THIEF AUTO", Vector2(0, 280), 78, Color(1.0, 0.25 + 0.2 * pulse, 0.5), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	txt("Pulsa ENTER para empezar", Vector2(0, 360), 34, Color(1, 1, 1, 0.5 + 0.5 * pulse), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	var lines := [
		"WASD mover · SHIFT correr · ESPACIO saltar · Ratón: cámara",
		"Clic izq: disparar/pegar · Clic der: apuntar · 1 puños · 2 pistola",
		"F: subir/bajar de un coche (¡róbalo!) · H: claxon · R: radio",
		"En coche: W/S acelerar-frenar · A/D girar · ESPACIO freno de mano",
	]
	for i in lines.size():
		txt(lines[i], Vector2(0, 450 + i * 34), 22, Color(0.85, 0.9, 1), HORIZONTAL_ALIGNMENT_CENTER, s.x)
