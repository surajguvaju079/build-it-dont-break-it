class_name PlaytestOverlay
extends PanelContainer
## A process-frame timing window, not GPU time or solver-only timing.
@export_range(0.25, 2.0, 0.25) var refresh_interval: float = 0.5
var metrics_label: Label
var sample_seconds: float = 0.0
var sample_frames: int = 0
var sample_peak_seconds: float = 0.0
var last_fps: int = 0
var last_average_ms: float = 0.0
var last_peak_ms: float = 0.0

static func allowed_in_build(debug_build: bool, editor_hint: bool) -> bool:
	return debug_build and not editor_hint

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A release export cannot enable this through a setting or command-line flag.
	if not allowed_in_build(OS.is_debug_build(), Engine.is_editor_hint()):
		visible = false
		set_process(false)
		return
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.08, 0.22, 0.28, 0.9)
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 7
	panel.content_margin_bottom = 7
	add_theme_stylebox_override("panel", panel)
	metrics_label = Label.new()
	metrics_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	metrics_label.add_theme_font_size_override("font_size", 16)
	metrics_label.add_theme_color_override("font_color", Color("fff2cb"))
	metrics_label.text = "DEBUG · measuring FPS…\nProcess frame time: collecting…"
	add_child(metrics_label)

func _process(delta: float) -> void:
	record_frame(delta)

func record_frame(delta: float) -> void:
	if metrics_label == null or delta <= 0.0 or not is_finite(delta):
		return
	sample_seconds += delta
	sample_frames += 1
	sample_peak_seconds = maxf(sample_peak_seconds, delta)
	if sample_seconds < refresh_interval:
		return
	last_fps = roundi(sample_frames / sample_seconds)
	last_average_ms = sample_seconds * 1000.0 / sample_frames
	last_peak_ms = sample_peak_seconds * 1000.0
	metrics_label.text = "DEBUG · %d FPS\nFrame avg %.1f ms | peak %.1f ms" % [last_fps, last_average_ms, last_peak_ms]
	sample_seconds = 0.0
	sample_frames = 0
	sample_peak_seconds = 0.0
