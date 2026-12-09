extends Node3D
# MIGUELASGO THIEF AUTO - gestor del juego

const Cfg = preload("res://cfg.gd")
const Models = preload("res://models.gd")
const WorldGen = preload("res://world.gd")
const CarScript = preload("res://car.gd")
const PedScript = preload("res://ped.gd")
const AudioScript = preload("res://audio.gd")
const HudScript = preload("res://hud.gd")

var st := 0                 # 0 título, 1 jugando, 2 muerto/arrestado
var t := 0.0
var player: CharacterBody3D
var pmodel: Node3D
var pcol: CollisionShape3D
var cam: Camera3D
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var muzzle: OmniLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var info: Dictionary = {}
var audio
var hud
var marker: Node3D

var cars: Array = []
var peds: Array = []
var in_car = null
var cam_yaw := 0.0
var cam_pitch := 0.35
var mouse_idle := 0.0
var shake := 0.0

var health := 100.0
var armor := 0.0
var money := 500
var ammo := 48
var weapon := 1
var heat := 0.0
var wanted := 0
var evade_t := 0.0
var busted_t := 0.0
var inv_t := 0.0
var since_hurt := 0.0
var tod := 17.4
var night := 0.0
var aiming := false
var shoot_cd := 0.0
var walk_phase := 0.0
var step_t := 0.0
var radio_idx := 0
var radio_toast := 0.0
var msgs: Array = []
var hint := ""
var dead_t := 0.0
var dead_text := ""
var dead_color := Color.RED
var kills := 0
var spawn_t := 0.0
var police_t := 0.0

var m_active := false
var m_title := ""
var m_text := ""
var m_pos := Vector3.ZERO
var m_step := 0
var m_type := 0
var m_timer := -1.0
var m_reward := 0
var m_wait := 20.0
var m_car = null
var m_done := 0


func _ready() -> void:
	randomize()
	audio = AudioScript.new()
	add_child(audio)
	setup_env()
	info = WorldGen.build(self)
	setup_player()
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 1200.0
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	marker = make_marker()
	add_child(marker)
	marker.visible = false
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.g = self
	layer.add_child(hud)
	init_traffic()


func kp(code: Key) -> bool:
	return Input.is_key_pressed(code)


# ---------------------------------------------------------------- ENTORNO
func setup_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.08
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.0009
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.6, 1.0)
	moon.light_energy = 0.25
	moon.rotation = Vector3(-deg_to_rad(55.0), 2.2, 0.0)
	add_child(moon)


func update_time(dt: float) -> void:
	tod = fposmod(tod + dt / 30.0, 24.0)
	var ang := (tod - 6.0) / 12.0 * PI
	var sun_h := sin(ang)
	sun.rotation = Vector3(-ang, 0.6, 0.0)
	sun.light_energy = clampf(sun_h * 1.6, 0.0, 1.3)
	sun.visible = sun_h > 0.0
	sun.light_color = Color(1, 0.55, 0.3).lerp(Color(1, 0.97, 0.9), clampf(sun_h * 3.0, 0.0, 1.0))
	moon.visible = sun_h < 0.05
	night = clampf(0.45 - sun_h * 3.0, 0.0, 1.0)
	var day_t := clampf(sun_h * 2.5, 0.0, 1.0)
	var dusk_t := 1.0 - clampf(absf(sun_h) * 3.5, 0.0, 1.0)
	var top := Color(0.01, 0.02, 0.07).lerp(Color(0.22, 0.45, 0.85), day_t)
	var hor := Color(0.04, 0.06, 0.13).lerp(Color(0.68, 0.8, 0.95), day_t)
	top = top.lerp(Color(0.22, 0.2, 0.45), dusk_t * 0.6)
	hor = hor.lerp(Color(1.0, 0.5, 0.28), dusk_t * 0.85)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = hor
	sky_mat.ground_horizon_color = hor
	sky_mat.ground_bottom_color = hor.darkened(0.5)
	env.fog_light_color = hor
	for m in info.facade_mats:
		m.emission_energy_multiplier = night * 1.8
	info.shop_mat.emission_energy_multiplier = 0.3 + night * 1.4
	info.lamp_mat.emission_energy_multiplier = night * 4.0
	info.blink_mat.emission_energy_multiplier = 4.0 if int(t * 1.2) % 2 == 0 else 0.2


