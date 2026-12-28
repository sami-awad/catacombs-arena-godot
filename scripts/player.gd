class_name Player
extends CharacterBody2D
## One fighter. The host runs step() for everybody; a client runs step() only
## for its own player (prediction) and lerps the rest from snapshots.

const SELF_W := 26.0
const SELF_H := 46.0

static var _frames_cache := {}
static var _wjson := {}

var id := 1
var slot := 0
var team := 0
var palette := "team_blue"
var display_name := "Player"
var is_local := false
var is_bot := false

var hp := 100.0
var fuel := 100.0
var alive := true
var aim := 0.0
var facing := 1
var weapons := ["pistol", ""]
var slot_idx := 0
var ammo := {"pistol": 9999}
var mag := {"pistol": 12}
var reloading := 0.0
var reload_total := 1.0
var reload_wid := ""
var score := 0
var deaths := 0
var respawn_t := 0.0
var fire_cd := 0.0
var fuel_idle := 0.0
var spawn_protect := 0.0
var last_attacker := 0

var arena: Node = null
var sprite: AnimatedSprite2D
var weapon_sprite: Sprite2D
var jet_snd: AudioStreamPlayer2D
var flame: CPUParticles2D
var jet_fire: AnimatedSprite2D
var shadow: Sprite2D
var camera: Camera2D

var _prev_jump := false
var _prev_fire := false
var _anim := "idle"
var net_pos := Vector2.ZERO
var net_vel := Vector2.ZERO


static func frames_for(pal: String) -> SpriteFrames:
	if _frames_cache.has(pal):
		return _frames_cache[pal]
	var sf := SpriteFrames.new()
	var tex: Texture2D = load("res://assets/sprites/player_%s.png" % pal)
	var man = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/player_atlas.json"))
	var cell: int = int(man["cell"])
	var cols: int = int(man["cols"])
	for anim in man["anims"]:
		var d: Dictionary = man["anims"][anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(d["fps"]))
		sf.set_animation_loop(anim, bool(d["loop"]))
		for i in int(d["count"]):
			var idx := int(d["start"]) + i
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2((idx % cols) * cell, (idx / cols) * cell, cell, cell)
			sf.add_frame(anim, at)
	_frames_cache[pal] = sf
	return sf


static func weapon_meta(id: String) -> Dictionary:
	if _wjson.is_empty():
		_wjson = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/weapons.json"))
	return _wjson.get(id, {"origin": [20, 20], "muzzle": [30, 20]})


func setup(pid: int, pslot: int, pteam: int, pal: String, nm: String) -> void:
	id = pid
	slot = pslot
	team = pteam
	palette = pal
	display_name = nm


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 6.0
	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = SELF_W * 0.5
	cap.height = SELF_H
	cs.shape = cap
	cs.position = Vector2(0, -SELF_H * 0.5 + 2)
	add_child(cs)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames_for(palette)
	sprite.offset = Vector2(0, -38)
	sprite.play("idle")
	add_child(sprite)
	weapon_sprite = Sprite2D.new()
	weapon_sprite.texture = load("res://assets/sprites/w_%s.png" % weapons[0])
	weapon_sprite.z_index = 3
	add_child(weapon_sprite)
	shadow = Sprite2D.new()
	shadow.texture = load("res://assets/sprites/shadow.png")
	shadow.position = Vector2(0, -2)
	shadow.z_index = -2
	shadow.scale = Vector2(0.95, 0.9)
	add_child(shadow)
	flame = Fx.jet_flame()
	flame.position = Vector2(-12, -6)
	add_child(flame)
	jet_fire = AnimatedSprite2D.new()
	var jf := SpriteFrames.new()
	jf.add_animation("burn")
	jf.set_animation_speed("burn", 14.0)
	for i in 3:
		jf.add_frame("burn", load("res://assets/sprites/flame_%d.png" % i))
	jet_fire.sprite_frames = jf
	jet_fire.position = Vector2(-9, -4)
	jet_fire.rotation = PI
	jet_fire.scale = Vector2(0.9, 0.9)
	jet_fire.z_index = 1
	jet_fire.visible = false
	add_child(jet_fire)
	jet_snd = AudioStreamPlayer2D.new()
	jet_snd.stream = Sfx.loop_stream("jetpack")
	jet_snd.volume_db = -14.0
	jet_snd.max_distance = 900.0
	add_child(jet_snd)
	_refresh_weapon_visual()


