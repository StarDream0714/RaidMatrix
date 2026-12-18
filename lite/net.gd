extends Node
## 两人 ENet 局域网：房主 ID=1，唯一客人握手后生效；RPC 仅接受当前角色与合法来源。

signal joined()
signal lost(reason: String)
signal intent(data: Dictionary)
signal synced(data: Dictionary)

enum Mode { OFF, HOST, JOIN, CLIENT }
const HOST_ID: int = 1

var _mode: Mode = Mode.OFF
var _guest: int = 0

func _enter_tree() -> void:
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_connect_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func host(port: int) -> Error:
	close()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, 1)
	if err != OK: return err
	_mode = Mode.HOST
	multiplayer.multiplayer_peer = peer
	return OK

func join(ip: String, port: int) -> Error:
	close()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(ip, port)
	if err != OK: return err
	_mode = Mode.JOIN
	multiplayer.multiplayer_peer = peer
	return OK

func send(data: Dictionary) -> void:
	if _mode == Mode.CLIENT: _intent.rpc_id(HOST_ID, data)

func sync(data: Dictionary) -> void:
	if _mode == Mode.HOST and _guest != 0: _snapshot.rpc_id(_guest, data)

@rpc("any_peer", "call_remote", "reliable")
func _hello() -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if _mode != Mode.HOST or _guest != 0 or sender <= HOST_ID:
		return
	_guest = sender
	joined.emit()

@rpc("any_peer", "call_remote", "reliable")
func _intent(data: Dictionary) -> void:
	if _mode == Mode.HOST and _guest != 0 and multiplayer.get_remote_sender_id() == _guest:
		intent.emit(data)

@rpc("authority", "call_remote", "reliable")
func _snapshot(data: Dictionary) -> void:
	if _mode == Mode.CLIENT and multiplayer.get_remote_sender_id() == HOST_ID:
		synced.emit(data)

func _on_connected() -> void:
	if _mode != Mode.JOIN: return
	_mode = Mode.CLIENT
	_hello.rpc_id(HOST_ID)

func _on_peer_disconnected(id: int) -> void:
	if _mode == Mode.HOST and id == _guest: _lost("客人已断开")

func _on_connect_failed() -> void:
	if _mode == Mode.JOIN: _lost("连接失败")

func _on_server_disconnected() -> void:
	if _mode in [Mode.CLIENT,Mode.JOIN]: _lost("房主已断开")

func _lost(reason: String) -> void:
	close()
	lost.emit(reason)

func close() -> void:
	_mode = Mode.OFF
	_guest = 0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
