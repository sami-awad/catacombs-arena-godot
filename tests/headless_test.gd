extends Node
## Headless checks: 12-player tick cost, snapshot bandwidth, fire-threshold
## latency, map collision, weapon filtering and the two-slot rule.

var out: Array = []


func log_line(s: String) -> void:
	out.append(s)
	print(s)


func _ready() -> void:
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
	p.fire_cd = 0.0
	hud.set_stick("aim", Vector2(0.55, 0.0))
	arena._host_tick(dt)
	var after_low := int(p.ammo["smg"])
	hud.set_stick("aim", Vector2(0.96, 0.0))
	var frames := 0
	while frames < 10:
		frames += 1
		arena._host_tick(dt)
		if int(p.ammo["smg"]) < after_low:
			break
	log_line("fire_latency_ticks=%d (%.1f ms at 60 fps)" % [frames, frames * 16.67])
	log_line("rounds_fired_below_threshold=%d (0 is correct)" % (200 - after_low))
	log_line("rounds_fired_after_crossing=%d" % (after_low - int(p.ammo["smg"])))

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