func make_marker() -> Node3D:
	var root := Node3D.new()
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.4
	cm.bottom_radius = 2.4
	cm.height = 90.0
	cm.radial_segments = 24
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.85, 0.1, 0.28)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.8, 0.1)
	beam.material_override = bm
	beam.position = Vector3(0, 45, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.6
	tm.outer_radius = 3.0
	ring.mesh = tm
	ring.material_override = Models.mat(Color(1, 0.85, 0.1), 0.4, 0.0, Color(1, 0.8, 0.1), 3.0)
	ring.position = Vector3(0, 0.2, 0)
	root.add_child(ring)
	return root


# ---------------------------------------------------------------- JUGADOR
func setup_player() -> void:
	player = CharacterBody3D.new()
	player.collision_layer = 2
	player.collision_mask = 1 | 4
	player.floor_max_angle = deg_to_rad(50.0)
	pcol = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	pcol.shape = cap
	pcol.position = Vector3(0, 0.875, 0)
	player.add_child(pcol)
	pmodel = Models.make_person(Color(0.85, 0.1, 0.18), Color(0.12, 0.17, 0.35), Color(0.88, 0.68, 0.54), Color(0.08, 0.06, 0.04), true)
	player.add_child(pmodel)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1, 0.8, 0.4)
	muzzle.light_energy = 0.0
	muzzle.omni_range = 12.0
	muzzle.position = Vector3(0, 1.4, -0.8)
	player.add_child(muzzle)
	add_child(player)
	player.global_position = Vector3(9.0, 0.1, 24.0)
	player.visible = false


func start_game() -> void:
	st = 1
	player.visible = true
	player.global_position = Vector3(9.0, 0.1, 24.0)
	cam_yaw = PI
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	audio.set_ambient(true)
	audio.play("click")
	msg("Bienvenido a Miguelasgo City. Roba un coche con F.", Color(1, 1, 0.6))
	m_wait = 20.0


func _unhandled_input(event) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ENTER or k == KEY_KP_ENTER:
			if st == 0:
				start_game()
		elif k == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif st == 1:
			if k == KEY_F:
				toggle_car()
			elif k == KEY_R and in_car != null:
				radio_idx = (radio_idx + 1) % 4
				radio_toast = 3.0
				audio.set_station(radio_idx)
			elif k == KEY_1:
				weapon = 0
			elif k == KEY_2:
				weapon = 1
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0028
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.0028, 0.02, 1.25)
		mouse_idle = 0.0
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and st != 2:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func msg(s: String, c: Color = Color.WHITE) -> void:
	msgs.append({"t": 4.0, "s": s, "c": c})
	if msgs.size() > 8:
		msgs.pop_front()


func add_heat(h: float) -> void:
	heat = minf(15.0, heat + h)


# ---------------------------------------------------------------- BUCLE
func _process(dt: float) -> void:
	t += dt
	update_time(dt)
	for m in msgs:
		m.t -= dt
	while msgs.size() > 0 and msgs[0].t <= 0.0:
		msgs.pop_front()
	radio_toast = maxf(0.0, radio_toast - dt)
	marker.rotation.y += dt
	if st == 0:
		title_cam()
	else:
		update_camera(dt)
	manage_traffic(dt)
	if st == 1:
		game_logic(dt)
	elif st == 2:
		dead_t += dt
		if dead_t > 4.5:
			respawn()


func _physics_process(dt: float) -> void:
	if st == 1 and in_car == null:
		foot_move(dt)
	elif in_car != null:
		player.velocity = Vector3.ZERO


func title_cam() -> void:
	var a := t * 0.08
	cam.global_position = Vector3(sin(a) * 90.0, 55.0 + sin(t * 0.1) * 10.0, cos(a) * 90.0)
	cam.look_at(Vector3(0, 22, 0), Vector3.UP)


