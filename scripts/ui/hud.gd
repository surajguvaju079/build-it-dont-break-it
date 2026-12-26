class_name GameHUD
extends Control
signal material_selected(index: int)
signal start_requested
signal restart_requested
signal undo_requested
signal delete_toggled(enabled: bool)
signal example_requested
signal clear_requested
var debug_overlay: PlaytestOverlay
var budget_label: Label
var status_label: Label
var hint_label: Label
var result_panel: PanelContainer
var result_title: Label
var result_detail: Label
var start_button: Button
var delete_button: Button
var edit_controls: Array[Control] = []
var material_buttons: Array[Button] = []
var materials: Array[BridgeMaterial] = []
var safe_content: Control
var safe_rect: Rect2 = Rect2(0, 0, 1280, 720)
var budget_bar: ProgressBar
var material_detail: Label
var progress_panel: PanelContainer
var crossing_bar: ProgressBar
var crossing_label: Label
var stress_label: Label
var result_shade: ColorRect
var result_tween: Tween
var safe_poll_elapsed: float = 0.0
var level: LevelConfig

func configure(config: LevelConfig, specs: Array[BridgeMaterial]) -> void:
	level = config
	materials = specs
	_build()
	set_budget(config.budget)
	set_state(GameStateManager.State.BUILDING)

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_content = Control.new()
	safe_content.size = Vector2(1280, 720)
	safe_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe_content)
	get_viewport().size_changed.connect(refresh_safe_area)
	var theme_value := Theme.new()
	theme_value.default_font_size = 20
	theme_value.set_color("font_color", "Label", Color("234955"))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var color := Color("fff5dc")
		if state == "hover":
			color = Color("ffe1a1")
		elif state == "pressed":
			color = Color("ffc566")
		elif state == "disabled":
			color = Color("b9c8c5")
		theme_value.set_stylebox(state, "Button", _panel(color, 12))
	theme_value.set_color("font_color", "Button", Color("234955"))
	theme_value.set_color("font_pressed_color", "Button", Color("234955"))
	theme_value.set_color("font_hover_color", "Button", Color("234955"))
	theme_value.set_color("font_disabled_color", "Button", Color("597777"))
	theme = theme_value
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _panel(Color("fff5dc"), 18))
	_position(header, Vector2(24, 20), Vector2(1232, 80))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	header.add_child(row)
	var name_column := VBoxContainer.new()
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_column)
	var title := Label.new()
	title.text = "BUILD IT, DON'T BREAK IT"
	title.add_theme_font_size_override("font_size", 27)
	name_column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "SUNNY GORGE   /   YOUR FIRST CROSSING"
	subtitle.add_theme_font_size_override("font_size", 13)
	name_column.add_child(subtitle)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 17)
	row.add_child(status_label)
	var budget_column := VBoxContainer.new()
	row.add_child(budget_column)
	budget_label = Label.new()
	budget_label.custom_minimum_size.x = 220
	budget_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	budget_column.add_child(budget_label)
	budget_bar = ProgressBar.new()
	budget_bar.show_percentage = false
	budget_bar.custom_minimum_size = Vector2(220, 8)
	budget_bar.max_value = level.budget
	budget_bar.add_theme_stylebox_override("background", _panel(Color("e1e4cb"), 4))
	budget_bar.add_theme_stylebox_override("fill", _panel(Color("58ad83"), 4))
	budget_column.add_child(budget_bar)
	var instruction := PanelContainer.new()
	instruction.add_theme_stylebox_override("panel", _panel(Color(1, 1, 0.96, 0.85), 12))
	_position(instruction, Vector2(260, 116), Vector2(760, 64))
	var message := Label.new()
	message.text = "Join the gold anchors. Build a road along the dashed line.
