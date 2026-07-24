extends Node3D

@onready var ball: RigidBody3D = $ball
@onready var camera: Camera3D = $Camera3D
@onready var goal_area: Area3D = $goal
@onready var aim_line: MeshInstance3D = $AimLine

@onready var kick_sound: AudioStreamPlayer3D = $ball/KickSound
@onready var kick_dust: GPUParticles3D = $ball/KickDust
@onready var goal_sound: AudioStreamPlayer = $GoalSound
@onready var goal_celebration: GPUParticles3D = $goal/GoalCelebration
@onready var miss_sound: AudioStreamPlayer = $MissZone/MissSound
@onready var miss_zone: Area3D = $MissZone
@onready var name_label: Label = $"CanvasLayer/game over panel/VBoxContainer/NameInputPanel/name_label"


var start_pos = Vector3(0, 0.5, 5)
var target_pos = Vector3.ZERO
var score = 0
var high_score = 0
var ground_plane = Plane(Vector3.UP, 0)

var lives = 2
var max_shot_time = 5.0
var current_shot_time = 5.0
var is_game_over = false
var is_waiting = false

var all_obstacles = []

var kick_power = 0.0
var is_charging = false
var max_kick_force = 30.0
var charge_speed = 1.2
var base_fov = 75.0
var zoom_fov = 65.0

var player_name = ""
var name_saved = false
var waiting_multi = false
var is_counting_down = false

@onready var score_label: Label = $"CanvasLayer/MarginContainer/score players/HBoxContainer/score_label"
@onready var card_yellow: ColorRect = $"CanvasLayer/MarginContainer/score players/HBoxContainer/HBoxContainer/card_yellow"
@onready var card_red: ColorRect = $"CanvasLayer/MarginContainer/score players/HBoxContainer/HBoxContainer/card_red"
@onready var timer_bar: ProgressBar = $CanvasLayer/MarginContainer/VBoxContainer/timer_bar
@onready var game_over_panel: PanelContainer = $"CanvasLayer/game over panel"
@onready var message_label: Label = $CanvasLayer/HBoxContainer/message_label
@onready var final_score_lbl: Label = $"CanvasLayer/game over panel/VBoxContainer/final_score_lbl"
@onready var high_score_lbl: Label = $"CanvasLayer/game over panel/VBoxContainer/high_score_lbl"
@onready var power_bar: ProgressBar = $CanvasLayer/power_bar
@onready var hold_label: Label = $CanvasLayer/MarginContainer/HoldInstructionLabel
@onready var restart_btn: Button = $"CanvasLayer/game over panel/VBoxContainer/VBoxContainer/restart_btn"
@onready var back_menu: Button = $"CanvasLayer/game over panel/VBoxContainer/VBoxContainer/back_menu"
@onready var label_out: Label = $"CanvasLayer/game over panel/VBoxContainer/label_out"
@onready var time_label: Label = $CanvasLayer/MarginContainer/VBoxContainer/HBoxContainer/Label
@onready var timer_seconds_label: Label = $CanvasLayer/MarginContainer/VBoxContainer/HBoxContainer/timer_seconds_label
@onready var multiplayer_label: Label = $"CanvasLayer/MarginContainer/score players/multiplayer"
@onready var name_input_panel: VBoxContainer = $"CanvasLayer/game over panel/VBoxContainer/NameInputPanel"
@onready var name_line_edit: LineEdit = $"CanvasLayer/game over panel/VBoxContainer/NameInputPanel/Panel/HBoxContainer/name_line_edit"
@onready var save_name_btn: Button = $"CanvasLayer/game over panel/VBoxContainer/NameInputPanel/Panel/HBoxContainer/save_name_btn"

