extends Node




var replicator: Node = null

func _ready() -> void :
	set_process(false)

func start_host() -> bool:
	return _start(true)

func start_client() -> bool:
	return _start(false)

func _start(as_host: bool) -> bool:
	var app_id: = ""
	var cfg = load("res://scripts/photon_config.gd")
	if cfg != null and "APP_ID" in cfg:
		app_id = str(cfg.APP_ID)
	if app_id == "" or not ClassDB.class_exists("FusionSharedReplicator"):
		return false
	replicator = ClassDB.instantiate("FusionSharedReplicator")
	if replicator == null:
		return false
	add_child(replicator)
	if "app_id" in replicator:
		replicator.set("app_id", app_id)
	if "session_name" in replicator:
		replicator.set("session_name", "mirage-lands")
	if "host_mode" in replicator:
		replicator.set("host_mode", as_host)
	if replicator.has_method("start"):
		replicator.call("start")
	return true

func stop() -> void :
	if replicator != null and is_instance_valid(replicator):
		if replicator.has_method("stop"):
			replicator.call("stop")
		replicator.queue_free()
	replicator = null
