extends Node
## Raid Matrix 联机管理器：1–4 人 UU 局域网（ENetMultiplayerPeer）。房主权威：座位表 / 准备 / 快照 / 开战种子由房主广播。
signal lobby_updated
signal state_synced(snap: Dictionary)
signal combat_started(seed_val: int, snap: Dictionary)
signal action_received(peer_id: int, action: Dictionary)
signal connection_failed(reason: String)
signal speed_synced(spd: int, is_paused: bool)

enum Mode { SOLO_ALL = 0, SOLO_AI = 1, HOST = 2, CLIENT = 3 }
const DEFAULT_PORT := 7777
const SEATS := 4
const LAN_HEADS: Array[String] = ["192.168.", "10.", "26.", "172."]

var mode: int = Mode.SOLO_ALL
var seats: Array[Dictionary] = []
var local_peer_id: int = 1
var local_name: String = "玩家"
var in_lobby: bool = true
var status_text: String = ""

static func get_lan_ips() -> Array[String]:
	var lan: Array[String] = []
	var rest: Array[String] = []
	for ip: String in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		var head_hit: bool = false
		for h: String in LAN_HEADS:
			head_hit = head_hit or ip.begins_with(h)
		(lan if head_hit else rest).append(ip)
	lan.append_array(rest)
	return lan

func is_host_or_solo() -> bool:
	return mode != Mode.CLIENT

func is_multiplayer() -> bool:
	return mode == Mode.HOST or mode == Mode.CLIENT

func is_client() -> bool:
	return mode == Mode.CLIENT

func broadcast_speed(spd: int, is_paused: bool) -> void:
	if mode == Mode.HOST and is_multiplayer():
		_rpc_speed.rpc(spd, is_paused)

func can_control_row(row: int) -> bool:
	if mode == Mode.SOLO_ALL:
		return true
	if row < 0 or row >= mini(SEATS, seats.size()):
		return false
	var s: Dictionary = seats[row]
	return not bool(s.is_ai) and int(s.peer_id) == local_peer_id

func my_row() -> int:
	if mode == Mode.SOLO_ALL:
		return 0
	for i: int in seats.size():
		if not bool(seats[i].is_ai) and int(seats[i].peer_id) == local_peer_id:
			return i
	return -1

func ai_rows() -> Array[int]:
	var out: Array[int] = []
	for i: int in seats.size():
		if bool(seats[i].is_ai):
			out.append(i)
	return out

func all_humans_ready() -> bool:
	for s: Dictionary in seats:
		if not bool(s.is_ai) and not bool(s.ready):
			return false
	return true

func start_solo(full_control: bool, picked_row: int = 0) -> void:
	disconnect_net()
	mode = Mode.SOLO_ALL if full_control else Mode.SOLO_AI
	var target: int = clampi(picked_row, 0, SEATS - 1)
	seats.clear()
	for i: int in SEATS:
		var human: bool = full_control or i == target
		seats.append(_seat(local_peer_id if human else 0, local_name if human else "", not human))
	in_lobby = false
	status_text = "单人整备"
	lobby_updated.emit()

func host_lan(port: int = DEFAULT_PORT, player_name: String = "房主", picked_row: int = 0) -> Error:
	disconnect_net()
	_attach_mp_signals()
	local_name = _clean(player_name, "房主")
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, SEATS - 1)
	if err != OK:
		return _fail("创建房间失败：端口 %d 可能被占用（%s）" % [port, error_string(err)])
	mode = Mode.HOST
	multiplayer.multiplayer_peer = peer
	local_peer_id = 1
	var target: int = clampi(picked_row, 0, SEATS - 1)
	seats.clear()
	for i: int in SEATS:
		seats.append(_seat(local_peer_id, local_name, false) if i == target else _seat(0, "", true))
	in_lobby = true
	status_text = "房间已创建 · 端口 %d" % port
	lobby_updated.emit()
	return OK

func join_lan(ip: String, port: int = DEFAULT_PORT, player_name: String = "队友") -> Error:
	disconnect_net()
	_attach_mp_signals()
	local_name = _clean(player_name, "队友")
	var host: String = ip.strip_edges()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(host, port)
	if err != OK:
		return _fail("无法连接 %s:%d（%s）" % [host, port, error_string(err)])
	mode = Mode.CLIENT
	multiplayer.multiplayer_peer = peer
	local_peer_id = multiplayer.get_unique_id()
	seats.clear()
	for i: int in SEATS:
		seats.append(_seat(0, "", true))
	in_lobby = true
	status_text = "正在连接 %s:%d …" % [host, port]
	lobby_updated.emit()
	return OK

func disconnect_net() -> void:
	_detach_mp_signals()
	if is_inside_tree() and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	mode = Mode.SOLO_ALL
	local_peer_id = 1
	in_lobby = true
	status_text = ""

func claim_seat(row: int) -> void:
	if row < 0 or row >= seats.size():
		return
	if mode == Mode.HOST:
		_move_seat(local_peer_id, row)
	elif mode == Mode.CLIENT:
		_rpc_claim_seat.rpc_id(1, row)

func set_ready(val: bool) -> void:
	var row: int = my_row()
	if row < 0:
		return
	if mode == Mode.HOST:
		seats[row]["ready"] = val
		broadcast_lobby()
	elif mode == Mode.CLIENT:
		_rpc_set_ready.rpc_id(1, val)