func update_camera(dt: float) -> void:
	var target: Vector3
	var dist: float
	var rightv := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	if in_car != null:
		target = in_car.global_position + Vector3(0, 1.3, 0)
		dist = 7.2 + absf(in_car.speed) * 0.06
		mouse_idle += dt
		if mouse_idle > 1.0:
			cam_yaw = lerp_angle(cam_yaw, in_car.rotation.y, minf(1.0, 2.2 * dt))
			cam_pitch = lerpf(cam_pitch, 0.28, minf(1.0, 1.5 * dt))
		cam.fov = lerpf(cam.fov, 70.0 + clampf(absf(in_car.speed) / 30.0, 0.0, 1.0) * 14.0, minf(1.0, 3.0 * dt))
	else:
		target = player.global_position + Vector3(0, 1.45, 0)
		dist = 2.6 if aiming else 4.4
		if aiming:
			target += rightv * 0.6
		cam.fov = lerpf(cam.fov, 62.0 if aiming else 70.0, minf(1.0, 6.0 * dt))
	var off := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * dist
	var want := target + off
	var q := PhysicsRayQueryParameters3D.create(target, want, 1)
	var res := get_world_3d().direct_space_state.intersect_ray(q)
	if not res.is_empty():
		want = res.position + res.normal * 0.35
	cam.global_position = cam.global_position.lerp(want, minf(1.0, 18.0 * dt))
	if shake > 0.0:
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.25
		shake = move_toward(shake, 0.0, dt * 2.0)
	cam.look_at(target + Vector3(0, 0.2, 0), Vector3.UP)


func foot_move(dt: float) -> void:
	var f := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var r := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var ix := (1.0 if kp(KEY_D) else 0.0) - (1.0 if kp(KEY_A) else 0.0)
	var iy := (1.0 if kp(KEY_W) else 0.0) - (1.0 if kp(KEY_S) else 0.0)
	var mv := r * ix + f * iy
	if mv.length() > 1.0:
		mv = mv.normalized()
	var spd := 4.0
	if kp(KEY_SHIFT):
		spd = 7.5
	if aiming:
		spd = 2.5
	var tv := mv * spd
	player.velocity.x = lerpf(player.velocity.x, tv.x, minf(1.0, 14.0 * dt))
	player.velocity.z = lerpf(player.velocity.z, tv.z, minf(1.0, 14.0 * dt))
	if player.is_on_floor():
		player.velocity.y = -1.0
		if kp(KEY_SPACE):
			player.velocity.y = 6.0
	else:
		player.velocity.y -= 20.0 * dt
	player.move_and_slide()
	if player.global_position.y < -5.0:
		player.global_position = Vector3(9.0, 0.5, 24.0)
	var moving := mv.length() > 0.1
	var face: float = pmodel.rotation.y
	if aiming or shoot_cd > 0.15:
		face = cam_yaw
	elif moving:
		face = atan2(-mv.x, -mv.z)
	pmodel.rotation.y = lerp_angle(pmodel.rotation.y, face, minf(1.0, 14.0 * dt))
	var gun = pmodel.get_meta("gun", null)
	if gun != null:
		gun.visible = weapon == 1
	if moving:
		walk_phase += dt * spd * 2.6
		step_t -= dt
		if step_t <= 0.0:
			step_t = 0.5 if spd > 5.0 else 0.7
			audio.play("step", randf_range(0.9, 1.2), -22.0)
	var amp := 0.7 if moving else 0.0
	Models.animate_person(pmodel, walk_phase, amp, (aiming or shoot_cd > 0.15) and weapon == 1)