func is_player() -> bool:
	return true


func set_weapons(a: String, b: String, idx: int) -> void:
	weapons[0] = a
	weapons[1] = b
	slot_idx = clampi(idx, 0, 1)
	_init_ammo(a)
	if b != "":
		_init_ammo(b)
	_refresh_weapon_visual()


func _init_ammo(wid: String) -> void:
	if wid == "" or ammo.get(wid) != null:
		return
	var w := Cfg.weapon(wid)
	ammo[wid] = int(w["ammo"])
	mag[wid] = int(w["mag"])


func give_weapon(wid: String, replace_slot: int) -> void:
	_init_ammo(wid)
	weapons[replace_slot] = wid
	slot_idx = replace_slot
	_refresh_weapon_visual()


func has_weapon(wid: String) -> bool:
	return weapons[0] == wid or weapons[1] == wid


func _refresh_weapon_visual() -> void:
	var wid: String = weapons[slot_idx]
	if wid == "":
		weapon_sprite.visible = false
		return
	weapon_sprite.visible = true
	weapon_sprite.texture = load("res://assets/sprites/w_%s.png" % wid)


func current_weapon() -> String:
	return weapons[slot_idx]


# ---------------- simulation (host + local prediction) ----------------
func step(inp: Dictionary, delta: float) -> void:
	if not alive:
		respawn_t -= delta
		return
	fire_cd = max(0.0, fire_cd - delta)
	if reloading > 0.0:
		reloading = maxf(0.0, reloading - delta)
		if reloading == 0.0:
			_finish_reload()
	spawn_protect = max(0.0, spawn_protect - delta)

	var mx := clampf(float(inp.get("mx", 0.0)), -1.0, 1.0)
	var ax := float(inp.get("ax", 0.0))
	var ay := float(inp.get("ay", 0.0))
	var amag := sqrt(ax * ax + ay * ay)

	# analogue move: short drag walks, full extension runs
	var target := 0.0
	if absf(mx) > Tune.move_deadzone:
		var mag := clampf((absf(mx) - Tune.move_deadzone) / (1.0 - Tune.move_deadzone), 0.0, 1.0)
		var curved := pow(mag, Tune.move_curve_exp)
		target = signf(mx) * lerpf(Tune.walk_speed, Tune.run_speed, curved)
	var accel := Tune.accel_ground if is_on_floor() else Tune.accel_air
	if absf(target) > 1.0:
		velocity.x = move_toward(velocity.x, target, accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, Tune.friction * delta)

	if amag > Tune.aim_deadzone:
		aim = atan2(ay, ax)
		facing = 1 if ax >= 0.0 else -1

	# jump
	var jump := bool(inp.get("jump", false))
	if jump and not _prev_jump and is_on_floor():
		velocity.y = Tune.jump_velocity
		Sfx.play("click", global_position, -18.0)
	_prev_jump = jump

	# jetpack
	var jet := bool(inp.get("jet", false))
	var jetting := false
	if jet and fuel > 0.5:
		velocity.y = maxf(velocity.y - Tune.jet_accel * delta, Tune.jet_max_up)
		fuel = maxf(0.0, fuel - Tune.fuel_drain * delta)
		fuel_idle = 0.0
		jetting = true
	else:
		fuel_idle += delta
		if fuel_idle > Tune.fuel_regen_delay:
			fuel = minf(Tune.fuel_max, fuel + Tune.fuel_regen * delta)
	if reloading > 0.0:
		jetting = jetting
	flame.emitting = jetting
	jet_fire.visible = jetting
	if jetting and not jet_fire.is_playing():
		jet_fire.play("burn")
	if jetting and not jet_snd.playing:
		jet_snd.play()
	elif not jetting and jet_snd.playing:
		jet_snd.stop()

	velocity.y = minf(velocity.y + Tune.gravity * delta, Tune.max_fall)

	# swap slots
	if bool(inp.get("swap", false)) and weapons[1] != "":
		slot_idx = 1 - slot_idx
		_refresh_weapon_visual()

	# trigger: right stick past the threshold fires, held keeps firing
	var want_fire := bool(inp.get("fire", false))
	if want_fire and fire_cd <= 0.0:
		fire()
	_prev_fire = want_fire

	move_and_slide()
	if global_position.y > 2400.0:
		global_position = Vector2(global_position.x, 100.0)
		velocity = Vector2.ZERO


