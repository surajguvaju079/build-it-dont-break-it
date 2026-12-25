class_name SafeAreaLayout
extends RefCounted
## Map physical display safe bounds through the letterboxed design viewport.
static func to_design(safe_pixels: Rect2, window_pixels: Rect2, design: Vector2 = Vector2(1280, 720)) -> Rect2:
	if safe_pixels.size.x <= 0 or safe_pixels.size.y <= 0 or window_pixels.size.x <= 0 or window_pixels.size.y <= 0:
		return Rect2(Vector2.ZERO, design)
	var factor: float = minf(window_pixels.size.x / design.x, window_pixels.size.y / design.y)
	var content := Rect2(window_pixels.position + (window_pixels.size - design * factor) * 0.5, design * factor)
	var visible: Rect2 = content.intersection(safe_pixels)
	if not visible.has_area():
		return Rect2(Vector2.ZERO, design)
	return Rect2((visible.position - content.position) / factor, visible.size / factor)

static func fitted_transform(safe: Rect2, design: Vector2 = Vector2(1280, 720)) -> Transform2D:
	var factor: float = minf(safe.size.x / design.x, safe.size.y / design.y)
	return Transform2D(0.0, Vector2.ONE * factor, 0.0, safe.position + (safe.size - design * factor) * 0.5)

static func touch_target_height(dpi: float, pixel_scale: float) -> float:
	# Keep the fixed landscape toolbar usable; unusually small/high-DPI screens
	# hit this upper bound and still require physical-device review.
	return clampf(48.0 * maxf(160.0, dpi) / 160.0 / maxf(0.1, pixel_scale), 64.0, 96.0)