Add triangles above or below to carry the truck's weight."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 17)
	instruction.add_child(message)
	var footer := PanelContainer.new()
	footer.add_theme_stylebox_override("panel", _panel(Color("234955"), 16))
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24
	footer.offset_right = -24
	footer.offset_top = -142
	footer.offset_bottom = -20
	safe_content.add_child(footer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	footer.add_child(column)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	column.add_child(toolbar)
	var material_group := ButtonGroup.new()
	for i: int in materials.size():
		var spec: BridgeMaterial = materials[i]
		var button: Button = _button(toolbar, "%s\n$%d/m" % [spec.display_name, int(spec.cost_per_pixel * 100)], func() -> void: select_material(i))
		button.toggle_mode = true
		button.button_group = material_group
		button.add_theme_font_size_override("font_size", 18)
		button.custom_minimum_size.x = 144
		material_buttons.append(button)
		edit_controls.append(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)
	var undo: Button = _button(toolbar, "Undo", func() -> void: undo_requested.emit())
	edit_controls.append(undo)
	delete_button = _button(toolbar, "Erase", func() -> void: delete_toggled.emit(delete_button.button_pressed))
	delete_button.toggle_mode = true
	edit_controls.append(delete_button)
	_button(toolbar, "Restart", func() -> void: restart_requested.emit())
	start_button = _button(toolbar, "▶  Test bridge", func() -> void: start_requested.emit())
	start_button.custom_minimum_size.x = 170
	start_button.add_theme_stylebox_override("normal", _panel(Color("ffd17a"), 12))
	hint_label = Label.new()
	hint_label.text = "Tap two points or drag to build  ·  Z: undo  ·  Space: test  ·  R: rebuild"
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.custom_minimum_size.y = 22
	hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint_label.add_theme_color_override("font_color", Color("d2e9e2"))
	column.add_child(hint_label)
	var helpers := HBoxContainer.new()
	helpers.add_theme_constant_override("separation", 10)
	_position(helpers, Vector2(30, 506), Vector2(325, 52))
	edit_controls.append(_button(helpers, "Example bridge", func() -> void: example_requested.emit()))
	edit_controls.append(_button(helpers, "Clear", func() -> void: clear_requested.emit()))
	material_detail = Label.new()
	material_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	material_detail.add_theme_font_size_override("font_size", 17)
	_position(material_detail, Vector2(350, 195), Vector2(580, 36))
	progress_panel = PanelContainer.new()
	progress_panel.add_theme_stylebox_override("panel", _panel(Color("fff5dc"), 10))
	_position(progress_panel, Vector2(350, 190), Vector2(580, 46))
	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 12)
	progress_panel.add_child(progress_row)
	crossing_label = Label.new()
	crossing_label.text = "CROSSING 0%"
	crossing_label.add_theme_font_size_override("font_size", 16)
	progress_row.add_child(crossing_label)
	crossing_bar = ProgressBar.new()
	crossing_bar.show_percentage = false
	crossing_bar.custom_minimum_size = Vector2(170, 14)
	crossing_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crossing_bar.add_theme_stylebox_override("background", _panel(Color("dce8d9"), 5))
	crossing_bar.add_theme_stylebox_override("fill", _panel(Color("54b990"), 5))
	progress_row.add_child(crossing_bar)
	stress_label = Label.new()
	stress_label.add_theme_font_size_override("font_size", 16)
	progress_row.add_child(stress_label)
	debug_overlay = preload("res://scenes/ui/playtest_overlay.tscn").instantiate()
	safe_content.add_child(debug_overlay)
	result_shade = ColorRect.new()
	result_shade.color = Color(0.06, 0.18, 0.23, 0.35)
	result_shade.size = Vector2(1280, 720)
	safe_content.add_child(result_shade)
	result_panel = PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel", _panel(Color("fff5dc"), 20))
	_position(result_panel, Vector2(365, 245), Vector2(550, 220))
	var result_column := VBoxContainer.new()
	result_column.add_theme_constant_override("separation", 12)
	result_panel.add_child(result_column)
	result_title = Label.new()
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title.add_theme_font_size_override("font_size", 34)
	result_column.add_child(result_title)
	result_detail = Label.new()
	result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_detail.add_theme_font_size_override("font_size", 18)
	result_column.add_child(result_detail)
	_button(result_column, "Back to the drawing board", func() -> void: restart_requested.emit())
	select_material(0)
	refresh_safe_area()

func _position(control: Control, origin: Vector2, size_value: Vector2) -> void:
	control.position = origin
	control.size = size_value
	safe_content.add_child(control)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(76, 64)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _panel(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.shadow_color = Color(0.07, 0.2, 0.24, 0.12)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 3)
	return style

func select_material(index: int) -> void:
	for i: int in material_buttons.size():
		material_buttons[i].set_pressed_no_signal(i == index)
	var spec: BridgeMaterial = materials[index]
	material_detail.text = "%s  ·  max %d px  ·  %s" % [spec.display_name.to_upper(), roundi(spec.max_length), "tension only / no road" if spec.tension_only else "road + support"]
	material_selected.emit(index)

func set_budget(remaining: int) -> void:
	budget_label.text = "LEFT  $%d / $%d" % [remaining, level.budget]
	budget_bar.value = remaining
	budget_label.add_theme_color_override("font_color", Color("b84d3b") if remaining < level.budget * 0.15 else Color("234955"))