func fire() -> void:
	var wid := current_weapon()
	if wid == "":
		return
	var w := Cfg.weapon(wid)
	if reloading > 0.0:
		return
	if int(mag.get(wid, 0)) <= 0:
		start_reload()
		return
	mag[wid] = int(mag[wid]) - 1
	if int(mag[wid]) <= 0:
		start_reload()
	fire_cd = 60.0 / float(w["rpm"])
	var dir := Vector2(cos(aim), sin(aim))
	var muzzle_pos := global_position + Vector2(0, -36) + dir * 30.0

	if bool(w["melee"]):
		Fx.flash(get_parent(), muzzle_pos, aim, 0)
		Sfx.play("blade", global_position)
		if arena != null and arena.is_host:
			arena.melee_sweep(self, global_position + Vector2(0, -34), dir, float(w["reach"]), float(w["dmg"]))
		return

	for i in int(w["pellets"]):
		var spread := deg_to_rad(float(w["spread"]))
		var a := aim + randf_range(-spread, spread)
		var d := Vector2(cos(a), sin(a))
		var speed := float(w["speed"]) * randf_range(0.96, 1.04)
		if arena != null:
			arena.spawn_projectile(muzzle_pos, d, speed, float(w["dmg"]), id, team,
				wid == "rocket", wid == "rocket")
	Fx.flash(get_parent(), muzzle_pos, aim, int(w["flash"]))
	if wid != "rocket":
		Fx.shell(get_parent(), global_position + Vector2(-facing * 8, -34), dir)
	Sfx.play(String(w["sound"]), global_position)
	if is_local and camera != null:
		camera.add_shake(float(w["kick"]) * 0.06)
	velocity.x -= dir.x * float(w["kick"]) * 0.5
	if arena != null:
		Net.send_event("shot", {"id": id, "pos": [muzzle_pos.x, muzzle_pos.y], "a": aim,
			"w": wid}, false)


func start_reload() -> void:
	var wid := current_weapon()
	if wid == "" or reloading > 0.0:
		return
	var w := Cfg.weapon(wid)
	var cap := int(w["mag"])
	if cap > 9000:
		return
	if int(mag.get(wid, 0)) >= cap:
		return
	if int(ammo.get(wid, 0)) <= 0:
		Sfx.play("click", global_position, -12.0)
		return
	reloading = float(w["reload"])
	reload_total = reloading
	reload_wid = wid
	Sfx.play("reload", global_position, -4.0)


func _finish_reload() -> void:
	var wid := reload_wid
	reloading = 0.0
	reload_wid = ""
	if wid == "":
		return
	var cap := int(Cfg.weapon(wid)["mag"])
	var need := cap - int(mag.get(wid, 0))
	var have := int(ammo.get(wid, 0))
	var take := mini(need, have)
	mag[wid] = int(mag.get(wid, 0)) + take
	ammo[wid] = have - take


func take_damage(amount: float, from_id: int) -> void:
	if not alive or spawn_protect > 0.0:
		return
	if arena != null and arena.is_host:
		hp -= amount
		last_attacker = from_id
		Net.send_event("hurt", {"id": id, "hp": hp, "from": from_id})
		arena.note_hit(self, from_id)
		Sfx.play("hurt", global_position, -6.0)
		if hp <= 0.0:
			arena.kill_player(self, from_id)


func apply_hurt(hp_left: float) -> void:
	hp = hp_left
	sprite.modulate = Color(2.0, 0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 1, 1), 0.18)


func die() -> void:
	alive = false
	deaths += 1
	respawn_t = Tune.respawn_time
	sprite.play("death")
	sprite.modulate = Color(1, 1, 1, 0.85)
	collision_layer = 0
	flame.emitting = false
	jet_snd.stop()
	weapon_sprite.visible = false


