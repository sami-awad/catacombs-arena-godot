class_name Arena
extends Node2D
## Builds the Catacombs map, owns the match: spawns, pickups, the host
## simulation loop, snapshots, rounds and rematches.

signal round_finished(summary: Dictionary)
signal drop_prompt(wid: String)

const SNAP_DT := 0.05
const CRATE_RESPAWN := 9.0

var is_host := false
var players := {}
var brains := {}
var map_data := {}
var bounds := Rect2(0, 0, 3584, 1920)
var time_left := 240.0
var state := 0            # 0 = playing, 1 = round over
var winner := ""
var tick := 0
var hud: Node = null
var cam: ArenaCamera
var local: Player = null
var team_score := [0, 0]
var killfeed: Array = []

var _snap_acc := 0.0
var last_snapshot := {}
var tick_usec := 0
var _lights: Array = []
var _flick := 0.0
var _map_sprite: Sprite2D
var _solids: StaticBody2D
var _pickup_root: Node2D
var _proj_root: Node2D
var _fx_root: Node2D
var _crate_spots: Array = []
var _crate_timers := {}


func _ready() -> void:
	is_host = Net.is_host
	name = "Arena"
	# depth: two parallax layers behind the play field, then the map itself
	var pb := ParallaxBackground.new()
	add_child(pb)
	var far := ParallaxLayer.new()
	far.motion_scale = Vector2(0.22, 0.22)
	far.motion_mirroring = Vector2(1024, 1024)
	var fs := Sprite2D.new()
	fs.texture = load("res://assets/bg/bg_far.png")
	fs.centered = false
	far.add_child(fs)
	pb.add_child(far)
	var mid := ParallaxLayer.new()
	mid.motion_scale = Vector2(0.5, 0.5)
	mid.motion_mirroring = Vector2(1024, 1024)
	var ms := Sprite2D.new()
	ms.texture = load("res://assets/bg/bg_mid.png")
	ms.centered = false
	mid.add_child(ms)
	pb.add_child(mid)
	_map_sprite = Sprite2D.new()
	_map_sprite.centered = false
	_map_sprite.z_index = -10
	add_child(_map_sprite)
	# a screen-pinned frame of broken arches and chains above the world
	var fg := CanvasLayer.new()
	fg.layer = 2
	var frame := TextureRect.new()
	frame.texture = load("res://assets/bg/bg_frame.png")
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fg.add_child(frame)
	add_child(fg)
	# ambient darkness so the torches actually light the stone
	var amb := CanvasModulate.new()
	amb.color = Color(0.95, 0.93, 1.0)
	add_child(amb)
	_solids = StaticBody2D.new()
	_solids.collision_layer = 1
	_solids.collision_mask = 0
	add_child(_solids)
	_fx_root = Node2D.new()
	_fx_root.z_index = 4
	add_child(_fx_root)
	_proj_root = Node2D.new()
	_proj_root.z_index = 5
	add_child(_proj_root)
	_pickup_root = Node2D.new()
	add_child(_pickup_root)
	_build_map()
	_spawn_roster()
	_build_pickups()
	cam = ArenaCamera.new()
	cam.bounds = bounds
	add_child(cam)
	if local != null:
		cam.target = local
		cam.make_current()
	time_left = Cfg.time_limit
	Net.game_event.connect(_on_event)
	Net.snapshot.connect(_on_snapshot)
	Net.roster_changed.connect(_on_roster)


