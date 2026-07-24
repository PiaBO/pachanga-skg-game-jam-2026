class_name MainMenu
extends Control

@onready var main_scene: PackedScene = preload("res://escenas/prototipos/prototipo_futbol.tscn")
@onready var btn_start: Button = $"Escena Menu/MarginContainer/VBoxContainer/btn_start"
@onready var btn_options: Button = $"Escena Menu/MarginContainer/VBoxContainer/btn_options"
@onready var btn_salir: Button = $"Escena Menu/MarginContainer/VBoxContainer/btn_salir"
@onready var top: Label = $MarginContainer/HBoxContainer2/VBoxContainer/top
@onready var menu_options: Panel = $"Escena Menu/MarginContainer/menu_options"
@onready var label_opciones: Label = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/label_opciones"
@onready var btn_cerrar_opciones: Button = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/btn_cerrar_opciones"
@onready var botones_menu: VBoxContainer = $"Escena Menu/MarginContainer/VBoxContainer"
@onready var musica_label: Label = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/musica_label"
@onready var sfx_label: Label = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/sfx_label"
@onready var full_screen: CheckButton = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/FullScreen"
@onready var idioma: Label = $"Escena Menu/MarginContainer/menu_options/MarginContainer/VBoxContainer/HBoxContainer/idioma"
@onready var multi_panel: Panel = $"Escena Menu/MarginContainer/multi_panel"
@onready var btn_multi: Button = $"Escena Menu/MarginContainer/VBoxContainer/btn_multi"
@onready var multiplayer_label: Label = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/multiplayer_label"
@onready var codigo_sala: Label = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/CreateGame/CodigoSala"
@onready var start_btn: Button = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/CreateGame/StartBtn"
@onready var join_btn: Button = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/Join game/JoinBtn"
@onready var create_btn: Button = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/container basico/CreateBtn"
@onready var join_menu_btn: Button = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/container basico/JoinMenuBtn"
@onready var atras_btn: Button = $"Escena Menu/MarginContainer/multi_panel/VBoxContainer/atras_btn"
@onready var menu_credits: Panel = $"Escena Menu/MarginContainer/menu_credits"
@onready var btn_cerrar_credits: Button = $"Escena Menu/MarginContainer/menu_credits/MarginContainer/VBoxContainer/btn_cerrar_creditss"
@onready var label_credits: Label = $"Escena Menu/MarginContainer/menu_credits/MarginContainer/VBoxContainer/label_credits"



func _ready() -> void:
	GameManager.fetch_global_ranking()
	_on_actualizar_top()
	_hud_update()
	GameManager.on_update_ui_texts.connect(_hud_update)

func _hud_update():
	multi_panel.visible = false
	btn_salir.text = T.t("btn_credits")
	btn_start.text = T.t("btn_start")
	btn_options.text = T.t("btn_options")
	label_opciones.text = T.t("label_opciones")
	btn_cerrar_opciones.text = T.t("btn_cerrar_opciones")
	full_screen.text = T.t("fullscreen")
	idioma.text = T.t("language")
	musica_label.text = T.t("musica_label")
	sfx_label.text = T.t("sfx_label")
	btn_multi.text = T.t("btn_multi")
	multiplayer_label.text = T.t("btn_multi")
	codigo_sala.text = T.t("code")
	start_btn.text = T.t("multi_start")
	join_btn.text = T.t("multi_join")
	create_btn.text = T.t("multi_create")
	join_menu_btn.text =T.t("multi_join")
	atras_btn.text = T.t("multi_atras")
	label_credits.text = T.t("btn_credits")
	btn_cerrar_credits.text = T.t("btn_cerrar_opciones")
	
	

func _process(delta: float) -> void:
	_on_actualizar_top()

func _on_btn_start_pressed() -> void:
	get_tree().change_scene_to_packed(main_scene)

func _on_btn_salir_pressed() -> void:
	menu_credits.visible = true
	botones_menu.visible = false

func _on_actualizar_top():
	top.text = T.t("top")
	
	var ranking = GameManager.global_ranking
	
	for i in range(0, 10):
		top.text += "\n" + str(i + 1) + ". "
		if ranking.size() > i:
			top.text += ranking[i].name + " - " + str(ranking[i].score) + T.t("goal_ranking")
		else:
			top.text += "???????????????"

func _on_btn_options_pressed() -> void:
	menu_options.visible = true
	botones_menu.visible = false

func _on_btn_cerrar_opciones_pressed() -> void:
	menu_options.visible = false
	botones_menu.visible = true

func _on_btn_multi_pressed() -> void:
	multi_panel.visible = true
	botones_menu.visible = false
	$"Escena Menu/MarginContainer/multi_panel/VBoxContainer/container basico".visible = true
	$"Escena Menu/MarginContainer/multi_panel/VBoxContainer/CreateGame".visible = false
	$"Escena Menu/MarginContainer/multi_panel/VBoxContainer/Join game".visible = false

func _on_atras_btn_pressed() -> void:
	multi_panel.visible = false
	botones_menu.visible = true
	multi_panel.reset_ui()
	if GameManager.is_in_room:
		GameManager.leave_lobby()


func _on_btn_cerrar_creditss_pressed() -> void:
	menu_credits.visible = false
	botones_menu.visible = true