func game_logic(dt: float) -> void:
	inv_t -= dt
	shoot_cd -= dt
	since_hurt += dt
	if since_hurt > 8.0 and health < 100.0 and health > 0.0:
		health = minf(100.0, health + 2.0 * dt)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	aiming = captured and in_car == null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if in_car == null and captured and shoot_cd <= 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		fire_weapon()
	muzzle.light_energy = move_toward(muzzle.light_energy, 0.0, dt * 40.0)
	hint = ""
	if in_car != null:
		player.global_position = in_car.global_position
		car_logic(dt)
		hint = "F: salir del coche   R: radio   H: claxon"
	else:
		audio.set_engine(false, 0.0, 0.0)
		audio.horn_on(false)
		var bd := 4.5
		for c in cars:
			if c.mode != Cfg.WRECK and c.global_position.distance_to(player.global_position) < bd:
				hint = "F: subir al coche (¡róbalo!)"
				break
	update_wanted(dt)
	update_mission(dt)
	if health <= 0.0 and st == 1:
		die("WASTED", Color(0.85, 0.05, 0.05))


func car_logic(dt: float) -> void:
	var c = in_car
	var thr := 1.0 if (kp(KEY_W) or kp(KEY_UP)) else 0.0
	audio.set_engine(true, absf(c.speed), thr)
	audio.horn_on(kp(KEY_H))
	for p in peds:
		if p.state == 2:
			continue
		var d: float = p.global_position.distance_to(c.global_position)
		if d < 2.4 and absf(c.speed) > 5.0:
			p.hurt(999.0, true)
			shake = maxf(shake, 0.3)
		elif d < 7.0 and absf(c.speed) > 6.0:
			p.scare(c.global_position)
	if c.is_police and c.mode == Cfg.PLAYER and wanted > 0 and heat < 4.0:
		pass


func toggle_car() -> void:
	if in_car != null:
		exit_car()
		return
	var best = null
	var bd := 4.5
	for c in cars:
		if c.mode == Cfg.WRECK:
			continue
		var d: float = c.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = c
	if best != null:
		enter_car(best)


func enter_car(c) -> void:
	var was: int = c.mode
	if was == Cfg.TRAFFIC or was == Cfg.POLICE:
		var side: Vector3 = -c.global_transform.basis.x * 2.2
		spawn_ped_at(c.global_position + side, c.dir, true)
		add_heat(4.0 if c.is_police else 2.0)
		msg("¡Has robado un coche!", Color(1, 0.6, 0.3))
	c.set_player(true)
	in_car = c
	player.visible = false
	pcol.set_deferred("disabled", true)
	audio.play("click")
	if radio_idx > 0:
		audio.set_station(radio_idx)


func exit_car() -> void:
	var c = in_car
	var left: Vector3 = -c.global_transform.basis.x
	var pos: Vector3 = c.global_position + left * 2.4
	player.global_position = Vector3(pos.x, 0.1, pos.z)
	player.visible = true
	pcol.set_deferred("disabled", false)
	c.set_player(false)
	in_car = null
	audio.set_station(0)
	audio.horn_on(false)
	pmodel.rotation.y = c.rotation.y


# ---------------------------------------------------------------- COMBATE
func fire_weapon() -> void:
	if weapon == 1:
		if ammo <= 0:
			audio.play("click", 1.0, -4.0)
			shoot_cd = 0.3
			return
		ammo -= 1
		shoot_cd = 0.22
		audio.play("shoot", randf_range(0.95, 1.05))
		muzzle.light_energy = 3.0
		shake = maxf(shake, 0.12)
		add_heat(0.35)
		var origin := cam.global_position
		var dirv := -cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(origin + dirv * 3.0, origin + dirv * 90.0, 1 | 4)
		var res := get_world_3d().direct_space_state.intersect_ray(q)
		var endp := origin + dirv * 90.0
		var coll = null
		if not res.is_empty():
			endp = res.position
			coll = res.collider
		var maxd := origin.distance_to(endp) + 0.5
		var best_ped = null
		var best_t := 1e9
		for p in peds:
			if p.state == 2:
				continue
			var cc: Vector3 = p.global_position + Vector3(0, 1.0, 0)
			var tp := (cc - origin).dot(dirv)
			if tp < 1.0 or tp > maxd:
				continue
			if (origin + dirv * tp).distance_to(cc) < 0.6 and tp < best_t:
				best_t = tp
				best_ped = p
		if best_ped != null:
			best_ped.hurt(35.0, true)
			fx_spark(origin + dirv * best_t)
		else:
			if coll != null and coll.has_method("damage"):
				coll.damage(9.0)
				if coll.is_police:
					add_heat(0.5)
			if not res.is_empty():
				fx_spark(endp)
		for p in peds:
			if p.global_position.distance_to(player.global_position) < 35.0:
				p.scare(player.global_position)
	else:
		shoot_cd = 0.4
		var hit := false
		for p in peds:
			if p.state == 2:
				continue
			var to: Vector3 = p.global_position - player.global_position
			var fwd := -pmodel.global_transform.basis.z
			if to.length() < 1.9 and to.normalized().dot(fwd) > 0.3:
				p.hurt(18.0, true)
				add_heat(1.0)
				hit = true
				break
		audio.play("punch" if hit else "step", randf_range(0.9, 1.1))


