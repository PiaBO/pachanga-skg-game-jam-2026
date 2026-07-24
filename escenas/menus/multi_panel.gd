extends Panel

@onready var create_game: VBoxContainer = $VBoxContainer/CreateGame
@onready var player_label_create: Label = $VBoxContainer/CreateGame/PlayerLabel
@onready var start_btn: Button = $VBoxContainer/CreateGame/StartBtn
@onready var status_label_create: Label = $VBoxContainer/CreateGame/StatusLabel
@onready var join_game: VBoxContainer = $"VBoxContainer/Join game"
@onready var status_label_join: Label = $"VBoxContainer/Join game/StatusLabel_join"
@onready var code_input: LineEdit = $"VBoxContainer/Join game/codeInput"
@onready var player_label_join: Label = $"VBoxContainer/Join game/PlayerLabel"
@onready var join_btn: Button = $"VBoxContainer/Join game/JoinBtn"
@onready var container_basico: HBoxContainer = $"VBoxContainer/container basico"
@onready var create_btn: Button = $"VBoxContainer/container basico/CreateBtn"
@onready var join_menu_btn: Button = $"VBoxContainer/container basico/JoinMenuBtn"
@onready var codigo_sala: Label = $VBoxContainer/CreateGame/CodigoSala

var poll_timer: Timer

func _ready():
	visible = false
	container_basico.visible = true
	GameManager.room_created_signal.connect(_on_room_created)
	GameManager.room_joined_signal.connect(_on_room_joined)
	GameManager.error_signal.connect(_on_error)
	GameManager.players_updated.connect(_on_players_updated)
	GameManager.game_start_signal.connect(_on_game_started)  
	
	start_btn.visible = false
	start_btn.pressed.connect(_on_start_btn_pressed)
	join_game.visible = false
	create_game.visible = false

	reset_ui()

func reset_ui():
	create_btn.disabled = false
	join_btn.disabled = false
	status_label_create.text = ""
	status_label_join.text = ""
	code_input.text = ""
	if poll_timer:
		poll_timer.stop()
		poll_timer.queue_free()
		poll_timer = null

func _on_create_btn_pressed():
	container_basico.visible = false
	create_game.visible = true
	create_btn.disabled = true
	join_btn.disabled = true
	status_label_create.text = T.t("status_create")
	GameManager.start_multiplayer_create()

func _on_join_btn_pressed():
	player_label_join.visible = false
	var code = code_input.text.strip_edges()
	if code.length() != 4:
		status_label_join.text = T.t("status_error")
		return
	create_btn.disabled = true
	join_btn.disabled = true
	status_label_join.text = T.t("status_searching")
	GameManager.start_multiplayer_join(code)

func _on_start_btn_pressed():
	if GameManager.is_host:
		status_label_create.text = T.t("status_start")
		GameManager.host_start_game()

func _on_room_created(code: String):
	status_label_create.text = T.t("status_room")
	codigo_sala.text = T.t("code")+code
	if GameManager.is_host:
		start_btn.visible = true
	_start_lobby_polling()

func _on_room_joined():
	status_label_join.text = T.t("status_connect") + GameManager.room_code
	
	start_btn.visible = false
	_start_lobby_polling()

func _on_error(msg: String):
	status_label_create.text = msg
	status_label_join.text = msg
	
	create_btn.disabled = false
	join_btn.disabled = false

func _start_lobby_polling():
	if poll_timer: poll_timer.stop()
	poll_timer = Timer.new()
	poll_timer.wait_time = 1.5
	poll_timer.timeout.connect(func(): GameManager.poll_room_data())
	add_child(poll_timer)
	poll_timer.start()

func _on_players_updated(players: Dictionary):
	var count = players.size()
	player_label_join.visible = true
	player_label_create.text = T.t("players") +" "+ str(count) + "/4"
	player_label_join.text = T.t("players") +" "+ str(count) + "/4"
	
func _on_game_started():
	if poll_timer: poll_timer.stop()
	status_label_join.text = T.t("status_start")
	await get_tree().create_timer(1.0).timeout
	get_tree().change_scene_to_file("res://escenas/prototipos/prototipo_futbol.tscn")


func _on_join_menu_btn_pressed() -> void:
	container_basico.visible = false
	join_game.visible = true
