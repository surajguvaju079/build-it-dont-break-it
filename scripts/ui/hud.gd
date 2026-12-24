class_name GameHUD
extends Control
signal material_selected(index: int)
signal start_requested
signal restart_requested
signal undo_requested
signal delete_toggled(enabled: bool)
signal example_requested
signal clear_requested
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
	budget_label = Label.new()
	budget_label.custom_minimum_size.x = 220
	budget_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(budget_label)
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
	footer.offset_top = -112
	footer.offset_bottom = -20
	add_child(footer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	footer.add_child(column)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	column.add_child(toolbar)
	for i: int in materials.size():
		var spec: BridgeMaterial = materials[i]
		var button: Button = _button(toolbar, "%s  $%d/m" % [spec.display_name, int(spec.cost_per_pixel * 100)], func() -> void: select_material(i))
		button.toggle_mode = true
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
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color("d2e9e2"))
	column.add_child(hint_label)
	var helpers := HBoxContainer.new()
	helpers.add_theme_constant_override("separation", 10)
	_position(helpers, Vector2(30, 532), Vector2(325, 52))
	edit_controls.append(_button(helpers, "Example bridge", func() -> void: example_requested.emit()))
	edit_controls.append(_button(helpers, "Clear", func() -> void: clear_requested.emit()))
	result_panel = PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel", _panel(Color("fff5dc"), 20))
	_position(result_panel, Vector2(390, 215), Vector2(500, 190))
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

func _position(control: Control, origin: Vector2, size_value: Vector2) -> void:
	control.position = origin
	control.size = size_value
	add_child(control)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(76, 48)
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
	material_selected.emit(index)

func set_budget(remaining: int) -> void:
	budget_label.text = "BUDGET  $%d / $%d" % [remaining, level.budget]

func set_hint(text: String) -> void:
	hint_label.text = text

func set_state(state: GameStateManager.State) -> void:
	var building: bool = state == GameStateManager.State.BUILDING
	for control: Control in edit_controls:
		(control as Button).disabled = not building
	start_button.disabled = not building
	delete_button.set_pressed_no_signal(false)
	result_panel.visible = state == GameStateManager.State.LEVEL_COMPLETED or state == GameStateManager.State.LEVEL_FAILED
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