func clear_ready() -> void:
	if mode != Mode.HOST:
		return
	for s: Dictionary in seats:
		if not bool(s.is_ai):
			s["ready"] = false
	broadcast_lobby()

func send_action(action: Dictionary) -> void:
	if mode == Mode.CLIENT:
		_rpc_action.rpc_id(1, action)
	else:
		action_received.emit(local_peer_id, action)

func broadcast_lobby() -> void:
	if mode == Mode.HOST and is_multiplayer():
		_rpc_lobby.rpc(seats.duplicate(true), in_lobby)
	lobby_updated.emit()

func broadcast_snapshot(snap: Dictionary) -> void:
	if mode == Mode.HOST and is_multiplayer():
		_rpc_snapshot.rpc(snap)
	state_synced.emit(snap)

func broadcast_start_combat(seed_val: int, snap: Dictionary) -> void:
	if mode == Mode.HOST and is_multiplayer():
		_rpc_start_combat.rpc(seed_val, snap)
	combat_started.emit(seed_val, snap)

# ── 客户端 → 房主 ─────────────────────────────────────────────────────────────
@rpc("any_peer", "call_remote", "reliable")
func _rpc_report_name(player_name: String) -> void:
	if mode != Mode.HOST:
		return
	var peer: int = multiplayer.get_remote_sender_id()
	var row: int = _row_of(peer)
	if row < 0:
		for i: int in seats.size():
			if row < 0 and bool(seats[i].is_ai):
				row = i
		if row < 0:
			return
	seats[row] = _seat(peer, _clean(player_name, "队友"), false)
	status_text = "%s 已加入" % str(seats[row].name)
	broadcast_lobby()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_claim_seat(row: int) -> void:
	if mode == Mode.HOST:
		_move_seat(multiplayer.get_remote_sender_id(), row)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(val: bool) -> void:
	if mode != Mode.HOST:
		return
	var row: int = _row_of(multiplayer.get_remote_sender_id())
	if row >= 0:
		seats[row]["ready"] = val
		broadcast_lobby()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(action: Dictionary) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and _row_of(peer) >= 0:
		action_received.emit(peer, action)

# ── 房主 → 客户端 ─────────────────────────────────────────────────────────────
@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(data: Array, lobby: bool) -> void:
	seats.clear()
	for s: Dictionary in data:
		seats.append(s)
	in_lobby = lobby
	local_peer_id = multiplayer.get_unique_id()
	lobby_updated.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_snapshot(snap: Dictionary) -> void:
	state_synced.emit(snap)

@rpc("authority", "call_remote", "reliable")
func _rpc_start_combat(seed_val: int, snap: Dictionary) -> void:
	in_lobby = false
	combat_started.emit(seed_val, snap)

@rpc("authority", "call_remote", "reliable")
func _rpc_speed(spd: int, is_paused: bool) -> void:
	speed_synced.emit(spd, is_paused)

# ── 连接事件与内部辅助 ────────────────────────────────────────────────────────
func _on_peer_connected(_id: int) -> void:
	if mode == Mode.HOST:
		broadcast_lobby()

func _on_peer_disconnected(id: int) -> void:
	var row: int = _row_of(id)
	if mode == Mode.HOST and row >= 0:
		status_text = "%s 已掉线，AI 托管" % str(seats[row].name)
		seats[row] = _seat(0, "", true)
		broadcast_lobby()

func _on_connected() -> void:
	local_peer_id = multiplayer.get_unique_id()
	status_text = "已连接房主"
	lobby_updated.emit()
	_rpc_report_name.rpc_id(1, local_name)

func _on_connect_failed() -> void:
	disconnect_net()
	_fail("无法连接房主，请检查 IP / 端口与 UU 虚拟局域网")

func _on_server_disconnected() -> void:
	disconnect_net()
	_fail("房主已解散房间")

func _move_seat(peer: int, row: int) -> void:
	var from_row: int = _row_of(peer)
	if from_row < 0 or row < 0 or row >= seats.size() or not bool(seats[row].is_ai):
		return
	seats[row] = seats[from_row].duplicate()
	seats[from_row] = _seat(0, "", true)
	broadcast_lobby()

func _attach_mp_signals() -> void:
	if not is_inside_tree():
		return
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_connect_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func _detach_mp_signals() -> void:
	if not is_inside_tree():
		return
	for pair: Array in [[multiplayer.peer_connected, _on_peer_connected], [multiplayer.peer_disconnected, _on_peer_disconnected], [multiplayer.connected_to_server, _on_connected], [multiplayer.connection_failed, _on_connect_failed], [multiplayer.server_disconnected, _on_server_disconnected]]:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])

func _row_of(peer_id: int) -> int:
	for i: int in seats.size():
		if not bool(seats[i].is_ai) and int(seats[i].peer_id) == peer_id:
			return i
	return -1

func _seat(peer_id: int, player_name: String, is_ai: bool) -> Dictionary:
	return {"peer_id": peer_id, "name": player_name, "is_ai": is_ai, "ready": is_ai}

func _clean(player_name: String, fallback: String) -> String:
	var trimmed: String = player_name.strip_edges()
	return trimmed if not trimmed.is_empty() else fallback

func _fail(reason: String) -> Error:
	status_text = reason
	connection_failed.emit(reason)
	return FAILED
