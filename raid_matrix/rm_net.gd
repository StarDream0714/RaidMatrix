extends Node
## Raid Matrix 联机管理器：1–4 人 UU 局域网（ENetMultiplayerPeer）。房主权威：座位表 / 准备 / 快照 / 开战种子由房主广播。
signal lobby_updated
signal state_synced(snap: Dictionary)
signal combat_started(seed_val: int, snap: Dictionary)
signal action_received(peer_id: int, action: Dictionary)
signal connection_failed(reason: String)
signal speed_synced(spd: int, is_paused: bool)
signal seats_abandoned(rows: Array[int])

enum Mode { SOLO_ALL = 0, SOLO_AI = 1, HOST = 2, CLIENT = 3 }
const DEFAULT_PORT := 7777
const SEATS := 4
const LAN_HEADS: Array[String] = ["192.168.", "10.", "26.", "172."]

var mode: int = Mode.SOLO_ALL
var seats: Array[Dictionary] = []
var local_peer_id: int = 1
var local_name: String = "玩家"
var in_lobby: bool = true
## 房间难度（0/1/2）：房主创建时写入并锁定，客户端只读同步，不改本地偏好。
var difficulty: int = 0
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
	return 0 if mode == Mode.SOLO_ALL else _row_of(local_peer_id)

## 两人房用原席位表同步控制权，副位标记只用于开局前还原或互换。
func extra_rows() -> Array:
	return range(seats.size()).filter(func(i): return seats[i].get("extra", false))

func set_duo(enabled: bool) -> void:
	if mode != Mode.HOST or not in_lobby: return
	if enabled:
		var free := ai_rows()
		if free.size() != 2: return
		var other := 0
		for seat in seats:
			if not seat.is_ai and seat.peer_id != local_peer_id:
				other = seat.peer_id
		if other == 0: return
		for i in 2:
			var copy := seats[_row_of(local_peer_id if i == 0 else other)].duplicate()
			copy["extra"] = true
			seats[free[i]] = copy
	else:
		for i in extra_rows(): seats[i] = _seat(0, "", true)
	broadcast_lobby()

func ai_rows() -> Array[int]:
	var out: Array[int] = []
	for i: int in seats.size():
		if bool(seats[i].is_ai):
			out.append(i)
	return out

func all_humans_ready() -> bool:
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
	multiplayer.server_relay = false  # 客户端只与房主通信，避免向同时退出的队友转发消息。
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

## 英雄换位：席位（控制权 / ready / AI 标记）随英雄一起换行；全控四席同属本人，无需移动。
func swap_seats(r1: int, r2: int) -> void:
	if mode == Mode.SOLO_ALL or r1 == r2 or r1 < 0 or r2 < 0 or r1 >= seats.size() or r2 >= seats.size():
		return
	var s: Dictionary = seats[r1]
	seats[r1] = seats[r2]
	seats[r2] = s
	broadcast_lobby()

func clear_ready() -> void:
	if mode != Mode.HOST:
		return
	for s: Dictionary in seats:
		if not bool(s.is_ai):
			s["ready"] = false

func send_action(action: Dictionary) -> void:
	if mode == Mode.CLIENT:
		_rpc_action.rpc_id(1, action)
	else:
		action_received.emit(local_peer_id, action)

func broadcast_lobby() -> void:
	if mode == Mode.HOST and is_multiplayer():
		_rpc_lobby.rpc(seats.duplicate(true), in_lobby, difficulty)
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
	if not in_lobby:
		_refuse(peer, "对局进行中，暂不支持中途加入")
		return
	var row: int = _row_of(peer)
	if row < 0:
		for i: int in seats.size():
			if row < 0 and bool(seats[i].is_ai):
				row = i
		if row < 0:
			_refuse(peer, "房间已满，无法加入")
			return
	seats[row] = _seat(peer, _clean(player_name, "队友"), false)
	status_text = "%s 已加入" % str(seats[row].name)
	broadcast_lobby()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_claim_seat(row: int) -> void:
	if mode == Mode.HOST:
		_move_seat(multiplayer.get_remote_sender_id(), row)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(action: Dictionary) -> void:
	var peer: int = multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and not in_lobby and _row_of(peer) >= 0:
		action_received.emit(peer, action)

# ── 房主 → 客户端 ─────────────────────────────────────────────────────────────
@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(data: Array, lobby: bool, diff: int = 0) -> void:
	seats.clear()
	for s: Dictionary in data:
		seats.append(s)
	in_lobby = lobby
	difficulty = clampi(diff, 0, 2)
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

@rpc("authority", "call_remote", "reliable")
func _rpc_refused(reason: String) -> void:
	if mode != Mode.CLIENT:
		return
	disconnect_net()
	_fail(reason)

# ── 连接事件与内部辅助 ────────────────────────────────────────────────────────
func _on_peer_connected(_id: int) -> void:
	if mode == Mode.HOST and in_lobby:
		broadcast_lobby()

func _on_peer_disconnected(id: int) -> void:
	if mode != Mode.HOST or _row_of(id) < 0: return
	var rows: Array[int] = []
	for i in seats.size():
		if seats[i].peer_id == id:
			rows.append(i)
			seats[i] = _seat(0, "", true)
	status_text = "队友已离开" if in_lobby else "队友已掉线，AI 托管"
	if in_lobby:
		set_duo(false)
	else:
		broadcast_lobby()
		seats_abandoned.emit(rows)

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
	if not in_lobby or from_row < 0 or row < 0 or row >= seats.size() or not bool(seats[row].is_ai):
		return
	seats[row] = seats[from_row].duplicate()
	seats[from_row] = _seat(0, "", true)
	broadcast_lobby()

func _attach_mp_signals() -> void:
	if not is_inside_tree():
		return
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected, CONNECT_DEFERRED)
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
		if seats[i].peer_id == peer_id and not seats[i].is_ai and not seats[i].get("extra", false):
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

func _refuse(peer: int, reason: String) -> void:
	status_text = reason
	_rpc_refused.rpc_id(peer, reason)
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer)
	lobby_updated.emit()