func _build_map() -> void:
	var txt := FileAccess.get_file_as_string("res://assets/bg/map_catacombs.json")
	map_data = JSON.parse_string(txt)
	var tex: Texture2D = load(String(map_data["image"]))
	_map_sprite.texture = tex
	bounds = Rect2(0, 0, float(map_data["w"]) * float(map_data["tile"]),
		float(map_data["h"]) * float(map_data["tile"]))
	var tile := float(map_data["tile"])
	for r in map_data["solids"]:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(float(r[2]) * tile, float(r[3]) * tile)
		cs.shape = sh
		cs.position = Vector2(float(r[0]) * tile + sh.size.x * 0.5,
			float(r[1]) * tile + sh.size.y * 0.5)
		_solids.add_child(cs)
	for t in map_data["torches"]:
		var l := PointLight2D.new()
		l.texture = load("res://assets/sprites/light_soft.png")
		l.texture_scale = 1.9
		l.energy = 1.5
		l.color = Color(1.0, 0.72, 0.42)
		l.position = Vector2(float(t[0]), float(t[1]))
		add_child(l)
		_lights.append(l)
	# a soft vignette above the world, below the HUD
	var vl := CanvasLayer.new()
	vl.layer = 4
	var tr := TextureRect.new()
	tr.texture = load("res://assets/ui/vignette.png")
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vl.add_child(tr)
	add_child(vl)


func _spawn_roster() -> void:
	for id in Net.roster:
		_add_player(int(id), Net.roster[id])
	if local == null and Net.roster.has(1):
		local = players.get(1)


func spawn_point_for(pid: int) -> Vector2:
	## Teams spawn on their own side of the map, and never next to an enemy.
	var spawns: Array = map_data["spawns"]
	var mid := bounds.size.x * 0.5
	var pool: Array = []
	if Cfg.mode == 1 and players.has(pid):
		var team: int = players[pid].team
		for sp in spawns:
			var left: bool = float(sp[0]) < mid
			if (team == 0 and left) or (team == 1 and not left):
				pool.append(sp)
	if pool.is_empty():
		pool = spawns
	var best: Array = pool[0]
	var best_d := -1.0
	for sp in pool:
		var d := 1e9
		for other in players:
			if other == pid:
				continue
			var o: Player = players[other]
			if not o.alive:
				continue
			if Cfg.mode == 1 and o.team == players[pid].team:
				continue
			d = minf(d, o.global_position.distance_to(Vector2(float(sp[0]), float(sp[1]))))
		if d > best_d:
			best_d = d
			best = sp
	return Vector2(float(best[0]), float(best[1]) - 4.0)


func _add_player(id: int, info: Dictionary) -> void:
	if players.has(id):
		return
	var p := Player.new()
	var pal: String = Cfg.palette_for(int(info["team"]), int(info["slot"]))
	p.setup(id, int(info["slot"]), int(info["team"]), pal, String(info["name"]))
	var spawns: Array = map_data["spawns"]
	var sp: Array = spawns[int(info["slot"]) % spawns.size()]
	p.global_position = Vector2(float(sp[0]), float(sp[1]) - 4.0)
	p.arena = self
	p.is_local = (id == Net.local_id)
	p.is_bot = bool(info.get("bot", false))
	add_child(p)
	players[id] = p
	if p.is_bot:
		brains[id] = BotBrain.new()
		p.set_weapons(Cfg.enabled_list()[0], "", 0)
	if p.is_local:
		local = p


func _build_pickups() -> void:
	if not is_host:
		return
	var list := Cfg.enabled_list()
	var spots: Array = map_data["weapon_spawns"]
	for i in spots.size():
		var wid: String = list[i % list.size()]
		_spawn_crate(i, wid)


func _spawn_crate(spot: int, wid: String) -> void:
	var spots: Array = map_data["weapon_spawns"]
	var sp: Array = spots[spot]
	var c := Pickup.new()
	c.weapon_id = wid
	c.arena = self
	c.position = Vector2(float(sp[0]), float(sp[1]) - 26.0)
	_pickup_root.add_child(c)
	_crate_timers[spot] = 0.0


# ---------------- host simulation ----------------
func _process(delta: float) -> void:
	_flick += delta
	for i in _lights.size():
		var l: PointLight2D = _lights[i]
		var f := 0.86 + 0.14 * sin(_flick * (6.0 + i * 0.7) + i) + randf_range(-0.03, 0.03)
		l.energy = 1.5 * f