func fx_spark(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = Models.mat(Color(1, 0.8, 0.3), 0.5, 0.0, Color(1, 0.7, 0.2), 6.0)
	add_child(mi)
	mi.global_position = pos
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ZERO, 0.18)
	tw.tween_callback(mi.queue_free)


func fx_explosion(pos: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos + Vector3(0, 1.0, 0)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	mi.mesh = sm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(1.0, 0.55, 0.1, 0.9)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.emission_enabled = true
	mt.emission = Color(1.0, 0.45, 0.05)
	mt.emission_energy_multiplier = 3.0
	mi.material_override = mt
	root.add_child(mi)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.6, 0.2)
	lt.light_energy = 12.0
	lt.omni_range = 40.0
	root.add_child(lt)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 6.5, 0.5)
	tw.parallel().tween_property(mt, "albedo_color:a", 0.0, 0.6)
	tw.parallel().tween_property(lt, "light_energy", 0.0, 0.8)
	tw.tween_callback(root.queue_free)


func explode_car(c) -> void:
	if c.mode == Cfg.WRECK:
		return
	var was_police: bool = c.is_police
	var pos: Vector3 = c.global_position
	var driven: bool = (c == in_car)
	c.make_wreck()
	fx_explosion(pos)
	audio.play3d("explosion", pos, 4.0)
	shake = maxf(shake, 1.2 if driven else clampf(1.0 - pos.distance_to(player.global_position) / 60.0, 0.0, 1.0))
	if driven:
		exit_car()
		hurt_player(60.0)
	elif pos.distance_to(player.global_position) < 8.0 and in_car == null:
		hurt_player(40.0)
	for p in peds:
		if p.state != 2 and p.global_position.distance_to(pos) < 9.0:
			p.hurt(999.0, false)
	for o in cars:
		if o != c and o.mode != Cfg.WRECK and o.global_position.distance_to(pos) < 7.0:
			o.damage(45.0)
	if was_police:
		add_heat(4.0)
		msg("¡Has destruido un coche patrulla!", Color(1, 0.5, 0.4))


func car_crash(c, impact: float, _other) -> void:
	var dmg := (impact - 3.0) * 2.6
	c.health -= dmg
	audio.play3d("crash", c.global_position, clampf(impact * 0.6 - 14.0, -14.0, 5.0))
	if c == in_car:
		shake = maxf(shake, clampf(impact * 0.05, 0.1, 0.9))
		hud.flash = maxf(hud.flash, clampf(impact * 0.03, 0.0, 0.5))
	if c.health <= 0.0 and c.mode != Cfg.WRECK:
		explode_car(c)


func hurt_player(d: float) -> void:
	if st != 1 or inv_t > 0.0:
		return
	inv_t = 0.35
	since_hurt = 0.0
	var dd := d
	if armor > 0.0:
		var ab := minf(armor, dd * 0.6)
		armor -= ab
		dd -= ab
	health -= dd
	hud.flash = 1.0
	shake = maxf(shake, 0.3)
	audio.play("hit", 0.8)


func cop_shoot(c) -> void:
	audio.play3d("shoot", c.global_position, -2.0, 0.85)
	if in_car != null:
		in_car.damage(3.0)
	else:
		hurt_player(5.0)


