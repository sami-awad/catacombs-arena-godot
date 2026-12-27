extends Node
## Two-process net test, client side. Run: godot --headless --path . -- --netjoin

var snaps := 0
var left := false


func _ready() -> void:
	await get_tree().process_frame
	Net.disconnected.connect(func(r: String):
		left = true
		print("CLIENT_DISCONNECTED=%s" % r))
	var err := Net.join_game("127.0.0.1", "ClientB")
	print("CLIENT_JOIN=%s" % ("ok" if err == "" else err))
	var t := 0.0
	while t < 20.0 and Net.roster.size() < 2:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
	print("CLIENT_ROSTER=%d" % Net.roster.size())
	Net.in_game = true
	var arena := Arena.new()
	add_child(arena)
	var hud := GameHud.new()
	add_child(hud)
	hud.arena = arena
	arena.hud = hud
	Net.snapshot.connect(func(_d): snaps += 1)
	await get_tree().create_timer(4.0).timeout
	print("CLIENT_SNAPSHOTS=%d CLIENT_PLAYERS=%d" % [snaps, arena.players.size()])
	var w := 0.0
	while w < 16.0 and not left:
		await get_tree().create_timer(0.2).timeout
		w += 0.2
	print("CLIENT_HOST_LEFT_HANDLED=%s" % str(left))
	print("CLIENT_DONE")
	get_tree().quit()