func _physics_process(delta: float) -> void:
	if hud == null:
		return
	if is_host:
		_host_tick(delta)
	else:
		_client_tick(delta)


func _host_tick(delta: float) -> void:
	var _t0 := Time.get_ticks_usec()
	if state == 0:
		time_left = maxf(0.0, time_left - delta)
	for id in players.keys():
		var p: Player = players[id]
		var inp: Dictionary
		if p.is_local:
			inp = hud.input_state()
		elif p.is_bot:
			inp = brains[id].think(p, self, delta)
		else:
			inp = Net.take_input(id)
		if p.alive:
			p.step(inp, delta)
		else:
			p.respawn_t -= delta
			if p.respawn_t <= 0.0 and state == 0:
				p.respawn(spawn_point_for(p.id))
	for spot in _crate_timers.keys():
		if _crate_timers[spot] > 0.0:
			_crate_timers[spot] -= delta
			if _crate_timers[spot] <= 0.0:
				var list := Cfg.enabled_list()
				_spawn_crate(int(spot), list[int(spot) % list.size()])
	_snap_acc += delta
	if _snap_acc >= SNAP_DT:
		_snap_acc = 0.0
		_push_snapshot()
	if state == 0 and (time_left <= 0.0 or _score_reached()):
		_end_round()
	tick_usec = Time.get_ticks_usec() - _t0


func _score_reached() -> bool:
	if Cfg.mode == 1:
		return team_score[0] >= Cfg.score_limit or team_score[1] >= Cfg.score_limit
	for id in players:
		if players[id].score >= Cfg.score_limit:
			return true
	return false


func _client_tick(delta: float) -> void:
	if local == null:
		return
	var inp: Dictionary = hud.input_state()
	if local.alive:
		local.step(inp, delta)
	Net.send_input(inp)


func _push_snapshot() -> void:
	tick += 1
	# packed: one int id per player plus a flat float array, 16 floats each.
	var ids := PackedInt32Array()
	var vals := PackedFloat32Array()
	for id in players:
		var p: Player = players[id]
		var a: Array = p.snapshot_arr()
		ids.append(int(id))
		for v in a:
			vals.append(float(v))
	var d := {"t": tick, "tm": time_left, "st": state, "win": winner,
		"ts": team_score.duplicate(), "ids": ids, "v": vals}
	last_snapshot = d
	Net.push_snapshot(d)
	_apply_net_state(d)


func _on_snapshot(d: Dictionary) -> void:
	if is_host:
		return
	_apply_net_state(d)


func _apply_net_state(d: Dictionary) -> void:
	time_left = float(d.get("tm", time_left))
	team_score = d.get("ts", team_score)
	var was := state
	state = int(d.get("st", state))
	winner = String(d.get("win", winner))
	var ids: PackedInt32Array = d.get("ids", PackedInt32Array())
	var vals: PackedFloat32Array = d.get("v", PackedFloat32Array())
	var stride := 16
	for i in ids.size():
		var pid := int(ids[i])
		if not players.has(pid):
			continue
		var base := i * stride
		if base + stride > vals.size():
			break
		var arr := []
		for k in stride:
			arr.append(vals[base + k])
		players[pid].apply_snapshot(arr, 0.35)
	if was == 0 and state == 1:
		_show_round_end()


# ---------------- combat ----------------
func spawn_projectile(pos: Vector2, dir: Vector2, speed: float, dmg: float,
		owner_id: int, team: int, rocket: bool, _is_rocket: bool) -> void:
	var pr := Projectile.new()
	pr.arena = self
	pr.setup(pos, dir, speed, dmg, owner_id, team, rocket)
	if rocket:
		pr.splash = Cfg.weapon("rocket")["splash"]
		pr.splash_r = Cfg.weapon("rocket")["splash_r"]
	_proj_root.add_child(pr)
	if is_host:
		Net.send_event("proj", {"p": [pos.x, pos.y], "d": [dir.x, dir.y],
			"s": speed, "o": owner_id, "t": team, "r": rocket}, false)