func _ready():

	goal_area.body_entered.connect(_on_goal_scored)
	name_input_panel.visible = false
	save_name_btn.pressed.connect(_on_save_name_pressed)
	name_line_edit.text_submitted.connect(_on_save_name_pressed)
	multiplayer_label.visible = false
	GameManager.on_update_ui_texts.connect(update_ui_texts)
	
	miss_zone.body_entered.connect(_on_miss)
	
	var immediate_mesh = ImmediateMesh.new()
	aim_line.mesh = immediate_mesh
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	aim_line.material_override = material
	
	update_ui_texts()
	reset_turn()
	
	if GameManager.is_multiplayer:
		GameManager.players_updated.connect(_on_network_players_updated)
		GameManager.all_players_eliminated.connect(_on_all_network_players_eliminated)
		GameManager.game_start_signal.connect(_on_game_start_signal)
		multiplayer_label.visible = true
		var poll_timer = Timer.new()
		poll_timer.wait_time = 2.0
		poll_timer.timeout.connect(func(): GameManager.poll_room_data())
		add_child(poll_timer)
		poll_timer.start()
		if GameManager.game_started:
			_on_game_start_signal()
	else:
		start_countdown()

func _process(delta):
	if is_counting_down: return  
	if waiting_multi:
		show_waiting_for_others()
	if is_game_over or is_waiting: return

	current_shot_time -= delta
	timer_bar.value = (current_shot_time / max_shot_time) * 100
	if timer_seconds_label:
		timer_seconds_label.text = str(ceili(current_shot_time)) + "s"
	
	if current_shot_time < 2.0:
		timer_bar.modulate = Color.RED
	else:
		timer_bar.modulate = Color.WHITE

	if current_shot_time <= 0:
		lose_life(T.t("time_out"))
		miss_sound.play()
		return

	var ball_speed = ball.linear_velocity.length()
	if ball_speed < 0.5 and ball.global_position.distance_to(start_pos) > 2.5:
		if not goal_area.get_overlapping_bodies().has(ball):
			lose_life(T.t("fail"))
			return

	for obs_data in all_obstacles:
		if obs_data.is_moving and is_instance_valid(obs_data.node):
			var current_pos = obs_data.node.global_position
			var next_pos = current_pos + (obs_data.dir * obs_data.speed * delta)
			var next_aabb = AABB(next_pos - (obs_data.size / 2.0), obs_data.size)
			var should_bounce = false
			if next_pos.x < obs_data.min_x or next_pos.x > obs_data.max_x:
				obs_data.dir.x *= -1
				should_bounce = true
			if not should_bounce:
				if check_aabb_collision(next_aabb, obs_data):
					obs_data.dir *= -1.0
					should_bounce = true
			if not should_bounce:
				obs_data.node.global_position = next_pos
	
	var mouse_pos = get_viewport().get_mouse_position()
	var ray_origin = camera.project_ray_origin(mouse_pos)
	var ray_dir = camera.project_ray_normal(mouse_pos)
	target_pos = ground_plane.intersects_ray(ray_origin, ray_dir)	
	
	if is_charging:
		kick_power = min(kick_power + delta * charge_speed, 1.0)
		update_power_bar() 
		camera.fov = lerp(camera.fov, zoom_fov, kick_power * 0.3 + delta * 1.5)
	else:
		camera.fov = lerp(camera.fov, base_fov, delta * 5.0)
		if power_bar: power_bar.value = 0 
				
	if target_pos and ball_speed < 1.0:
		var shot_dir = get_shot_direction()
		var min_force = 5.0
		var predicted_force = lerp(min_force, max_kick_force, kick_power)
		draw_trajectory(ball.global_position, shot_dir, predicted_force)
	else:
		clear_line()

	if ball_speed < 1.0 and not is_charging and not is_game_over and not is_waiting:
		hold_label.visible = true
		hold_label.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.005)
	else:
		hold_label.visible = false
		
