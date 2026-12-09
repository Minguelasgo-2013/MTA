extends Node3D
# Peatón que camina por las aceras, huye cuando hay peligro.

const Cfg = preload("res://cfg.gd")
const Models = preload("res://models.gd")

var game
var dir := Vector3.RIGHT
var state := 0      # 0 camina, 1 huye, 2 muerto
var hp := 40.0
var speed := 1.5
var flee_t := 0.0
var phase := 0.0
var prev_a := 0.0
var turn_cd := 1.0
var dead_t := 0.0
var body: Node3D


func setup() -> void:
	var shirt := Color.from_hsv(randf(), randf_range(0.3, 0.85), randf_range(0.4, 0.95))
	var pants := Color.from_hsv(randf(), randf_range(0.0, 0.5), randf_range(0.15, 0.6))
	var skins := [Color(0.95, 0.78, 0.65), Color(0.8, 0.6, 0.45), Color(0.55, 0.37, 0.26), Color(0.35, 0.24, 0.17)]
	var hairs := [Color(0.08, 0.06, 0.04), Color(0.35, 0.22, 0.1), Color(0.75, 0.6, 0.3), Color(0.6, 0.6, 0.6)]
	body = Models.make_person(shirt, pants, skins[randi() % 4], hairs[randi() % 4])
	body.scale = Vector3.ONE * randf_range(0.93, 1.07)
	add_child(body)
	speed = randf_range(1.2, 1.9)
	phase = randf() * 6.0


func place(pos: Vector3, d: Vector3) -> void:
	global_position = pos
	dir = d
	prev_a = pos.x if absf(d.x) > 0.5 else pos.z
	rotation.y = atan2(-d.x, -d.z)


func scare(from: Vector3) -> void:
	if state == 2:
		return
	state = 1
	flee_t = 5.0
	var away := global_position - from
	if away.dot(dir) < 0.0:
		dir = -dir


func hurt(d: float, by_player: bool) -> void:
	if state == 2:
		return
	hp -= d
	if hp <= 0.0:
		state = 2
		dead_t = 0.0
		game.on_ped_killed(self, by_player)
	else:
		scare(game.player.global_position)


func maybe_turn(p: Vector3) -> void:
	var cx := Cfg.road_snap(p.x)
	var cz := Cfg.road_snap(p.z)
	var right := dir.cross(Vector3.UP)
	var opts: Array = []
	var wts: Array = []
	var cands := [dir, right, -right]
	var ws := [6, 2, 2]
	for i in 3:
		var cand: Vector3 = cands[i]
		var nx: float = cx + cand.x * Cfg.B
		var nz: float = cz + cand.z * Cfg.B
		if absf(nx) > Cfg.HALF + 0.1 or absf(nz) > Cfg.HALF + 0.1:
			continue
		for k in ws[i]:
			opts.append(cand)
	if opts.is_empty():
		dir = -dir
	elif state == 0:
		dir = opts[randi() % opts.size()]


func _process(dt: float) -> void:
	if game == null:
		return
	if state == 2:
		dead_t += dt
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, minf(1.0, 8.0 * dt))
		if dead_t > 8.0:
			game.remove_ped(self)
		return
	turn_cd -= dt
	if flee_t > 0.0:
		flee_t -= dt
		if flee_t <= 0.0:
			state = 0
	var spd := speed if state == 0 else 5.8
	var p := global_position
	var axis_x: bool = absf(dir.x) > 0.5
	var a: float = p.x if axis_x else p.z
	if turn_cd <= 0.0 and floorf(a / Cfg.B) != floorf(prev_a / Cfg.B):
		maybe_turn(p)
		turn_cd = 2.0
		axis_x = absf(dir.x) > 0.5
		a = p.x if axis_x else p.z
	prev_a = a
	var right := dir.cross(Vector3.UP)
	var line: float = Cfg.road_snap(p.z if axis_x else p.x)
	var lane_t: float = line + (right.z if axis_x else right.x) * Cfg.WALK
	var perp: float = p.z if axis_x else p.x
	var lat: float = clampf(lane_t - perp, -2.5 * dt, 2.5 * dt)
	var lat_vec := Vector3(0, 0, lat) if axis_x else Vector3(lat, 0, 0)
	global_position += dir * spd * dt + lat_vec
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 8.0 * dt))
	phase += dt * spd * 3.2
	Models.animate_person(body, phase, 0.55 if state == 0 else 1.0, false)