func explode(pos: Vector2, dmg: float, radius: float, owner_id: int, team: int) -> void:
	Fx.explosion(_fx_root, pos)
	Sfx.play("explosion", pos)
	if cam != null:
		cam.add_shake(0.9)
	if not is_host:
		return
	Net.send_event("boom", {"p": [pos.x, pos.y]}, false)
	for id in players:
		var p: Player = players[id]
		if not p.alive:
			continue
		if id == owner_id:
			continue
		if Cfg.mode == 1 and p.team == team and not Cfg.friendly_fire:
			continue
		var dist: float = p.global_position.distance_to(pos + Vector2(0, -24))
		if dist <= radius:
			var f := 1.0 - clampf(dist / radius, 0.0, 1.0)
			p.take_damage(dmg * (0.35 + 0.65 * f), owner_id)


func melee_sweep(attacker: Player, origin: Vector2, dir: Vector2, reach: float, dmg: float) -> void:
	if not is_host:
		return
	for id in players:
		var p: Player = players[id]
		if id == attacker.id or not p.alive:
			continue
		if Cfg.mode == 1 and p.team == attacker.team and not Cfg.friendly_fire:
			continue
		var to: Vector2 = p.global_position + Vector2(0, -24) - origin
		if to.length() <= reach and to.normalized().dot(dir) > 0.25:
			p.take_damage(dmg, attacker.id)


func note_hit(victim: Player, from_id: int) -> void:
	if not is_host:
		return
	Net.send_event("hit", {"to": from_id, "at": victim.id}, false)


func kill_player(victim: Player, killer_id: int) -> void:
	if not is_host:
		return
	victim.die()
	Fx.sparks(_fx_root, victim.global_position + Vector2(0, -30), 14)
	Sfx.play("death", victim.global_position)
	var killer: Player = players.get(killer_id)
	if killer != null and killer.id != victim.id:
		killer.score += 1
		if Cfg.mode == 1:
			team_score[killer.team] += 1
	Net.send_event("kill", {"v": victim.id, "k": killer_id, "vn": victim.display_name,
		"kn": killer.display_name, "ts": team_score.duplicate()})
	killfeed.append("%s  ->  %s" % [killer.display_name, victim.display_name])
	if killfeed.size() > 5:
		killfeed.pop_front()


func nearest_enemy(p: Player) -> Player:
	var best: Player = null
	var bd := 1e9
	for id in players:
		var o: Player = players[id]
		if o.id == p.id or not o.alive:
			continue
		if Cfg.mode == 1 and o.team == p.team:
			continue
		var d: float = o.global_position.distance_squared_to(p.global_position)
		if d < bd:
			bd = d
			best = o
	return best


func offer_weapon(p: Player, wid: String) -> bool:
	if not is_host:
		return false
	if p.has_weapon(wid):
		return false
	var free := -1
	for i in 2:
		if p.weapons[i] == "":
			free = i
			break
	if free >= 0:
		p.give_weapon(wid, free)
		Sfx.play("pickup", p.global_position)
		Net.send_event("pickup", {"id": p.id, "w": wid})
		return true
	if p.is_bot:
		p.give_weapon(wid, p.slot_idx)
		return true
	if p.is_local:
		drop_prompt.emit(wid)
	else:
		Net.prompt_drop(p.id, wid)
	return true


func apply_drop_choice(pid: int, wid: String, slot: int) -> void:
	var p: Player = players.get(pid)
	if p == null:
		return
	if p.has_weapon(wid):
		return
	p.give_weapon(wid, clampi(slot, 0, 1))
	Net.send_event("pickup", {"id": pid, "w": wid})


