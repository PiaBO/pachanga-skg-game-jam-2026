extends OptionButton


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	T.set_language("en")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_item_selected(index: int) -> void:
	if index == 0:
		T.set_language("es")
	else:
		T.set_language("en")
	
	GameManager.update_ui_texts()
		