func _unhandled_input(event):
	if is_counting_down: return 
	if is_game_over or is_waiting: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if ball.linear_velocity.length() < 1.0:
				is_charging = true
				kick_power = 0.0
				kick_dust.emitting = true
		elif !event.pressed and is_charging:
			is_charging = false
			kick_dust.emitting = false
			shoot_ball()

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			var fake_mouse_event = InputEventMouseButton.new()
			fake_mouse_event.button_index = MOUSE_BUTTON_LEFT
			fake_mouse_event.pressed = true
			fake_mouse_event.position = event.position
			fake_mouse_event.global_position = event.global_position
			_unhandled_input(fake_mouse_event)
		else:
			var fake_mouse_event = InputEventMouseButton.new()
			fake_mouse_event.button_index = MOUSE_BUTTON_LEFT
			fake_mouse_event.pressed = false
			fake_mouse_event.position = event.position
			fake_mouse_event.global_position = event.global_position
			_unhandled_input(fake_mouse_event)

func shoot_ball():
	var direction = get_shot_direction()
	if direction == Vector3.ZERO: return
	var min_force = 5.0
	var actual_force = lerp(min_force, max_kick_force, kick_power)
	ball.apply_impulse(direction * actual_force)
	if kick_sound: 
		kick_sound.pitch_scale = 0.8 + (kick_power * 0.4)
		kick_sound.play()
	kick_power = 0.0
	if power_bar: power_bar.value = 0 

func get_shot_direction() -> Vector3:
	if not target_pos: return Vector3.ZERO
	var direction = (target_pos - ball.global_position).normalized()
	direction.y = 0.4 
	return direction.normalized()

func lose_life(reason: String):
	if is_waiting: return
	is_waiting = true
	lives -= 1
	show_message(reason)
	if lives == 1:
		card_yellow.visible = true
	elif lives <= 0:
		card_red.visible = true
		if GameManager.is_multiplayer:
			GameManager.sync_eliminated(score)
			show_waiting_for_others()
			return 
	await get_tree().create_timer(1.5).timeout
	if lives <= 0:
		trigger_game_over()
	else:
		reset_turn()

func show_waiting_for_others():
	waiting_multi = true
	ball.visible = false
	message_label.text = T.t("msg_waiting")
	message_label.visible = true
	message_label.modulate = Color.WHITE	

func reset_turn():
	ball.global_position = start_pos
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	current_shot_time = max_shot_time
	kick_power = 0.0
	is_charging = false
	is_waiting = false
	waiting_multi = false
	if power_bar: power_bar.value = 0 
	clear_line()
	if kick_dust: kick_dust.emitting = false
	if goal_celebration: goal_celebration.emitting = false

func _on_goal_scored(body):
	if is_counting_down: return 
	if body == ball and not is_game_over and not is_waiting:
		is_waiting = true
		score += 1
		score_label.text = T.t("score") + str(score)
		show_message(T.t("goal"))
		goal_sound.play()
		goal_celebration.emitting = true
		if GameManager.is_multiplayer:
			GameManager.sync_score(score)
		await get_tree().create_timer(0.5).timeout
		spawn_obstacle()
		camera.fov = 90.0 
		await get_tree().create_timer(0.5).timeout
		reset_turn()

func _on_miss(body):
	if body == ball and not is_game_over and not is_waiting:
		miss_sound.play()
		lose_life(T.t("out"))

func spawn_obstacle():
	clear_all_obstacles()
	var base_obstacles = 1 + (score / 3)
	var random_bonus = randi() % 2
	var total_obstacles = min(base_obstacles + random_bonus, 8)
	for i in range(total_obstacles):
		create_obstacle()

