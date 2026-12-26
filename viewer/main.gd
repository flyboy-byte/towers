extends Node3D
## Read only, deliberately offline: a public replay can be copied after a match.

var frames: Array[Dictionary] = []
var index := 0
var units_root: Node3D
var title: Label
var slider: HSlider
var timer: Timer
var play_button: Button
var playing := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Usage: godot --path viewer -- /absolute/path/replay.jsonl")
		get_tree().quit(2)
		return
	var file := FileAccess.open(args[0], FileAccess.READ)
	if file == null:
		push_error("Cannot open replay")
		get_tree().quit(2)
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		var obj: Variant = JSON.parse_string(line)
		if obj is Dictionary and obj.has("state") and obj.state is Dictionary:
			frames.append(obj.state)
	if frames.is_empty() or frames[0].get("engine") != "grid-v1":
		push_error("No supported grid-v1 frames")
		get_tree().quit(2)
		return
	setup_world(frames[0])
	setup_ui()
	display_frame(0)
	print("Towers replay loaded: ", frames.size(), " frames")

func mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	return material

func cube(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat(color)
	node.position = pos
	parent.add_child(node)
	return node

func setup_world(state: Dictionary) -> void:
	var w := int(state.width)
	var h := int(state.height)
	var ground := Node3D.new()
	add_child(ground)
	for x in range(w):
		for y in range(h):
			var tint := Color("#465d4b") if (x + y) % 2 == 0 else Color("#4b634f")
			cube(ground, Vector3(x, -0.11, y), Vector3(0.98, 0.2, 0.98), tint)
	for point in state.objectives:
		var base := cube(ground, Vector3(point[0], 0.03, point[1]), Vector3(0.94, 0.12, 0.94), Color("#d0a65a"))
		base.name = "Objective"
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(w / 2.0, 14, h + 10)
	camera.look_at(Vector3((w - 1) / 2.0, 0, (h - 1) / 2.0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(float(w), float(h)) + 4
	camera.current = true
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#182322")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e5e9e4")
	env.ambient_light_energy = 0.55
	world.environment = env
	add_child(world)
	units_root = Node3D.new()
	add_child(units_root)

func setup_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -115
	canvas.add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 14)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	margin.add_child(col)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 20)
	col.add_child(title)
	var row := HBoxContainer.new()
	col.add_child(row)
	var previous := Button.new()
	previous.text = "Previous"
	previous.pressed.connect(func(): display_frame(index - 1))
	row.add_child(previous)
	play_button = Button.new()
	play_button.text = "Play"
	play_button.pressed.connect(toggle_play)
	row.add_child(play_button)
	var next := Button.new()
	next.text = "Next"
	next.pressed.connect(func(): display_frame(index + 1))
	row.add_child(next)
	slider = HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.max_value = frames.size() - 1
	slider.step = 1
	slider.value_changed.connect(func(value: float): display_frame(int(value)))
	row.add_child(slider)
	timer = Timer.new()
	timer.wait_time = 0.6
	timer.timeout.connect(func():
		if index == frames.size() - 1:
			toggle_play()
		else:
			display_frame(index + 1))
	add_child(timer)

func toggle_play() -> void:
	playing = not playing
	play_button.text = "Pause" if playing else "Play"
	if playing:
		if index == frames.size() - 1:
			display_frame(0)
		timer.start()
	else:
		timer.stop()

func display_frame(frame: int) -> void:
	index = clampi(frame, 0, frames.size() - 1)
	var state := frames[index]
	for child in units_root.get_children():
		units_root.remove_child(child)
		child.queue_free()
	for unit in state.units:
		var color := Color("#d45f49") if unit.team == "red" else Color("#488cd6")
		# Each token is a squad. Strength changes token height; no per-soldier physics.
		var offset := -0.22 if unit.team == "red" else 0.22
		var height := 0.25 + float(unit.strength) * 0.18
		cube(units_root, Vector3(float(unit.x) + offset, height * 0.5, float(unit.y)),
			Vector3(0.38, height, 0.5), color)
	title.text = "TOWERS   |   Epoch %d   |   Red %d : %d Blue%s" % [
		int(state.epoch), int(state.scores.red), int(state.scores.blue),
		"   |   Result: " + str(state.winner) if state.done else ""]
	slider.set_value_no_signal(index)