func set_hint(text: String) -> void:
	hint_label.text = text
	hint_label.add_theme_color_override("font_color", Color("d2e9e2"))

func set_state(state: GameStateManager.State) -> void:
	var building: bool = state == GameStateManager.State.BUILDING
	for control: Control in edit_controls:
		(control as Button).disabled = not building
	start_button.disabled = not building
	delete_button.set_pressed_no_signal(false)
	if result_tween != null and result_tween.is_valid():
		result_tween.kill()
	var finished: bool = state in [GameStateManager.State.LEVEL_COMPLETED, GameStateManager.State.LEVEL_FAILED]
	result_panel.visible = finished
	result_shade.visible = finished
	progress_panel.visible = not building
	material_detail.visible = building
	if finished:
		result_panel.pivot_offset = result_panel.size * 0.5
		result_panel.scale = Vector2.ONE * 0.94
		result_panel.modulate.a = 0.0
		result_shade.modulate.a = 0.0
		result_tween = create_tween().set_parallel(true)
		result_tween.tween_property(result_panel, "modulate:a", 1.0, 0.22)
		result_tween.tween_property(result_shade, "modulate:a", 1.0, 0.22)
		result_tween.tween_property(result_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		result_panel.scale = Vector2.ONE
		result_panel.modulate.a = 1.0
		result_shade.modulate.a = 1.0
	status_label.text = "01  /  BUILD" if building else "01  /  TESTING"
	if state == GameStateManager.State.LEVEL_COMPLETED:
		status_label.text = "01  /  DELIVERED!"
		result_title.text = "Nice engineering!"
		result_detail.text = "The truck made it safely across.
Try again with a smaller budget!"
	elif state == GameStateManager.State.LEVEL_FAILED:
		status_label.text = "01  /  TRY AGAIN"
		result_title.text = "A bridge too far!"
		result_detail.text = "Add triangles or reinforce red beams.
Your design is saved — restart to improve it."

func set_preview(cost: int, length: float, reason: String) -> void:
	if length <= 0:
		set_hint("Tap two points or drag to build  ·  Z: undo  ·  Space: test  ·  R: rebuild")
		return
	set_hint("$%d  ·  %d px  ·  %s" % [cost, roundi(length), "Ready — release or tap to place" if reason.is_empty() else reason])
	hint_label.add_theme_color_override("font_color", Color("d2e9e2") if reason.is_empty() else Color("ffb3a0"))

func set_crossing(progress: float, stress: float, broken: int) -> void:
	crossing_bar.value = clampf(progress, 0.0, 1.0) * 100.0
	crossing_label.text = "CROSSING %d%%" % roundi(crossing_bar.value)
	stress_label.text = "STRESS %d%%  ·  %d broken" % [roundi(stress * 100), broken]
	stress_label.add_theme_color_override("font_color", Color("b84d3b") if stress >= 0.85 else Color("234955"))

func refresh_safe_area() -> void:
	var window := get_window()
	var pixels: Rect2 = Rect2(Vector2(window.position), Vector2(window.size))
	var safe_pixels := Rect2(DisplayServer.get_display_safe_area())
	# Desktop display-safe-area APIs may describe the monitor rather than the window.
	if not OS.has_feature("android") and not OS.has_feature("ios"):
		safe_pixels = pixels
	apply_safe_area(SafeAreaLayout.to_design(safe_pixels, pixels))

func apply_safe_area(area: Rect2) -> void:
	safe_rect = area
	var transform: Transform2D = SafeAreaLayout.fitted_transform(area)
	safe_content.position = transform.origin
	safe_content.scale = transform.get_scale()
	if OS.has_feature("android") or OS.has_feature("ios"):
		var dpi: float = maxf(160.0, DisplayServer.screen_get_dpi())
		var pixel_scale: float = maxf(0.1, get_viewport().get_stretch_transform().get_scale().y * safe_content.scale.y)
		var target: float = SafeAreaLayout.touch_target_height(dpi, pixel_scale)
		_resize_touch_targets(safe_content, target)

func _resize_touch_targets(parent: Node, height: float) -> void:
	for child: Node in parent.get_children():
		if child is Button:
			child.custom_minimum_size.y = height
		_resize_touch_targets(child, height)

func _process(delta: float) -> void:
	# Rotation/cutout changes are infrequent; no per-frame platform polling.
	safe_poll_elapsed += delta
	if safe_poll_elapsed >= 1.0:
		safe_poll_elapsed = 0.0
		refresh_safe_area()
