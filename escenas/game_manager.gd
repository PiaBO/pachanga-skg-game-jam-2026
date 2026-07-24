extends Node

@onready var main_scene: PackedScene = preload("res://escenas/menus/main_menu.tscn")
const HEARTBEAT_INTERVAL = 10.0
const ROOM_TIMEOUT = 600.0 

var firebase_url = ""
var room_code = ""
var player_id = ""
var is_multiplayer = false
var is_in_room = false
var is_host = false
var game_started = false
var player_data = {}
var heartbeat_timer: Timer = null
var room_cleanup_scheduled = false
var global_ranking = []
var has_seen_splash = false

signal players_updated(players: Dictionary)
signal global_ranking_updated(ranking: Array)
signal room_created_signal(code: String)
signal error_signal(message: String)
signal all_players_eliminated()
signal room_joined_signal()
signal game_start_signal()
signal on_update_ui_texts

func _ready():
	player_id = str(randi() % 100000)
	_cleanup_old_rooms()
	_cleanup_global_ranking() 
	_register_before_unload()

func volver_a_menu():
	if is_multiplayer and is_in_room:
		leave_room()
	is_multiplayer = false
	is_in_room = false
	is_host = false
	game_started = false
	_stop_heartbeat()
	get_tree().change_scene_to_packed(main_scene)

func sanitize_player_name(name_input: String) -> String:
	var clean = name_input.strip_edges()
	clean = clean.replace(".", "").replace("$", "").replace("#", "")
	clean = clean.replace("[", "").replace("]", "").replace("/", "")
	var regex = RegEx.new()
	regex.compile("^[a-zA-Z0-9_ -]+$")
	if not regex.search(clean):
		return ""
	return clean.substr(0, 15)

func save_global_score(player_name: String, final_score: int):
	var safe_name = sanitize_player_name(player_name)
	if safe_name == "" or final_score <= 0:
		return
	
	if global_ranking.size() >= 10:
		var min_top_score = global_ranking[9].score  
		if final_score <= min_top_score:
			return
	
	var unique_id = str(int(Time.get_unix_time_from_system())) + "_" + player_id
	var data = {
		"name": safe_name,
		"score": final_score,
		"timestamp": int(Time.get_unix_time_from_system())
	}
	_make_request("PUT", "global_ranking/" + unique_id + ".json", data, "_on_global_score_saved")

func _on_global_score_saved(result, response_code, headers, body):
	if response_code == 200:
		print("Score guardado en Firebase")
	else:
		print("Error al guardar score: ", body.get_string_from_utf8())

func fetch_global_ranking():
	_make_request("GET", "global_ranking.json", null, "_on_global_ranking_fetched")

