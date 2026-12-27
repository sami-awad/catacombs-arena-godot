extends Node
## Host-authoritative LAN networking: ENet transport, UDP host discovery,
## roster sync, 20 Hz snapshots down and 60 Hz inputs up.

signal roster_changed
signal match_started(settings: Dictionary)
signal snapshot(data: Dictionary)
signal game_event(kind: String, data: Dictionary)
signal disconnected(reason: String)
signal hosts_changed

const PORT := 47800
const DISCOVERY_PORT := 47801
const MAX_CLIENTS := 11
const SNAP_HZ := 20.0

var is_host := false
var local_id := 1
var in_game := false
var roster := {}          # id -> {name, team, slot, bot, ready}
var hosts := []           # [{name, ip, players, max}]
var nick := "Player"
var last_ping := 0
var rtt_ms := 0

var _inputs := {}         # peer_id -> latest input dict (host side)
var _beacon := 0.0
var _udp_send: PacketPeerUDP
var _udp_listen: PacketPeerUDP
var _ping_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if is_host and in_game == false:
		_beacon += delta
		if _beacon > 1.0:
			_beacon = 0.0
			_send_beacon()
	elif is_host == false and _udp_listen != null:
		_poll_beacon()
	if in_game == false and is_host == false and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		_ping_t += delta
		if _ping_t > 2.0:
			_ping_t = 0.0
			if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
				rpc_id(1, "ping_up", Time.get_ticks_msec())


# ---------------- hosting ----------------
func host_game(player_name: String) -> String:
	nick = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_CLIENTS)
	if err != OK:
		return "Cannot host on port %d (error %d)" % [PORT, err]
	multiplayer.multiplayer_peer = peer
	is_host = true
	local_id = 1
	roster = {}
	_add_member(1, nick, false)
	_hook()
	_udp_send = PacketPeerUDP.new()
	_udp_send.set_broadcast_enabled(true)
	_udp_send.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	roster_changed.emit()
	return ""


func join_game(ip: String, player_name: String) -> String:
	nick = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		return "Cannot reach %s (error %d)" % [ip, err]
	multiplayer.multiplayer_peer = peer
	is_host = false
	_hook()
	return ""


func start_discovery() -> void:
	if _udp_listen == null:
		_udp_listen = PacketPeerUDP.new()
		var err := _udp_listen.bind(DISCOVERY_PORT)
		if err != OK:
			_udp_listen = null
			return


func stop_discovery() -> void:
	if _udp_listen != null:
		_udp_listen.close()
		_udp_listen = null


func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.") and not a.begins_with("172.17."):
			if not a.contains(":"):
				out.append(a)
	return out


func _send_beacon() -> void:
	if _udp_send == null:
		return
	var info := {"name": nick, "players": roster.size(), "max": Cfg.max_players, "port": PORT}
	_udp_send.put_packet(JSON.stringify(info).to_utf8_buffer())


func _poll_beacon() -> void:
	var found := false
	while _udp_listen.get_available_packet_count() > 0:
		var pkt := _udp_listen.get_packet()
		var ip := _udp_listen.get_packet_ip()
		var info = JSON.parse_string(pkt.get_string_from_utf8())
		if typeof(info) != TYPE_DICTIONARY:
			continue
		var entry := {"name": str(info.get("name", "Host")), "ip": ip,
			"players": int(info.get("players", 1)), "max": int(info.get("max", 12))}
		var known := false
		for h in hosts:
			if h["ip"] == ip:
				h["players"] = entry["players"]
				h["name"] = entry["name"]
				known = true
		if not known:
			hosts.append(entry)
			found = true
	if found:
		hosts_changed.emit()


# ---------------- membership ----------------
func _hook() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_conn_failed)
		multiplayer.server_disconnected.connect(_on_server_gone)


func _add_member(id: int, player_name: String, bot: bool) -> void:
	var slot := 0
	var used := {}
	for k in roster:
		used[roster[k]["slot"]] = true
	while used.has(slot):
		slot += 1
	roster[id] = {"name": player_name, "team": slot % 2, "slot": slot, "bot": bot, "ready": bot}


func _on_peer_connected(id: int) -> void:
	if is_host:
		pass  # wait for their register call


func _on_peer_disconnected(id: int) -> void:
	if is_host and roster.has(id):
		roster.erase(id)
		_inputs.erase(id)
		roster_changed.emit()
		game_event.emit("peer_left", {"id": id})
		rpc("sync_roster", roster)


func _on_connected() -> void:
	rpc_id(1, "register", nick)


func _on_conn_failed() -> void:
	multiplayer.multiplayer_peer = null
	disconnected.emit("Could not connect to the host")