func on_ped_killed(p, by_player: bool) -> void:
	audio.play3d("hit", p.global_position)
	if by_player:
		kills += 1
		var cash := randi_range(8, 60)
		money += cash
		ammo += 4
		add_heat(2.0)
		msg("+$%d" % cash, Color(0.5, 1, 0.4))
		audio.play("cash", 1.0, -10.0)
	for o in peds:
		if o != p and o.state != 2 and o.global_position.distance_to(p.global_position) < 25.0:
			o.scare(p.global_position)


# ---------------------------------------------------------------- POLICÍA
func update_wanted(dt: float) -> void:
	wanted = clampi(int(ceil(heat / 3.0)), 0, 5)
	var chasing_n := 0
	var nearest := 1e9
	for c in cars:
		if c.is_police and c.mode == Cfg.POLICE:
			c.chasing = wanted > 0
			if wanted > 0:
				chasing_n += 1
			nearest = minf(nearest, c.global_position.distance_to(player.global_position))
	if wanted > 0:
		police_t -= dt
		if police_t <= 0.0:
			police_t = 2.5
			if chasing_n < wanted * 2:
				spawn_police()
		if nearest < 70.0:
			evade_t = 0.0
		else:
			evade_t += dt
			if evade_t > 14.0:
				heat = 0.0
				evade_t = 0.0
				msg("Has despistado a la policía", Color(0.6, 0.9, 1))
		var spd: float = absf(in_car.speed) if in_car != null else 0.0
		if nearest < 7.0 and spd < 3.0:
			busted_t += dt
			if busted_t > 2.5:
				die("BUSTED", Color(0.3, 0.5, 1.0))
		else:
			busted_t = maxf(0.0, busted_t - dt)
	else:
		evade_t = 0.0
		busted_t = 0.0


func spawn_police() -> void:
	var s := road_spot(player.global_position, 110.0, 180.0, Cfg.LANE)
	if s.is_empty():
		return
	var c = spawn_car(s.pos, s.dir, Cfg.POLICE, 0, true, Color.WHITE)
	c.chasing = true


func die(reason: String, col: Color) -> void:
	st = 2
	dead_t = 0.0
	dead_text = reason
	dead_color = col
	audio.play("fail")
	audio.set_engine(false, 0.0, 0.0)
	audio.horn_on(false)
	aiming = false
	if reason == "WASTED":
		money = maxi(0, money - 200)
	else:
		money = int(money * 0.75)
	m_active = false
	m_wait = 25.0
	marker.visible = false


func respawn() -> void:
	if in_car != null:
		var c = in_car
		c.set_player(false)
		in_car = null
	audio.set_station(0)
	st = 1
	health = 100.0
	armor = 0.0
	heat = 0.0
	wanted = 0
	busted_t = 0.0
	ammo = maxi(ammo, 30)
	player.visible = true
	pcol.set_deferred("disabled", false)
	player.global_position = Vector3(9.0, 0.1, 24.0)
	player.velocity = Vector3.ZERO
	pmodel.rotation = Vector3.ZERO
	cam_yaw = PI
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	msg("Te han dado el alta en el hospital", Color(0.8, 1, 0.8))


# ---------------------------------------------------------------- TRÁFICO
func road_spot(center: Vector3, rmin: float, rmax: float, off: float) -> Dictionary:
	for i in 24:
		var axis_x := randf() < 0.5
		var line := (randi_range(0, Cfg.N) - Cfg.N * 0.5) * Cfg.B
		var along := randf_range(-Cfg.HALF + 10.0, Cfg.HALF - 10.0)
		if Cfg.near_inter(along, 14.0):
			continue
		var sgn := 1.0 if randf() < 0.5 else -1.0
		var d := Vector3(sgn, 0, 0) if axis_x else Vector3(0, 0, sgn)
		var base := Vector3(along, 0, line) if axis_x else Vector3(line, 0, along)
		var p := base + d.cross(Vector3.UP) * off
		var dist := Vector2(p.x - center.x, p.z - center.z).length()
		if dist < rmin or dist > rmax:
			continue
		var ok := true
		for c in cars:
			if c.global_position.distance_squared_to(p) < 100.0:
				ok = false
				break
		if ok:
			return {"pos": p, "dir": d}
	return {}


