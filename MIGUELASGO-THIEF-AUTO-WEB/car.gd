extends CharacterBody3D
# Coche: sirve para tráfico, policía, aparcados y el del jugador.

const Cfg = preload("res://cfg.gd")
const Models = preload("res://models.gd")

var game
var mode: int = 1
var dir := Vector3.RIGHT
var speed := 0.0
var max_speed := 13.0
var top_speed := 30.0
var health := 100.0
var steer := 0.0
var prev_a := 0.0
var turn_cd := 0.0
var crash_cd := 0.0
var is_police := false
var chasing := false
var stuck_t := 0.0
var shoot_cd := 1.5
var wheels: Array = []
var fronts: Array = []
var flash: Array = []
var siren: AudioStreamPlayer3D = null
var smoke: CPUParticles3D = null
var headlight: SpotLight3D = null
var body_node: Node3D = null


func setup(kind: int, col: Color, police: bool, taxi: bool) -> void:
	is_police = police
	collision_layer = 4
	collision_mask = 1 | 4
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body_node = Models.make_car(kind, col, police, taxi)
	add_child(body_node)
	wheels = body_node.get_meta("wheels")
	fronts = body_node.get_meta("fronts")
	flash = body_node.get_meta("flash")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 1.3, 4.3)
	cs.shape = bs
	cs.position = Vector3(0, 0.75, 0)
	add_child(cs)
	top_speed = 38.0 if kind == 1 else (27.0 if kind == 2 else 31.0)
	max_speed = randf_range(10.0, 15.0)
	if police:
		max_speed = 15.0
		top_speed = 36.0
		siren = AudioStreamPlayer3D.new()
		siren.stream = game.audio.sounds["siren"]
		siren.max_distance = 220.0
		siren.unit_size = 25.0
		siren.volume_db = -3.0
		add_child(siren)


func place(pos: Vector3, d: Vector3) -> void:
	global_position = pos
	dir = d
	prev_a = pos.x if absf(d.x) > 0.5 else pos.z
	rotation.y = atan2(-d.x, -d.z)


func set_player(on: bool) -> void:
	if on:
		mode = Cfg.PLAYER
		chasing = false
		if headlight == null:
			headlight = SpotLight3D.new()
			headlight.spot_range = 45.0
			headlight.spot_angle = 32.0
			headlight.light_energy = 4.0
			headlight.position = Vector3(0, 0.8, -2.0)
			add_child(headlight)
		if siren != null:
			siren.stop()
	else:
		mode = Cfg.PARKED
		if headlight != null:
			headlight.queue_free()
			headlight = null


func damage(d: float) -> void:
	health -= d
	if health <= 0.0 and mode != Cfg.WRECK:
		game.explode_car(self)


func make_wreck() -> void:
	mode = Cfg.WRECK
	chasing = false
	speed = 0.0
	var burnt := Models.mat(Color(0.03, 0.03, 0.03), 1.0)
	for ch in body_node.get_children():
		if ch is MeshInstance3D:
			ch.material_override = burnt
	if siren != null:
		siren.stop()
	if headlight != null:
		headlight.queue_free()
		headlight = null
	if smoke == null:
		make_smoke()


func make_smoke() -> void:
	smoke = CPUParticles3D.new()
	smoke.amount = 24
	smoke.lifetime = 1.6
	smoke.direction = Vector3(0, 1, 0)
	smoke.spread = 25.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 3.0
	smoke.gravity = Vector3(0, 0.5, 0)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.5
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 8
	sm.rings = 4
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.12, 0.12, 0.12, 0.55)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = mt
	smoke.mesh = sm
	smoke.position = Vector3(0, 1.0, -1.6)
	add_child(smoke)
	smoke.emitting = true


func _process(dt: float) -> void:
	if game == null:
		return
	var spin := speed * dt / 0.36
	for w in wheels:
		w.rotation.x -= spin
	for f in fronts:
		f.rotation.y = steer
	if flash.size() == 2 and is_police and mode != Cfg.WRECK and (chasing or mode == Cfg.PLAYER):
		var on := int(game.t * 7.0) % 2 == 0
		flash[0].emission_energy_multiplier = 6.0 if on else 0.2
		flash[1].emission_energy_multiplier = 0.2 if on else 6.0
	if siren != null:
		var want: bool = chasing and mode == Cfg.POLICE
		if want and not siren.playing:
			siren.play()
		elif not want and siren.playing:
			siren.stop()
	if headlight != null:
		headlight.visible = game.night > 0.35
	if health < 35.0 and smoke == null and mode != Cfg.WRECK:
		make_smoke()
	crash_cd -= dt


func _physics_process(dt: float) -> void:
	if game == null:
		return
	if mode == Cfg.PLAYER:
		player_drive(dt)
	elif mode == Cfg.TRAFFIC or mode == Cfg.POLICE:
		ai_drive(dt)
	else:
		speed = move_toward(speed, 0.0, 12.0 * dt)
		if absf(speed) > 0.05:
			velocity = -global_transform.basis.z * speed
			move_and_slide()