func create_obstacle():
	var obstacle = StaticBody3D.new()
	obstacle.name = "Obstacle_" + str(all_obstacles.size())
	var height = randf_range(2.0, 4.0)
	var base_radius = randf_range(0.5, 0.9)
	var top_radius = base_radius * 0.1
	
	var cone_mesh_inst = MeshInstance3D.new()
	var cone_mesh = CylinderMesh.new()
	cone_mesh.top_radius = top_radius
	cone_mesh.bottom_radius = base_radius
	cone_mesh.height = height
	var cone_color = Color.from_hsv(0.038, 1.0, 0.937, 1.0)
	var cone_mat = StandardMaterial3D.new()
	cone_mat.albedo_color = cone_color
	cone_mat.emission_enabled = true
	cone_mat.emission = cone_color
	cone_mat.emission_energy_multiplier = 2.0
	cone_mesh.material = cone_mat
	cone_mesh_inst.mesh = cone_mesh
	cone_mesh_inst.position.y = 0
	obstacle.add_child(cone_mesh_inst)
	
	var base_mesh_inst = MeshInstance3D.new()
	var base_mesh = CylinderMesh.new()
	var base_height = 0.2
	var base_size = base_radius * 1.3
	base_mesh.top_radius = base_size
	base_mesh.bottom_radius = base_size
	base_mesh.height = base_height
	var base_mat = StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.1, 0.1, 0.1)
	base_mesh.material = base_mat
	base_mesh_inst.mesh = base_mesh
	base_mesh_inst.position.y = -height / 2.0 + base_height / 2.0
	obstacle.add_child(base_mesh_inst)
	
	var stripe1_mesh_inst = MeshInstance3D.new()
	var stripe1_mesh = CylinderMesh.new()
	var stripe1_height = height * 0.15
	var stripe1_y_pos = -height * 0.15
	var stripe1_t = (stripe1_y_pos + height / 2.0) / height
	var stripe1_radius = lerp(base_radius, top_radius, stripe1_t)
	stripe1_mesh.top_radius = stripe1_radius * 1.02
	stripe1_mesh.bottom_radius = stripe1_radius * 1.02
	stripe1_mesh.height = stripe1_height
	var stripe_mat = StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.95, 0.95)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(1, 1, 1)
	stripe_mat.emission_energy_multiplier = 1.5
	stripe1_mesh.material = stripe_mat
	stripe1_mesh_inst.mesh = stripe1_mesh
	stripe1_mesh_inst.position.y = stripe1_y_pos
	obstacle.add_child(stripe1_mesh_inst)
	
	var stripe2_mesh_inst = MeshInstance3D.new()
	var stripe2_mesh = CylinderMesh.new()
	var stripe2_height = height * 0.12
	var stripe2_y_pos = height * 0.15
	var stripe2_t = (stripe2_y_pos + height / 2.0) / height
	var stripe2_radius = lerp(base_radius, top_radius, stripe2_t)
	stripe2_mesh.top_radius = stripe2_radius * 1.02
	stripe2_mesh.bottom_radius = stripe2_radius * 1.02
	stripe2_mesh.height = stripe2_height
	stripe2_mesh.material = stripe_mat
	stripe2_mesh_inst.mesh = stripe2_mesh
	stripe2_mesh_inst.position.y = stripe2_y_pos
	obstacle.add_child(stripe2_mesh_inst)
	
	var col_shape = CollisionShape3D.new()
	var cylinder_shape = CylinderShape3D.new()
	cylinder_shape.radius = base_radius * 0.7
	cylinder_shape.height = height
	col_shape.shape = cylinder_shape
	obstacle.add_child(col_shape)
	
	var max_attempts = 20
	var valid_position = false
	var pos_x = 0.0
	var pos_y = 0.0
	var pos_z = 0.0
	var size = Vector3(base_radius * 2, height, base_radius * 2)
	for attempt in max_attempts:
		pos_x = randf_range(-5.0, 4.0)
		pos_z = randf_range(-5.0, 0.0)
		pos_y = height / 2.0 + base_height / 2.0
		var proposed_aabb = AABB(Vector3(pos_x, pos_y, pos_z) - (size / 2.0), size)
		if not check_aabb_collision(proposed_aabb, null):
			valid_position = true
			break
	if not valid_position:
		print("Advertencia: No se encontró espacio libre tras 20 intentos.")
	obstacle.global_position = Vector3(pos_x, pos_y, pos_z)
	add_child(obstacle)
	var move_range = 2.5
	var speed_multiplier = 1.0 + (score * 0.05)
	var obs_data = {
		"node": obstacle,
		"size": size,
		"is_moving": randf() > 0.5,
		"dir": Vector3(randf_range(-1, 1), 0, 0).normalized(),
		"speed": randf_range(2.0, 4.0) * speed_multiplier,
		"min_x": pos_x - move_range,
		"max_x": pos_x + move_range,
		"min_z": 0,
		"max_z": 0
	}
	all_obstacles.append(obs_data)

