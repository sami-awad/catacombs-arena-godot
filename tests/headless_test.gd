extends Node
## Headless checks: 12-player tick cost, snapshot bandwidth, fire-threshold
## latency, map collision, weapon filtering and the two-slot rule.

var out: Array = []


func log_line(s: String) -> void:
	out.append(s)
	print(s)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	Cfg.enabled = {"pistol": true, "smg": true, "shotgun": true, "rocket": true, "blade": true}
	Cfg.mode = 0
	Cfg.bots = 0
	var err := Net.host_game("Tester")
	log_line("host=%s" % ("ok" if err == "" else err))
	Net.add_bots(11)
	log_line("roster=%d" % Net.roster.size())
	Net.in_game = true

	var arena := Arena.new()
	add_child(arena)
	var hud := GameHud.new()
	add_child(hud)
	hud.arena = arena
	arena.hud = hud
	await get_tree().physics_frame
	await get_tree().physics_frame
	log_line("players=%d pickups=%d" % [arena.players.size(), arena._pickup_root.get_child_count()])

	arena.set_physics_process(false)
	var dt := 1.0 / 60.0

	# let everyone land
	for i in 120:
		arena._host_tick(dt)
	var grounded := 0
	for id in arena.players:
		if arena.players[id].is_on_floor():
			grounded += 1
	log_line("grounded_after_2s=%d/%d" % [grounded, arena.players.size()])

	# tick cost with 12 fighters
	var t0 := Time.get_ticks_usec()
	var N := 300
	for i in N:
		arena._host_tick(dt)
	var per := float(Time.get_ticks_usec() - t0) / float(N) / 1000.0
	log_line("tick_cost_ms_12p=%.3f" % per)

	# snapshot size / bandwidth
	var snap: Dictionary = arena.last_snapshot if "last_snapshot" in arena else {}
	var bytes := var_to_bytes(snap).size() if not snap.is_empty() else 0
	log_line("snapshot_bytes=%d  down_kbps_12p=%.1f" % [bytes, bytes * 20.0 * 8.0 / 1000.0])

	# fire threshold latency, bots frozen so nothing else can fire
	for id2 in arena.players:
		arena.players[id2].is_bot = false
	await get_tree().physics_frame
	var p: Player = arena.players[1]
	p.global_position = Vector2(1000, 700)
	p.velocity = Vector2.ZERO
	p.set_weapons("smg", "", 0)
	p.ammo["smg"] = 200
	p.mag["smg"] = 30
	p.reloading = 0.0
	p.fire_cd = 0.0
	hud.set_stick("aim", Vector2(0.55, 0.0))
	arena._host_tick(dt)
	var after_low := int(p.mag["smg"])
	hud.set_stick("aim", Vector2(0.96, 0.0))
	var frames := 0
	while frames < 10:
		frames += 1
		arena._host_tick(dt)
		if int(p.mag["smg"]) < after_low:
			break
	log_line("fire_latency_ticks=%d (%.1f ms at 60 fps)" % [frames, frames * 16.67])
	log_line("rounds_fired_below_threshold=%d (0 is correct)" % (30 - after_low))
	log_line("rounds_fired_after_crossing=%d" % (after_low - int(p.mag["smg"])))

	# ---- reload ----
	p.set_weapons("smg", "", 0)
	p.ammo["smg"] = 200
	p.mag["smg"] = 1
	p.reloading = 0.0
	p.fire_cd = 0.0
	hud.set_stick("aim", Vector2(0.96, 0.0))
	arena._host_tick(dt)
	hud.set_stick("aim", Vector2(0.0, 0.0))
	log_line("reload_started_after_empty=%s (%.2fs)" % [str(p.reloading > 0.0), p.reloading])
	var reload_time := float(Cfg.weapon("smg")["reload"])
	var ticks := 0
	while p.reloading > 0.0 and ticks < 300:
		arena._host_tick(dt)
		ticks += 1
	log_line("reload_ticks=%d expected=%d mag_after=%d reserve_after=%d" % [
		ticks, int(ceil(reload_time * 60.0)), int(p.mag["smg"]), int(p.ammo["smg"])])
	log_line("reload_mag_full=%s reserve_dropped=%s" % [
		str(int(p.mag["smg"]) == 30), str(int(p.ammo["smg"]) == 170)])

	# reload must not fire while it runs
	p.mag["smg"] = 5
	p.ammo["smg"] = 100
	p.start_reload()
	var mag_before := int(p.mag["smg"])
	hud.set_stick("aim", Vector2(0.99, 0.0))
	arena._host_tick(dt)
	log_line("no_fire_during_reload=%s" % str(int(p.mag["smg"]) == mag_before))
	hud.set_stick("aim", Vector2(0.0, 0.0))
	p.reloading = 0.0

	# ---- settings panel: CLOSE without SAVE must not touch the match ----
	var panel_script = load("res://scripts/settings_panel.gd")
	if panel_script != null:
		var pan = panel_script.new()
		add_child(pan)
		var before := float(Tune.run_speed)
		pan.open()
		pan._on_slide(before + 120.0, "run_speed")
		var changed := float(Tune.run_speed)
		pan.close_panel()
		var after := float(Tune.run_speed)
		log_line("settings_close_reverts=%s (changed=%.1f back_to=%.1f)" % [str(is_equal_approx(after, before)), changed, after])
		pan.open()
		pan._on_slide(before + 60.0, "run_speed")
		pan._on_save()
		var saved_on_disk := FileAccess.file_exists("user://tuning.cfg")
		pan.close_panel()
		var kept := float(Tune.run_speed)
		log_line("settings_save_keeps=%s disk=%s kept=%.1f" % [str(is_equal_approx(kept, before + 60.0)), str(saved_on_disk), kept])
		Tune.set("run_speed", before)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tuning.cfg"))
		pan.queue_free()

	# ---- HUD touch controls are gone and deaf while the panel is open ----
	var hud_script = load("res://scripts/hud.gd")
	if hud_script != null:
		var h = hud_script.new()
		h.arena = arena
		add_child(h)
		await get_tree().process_frame
		h.set_stick("move", Vector2(1, 0))
		h.set_stick("aim", Vector2(1, 0))
		var live_before: Dictionary = h.input_state()
		h._open_settings()
		var open_now: bool = h.settings_open()
		var hidden: bool = not h._btn_jet.visible and not h._move_base.visible and not h._aim_base.visible and not h._btn_jump.visible and not h._btn_swap.visible
		var deaf: Dictionary = h.input_state()
		log_line("controls_hidden_when_settings_open=%s open=%s fire_was=%s fire_now=%s move_now=%.2f" % [
			str(hidden and open_now), str(open_now), str(live_before["fire"]), str(deaf["fire"]), float(deaf["mx"])])
		h._settings.close_panel()
		var back: bool = h._btn_jet.visible and h._move_base.visible and not h.settings_open()
		log_line("controls_return_after_close=%s" % str(back))
		h.queue_free()
		await get_tree().process_frame

	# ---- bots steer around walls instead of walking into them ----
	var bot_id := 1000
	while not arena.players.has(bot_id) and bot_id < 1012:
		bot_id += 1
	if arena.players.has(bot_id):
		var bp: Player = arena.players[bot_id]
		bp.is_bot = true
		if arena.brains.has(bot_id):
			# free floor, then drop a test wall 40 px to his right with the target behind it
			bp.global_position = Vector2(16 * 64, 26 * 64 - 30)
			bp.velocity = Vector2.ZERO
			bp.fuel = 100.0
			var target: Player = arena.players[1]
			target.global_position = Vector2(20 * 64, 26 * 64 - 30)
			var wall := StaticBody2D.new()
			wall.collision_layer = 1
			var cs := CollisionShape2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(16, 260)
			cs.shape = shape
			wall.add_child(cs)
			wall.global_position = bp.global_position + Vector2(40, -60)
			arena.add_child(wall)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var out: Dictionary = arena.brains[bot_id].think(bp, arena, 0.016)
			var mx := float(out["mx"])
			# wall is to his right, so turning away means a clearly negative mx
			log_line("bot_vs_wall_jet=%s jump=%s steer=%.2f fire=%s" % [
				str(out["jet"]), str(out["jump"]), mx, str(out["fire"])])
			log_line("bot_avoided_wall=%s" % str(mx < -0.7 or bool(out["jet"]) or bool(out["jump"])))
			wall.queue_free()
			await get_tree().physics_frame

	# ---- team spawns ----
	Cfg.mode = 1
	for id3 in arena.players:
		arena.players[id3].team = 0 if int(id3) % 2 == 0 else 1
	var mid: float = arena.bounds.size.x * 0.5
	var blue_ok := true
	var red_ok := true
	for id4 in arena.players:
		var pl: Player = arena.players[id4]
		pl.alive = true
		var sp: Vector2 = arena.spawn_point_for(pl.id)
		if pl.team == 0 and sp.x > mid:
			blue_ok = false
		if pl.team == 1 and sp.x < mid:
			red_ok = false
	log_line("team_spawns_blue_left=%s red_right=%s" % [str(blue_ok), str(red_ok)])
	# no spawn on top of an enemy
	var closest := 1e9
	for id5 in arena.players:
		var a5: Player = arena.players[id5]
		var sp5: Vector2 = arena.spawn_point_for(a5.id)
		for id6 in arena.players:
			var b6: Player = arena.players[id6]
			if b6.team == a5.team or b6.id == a5.id:
				continue
			closest = minf(closest, sp5.distance_to(b6.global_position))
	log_line("closest_spawn_to_enemy_px=%d" % int(closest))
	Cfg.mode = 0

	# weapon filtering
	Cfg.enabled = {"pistol": true, "smg": false, "shotgun": false, "rocket": false, "blade": true}
	log_line("enabled_list=%s" % str(Cfg.enabled_list()))

	# two slots then the drop question
	var q: Player = arena.players[1]
	q.set_weapons("pistol", "", 0)
	log_line("give_smg_into_empty=%s" % str(arena.offer_weapon(q, "smg")))
	var got_prompt := [false]
	arena.drop_prompt.connect(func(_w): got_prompt[0] = true)
	log_line("give_shotgun_when_full=%s prompt=%s" % [str(arena.offer_weapon(q, "shotgun")), str(got_prompt[0])])
	arena.apply_drop_choice(1, "shotgun", 0)
	log_line("slots_after_drop=%s" % str(q.weapons))

	# round end on score
	q.score = Cfg.score_limit
	arena._host_tick(dt)
	log_line("round_state_after_limit=%d winner=%s" % [arena.state, arena.winner])

	print("TESTS_DONE")
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()


func _count_projectiles(arena: Arena) -> int:
	return arena._proj_root.get_child_count()
