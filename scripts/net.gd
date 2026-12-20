extends Node













signal peer_joined(id: int)
signal peer_left(id: int)
signal state_changed(state: String)
signal net_error(reason: String)

enum Backend{OFFLINE, ENET, PHOTON}

const PORT: = 7777
const MAX_PLAYERS: = 8

var backend: Backend = Backend.OFFLINE
var state: = "offline"
var is_host: = false
var my_id: = 1

var _photon_ready: = false
var _photon_app_id: = ""

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	_probe_photon()

func _probe_photon() -> void :


	_photon_ready = ClassDB.class_exists("FusionSharedReplicator")
	if ResourceLoader.exists("res://scripts/photon_config.gd"):
		var cfg = load("res://scripts/photon_config.gd")
		if cfg != null and "APP_ID" in cfg:
			_photon_app_id = str(cfg.APP_ID)
	if _photon_ready and _photon_app_id != "":
		backend = Backend.PHOTON

func photon_available() -> bool:
	return _photon_ready and _photon_app_id != ""

func photon_status() -> String:
	if not _photon_ready:
		return "addon_missing"
	if _photon_app_id == "":
		return "app_id_missing"
	return "ready"

func active_backend_name() -> String:
	match backend:
		Backend.ENET: return "ENET"
		Backend.PHOTON: return "Photon Fusion"
		_: return "Offline"

func _set_state(s: String) -> void :
	state = s
	state_changed.emit(s)



func host_game(port: = PORT) -> bool:
	leave()
	if photon_available():
		backend = Backend.PHOTON
		if _photon_host():
			is_host = true
			my_id = 1
			_set_state("hosting")
			return true

		backend = Backend.ENET
	var peer: = ENetMultiplayerPeer.new()
	var err: = peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		_set_state("error")
		net_error.emit("listen_failed")
		return false
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	backend = Backend.ENET
	is_host = true
	my_id = 1
	_set_state("hosting")
	return true

func join_game(ip: String, port: = PORT) -> bool:
	leave()
	var addr: = ip.strip_edges()
	if addr == "":
		addr = "127.0.0.1"
	if photon_available():
		backend = Backend.PHOTON
		if _photon_join():
			is_host = false
			_set_state("connecting")
			return true
		backend = Backend.ENET
	var peer: = ENetMultiplayerPeer.new()
	var err: = peer.create_client(addr, port)
	if err != OK:
		_set_state("error")
		net_error.emit("connect_failed")
		return false
	multiplayer.multiplayer_peer = peer
	_connect_signals()
	backend = Backend.ENET
	is_host = false
	_set_state("connecting")
	return true

func leave() -> void :
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_disconnect_signals()
	_photon_leave()
	backend = Backend.OFFLINE
	is_host = false
	my_id = 1
	_set_state("offline")

func is_online() -> bool:
	return state == "hosting" or state == "connected"

func _connect_signals() -> void :
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_failed)
		multiplayer.server_disconnected.connect(_on_server_gone)
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func _disconnect_signals() -> void :
	if multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.disconnect(_on_connected)
		multiplayer.connection_failed.disconnect(_on_failed)
		multiplayer.server_disconnected.disconnect(_on_server_gone)
		multiplayer.peer_connected.disconnect(_on_peer_connected)
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)

func _on_connected() -> void :
	my_id = multiplayer.get_unique_id()
	_set_state("connected")
	peer_joined.emit(my_id)

func _on_failed() -> void :
	_set_state("error")
	net_error.emit("connection_failed")

func _on_server_gone() -> void :
	_set_state("offline")
	net_error.emit("host_left")

func _on_peer_connected(id: int) -> void :
	peer_joined.emit(id)

func _on_peer_disconnected(id: int) -> void :
	peer_left.emit(id)





func _photon_host() -> bool:
	return _photon_call("start_host")

func _photon_join() -> bool:
	return _photon_call("start_client")

func _photon_leave() -> void :
	if backend == Backend.PHOTON:
		_photon_call("stop")

func _photon_call(method: String) -> bool:
	if not photon_available():
		return false
	var node: = get_node_or_null("PhotonBackend")
	if node == null:
		var script = load("res://scripts/photon_backend.gd")
		if script == null:
			return false
		node = script.new()
		node.name = "PhotonBackend"
		add_child(node)
	if not node.has_method(method):
		return false
	return bool(node.call(method))