func clear_all_obstacles():
	for obs_data in all_obstacles:
		if is_instance_valid(obs_data.node):
			obs_data.node.queue_free()
	all_obstacles.clear()

func trigger_game_over():
	if is_game_over:
		return
	is_game_over = true
	ball.linear_velocity = Vector3.ZERO
	
	if GameManager.is_multiplayer:
		restart_btn.visible = false
	else:
		restart_btn.visible = true
	
	if score > 0:
		game_over_panel.visible = true
		final_score_lbl.visible = false
		high_score_lbl.visible = false
		back_menu.visible = false
		label_out.visible = false
		restart_btn.visible = false
		name_input_panel.visible = true
		name_label.text = T.t("name_label")
		save_name_btn.text = T.t("btn_name_save")
		name_line_edit.text = ""
		name_line_edit.grab_focus()
	else:
		_show_final_game_over()

func _on_save_name_pressed():
	if name_saved:
		return
	if player_name != "": 
		name_input_panel.visible = false
		_show_final_game_over()
	else:
		player_name = name_line_edit.text.strip_edges()
		if player_name.length() < 1:
			return
		GameManager.save_global_score(player_name, score)
		name_saved = true
		name_input_panel.visible = false
		_show_final_game_over()

func _show_final_game_over():
	final_score_lbl.visible = true
	high_score_lbl.visible = true
	back_menu.visible = true
	label_out.visible = true
	
	if GameManager.is_multiplayer:
		restart_btn.visible = false
	else:
		restart_btn.visible = true
	
	final_score_lbl.text = T.t("final_score") + str(score)
	

	var top_global_score = 0
	if GameManager.global_ranking.size() > 0:
		top_global_score = GameManager.global_ranking[0].score
		
	if score > 0 and score > top_global_score:
		high_score_lbl.text = T.t("record")
	else:
		high_score_lbl.text = T.t("high_score") + str(top_global_score)
		
	game_over_panel.visible = true

func restart_game():
	clear_all_obstacles()
	game_over_panel.visible = false
	start_pos = Vector3(0, 0.5, 5)
	target_pos = Vector3.ZERO
	score = 0
	lives = 2
	max_shot_time = 5.0
	current_shot_time = 5.0
	is_game_over = false
	is_waiting = false
	player_name = ""
	name_saved = false
	name_line_edit.editable = true
	save_name_btn.disabled = false
	score_label.text = T.t("score") + "0"
	card_yellow.visible = false
	card_red.visible = false
	var immediate_mesh = ImmediateMesh.new()
	aim_line.mesh = immediate_mesh
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	aim_line.material_override = material
	reset_turn()

func update_power_bar():
	if not power_bar: return
	power_bar.value = kick_power * 100
	var bar_color: Color
	if kick_power < 0.5:
		bar_color = Color.GREEN.lerp(Color.YELLOW, kick_power * 2.0)
	else:
		bar_color = Color.YELLOW.lerp(Color.RED, (kick_power - 0.5) * 2.0)
	var fill_style = power_bar.get_theme_stylebox("fill")
	if fill_style is StyleBoxFlat:
		fill_style.bg_color = bar_color

func show_message(text: String):
	message_label.text = text
	message_label.visible = true
	message_label.modulate = Color(1, 1, 1, 1)
	var tween = create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(message_label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func(): message_label.visible = false)

