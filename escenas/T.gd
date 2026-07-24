extends Node

# Idioma actual (cámbialo aquí por defecto)
var current_lang: String = "en"


func _ready():
	load_language()
	if current_lang == "en":  # o el valor por defecto que hayas puesto
		var os_lang = OS.get_locale().substr(0, 2)
		if translations.has(os_lang):
			current_lang = os_lang
# Diccionario con todas las traducciones
var translations = {
	"es": {
		"btn_start" : "SOLO",
		"btn_salir": "SALIR",
		"top": "MEJORES PUNTUACIONES: ",
		"time_out": "¡TIEMPO AGOTADO!",
		"out": "¡FUERA!",
		"fail":"¡FALLO!",
		"goal": "¡GOOOOOOOOOOOOL!",
		"hold" : "MANTENER",
		"score": "Goles: ",
		"time": "TIEMPO",
		"label_out": "¡EXPULSADO!",
		"final_score": "Goles: ",
		"high_score": "Mejor: ",
		"back_menu": "Volver al menu ",
		"restart_btn": "Jugar de nuevo",
		"record": "¡NUEVO RECORD!",
		"label_opciones": "OPCIONES",
		"btn_options": "OPCIONES",
		"btn_cerrar_opciones": "VOLVER",
		"musica_label": "MUSICA",
		"sfx_label": "EFECTOS DE SONIDO",
		"fullscreen": "Pantalla completa",
		"language": "IDIOMA",
		"goal_ranking" : " goles",
		"btn_multi":"MULTIJUGADOR",
		"code":"CÓDIGO: ",
		"players": "jugadores",
		"status_create":"Creando...",
		"status_error":"El código debe tener 4 dígitos.",
		"status_searching":"Buscando sala...",
		"status_start":"¡Empezando partida!",
		"status_room":"Sala creada. ",
		"status_connect":"Conectado a sala: ",
		"multi_start":"EMPEZAR",
		"multi_create": "CREAR SALA",
		"multi_atras": "SALIR",
		"multi_join": "UNIRSE",
		"error_create_room":"Error al crear la sala",
		"error_not_found":"Sala no encontrada",
		"error_players":"Se necesitan al menos 2 jugadores para empezar",
		"error_code":"Código de sala inválido",
		"error_full":"Sala llena (máx 4)",
		"error_game_started":"La partida ya ha empezado",
		"error_join":"Error al unirse",
		"msg_waiting":"Esperando a los demás jugadores...",
		"msg_players":" JUGADORES VIVOS",
		"msg_final": "¡PARTIDA TERMINADA!\n",
		"msg_player": "Jugador ",
		"name_label":"Nombre para guardar puntuación.",
		"btn_name_save":"GUARDAR",
		"btn_credits":"CREDITOS",
		"btn_back":"ATRÁS"
			
	},
	"en": {
		"btn_start" : "SOLO",
		"btn_salir": "EXIT",
		"top": "TOP SCORES: ",
		"time_out": "TIME'S UP!",
		"out": "OUT!",
		"fail":"MISS!",
		"goal": "GOOOOOOOOOOOAL!",
		"hold" : "HOLD",
		"score": "Goals: ",
		"time": "TIME",
		"label_out": "RED CARD!",
		"final_score": "Goals: ",
		"high_score": "Best: ",
		"back_menu": "Back to menu ",
		"restart_btn": "Play again",
		"record": "NEW RECORD!",
		"label_opciones": "OPTIONS",
		"btn_options": "OPTIONS",
		"btn_cerrar_opciones": "BACK",
		"musica_label": "MUSIC",
		"sfx_label": "SOUND EFFECTS",
		"fullscreen": "Fullscreen",
		"language": "LANGUAGE",
		"goal_ranking" : " goals",
		"btn_multi":"MULTIPLAYER",
		"code":"CODE: ",
		"players": "players",
		"status_create":"Creating room...",
		"status_error":"The code must be 4 digits.",
		"status_searching":"Searching...",
		"status_start":"Starting match!",
		"status_room":"Room created. ",
		"status_connect":"Connecting room: ",
		"multi_start":"START GAME",
		"multi_create": "CREATE ROOM",
		"multi_atras": "EXIT",
		"multi_join": "JOIN",
		"error_create_room":"Error creating the room",
		"error_not_found":"Room not found",
		"error_code":"Invalid code",
		"error_players":"Minimun 2 players to start",
		"error_full":"This room is full (max. 4)",
		"error_game_started":"The match already started.",
		"error_join":"Failed to join",
		"msg_waiting":"Waiting the match to end...",
		"msg_players":" PLAYERS LEFT",
		"msg_final": "END OF MATCH!\n",
		"msg_player": "Player ",
		"name_label":"Name to save score.",
		"btn_name_save":"SAVE",
		"btn_credits":"CREDITS",
		"btn_back":"BACK"
		
	}
}

func t(key: String) -> String:
	if translations.has(current_lang) and translations[current_lang].has(key):
		return translations[current_lang][key]
	return key 

func set_language(lang: String):
	if translations.has(lang):
		current_lang = lang
		save_language()

func save_language():
	var config = ConfigFile.new()
	config.set_value("game", "language", current_lang)
	config.save("user://settings.cfg")

func load_language():
	var config = ConfigFile.new()
	if config.load("user://settings.cfg") == OK:
		current_lang = config.get_value("game", "language", "es")