func respawn(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	hp = Tune.max_hp
	fuel = Tune.fuel_max
	alive = true
	respawn_t = 0.0
	spawn_protect = Tune.spawn_protect
	collision_layer = 2
	sprite.modulate = Color(1, 1, 1)
	sprite.play("idle")
	weapon_sprite.visible = weapons[slot_idx] != ""
	Sfx.play("spawn", global_position, -8.0)


# ---------------- presentation ----------------
func _process(delta: float) -> void:
	if alive:
		var spd := absf(velocity.x)
		var want := "idle"
		if not is_on_floor():
			want = "jet" if flame.emitting else ("jump" if velocity.y < 0 else "fall")
		elif spd > 30.0:
			want = "run"
		if want != _anim:
			_anim = want
			sprite.play(want)
		if want == "run":
			sprite.speed_scale = clampf(spd / Tune.run_speed, 0.6, 1.6)
		else:
			sprite.speed_scale = 1.0
	sprite.flip_h = facing < 0
	weapon_sprite.flip_h = facing < 0
	weapon_sprite.flip_v = facing < 0
	var wid := current_weapon()
	if wid != "":
		var meta := weapon_meta(wid)
		var o: Array = meta["origin"]
		weapon_sprite.flip_v = facing < 0
		weapon_sprite.flip_h = false
		weapon_sprite.rotation = aim
		weapon_sprite.position = Vector2(0, -36) + Vector2(cos(aim), sin(aim)) * 12.0
		weapon_sprite.offset = Vector2(-float(o[0]), -float(o[1]))
	if shadow != null:
		var air := clampf(1.0 - (0.0 - 0.0), 0.0, 1.0)
		shadow.scale = Vector2(0.95, 0.9) * lerpf(1.0, 0.55, clampf(absf(velocity.y) / 900.0, 0.0, 1.0))


func snapshot_arr() -> Array:
	var wi0 := Cfg.WEAPON_ORDER.find(weapons[0])
	var wi1 := Cfg.WEAPON_ORDER.find(weapons[1])
	var wid := current_weapon()
	var mag_now := int(mag.get(wid, 0))
	var res_now := int(ammo.get(wid, 0))
	var rel := -1.0
	if reloading > 0.0 and reload_total > 0.0:
		rel = 1.0 - reloading / reload_total
	return [global_position.x, global_position.y, velocity.x, velocity.y, aim,
		hp, fuel, (1 if alive else 0), wi0, wi1, slot_idx, score, deaths,
		mag_now, rel, res_now]


func apply_snapshot(a: Array, smooth: float) -> void:
	net_pos = Vector2(float(a[0]), float(a[1]))
	net_vel = Vector2(float(a[2]), float(a[3]))
	if is_local:
		# prediction: only correct hard disagreements
		if global_position.distance_to(net_pos) > 90.0:
			global_position = net_pos
			velocity = net_vel
	else:
		global_position = global_position.lerp(net_pos + net_vel * 0.02, smooth)
		velocity = net_vel
	aim = float(a[4])
	hp = float(a[5])
	fuel = float(a[6])
	var was_alive := alive
	alive = int(a[7]) == 1
	score = int(a[11])
	deaths = int(a[12])
	var w0 := "" if int(a[8]) < 0 else String(Cfg.WEAPON_ORDER[int(a[8])])
	var w1 := "" if int(a[9]) < 0 else String(Cfg.WEAPON_ORDER[int(a[9])])
	if w0 != weapons[0] or w1 != weapons[1]:
		set_weapons(w0, w1, int(a[10]))
	if a.size() >= 16:
		var cw := current_weapon()
		if cw != "":
			mag[cw] = int(a[13])
			ammo[cw] = int(a[15])
			var rf := float(a[14])
			var rt := float(Cfg.weapon(cw)["reload"])
			if rf < 0.0:
				reloading = 0.0
				reload_wid = ""
			else:
				reloading = (1.0 - clampf(rf, 0.0, 1.0)) * rt
				reload_total = rt
				reload_wid = cw
	if was_alive and not alive:
		sprite.play("death")
		collision_layer = 0
	elif not was_alive and alive:
		respawn(global_position)