func draw_trajectory(start: Vector3, direction: Vector3, force: float):
	if not (aim_line.mesh is ImmediateMesh): return
	var immediate_mesh = aim_line.mesh as ImmediateMesh
	immediate_mesh.clear_surfaces()
	var gravity = Vector3.DOWN * ProjectSettings.get_setting("physics/3d/default_gravity")
	var velocity = direction * force
	var time_step = 0.1
	var points = [start]
	var current_pos = start
	for i in range(30):
		velocity += gravity * time_step
		current_pos += velocity * time_step
		points.append(current_pos)
		if current_pos.y < 0.0: break
	immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	immediate_mesh.surface_set_color(Color.WHITE)
	for i in range(points.size() - 1):
		var p1 = points[i]
		var p2 = points[i+1]
		var mid_point = (p1 + p2) / 2.0
		var dash_dir = (p2 - p1).normalized() * 0.15 
		immediate_mesh.surface_add_vertex(mid_point - dash_dir)
		immediate_mesh.surface_add_vertex(mid_point + dash_dir)
	immediate_mesh.surface_end()

func clear_line():
	if aim_line.mesh and aim_line.mesh is ImmediateMesh:
		var immediate_mesh = aim_line.mesh as ImmediateMesh
		immediate_mesh.clear_surfaces()

func _on_restart_btn_pressed() -> void:
	restart_game()

func get_obstacle_aabb(obs_data: Dictionary) -> AABB:
	var pos = obs_data.node.global_position
	var size = obs_data.size
	return AABB(pos - (size / 2.0), size)

func check_aabb_collision(new_aabb: AABB, exclude_obs_data = null) -> bool:
	for obs in all_obstacles:
		if exclude_obs_data != null and obs == exclude_obs_data:
			continue
		var existing_aabb = get_obstacle_aabb(obs)
		if new_aabb.intersects(existing_aabb):
			return true
	return false

func _on_back_menu_pressed() -> void:
	GameManager.volver_a_menu()

func update_ui_texts():
	hold_label.text = T.t("hold")
	restart_btn.text = T.t("restart_btn")
	back_menu.text = T.t("back_menu")
	time_label.text = T.t("time")
	label_out.text = T.t("label_out")
	score_label.text = T.t("score") + str(score)

# --- Funciones de Red ---
func _on_network_players_updated(players: Dictionary):
	var alive_count = 0
	for pid in players:
		if players[pid].get("alive", false):
			alive_count += 1
	multiplayer_label.text = str(alive_count) + T.t("msg_players")

func _on_all_network_players_eliminated():
	waiting_multi = false
	if is_game_over:
		return
	var players = []
	for pid in GameManager.player_data.get("players", {}):
		players.append({
			"id": T.t("msg_player") + pid.substr(0, 3),
			"score": GameManager.player_data.players[pid].get("score", 0)
		})
	players.sort_custom(func(a, b): return a.score > b.score)
	var final_text = T.t("msg_final")
	for i in range(players.size()):
		final_text += str(i + 1) + "º: " + str(int(players[i].score)) +T.t("goal_ranking") +"\n"
	message_label.text = final_text
	message_label.visible = true
	message_label.modulate = Color.YELLOW
	await get_tree().create_timer(3.0).timeout
	message_label.visible = false
	if GameManager.is_in_room and not GameManager.room_cleanup_scheduled:
		GameManager.room_cleanup_scheduled = true
		await get_tree().create_timer(15.0).timeout
		GameManager._make_request("DELETE", "rooms/" + GameManager.room_code + ".json")
		GameManager.is_in_room = false
	trigger_game_over()

func _on_game_start_signal():
	start_countdown()

func start_countdown():
	is_counting_down = true
	message_label.visible = true
	message_label.modulate = Color.WHITE
	
	for i in range(5, 0, -1):
		message_label.text = str(i)
		message_label.scale = Vector2(2.0, 2.0)
		var tween = create_tween()
		tween.tween_property(message_label, "scale", Vector2(1.0, 1.0), 0.8).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(1.0).timeout
	
	message_label.text = "GOOOOOOOOOOOOOOOO!"
	message_label.scale = Vector2(3.0, 3.0)
	var tween = create_tween()
	tween.tween_property(message_label, "scale", Vector2(1.0, 1.0), 0.3)
	tween.tween_property(message_label, "modulate:a", 0.0, 0.5)
	await get_tree().create_timer(0.8).timeout
	
	message_label.visible = false
	is_counting_down = false
