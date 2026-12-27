extends Node
## Joins, plays 2.5 s, then leaves mid-match (drop test).

func _ready() -> void:
	await get_tree().process_frame
	var err := Net.join_game("127.0.0.1", "Dropper")
	print("QUICK_JOIN=%s" % ("ok" if err == "" else err))
	var t := 0.0
	while t < 12.0 and Net.roster.size() < 2:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
	Net.in_game = true
	var arena := Arena.new()
	add_child(arena)
	var hud := GameHud.new()
	add_child(hud)
	hud.arena = arena
	arena.hud = hud
	await get_tree().create_timer(2.5).timeout
	print("QUICK_LEAVING")
	Net.reset()
	get_tree().quit()
