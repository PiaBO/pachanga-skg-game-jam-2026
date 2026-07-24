extends Control

@onready var title_label = $VBoxContainer

func _ready():
	if GameManager.has_seen_splash:
		get_tree().change_scene_to_file("res://escenas/menus/main_menu.tscn")
		return
	
	GameManager.has_seen_splash = true
	title_label.modulate.a = 0.0
	title_label.scale = Vector2(0.5, 0.5)
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(title_label, "modulate:a", 1.0, 1.5).set_ease(Tween.EASE_OUT)
	tween.tween_property(title_label, "scale", Vector2(1.0, 1.0), 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	
	await get_tree().create_timer(3.25).timeout
	
	var tween_out = create_tween()
	tween_out.tween_property(title_label, "modulate:a", 0.0, 1.0)
	
	await tween_out.finished
	
	get_tree().change_scene_to_file("res://escenas/menus/main_menu.tscn")