func _on_server_gone() -> void:
	var was := in_game
	multiplayer.multiplayer_peer = null
	in_game = false
	disconnected.emit("The host left the match" if was else "The host closed the lobby")


@rpc("any_peer", "call_remote", "reliable")
func register(player_name: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.size() >= Cfg.max_players:
		rpc_id(id, "rejected", "Lobby is full")
		return
	_add_member(id, player_name, false)
	roster_changed.emit()
	rpc("sync_roster", roster)


@rpc("authority", "call_remote", "reliable")
func rejected(reason: String) -> void:
	multiplayer.multiplayer_peer = null
	disconnected.emit(reason)


@rpc("authority", "call_remote", "reliable")
func sync_roster(r: Dictionary) -> void:
	roster = r
	local_id = multiplayer.get_unique_id()
	roster_changed.emit()


@rpc("any_peer", "call_remote", "unreliable")
func ping_up(sent_ms: int) -> void:
	if is_host:
		rpc_id(multiplayer.get_remote_sender_id(), "ping_down", sent_ms)


@rpc("authority", "call_remote", "unreliable")
func ping_down(sent_ms: int) -> void:
	rtt_ms = Time.get_ticks_msec() - sent_ms


func add_bots(n: int) -> void:
	if not is_host:
		return
	var id := 1000
	while n > 0:
		while roster.has(id):
			id += 1
		_add_member(id, "Bot %d" % (id - 999), true)
		id += 1
		n -= 1
	roster_changed.emit()
	rpc("sync_roster", roster)


func set_ready(state: bool) -> void:
	if is_host:
		return
	rpc_id(1, "set_ready_up", state)


@rpc("any_peer", "call_remote", "reliable")
func set_ready_up(state: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if roster.has(id):
		roster[id]["ready"] = state
		roster_changed.emit()
		rpc("sync_roster", roster)


func host_start() -> void:
	if not is_host:
		return
	in_game = true
	stop_discovery()
	rpc("begin_match", Cfg.settings_dict(), roster)
	match_started.emit(Cfg.settings_dict())


@rpc("authority", "call_remote", "reliable")
func begin_match(settings: Dictionary, r: Dictionary) -> void:
	Cfg.apply_settings(settings)
	roster = r
	local_id = multiplayer.get_unique_id()
	in_game = true
	match_started.emit(settings)


# ---------------- gameplay traffic ----------------
func send_input(input: Dictionary) -> void:
	if is_host:
		_inputs[1] = input
	else:
		rpc_id(1, "recv_input", input)


@rpc("any_peer", "call_remote", "unreliable")
func recv_input(input: Dictionary) -> void:
	if is_host:
		_inputs[multiplayer.get_remote_sender_id()] = input


func take_input(id: int) -> Dictionary:
	return _inputs.get(id, {})


func push_snapshot(data: Dictionary) -> void:
	if not is_host:
		return
	rpc("recv_snapshot", data)
	snapshot.emit(data)


@rpc("authority", "call_remote", "unreliable")
func recv_snapshot(data: Dictionary) -> void:
	snapshot.emit(data)


func send_event(kind: String, data: Dictionary, reliable := true) -> void:
	if not is_host:
		return
	if reliable:
		rpc("recv_event", kind, data)
	else:
		rpc("recv_event_unreliable", kind, data)
	game_event.emit(kind, data)


@rpc("authority", "call_remote", "reliable")
func recv_event(kind: String, data: Dictionary) -> void:
	game_event.emit(kind, data)


@rpc("authority", "call_remote", "unreliable")
func recv_event_unreliable(kind: String, data: Dictionary) -> void:
	game_event.emit(kind, data)


func reset() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	is_host = false
	in_game = false
	roster = {}
	_inputs = {}
	hosts = []
	stop_discovery()


# ---------------- weapon-drop choice ----------------
signal drop_prompt_local(wid: String)
signal choice_made(pid: int, wid: String, slot: int)


func prompt_drop(peer_id: int, wid: String) -> void:
	if not is_host:
		return
	rpc_id(peer_id, "recv_prompt", wid)


@rpc("authority", "call_remote", "reliable")
func recv_prompt(wid: String) -> void:
	drop_prompt_local.emit(wid)


func choose_slot(wid: String, slot: int) -> void:
	rpc_id(1, "choose_slot_up", wid, slot)


@rpc("any_peer", "call_remote", "reliable")
func choose_slot_up(wid: String, slot: int) -> void:
	if not is_host:
		return
	choice_made.emit(multiplayer.get_remote_sender_id(), wid, slot)