func _on_global_ranking_fetched(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	global_ranking.clear()
	if json:
		for entry_id in json.keys():
			var entry = json[entry_id]
			if entry is Dictionary and entry.has("name") and entry.has("score"):
				var safe_name = sanitize_player_name(str(entry.name))
				if safe_name != "":
					global_ranking.append({
						"name": safe_name,
						"score": int(entry.score)
					})
		global_ranking.sort_custom(func(a, b): return a.score > b.score)
		if global_ranking.size() > 10:
			global_ranking.resize(10)
	global_ranking_updated.emit(global_ranking)

func start_multiplayer_create():
	is_multiplayer = true
	is_host = true
	game_started = false
	room_code = str(randi() % 10000).pad_zeros(4)
	var data = {
		"max_players": 4,
		"host_id": player_id,
		"game_started": false,
		"created_at": Time.get_unix_time_from_system(),
		"last_activity": Time.get_unix_time_from_system(),
		"players": {
			player_id: {
				"score": 0,
				"lives": 2,
				"alive": true,
				"last_seen": Time.get_unix_time_from_system()
			}
		}
	}
	_make_request("PUT", "rooms/" + room_code + ".json", data, "_on_room_created")

func start_multiplayer_join(code: String):
	var sanitized_code = _sanitize_room_code(code)
	if not _is_valid_room_code(sanitized_code):
		error_signal.emit(T.t("error_code"))
		return
	is_multiplayer = true
	is_host = false
	game_started = false
	room_code = sanitized_code
	_make_request("GET", "rooms/" + room_code + ".json", null, "_on_check_room_to_join")

func _on_room_created(result, response_code, headers, body):
	if response_code == 200:
		is_in_room = true
		_start_heartbeat()
		_update_before_unload_js()
		room_created_signal.emit(room_code)
	else:
		error_signal.emit(T.t("error_create_room"))

func _on_check_room_to_join(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not json:
		error_signal.emit(T.t("error_not_found"))
		return
	var players = json.get("players", {})
	if players.size() >= 4:
		error_signal.emit(T.t("error_full"))
		return
	if json.get("game_started", false):
		error_signal.emit("error_game_started")
		return
	var data = {
		"score": 0,
		"lives": 2,
		"alive": true,
		"last_seen": Time.get_unix_time_from_system()
	}
	_make_request("PUT", "rooms/" + room_code + "/players/" + player_id + ".json", data, "_on_room_joined")

func _on_room_joined(result, response_code, headers, body):
	if response_code == 200:
		is_in_room = true
		_start_heartbeat()
		_update_before_unload_js()
		room_joined_signal.emit()
	else:
		error_signal.emit(T.t("error_join"))


func host_start_game():
	if not is_host: return
	var players = player_data.get("players", {})
	if players.size() <= 1:
		error_signal.emit(T.t("error_players"))
		return
	var data = {"game_started": true, "last_activity": Time.get_unix_time_from_system()}
	_make_request("PATCH", "rooms/" + room_code + ".json", data)
	game_started = true
	game_start_signal.emit()
	players_updated.emit(players)


func sync_score(new_score: int):
	if not is_multiplayer or not is_in_room: return
	var data = {"score": new_score, "last_seen": Time.get_unix_time_from_system()}
	_make_request("PATCH", "rooms/" + room_code + "/players/" + player_id + ".json", data)
	_update_room_activity()

func sync_eliminated(final_score: int):
	if not is_multiplayer or not is_in_room: return
	var data = {"alive": false, "score": final_score, "last_seen": Time.get_unix_time_from_system()}
	_make_request("PATCH", "rooms/" + room_code + "/players/" + player_id + ".json", data)

func leave_room():
	if not is_in_room: return
	if is_host:
		_make_request("GET", "rooms/" + room_code + "/players.json", null, "_on_host_left_check")
	else:
		_make_request("DELETE", "rooms/" + room_code + "/players/" + player_id + ".json", null, "")
	_stop_heartbeat()
	is_in_room = false
	is_host = false
	game_started = false

func leave_lobby():
	leave_room()
	is_multiplayer = false

func _on_host_left_check(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not json or json.is_empty():
		_make_request("DELETE", "rooms/" + room_code + ".json", null, "")

func _start_heartbeat():
	_stop_heartbeat()
	heartbeat_timer = Timer.new()
	heartbeat_timer.wait_time = HEARTBEAT_INTERVAL
	heartbeat_timer.timeout.connect(_send_heartbeat)
	add_child(heartbeat_timer)
	heartbeat_timer.start()

func _stop_heartbeat():
	if heartbeat_timer:
		heartbeat_timer.stop()
		heartbeat_timer.queue_free()
		heartbeat_timer = null

func _send_heartbeat():
	if not is_in_room: return
	var data = {"last_seen": Time.get_unix_time_from_system()}
	_make_request("PATCH", "rooms/" + room_code + "/players/" + player_id + ".json", data)
	_update_room_activity()

func _update_room_activity():
	if not is_in_room: return
	var data = {"last_activity": Time.get_unix_time_from_system()}
	_make_request("PATCH", "rooms/" + room_code + ".json", data)

func _register_before_unload():
	if not OS.has_feature("web"): return
	_update_before_unload_js()

func _update_before_unload_js():
	if not OS.has_feature("web") or not is_in_room: return
	var js_code = """
	window._pachangaUnload = function() {
		try {
			var xhr = new XMLHttpRequest();
			xhr.open('DELETE', '%srooms/%s/players/%s.json', false);
			xhr.send();
			var xhr2 = new XMLHttpRequest();
			xhr2.open('GET', '%srooms/%s.json', false);
			xhr2.send();
			if (xhr2.responseText) {
				var room = JSON.parse(xhr2.responseText);
				if (room && room.host_id === '%s') {
					var xhr3 = new XMLHttpRequest();
					xhr3.open('DELETE', '%srooms/%s.json', false);
					xhr3.send();
				}
			}
		} catch(e) {}
	};
	if (window._pachangaUnloadOld) {
		window.removeEventListener('beforeunload', window._pachangaUnloadOld);
	}
	window.addEventListener('beforeunload', window._pachangaUnload);
	window._pachangaUnloadOld = window._pachangaUnload;
	""" % [firebase_url, room_code, player_id, firebase_url, room_code, player_id, firebase_url, room_code]
	JavaScriptBridge.eval(js_code)

func poll_room_data():
	if not is_multiplayer or not is_in_room: return
	_make_request("GET", "rooms/" + room_code + ".json", null, "_on_data_polled")

func _on_data_polled(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not json:
		if is_in_room:
			is_in_room = false
			_stop_heartbeat()
		return
	player_data = json
	if json.get("game_started", false) and not game_started:
		game_started = true
		game_start_signal.emit()
	var players = json.get("players", {})
	players_updated.emit(players)
	_check_all_eliminated_locally(players)

func _check_all_eliminated_locally(players: Dictionary):
	if players.is_empty(): return
	var all_dead = true
	for pid in players:
		if players[pid].get("alive", false):
			all_dead = false
			break
	if all_dead:
		all_players_eliminated.emit()
		if is_host:
			await get_tree().create_timer(10.0).timeout
			_make_request("DELETE", "rooms/" + room_code + ".json", null, "")

func _cleanup_old_rooms():
	_make_request("GET", "rooms.json", null, "_on_cleanup_rooms")

func _on_cleanup_rooms(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not json: return
	var now = Time.get_unix_time_from_system()
	for room_id in json.keys():
		var room = json[room_id]
		if room is Dictionary:
			var last_activity = room.get("last_activity", 0)
			if now - last_activity > ROOM_TIMEOUT:
				_make_request("DELETE", "rooms/" + room_id + ".json", null, "")

func _make_request(method_str: String, endpoint: String, data = null, callback_name: String = ""):
	var http = HTTPRequest.new()
	add_child(http)
	var url = firebase_url + endpoint
	http.request_completed.connect(func(result, response_code, headers, body):
		if callback_name != "":
			call(callback_name, result, response_code, headers, body)
		http.queue_free()
	)
	var http_method: HTTPClient.Method = HTTPClient.METHOD_GET
	match method_str:
		"GET": http_method = HTTPClient.METHOD_GET
		"POST": http_method = HTTPClient.METHOD_POST
		"PUT": http_method = HTTPClient.METHOD_PUT
		"PATCH": http_method = HTTPClient.METHOD_PATCH
		"DELETE": http_method = HTTPClient.METHOD_DELETE
	if method_str == "GET" or method_str == "DELETE":
		http.request(url, PackedStringArray(), http_method)
	else:
		var json_data = JSON.stringify(data)
		http.request(url, PackedStringArray(), http_method, json_data)

func _is_valid_room_code(code: String) -> bool:
	if code.length() != 4:
		return false
	var regex = RegEx.new()
	regex.compile("^[a-zA-Z0-9]+$")
	var result = regex.search(code)
	return result != null

func _sanitize_room_code(code: String) -> String:
	var sanitized = ""
	for char in code:
		if char.is_valid_int() or (char >= "a" and char <= "z") or (char >= "A" and char <= "Z"):
			sanitized += char
	return sanitized
	
func update_ui_texts():
	on_update_ui_texts.emit()
	
func _cleanup_global_ranking():
	_make_request("GET", "global_ranking.json", null, "_on_cleanup_global_ranking")

func _on_cleanup_global_ranking(result, response_code, headers, body):
	var json = JSON.parse_string(body.get_string_from_utf8())
	if not json: return
	
	var all_entries = []
	for entry_id in json.keys():
		var entry = json[entry_id]
		if entry is Dictionary and entry.has("name") and entry.has("score"):
			all_entries.append({
				"id": entry_id,
				"score": int(entry.score)
			})
	if all_entries.size() <= 10:
		return
	
	all_entries.sort_custom(func(a, b): return a.score > b.score)
	
	for i in range(10, all_entries.size()):
		var entry_to_delete = all_entries[i]
		print("DEBUG: Borrando score fuera del Top 10: ", entry_to_delete.id, " con ", entry_to_delete.score, " goles")
		_make_request("DELETE", "global_ranking/" + entry_to_delete.id + ".json", null, "")