# ---------------- rounds ----------------
func _end_round() -> void:
	state = 1
	if Cfg.mode == 1:
		winner = "Blue" if team_score[0] >= team_score[1] else "Red"
	else:
		var best := 0
		var best_name := "-"
		for id in players:
			if players[id].score > best:
				best = players[id].score
				best_name = players[id].display_name
		winner = best_name
	Sfx.play("round_end", Vector2.ZERO, -2.0)
	var summary := {"winner": winner, "scores": _scores(), "teams": team_score.duplicate()}
	Net.send_event("round_end", summary)
	round_finished.emit(summary)


func _scores() -> Array:
	var out := []
	for id in players:
		out.append({"name": players[id].display_name, "score": players[id].score,
			"deaths": players[id].deaths, "team": players[id].team})
	out.sort_custom(func(a, b): return a["score"] > b["score"])
	return out


func rematch() -> void:
	if not is_host:
		return
	state = 0
	winner = ""
	team_score = [0, 0]
	time_left = Cfg.time_limit
	killfeed.clear()
	for id in players:
		var p: Player = players[id]
		p.score = 0
		p.deaths = 0
		p.respawn(spawn_point_for(p.id))
	for c in _pickup_root.get_children():
		c.queue_free()
	_crate_timers.clear()
	_build_pickups()
	Net.send_event("rematch", {})


func _show_round_end() -> void:
	pass


func _on_event(kind: String, data: Dictionary) -> void:
	match kind:
		"kill":
			team_score = data.get("ts", team_score)
			killfeed.append("%s  ->  %s" % [data.get("kn", "?"), data.get("vn", "?")])
			if killfeed.size() > 5:
				killfeed.pop_front()
			var v: Player = players.get(int(data.get("v", 0)))
			if v != null and v.alive and not is_host:
				v.die()
		"hurt":
			var p: Player = players.get(int(data.get("id", 0)))
			if p != null and not p.is_local:
				p.apply_hurt(float(data.get("hp", 100.0)))
		"proj":
			if not is_host:
				var pr := Projectile.new()
				pr.arena = self
				var pp: Array = data["p"]
				var dd: Array = data["d"]
				pr.setup(Vector2(float(pp[0]), float(pp[1])), Vector2(float(dd[0]), float(dd[1])),
					float(data["s"]), 0.0, int(data["o"]), int(data["t"]), bool(data["r"]))
				_proj_root.add_child(pr)
		"boom":
			if not is_host:
				var bp: Array = data["p"]
				Fx.explosion(_fx_root, Vector2(float(bp[0]), float(bp[1])))
				Sfx.play("explosion", Vector2(float(bp[0]), float(bp[1])))
				if cam != null:
					cam.add_shake(0.8)
		"shot":
			if not is_host:
				var sp2: Array = data.get("pos", [0, 0])
				Fx.flash(_fx_root, Vector2(float(sp2[0]), float(sp2[1])), float(data.get("a", 0.0)), 0)
		"hit":
			if int(data.get("to", 0)) == Net.local_id and hud != null:
				hud.flash_hit()
		"pickup":
			var p2: Player = players.get(int(data.get("id", 0)))
			if p2 != null:
				Sfx.play("pickup", p2.global_position)
		"round_end":
			if not is_host:
				winner = String(data.get("winner", ""))
				team_score = data.get("teams", team_score)
				_show_round_end()
		"rematch":
			if not is_host:
				state = 0
				winner = ""
				team_score = [0, 0]
				killfeed.clear()
		"peer_left":
			var gone: int = int(data.get("id", 0))
			if players.has(gone):
				players[gone].queue_free()
				players.erase(gone)
				brains.erase(gone)


func _on_roster() -> void:
	if is_host:
		return
	for id in Net.roster:
		if not players.has(int(id)):
			_add_player(int(id), Net.roster[id])
