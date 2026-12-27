extends Node
## Two-process net test, host side. Run: godot --headless --path . -- --nethost

func _ready() -> void:
	await get_tree().process_frame
	var err := Net.host_game("HostA")
	print("HOST_START=%s" % ("ok" if err == "" else err))
	var t := 0.0
	while t < 20.0 and Net.roster.size() < 2:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
	print("HOST_ROSTER=%d" % Net.roster.size())
	Net.in_game = true
	var arena := Arena.new()
	add_child(arena)
	var hud := GameHud.new()
	add_child(hud)
	hud.arena = arena
	arena.hud = hud
	await get_tree().create_timer(3.5).timeout
	print("HOST_ROSTER_AT_3S=%d TICK_AT_3S=%d" % [Net.roster.size(), arena.tick])
	await get_tree().create_timer(2.5).timeout
	print("HOST_ROSTER_AT_6S=%d TICK_AT_6S=%d" % [Net.roster.size(), arena.tick])
	print("HOST_SNAPSHOTS=%d HOST_PLAYERS=%d HOST_TICK_US=%d" % [arena.tick, arena.players.size(), arena.tick_usec])
	var moved := false
	for id in arena.players:
		var p: Player = arena.players[id]
		if id != 1 and p.global_position.distance_to(Vector2(160, 1700)) > 20.0:
			moved = true
	print("HOST_SAW_CLIENT_MOVE=%s" % str(moved))
	print("HOST_DONE")
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