func spawn_car(pos: Vector3, d: Vector3, mode: int, kind: int, police: bool, col: Color):
	var c = CarScript.new()
	c.game = self
	add_child(c)
	c.setup(kind, col, police, false)
	c.mode = mode
	c.place(pos, d)
	cars.append(c)
	return c


func remove_car(c) -> void:
	cars.erase(c)
	if c == m_car:
		m_car = null
	c.queue_free()


func random_car_color() -> Color:
	var cols := [Color(0.8, 0.1, 0.1), Color(0.1, 0.25, 0.7), Color(0.75, 0.77, 0.8), Color(0.05, 0.05, 0.06), Color(0.92, 0.92, 0.9), Color(0.1, 0.5, 0.25), Color(0.9, 0.45, 0.1), Color(0.5, 0.15, 0.5)]
	return cols[randi() % cols.size()]


func spawn_traffic(initial: bool) -> void:
	var fp := player.global_position
	var s := road_spot(fp, 35.0 if initial else 150.0, 700.0 if initial else 230.0, Cfg.LANE)
	if s.is_empty():
		return
	var kind := randi() % 3
	spawn_car(s.pos, s.dir, Cfg.TRAFFIC, kind, false, random_car_color())


func spawn_ped_at(pos: Vector3, d: Vector3, fleeing: bool) -> void:
	var p = PedScript.new()
	p.game = self
	add_child(p)
	p.setup()
	p.place(Vector3(pos.x, 0.05, pos.z), d)
	peds.append(p)
	if fleeing:
		p.scare(player.global_position)


func spawn_ped(initial: bool) -> void:
	var s := road_spot(player.global_position, 20.0 if initial else 90.0, 500.0 if initial else 200.0, Cfg.WALK)
	if s.is_empty():
		return
	spawn_ped_at(s.pos, s.dir, false)


func remove_ped(p) -> void:
	peds.erase(p)
	p.queue_free()


func init_traffic() -> void:
	spawn_car(Vector3(6.4, 0, 30), Vector3(0, 0, -1), Cfg.PARKED, 0, false, Color(0.8, 0.1, 0.1))
	spawn_car(Vector3(6.4, 0, 40), Vector3(0, 0, -1), Cfg.PARKED, 1, false, Color(0.1, 0.3, 0.85))
	spawn_car(Vector3(6.4, 0, 50), Vector3(0, 0, -1), Cfg.PARKED, 2, false, Color(0.9, 0.9, 0.9))
	for i in 24:
		spawn_traffic(true)
	for i in 2:
		var s := road_spot(player.global_position, 60.0, 700.0, Cfg.LANE)
		if not s.is_empty():
			spawn_car(s.pos, s.dir, Cfg.POLICE, 0, true, Color.WHITE)
	for i in 40:
		spawn_ped(true)