# ---------------------------------------------------------------- JUGADOR
func player_drive(dt: float) -> void:
	var thr := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		thr += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		thr -= 1.0
	var si := 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		si += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		si -= 1.0
	var hb := Input.is_key_pressed(KEY_SPACE)
	if game.st != 1:
		thr = 0.0
		si = 0.0
	if thr > 0.0:
		if speed < -0.5:
			speed += 30.0 * dt
		else:
			speed += (1.0 - clampf(speed / top_speed, 0.0, 1.0)) * 16.0 * dt
	elif thr < 0.0:
		if speed > 0.5:
			speed -= 26.0 * dt
		else:
			speed -= 8.0 * dt
	else:
		speed = move_toward(speed, 0.0, 3.5 * dt)
	if hb:
		speed = move_toward(speed, 0.0, 22.0 * dt)
	speed = clampf(speed, -9.0, top_speed)
	var max_st := lerpf(0.62, 0.13, clampf(absf(speed) / 26.0, 0.0, 1.0))
	steer = lerpf(steer, -si * max_st, minf(1.0, 8.0 * dt))
	var turn := speed / 2.7 * tan(steer) * dt
	if hb and absf(speed) > 6.0:
		turn *= 1.6
	rotation.y += turn
	var fwd := -global_transform.basis.z
	velocity = fwd * speed
	var pre := speed
	move_and_slide()
	if get_slide_collision_count() > 0:
		var col := get_slide_collision(0)
		var nrm := col.get_normal()
		var impact := absf(pre)
		if impact > 3.0 and nrm.dot(fwd * signf(pre)) < -0.3:
			if crash_cd <= 0.0:
				crash_cd = 0.3
				game.car_crash(self, impact, col.get_collider())
			speed = -pre * 0.25
		else:
			speed *= 0.97


# ---------------------------------------------------------------- IA
func pick_dir(p: Vector3) -> void:
	var cx := Cfg.road_snap(p.x)
	var cz := Cfg.road_snap(p.z)
	var right := dir.cross(Vector3.UP)
	var opts: Array = []
	for cand in [dir, right, -right]:
		var nx: float = cx + cand.x * Cfg.B
		var nz: float = cz + cand.z * Cfg.B
		if absf(nx) > Cfg.HALF + 0.1 or absf(nz) > Cfg.HALF + 0.1:
			continue
		opts.append(cand)
	if opts.is_empty():
		dir = -dir
		return
	if chasing:
		var tp: Vector3 = game.player.global_position
		var best: Vector3 = opts[0]
		var bd := 1e12
		for cand in opts:
			var q := Vector3(cx + cand.x * Cfg.B, 0.0, cz + cand.z * Cfg.B)
			var d := q.distance_squared_to(tp)
			if d < bd:
				bd = d
				best = cand
		dir = best
	else:
		var bag: Array = []
		for cand in opts:
			var wgt := 5 if cand == dir else 2
			for k in wgt:
				bag.append(cand)
		dir = bag[randi() % bag.size()]


func ai_drive(dt: float) -> void:
	turn_cd -= dt
	var p := global_position
	var axis_x: bool = absf(dir.x) > 0.5
	var a: float = p.x if axis_x else p.z
	if turn_cd <= 0.0 and floorf(a / Cfg.B) != floorf(prev_a / Cfg.B):
		pick_dir(p)
		turn_cd = 2.0
		axis_x = absf(dir.x) > 0.5
		a = p.x if axis_x else p.z
	prev_a = a
	var right := dir.cross(Vector3.UP)
	var line: float = Cfg.road_snap(p.z if axis_x else p.x)
	var lane_t: float = line + (right.z if axis_x else right.x) * Cfg.LANE
	var perp: float = p.z if axis_x else p.x
	var lat: float = clampf(lane_t - perp, -5.0 * dt, 5.0 * dt)
	var lat_vec := Vector3(0, 0, lat) if axis_x else Vector3(lat, 0, 0)

	var target := max_speed
	if chasing:
		target = 24.0
	for c in game.cars:
		if c == self:
			continue
		var d: Vector3 = c.global_position - p
		if d.length_squared() > 400.0:
			continue
		var ahead: float = d.dot(dir)
		if ahead > 0.5 and ahead < 16.0:
			var lim := 1.6 if c.mode == Cfg.PARKED else 2.3
			if absf(d.dot(right)) < lim:
				target = minf(target, maxf(0.0, ahead - 5.5))
	for q in game.peds:
		var dq: Vector3 = q.global_position - p
		if dq.length_squared() > 160.0:
			continue
		var aq: float = dq.dot(dir)
		if aq > 0.5 and aq < 11.0 and absf(dq.dot(right)) < 1.5 and q.state != 2:
			target = minf(target, maxf(0.0, aq - 4.0))
	if game.st == 1 and game.in_car == null:
		var dp: Vector3 = game.player.global_position - p
		var ap: float = dp.dot(dir)
		if ap > 0.5 and ap < 12.0 and absf(dp.dot(right)) < 1.6 and not (is_police and chasing):
			target = minf(target, maxf(0.0, ap - 4.5))
	if is_police and chasing and game.st == 1:
		var dist: float = p.distance_to(game.player.global_position)
		if game.in_car == null and dist < 9.0:
			target = 0.0
		if game.wanted >= 2 and dist < 30.0:
			shoot_cd -= dt
			if shoot_cd <= 0.0:
				shoot_cd = randf_range(1.0, 2.0)
				game.cop_shoot(self)
	if target > 3.0 and speed < 0.4:
		stuck_t += dt
	else:
		stuck_t = maxf(0.0, stuck_t - dt * 2.0)
	speed = move_toward(speed, target, (9.0 if target > speed else 22.0) * dt)
	velocity = dir * speed + lat_vec / maxf(dt, 0.0001)
	move_and_slide()
	var want_y := atan2(-dir.x, -dir.z)
	steer = clampf(angle_difference(rotation.y, want_y) * 0.8, -0.5, 0.5)
	rotation.y = lerp_angle(rotation.y, want_y, minf(1.0, 4.0 * dt))
	# atropellar al jugador a pie
	if game.st == 1 and game.in_car == null and speed > 4.0:
		var dd: float = p.distance_to(game.player.global_position)
		if dd < 2.3:
			game.hurt_player(speed * 2.5)