func manage_traffic(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0.0:
		return
	spawn_t = 0.4
	var fp := player.global_position
	for c in cars.duplicate():
		if c.mode == Cfg.TRAFFIC or c.mode == Cfg.POLICE:
			var d: float = c.global_position.distance_to(fp)
			if d > 300.0 or (c.stuck_t > 10.0 and d > 40.0):
				remove_car(c)
		elif c.mode == Cfg.WRECK and c.global_position.distance_to(fp) > 250.0:
			remove_car(c)
	var nt := 0
	for c in cars:
		if c.mode == Cfg.TRAFFIC:
			nt += 1
	if nt < 26:
		spawn_traffic(false)
	for p in peds.duplicate():
		if p.global_position.distance_to(fp) > 220.0:
			remove_ped(p)
	if peds.size() < 50:
		spawn_ped(false)


# ---------------------------------------------------------------- MISIONES
func random_corner(center: Vector3, rmin: float, rmax: float) -> Vector3:
	for i in 40:
		var p := Vector3(randi_range(-3, 3) * Cfg.B + 9.0, 0, randi_range(-3, 3) * Cfg.B + 9.0)
		var d := Vector2(p.x - center.x, p.z - center.z).length()
		if d >= rmin and d <= rmax:
			return p
	return Vector3(2 * Cfg.B + 9.0, 0, -2 * Cfg.B + 9.0)


func start_mission() -> void:
	m_active = true
	m_step = 0
	m_timer = -1.0
	m_type = randi() % 3
	var base := player.global_position
	if m_type == 0:
		m_title = "REPARTIDOR"
		m_text = "Recoge el paquete en el marcador amarillo"
		m_pos = random_corner(base, 90.0, 280.0)
		m_reward = 450
	elif m_type == 1:
		m_title = "ATRACO A LA TIENDA"
		m_text = "Ve a la tienda (marcador) y atraca la caja"
		m_pos = random_corner(base, 90.0, 280.0)
		m_reward = 1500
	else:
		m_title = "ENCARGO: COCHE DEPORTIVO"
		var s := road_spot(base, 90.0, 260.0, Cfg.LANE)
		if s.is_empty():
			m_active = false
			m_wait = 5.0
			return
		m_car = spawn_car(s.pos, s.dir, Cfg.PARKED, 1, false, Color(1.0, 0.75, 0.1))
		m_pos = s.pos
		m_text = "Roba el coche deportivo dorado (marcador)"
		m_reward = 1000
	msg("Nueva misión: " + m_title, Color(1, 0.9, 0.3))
	audio.play("click", 1.5)


func update_mission(dt: float) -> void:
	if not m_active:
		m_wait -= dt
		marker.visible = false
		if m_wait <= 0.0:
			start_mission()
		return
	if m_type == 2 and m_step == 0 and m_car != null:
		m_pos = m_car.global_position
	marker.visible = true
	marker.global_position = Vector3(m_pos.x, 0.0, m_pos.z)
	if m_timer > 0.0:
		m_timer -= dt
		if m_timer <= 0.0:
			fail_mission("Se acabó el tiempo")
			return
	var pp := player.global_position
	var d := Vector2(pp.x - m_pos.x, pp.z - m_pos.z).length()
	if m_type == 0:
		if m_step == 0 and d < 4.0:
			m_step = 1
			m_pos = random_corner(pp, 120.0, 300.0)
			m_text = "Entrega el paquete EN COCHE antes de que acabe el tiempo"
			m_timer = 120.0
			audio.play("cash")
		elif m_step == 1 and d < 6.0 and in_car != null:
			finish_mission()
	elif m_type == 1:
		if m_step == 0 and d < 4.0:
			m_step = 1
			add_heat(7.0)
			money += 800
			m_pos = random_corner(pp, 150.0, 320.0)
			m_text = "¡Policía! Despístala y llega al escondite"
			audio.play("cash")
			msg("¡Has atracado la tienda! +$800", Color(0.5, 1, 0.4))
		elif m_step == 1 and d < 6.0 and wanted == 0:
			finish_mission()
	else:
		if m_car == null or m_car.mode == Cfg.WRECK:
			fail_mission("El coche ha sido destruido")
			return
		if m_step == 0 and in_car == m_car:
			m_step = 1
			add_heat(3.0)
			m_pos = random_corner(pp, 150.0, 320.0)
			m_text = "Llévalo al garaje (marcador) sin destrozarlo"
			m_timer = 150.0
		elif m_step == 1 and d < 7.0 and in_car == m_car:
			finish_mission()


func finish_mission() -> void:
	money += m_reward
	armor = minf(100.0, armor + 40.0)
	ammo += 24
	m_done += 1
	msg("MISIÓN SUPERADA  +$%d" % m_reward, Color(1, 0.9, 0.2))
	audio.play("pass")
	m_active = false
	m_wait = 10.0
	m_car = null


func fail_mission(reason: String) -> void:
	msg("Misión fallida: " + reason, Color(1, 0.4, 0.4))
	audio.play("fail", 1.0, -6.0)
	m_active = false
	m_wait = 10.0
	m_car = null
