extends Node2D

# Small interface symbols drawn with vector primitives; no replacement game art.
class HomeGlyph extends Control:
	var kind: String = "book"
	var tint: Color = Color("#e6c66f")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	func _draw() -> void:
		var unit: float = minf(size.x, size.y) / 28.0
		var origin: Vector2 = (size - Vector2(28,28) * unit) * 0.5
		draw_set_transform(origin, 0, Vector2(unit, unit))
		match kind:
			"coin":
				draw_circle(Vector2(14,14), 11, Color("#98721d"))
				draw_circle(Vector2(14,14), 9, Color("#e9c454"))
				draw_arc(Vector2(14,14), 7, 0, TAU, 24, Color("#fff0a4"), 1.3, true)
			"shop":
				draw_polyline(PackedVector2Array([Vector2(2,4),Vector2(6,4),Vector2(10,19),Vector2(22,19),Vector2(26,8),Vector2(8,8)]), tint, 2, true)
				draw_circle(Vector2(11,24), 2, tint)
				draw_circle(Vector2(21,24), 2, tint)
			"home":
				draw_colored_polygon(PackedVector2Array([Vector2(2,12),Vector2(14,2),Vector2(26,12),Vector2(23,12),Vector2(23,25),Vector2(16,25),Vector2(16,17),Vector2(12,17),Vector2(12,25),Vector2(5,25),Vector2(5,12)]), tint)
			"fish":
				draw_arc(Vector2(12,12), 8, -0.4, 3.8, 20, tint, 2, true)
				draw_line(Vector2(18,6), Vector2(22,2), tint, 2, true)
				draw_line(Vector2(22,2), Vector2(22,14), tint, 2, true)
			"trophy":
				draw_rect(Rect2(8,3,12,10), tint, false, 2)
				draw_arc(Vector2(8,7), 5, 1.57, 4.71, 12, tint, 2, true)
				draw_arc(Vector2(20,7), 5, -1.57, 1.57, 12, tint, 2, true)
				draw_line(Vector2(14,13), Vector2(14,22), tint, 2, true)
				draw_line(Vector2(7,23), Vector2(21,23), tint, 2, true)
			"profile":
				draw_arc(Vector2(14,8), 5, 0, TAU, 24, tint, 2, true)
				draw_arc(Vector2(14,24), 9, PI, TAU, 24, tint, 2, true)
			"exit":
				draw_polyline(PackedVector2Array([Vector2(15,3),Vector2(4,3),Vector2(4,25),Vector2(15,25)]), tint, 2, true)
				draw_line(Vector2(11,14),Vector2(26,14),tint,2,true)
				draw_polyline(PackedVector2Array([Vector2(20,8),Vector2(26,14),Vector2(20,20)]),tint,2,true)
			"lock":
				draw_arc(Vector2(14,11), 6, PI, TAU, 20, tint, 2, true)
				draw_rect(Rect2(6,11,16,13), tint, false, 2)
				draw_circle(Vector2(14,17), 2, tint)
			"settings":
				draw_arc(Vector2(14,14), 9, 0, TAU, 32, tint, 2, true)
				draw_arc(Vector2(14,14), 3, 0, TAU, 16, tint, 2, true)
				for i in range(8):
					var v := Vector2.from_angle(TAU * float(i) / 8.0)
					draw_line(Vector2(14,14)+v*9,Vector2(14,14)+v*12,tint,3,true)
			"water":
				draw_arc(Vector2(14,10), 7, PI, TAU, 20, tint, 2, true)
				draw_line(Vector2(7,10), Vector2(14,23), tint, 2, true)
				draw_line(Vector2(21,10), Vector2(14,23), tint, 2, true)
				draw_circle(Vector2(14,9), 3, tint)
			_:
				draw_rect(Rect2(3,4,22,20), tint, false, 2)
				draw_line(Vector2(14,4), Vector2(14,24), tint, 2, true)
				for i in range(3):
					draw_line(Vector2(6,9+i*4), Vector2(11,9+i*4), tint, 1, true)
					draw_line(Vector2(17,9+i*4), Vector2(22,9+i*4), tint, 1, true)

class FreshUI extends RefCounted:
	static func surface(fill: Color, edge: Color, radius: int = 9, pad: int = 7, opacity: float = 0.60) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(fill.r, fill.g, fill.b, fill.a * opacity)
		box.border_color = Color(edge.r, edge.g, edge.b, edge.a * 0.42) if edge.is_equal_approx(Color("#887747")) else edge
		box.set_border_width_all(1)
		box.set_corner_radius_all(radius)
		box.content_margin_left = pad
		box.content_margin_right = pad
		box.content_margin_top = pad
		box.content_margin_bottom = pad
		return box

	static func label(caption: String, font_size: int, tint: Color = Color("#f5f3ed")) -> Label:
		var item := Label.new()
		item.text = caption
		item.add_theme_font_size_override("font_size", font_size)
		item.add_theme_color_override("font_color", tint)
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return item

	static func button(caption: String, green: bool = false, height: int = 40) -> Button:
		var item := Button.new()
		item.text = caption
		item.clip_text = false
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.custom_minimum_size.y = height
		item.add_theme_font_size_override("font_size", 13)
		var base := Color("#265c28") if green else Color("#1c2920")
		for color_key in ["font_color", "font_hover_color", "font_pressed_color"]:
			item.add_theme_color_override(color_key, Color("#f4dfb1"))
		var edge := Color("#8caa57") if green else Color("#887747")
		item.add_theme_stylebox_override("normal", surface(base, edge, 8, 6))
		item.add_theme_stylebox_override("hover", surface(base.lightened(0.12), edge, 8, 6))
		item.add_theme_stylebox_override("pressed", surface(Color("#396e32"), Color("#d4b85d"), 8, 6))
		item.add_theme_stylebox_override("disabled", surface(Color("#19231c"), Color("#4d5944"), 8, 6))
		return item

	static func panel(edge: Color = Color("#887747")) -> PanelContainer:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", surface(Color("#17251c"), edge, 9, 7))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return card

	static func picture(texture: Texture2D, width: int, height: int) -> TextureRect:
		var image := TextureRect.new()
		image.texture = texture
		image.custom_minimum_size = Vector2(width, height)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return image


# A compact, swipe-only selector. Vertical gestures still reach the page scroll.
class SwipeWaterPicker extends PanelContainer:
	signal item_selected(index: int)
	signal card_activated
	var names: PackedStringArray = []
	var selected: int = 0
	var touch_id: int = -1
	var mouse_tracking: bool = false
	var start_position: Vector2
	var drag_offset: float = 0.0
	var motion: Tween
	var hinted: bool = false
	var photo_paths: PackedStringArray = []
	var previews := preload("res://location_photos.gd").new()
	var photo_cache: Dictionary = previews.textures
	var wait_for_photo := false
	var card_info: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = 68 if photo_paths.is_empty() else 480
		clip_contents = true
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		visibility_changed.connect(show_hint)
		resized.connect(queue_redraw)
		set_process(false)

	func prepare_photos() -> void:
		wait_for_photo = false
		previews.focus(photo_paths if is_visible_in_tree() else PackedStringArray(),selected)
		set_process(previews.busy())

	func _process(_dt: float) -> void:
		if previews.poll():
			queue_redraw()
		set_process(previews.busy())
		if wait_for_photo and is_visible_in_tree() and not photo_paths.is_empty():
			var path := photo_paths[selected]
			if photo_cache.has(path) or previews.failed(path):
				wait_for_photo = false
				if photo_cache.has(path):
					card_activated.emit()

	func show_hint() -> void:
		prepare_photos()
		if not is_visible_in_tree():
			return
		if not photo_paths.is_empty():
			queue_redraw()
		if hinted:
			return
		hinted = true
		motion = create_tween()
		motion.tween_interval(0.35)
		motion.tween_method(set_carousel_drag_offset, 0.0, -14.0, 0.20)
		motion.tween_method(set_carousel_drag_offset, -14.0, 0.0, 0.30)

	func set_carousel_drag_offset(value: float) -> void:
		drag_offset = value
		queue_redraw()

	func stop_motion() -> void:
		if motion != null and motion.is_valid():
			motion.kill()

	func _draw() -> void:
		if names.is_empty() or size.x < 1.0:
			return
		if not photo_paths.is_empty():
			draw_photo_cards()
			return
		var width: float = size.x * 0.72
		var step: float = width + 8.0
		var font: Font = get_theme_default_font()
		for offset in [-2, -1, 0, 1, 2]:
			var index: int = posmod(selected + int(offset), names.size())
			var x: float = (size.x - width) * 0.5 + float(offset) * step + drag_offset
			var active: bool = offset == 0
			var rect := Rect2(x, 2.0 if active else 6.0, width, 44.0 if active else 36.0)
			var style := FreshUI.surface(Color("#24462c") if active else Color("#1c2223"), Color("#9db16b") if active else Color("#53594b"), 9)
			draw_style_box(style, rect)
			var font_size: int = 17 if active else 13
			var name_width: float = font.get_string_size(names[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var baseline: float = rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
			var text_x: float = rect.get_center().x - name_width * 0.5
			# Neighbor labels peek in at the visible edge instead of empty slivers.
			if offset == -1:
				text_x = rect.end.x - name_width - 7.0
			elif offset == 1:
				text_x = rect.position.x + 7.0
			draw_string(font, Vector2(text_x, baseline), names[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#f2f3ed") if active else Color("#9ba598"))
		var spacing: float = minf(13.0, size.x / float(names.size() + 1))
		for i in range(names.size()):
			var center := Vector2(size.x * 0.5 + (float(i) - float(names.size() - 1) * 0.5) * spacing, 58.0)
			draw_circle(center, 3.3 if i == selected else 2.3, Color("#a4c66e") if i == selected else Color("#474f46"))

	func set_cards(titles: PackedStringArray, paths: PackedStringArray, index: int) -> void:
		stop_motion()
		drag_offset = 0.0
		names = titles
		photo_paths = paths
		selected = clampi(index, 0, maxi(0, names.size() - 1))
		prepare_photos()
		custom_minimum_size.y = maxf(480.0, custom_minimum_size.y)
		queue_redraw()

	func card_fraction() -> float:
		return 0.72 if photo_paths.is_empty() else 0.98

	func photo_action_rect(x: float, width: float) -> Rect2:
		return Rect2(x + 16.0, size.y - 82.0, width - 32.0, 48.0)

	func draw_centered_text(font: Font, caption: String, rect: Rect2, font_size: int, tint: Color) -> void:
		var text_width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline: float = rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		draw_string(font, Vector2(rect.position.x + maxf(0.0, (rect.size.x - text_width) * 0.5), baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, font_size, tint)

	func draw_water_icon(center: Vector2, fish: bool) -> void:
		var gold := Color("#d5bb75")
		if fish:
			draw_arc(center, 8, -0.8, 0.8, 12, gold, 1.7, true)
			draw_arc(center, 8, 2.34, 3.94, 12, gold, 1.7, true)
			draw_polyline(PackedVector2Array([center + Vector2(-6,-5), center + Vector2(0,-8), center + Vector2(6,-5), center + Vector2(11,-8), center + Vector2(11,8), center + Vector2(6,5), center + Vector2(0,8), center + Vector2(-6,5)]), gold, 1.6, true)
			draw_circle(center + Vector2(-4,-1), 1.4, gold)
		else:
			draw_arc(center + Vector2(0,-3), 7, PI, TAU, 18, gold, 1.7, true)
			draw_polyline(PackedVector2Array([center + Vector2(-7,-3), center + Vector2(0,9), center + Vector2(7,-3)]), gold, 1.7, true)
			draw_circle(center + Vector2(0,-3), 2.3, gold)

	# Reserve a fixed readable information/action area and give remaining height to the photo.
	static func photo_height_for_card(height: float) -> float:
		return maxf(168.0, height - 270.0)

	static func photo_inner_rect(x: float, width: float, height: float) -> Rect2:
		return Rect2(x + 12.0, 15.0, width - 24.0, photo_height_for_card(height) - 8.0)

	static func rounded_photo_points(target: Rect2, radius: float) -> PackedVector2Array:
		var r: float = minf(radius, minf(target.size.x, target.size.y) * 0.5)
		var centers: Array[Vector2] = [
			target.position + Vector2(r, r),
			Vector2(target.end.x - r, target.position.y + r),
			target.end - Vector2(r, r),
			Vector2(target.position.x + r, target.end.y - r)]
		var points := PackedVector2Array()
		for corner in range(4):
			for segment in range(9):
				var angle: float = PI + (float(corner) + float(segment) / 8.0) * PI * 0.5
				points.append(centers[corner] + Vector2.from_angle(angle) * r)
		return points

	func draw_photo_cards() -> void:
		var width: float = size.x * card_fraction()
		var step: float = width + 8.0
		var font: Font = get_theme_default_font()
		var picture_height: float = photo_height_for_card(size.y)
		var content_y: float = 9.0 + picture_height
		for offset in [-2, -1, 0, 1, 2]:
			if names.size() == 1 and offset != 0:
				continue
			var index: int = posmod(selected + int(offset), names.size())
			var x: float = (size.x - width) * 0.5 + float(offset) * step + drag_offset
			if x > size.x or x + width < 0.0:
				continue
			var rect := Rect2(x, 3.0, width, size.y - 29.0)
			draw_style_box(FreshUI.surface(Color("#1b2020"), Color("#87976a"), 14), rect)
			var path := photo_paths[index]
			var texture: Texture2D = photo_cache.get(path)
			var target := photo_inner_rect(x, width, size.y)
			if texture==null:
				var hint := "Фото недоступне" if previews.failed(path) else "Завантаження…"
				draw_centered_text(font,hint,target,15,Color("#aab2ab"))
			else:
				var source_size: Vector2 = texture.get_size()
				var factor: float = maxf(target.size.x / source_size.x, target.size.y / source_size.y)
				var crop: Vector2 = target.size / factor
				# Original portrait scenes: keep the shore and horizon in the landscape crop.
				var crop_origin := Vector2((source_size.x - crop.x) * 0.5, (source_size.y - crop.y) * 0.18)
				var points: PackedVector2Array = rounded_photo_points(target, 12.0)
				var uvs := PackedVector2Array()
				for point in points:
					uvs.append((crop_origin + (point - target.position) / target.size * crop) / source_size)
				draw_colored_polygon(points, Color.WHITE, uvs, texture)
			var info: Dictionary = card_info[index] if index < card_info.size() else {}
			draw_string(font, Vector2(x + 16.0, content_y + 30.0), names[index], HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, 25, Color("#f2f3ed"))
			draw_string(font, Vector2(x + 16.0, content_y + 58.0), str(info.get("subtitle", "")), HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, 14, Color("#aab2ab"))
			draw_line(Vector2(x + 16.0, content_y + 77.0), Vector2(x + width - 16.0, content_y + 77.0), Color("#454f42"))
			var rows: Array = info.get("rows", [])
			if info.has("progress"):
				var fish_y: float = content_y + 108.0
				var spot_y: float = content_y + 152.0
				draw_water_icon(Vector2(x + 25.0, fish_y - 4.0), true)
				draw_water_icon(Vector2(x + 25.0, spot_y - 4.0), false)
				draw_string(font, Vector2(x + 43.0, fish_y), "Відкрито видів риб", HORIZONTAL_ALIGNMENT_LEFT, width - 104.0, 14, Color("#f2f3ed"))
				draw_string(font, Vector2(x + 43.0, spot_y), "Місця риболовлі", HORIZONTAL_ALIGNMENT_LEFT, width - 100.0, 15, Color("#f2f3ed"))
				var fish_count: String = str(info.get("fish_count", ""))
				var spot_count: String = str(info.get("spot_count", ""))
				draw_string(font, Vector2(x + width - 16.0 - font.get_string_size(fish_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, fish_y), fish_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#f2f3ed"))
				draw_string(font, Vector2(x + width - 16.0 - font.get_string_size(spot_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, spot_y), spot_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#f2f3ed"))
				var meter := Rect2(x + 43.0, fish_y + 8.0, width - 111.0, 6.0)
				draw_style_box(FreshUI.surface(Color("#353e34"), Color("#353e34"), 3, 0), meter)
				var fraction: float = clampf(float(info["progress"]), 0.0, 1.0)
				if fraction > 0.0:
					draw_style_box(FreshUI.surface(Color("#9cbd69"), Color("#9cbd69"), 3, 0), Rect2(meter.position, Vector2(meter.size.x * fraction, meter.size.y)))
			else:
				var line_y: float = content_y + 99.0
				for line in rows:
					draw_string(font, Vector2(x + 16.0, line_y), str(line), HORIZONTAL_ALIGNMENT_LEFT, width - 32.0, 14, Color("#e2e4db"))
					line_y += 19.0
			var enabled: bool = bool(info.get("enabled", false))
			var action := photo_action_rect(x, width)
			draw_style_box(FreshUI.surface(Color("#2b572c") if enabled else Color("#303432"), Color("#8da75e") if enabled else Color("#454d42"), 9), action)
			draw_centered_text(font, str(info.get("action", "")), action.grow(-4.0), 17, Color("#f2f3ed") if enabled else Color("#959b93"))
		var spacing: float = minf(15.0, size.x / float(names.size() + 1))
		for i in range(names.size()):
			var center := Vector2(size.x * 0.5 + (float(i) - float(names.size() - 1) * 0.5) * spacing, size.y - 12.0)
			if i == selected:
				draw_style_box(FreshUI.surface(Color("#a4c66e"), Color("#a4c66e"), 3, 0), Rect2(center - Vector2(6, 2.5), Vector2(12, 5)))
			else:
				draw_circle(center, 2.6, Color("#474f46"))

	func select(index: int) -> void:
		if names.is_empty():
			return
		var next: int = posmod(index, names.size())
		if next == selected:
			return
		selected = next
		if not photo_paths.is_empty():
			prepare_photos()
		queue_redraw()
		item_selected.emit(selected)

	func contains_point(point: Vector2) -> bool:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * point
		return Rect2(Vector2.ZERO, size).has_point(local)

	func begin_swipe(point: Vector2) -> void:
		stop_motion()
		set_carousel_drag_offset(0.0)
		start_position = point

	func track_swipe(point: Vector2) -> void:
		var delta: Vector2 = point - start_position
		if absf(delta.x) > absf(delta.y) * 1.4:
			set_carousel_drag_offset(clampf(delta.x, -size.x * card_fraction(), size.x * card_fraction()))
		else:
			set_carousel_drag_offset(0.0)

	func finish_swipe(point: Vector2) -> void:
		var delta: Vector2 = point - start_position
		stop_motion()
		if not photo_paths.is_empty() and delta.length() < 10.0 and selected < card_info.size():
			var transform: Transform2D = get_global_transform_with_canvas().affine_inverse()
			var width: float = size.x * card_fraction()
			var action := photo_action_rect((size.x - width) * 0.5, width)
			if action.has_point(transform * start_position) and action.has_point(transform * point) and bool(card_info[selected].get("enabled", false)):
				set_carousel_drag_offset(0.0)
				card_activated.emit()
				return
		if absf(delta.x) >= 38.0 and absf(delta.x) > absf(delta.y) * 1.4:
			var direction: int = 1 if delta.x < 0.0 else -1
			select(selected + direction)
			set_carousel_drag_offset(drag_offset + float(direction) * (size.x * card_fraction() + 8.0))
		motion = create_tween()
		motion.tween_method(set_carousel_drag_offset, drag_offset, 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			touch_id = -1
			mouse_tracking = false
			return
		if event is InputEventScreenTouch:
			if event.pressed:
				if touch_id == -1 and contains_point(event.position):
					touch_id = event.index
					begin_swipe(event.position)
			elif event.index == touch_id:
				touch_id = -1
				finish_swipe(event.position)
		elif event is InputEventScreenDrag and event.index == touch_id:
			track_swipe(event.position)
		elif event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_tracking = touch_id == -1 and contains_point(event.position)
				if mouse_tracking:
					begin_swipe(event.position)
			elif mouse_tracking:
				mouse_tracking = false
				finish_swipe(event.position)
		elif event is InputEventMouseMotion and mouse_tracking and event.device != -1:
			track_swipe(event.position)


class ProfileSwipeArea extends VBoxContainer:
	signal swiped(direction: int)
	var start := Vector2.ZERO
	var touch: int = -1
	var mouse_down: bool = false

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			touch = -1
			mouse_down = false
			return
		if event is InputEventScreenTouch:
			if event.pressed and touch < 0 and get_global_rect().has_point(event.position):
				touch = event.index
				start = event.position
			elif not event.pressed and event.index == touch:
				touch = -1
				finish(event.position)
		elif event is InputEventMouseButton and event.device != -1 and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_down = touch < 0 and get_global_rect().has_point(event.position)
				if mouse_down:
					start = event.position
			elif mouse_down:
				mouse_down = false
				finish(event.position)

	func finish(point: Vector2) -> void:
		var delta: Vector2 = point - start
		if absf(delta.x) > 45.0 and absf(delta.x) > absf(delta.y) * 1.5:
			swiped.emit(1 if delta.x < 0.0 else -1)


# Actual full-screen Control pages, independent of legacy modal windows.
class MenuPage extends PanelContainer:
	signal about_to_popup
	var title: String = ""
	var ok_button_text: String = ""
	var dialog_text: String = ""
	var body_scroll: ScrollContainer
	var message_label: Label

	func _ready() -> void:
		hide()

	func popup_centered() -> void:
		about_to_popup.emit()
		if is_instance_valid(message_label):
			message_label.text = dialog_text
		if is_instance_valid(body_scroll):
			body_scroll.set_deferred("scroll_vertical", 0)
		show()


# Shared touch-first card browser. Row indices and metadata deliberately use
# the same contract as the former ItemList so gameplay transactions stay intact.
class MenuCards extends VBoxContainer:
	signal item_selected(index: int)
	signal selection_cleared
	signal action_requested(index: int)
	var rows: Array[Dictionary] = []
	var wide_cards: bool = true
	var custom_card_height: int = 0
	var fit_card_content: bool = false
	var item_count: int:
		get: return rows.size()
	var selected_index: int = -1
	var pending_render: bool = false
	var grid: GridContainer
	var tiles: Dictionary = {}
	var empty_label: Label

	func _ready() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 6)
		grid = GridContainer.new()
		grid.columns = 1 if wide_cards else 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		add_child(grid)
		empty_label = Label.new()
		empty_label.text = "Поки немає записів"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(empty_label)
		request_render()

	func clear() -> void:
		rows.clear()
		selected_index = -1
		request_render()

	func add_item(caption: String, image: Texture2D = null, selectable: bool = true) -> int:
		rows.append({"text": caption, "image": image, "disabled": not selectable, "metadata": null, "tooltip": caption})
		request_render()
		return rows.size() - 1

	func remove_item(index: int) -> void:
		if index < 0 or index >= rows.size():
			return
		rows.remove_at(index)
		if selected_index == index:
			selected_index = -1
		elif selected_index > index:
			selected_index -= 1
		request_render()

	func set_item_progress(index: int, value: float, goal: float) -> void:
		rows[index]["progress"] = clampf(value / maxf(1.0, goal), 0.0, 1.0)
		request_render()

	func set_item_dimmed(index: int, dimmed: bool) -> void:
		rows[index]["dimmed"] = dimmed
		request_render()

	func set_item_action(index: int, caption: String, enabled: bool) -> void:
		rows[index]["action"] = caption
		rows[index]["action_enabled"] = enabled
		request_render()

	func set_item_image_path(index: int, path: String) -> void:
		rows[index]["image_path"] = path
		request_render()

	func set_item_metadata(index: int, value: Variant) -> void:
		rows[index]["metadata"] = value

	func get_item_metadata(index: int) -> Variant:
		return rows[index]["metadata"]

	func get_item_text(index: int) -> String:
		return str(rows[index]["text"])

	func set_item_tooltip(index: int, caption: String) -> void:
		rows[index]["tooltip"] = caption
		request_render()

	func set_item_disabled(index: int, disabled: bool) -> void:
		rows[index]["disabled"] = disabled
		if disabled and selected_index == index:
			selected_index = -1
		request_render()

	func get_selected_items() -> PackedInt32Array:
		return PackedInt32Array([selected_index]) if selected_index >= 0 else PackedInt32Array()

	func select(index: int) -> void:
		if index < 0 or index >= rows.size() or bool(rows[index]["disabled"]):
			return
		selected_index = index
		sync_selection()

	func deselect_all() -> void:
		selected_index = -1
		sync_selection()

	func sync_selection() -> void:
		for index in tiles:
			var tile: Button = tiles[index]
			tile.set_pressed_no_signal(int(index) == selected_index)

	func choose(index: int) -> void:
		if index < 0 or index >= rows.size() or bool(rows[index]["disabled"]):
			return
		selected_index = index
		sync_selection()
		item_selected.emit(index)

	func request_item_action(index: int) -> void:
		if index >= 0 and index < rows.size() and bool(rows[index].get("action_enabled", false)):
			choose(index)
			action_requested.emit(index)

	func request_render() -> void:
		if pending_render:
			return
		pending_render = true
		rebuild.call_deferred()

	func rebuild() -> void:
		pending_render = false
		if not is_instance_valid(grid):
			return
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
		tiles.clear()
		grid.columns = 1 if wide_cards else 2
		for index in range(rows.size()):
			var row: Dictionary = rows[index]
			var tile := Button.new()
			tile.tooltip_text = str(row["tooltip"])
			tile.mouse_filter = Control.MOUSE_FILTER_PASS
			tile.toggle_mode = true
			tile.disabled = bool(row["disabled"])
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.custom_minimum_size.y = custom_card_height if custom_card_height > 0 else (96 if wide_cards else 156)
			grid.add_child(tile)
			var content: BoxContainer = HBoxContainer.new() if wide_cards else VBoxContainer.new()
			tile.add_child(content)
			content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			content.offset_left = 9
			content.offset_right = -9
			content.offset_top = 7
			content.offset_bottom = -7
			content.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_theme_constant_override("separation", 8)
			var artwork: Texture2D = row["image"] as Texture2D
			var image_path: String = str(row.get("image_path", ""))
			if artwork == null and not image_path.is_empty():
				artwork = load(image_path) as Texture2D
			if artwork != null:
				var picture := TextureRect.new()
				picture.texture = artwork
				picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				picture.custom_minimum_size = Vector2(90, 0) if wide_cards else Vector2(0, 66)
				picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if bool(row.get("dimmed",false)):
					picture.modulate = Color(0.78, 0.78, 0.78, 1.0)
				content.add_child(picture)
			var details := VBoxContainer.new()
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			details.alignment = BoxContainer.ALIGNMENT_CENTER
			details.mouse_filter = Control.MOUSE_FILTER_IGNORE
			content.add_child(details)
			var parts: PackedStringArray = str(row["text"]).split(" · ")
			var caption := Label.new()
			caption.text = parts[0]
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
			caption.add_theme_font_size_override("font_size", 14 if wide_cards else 13)
			if tile.disabled:
				caption.modulate.a = 0.55
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			details.add_child(caption)
			for part_index in range(1, parts.size()):
				var detail := Label.new()
				detail.text = parts[part_index]
				detail.add_theme_font_size_override("font_size", 12)
				detail.add_theme_color_override("font_color", Color("#e7c875") if parts[part_index].contains("грн") else Color("#c6cebd"))
				detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
				details.add_child(detail)
			if row.has("progress"):
				var meter := ProgressBar.new()
				meter.max_value = 1.0
				meter.value = float(row["progress"])
				meter.show_percentage = false
				meter.custom_minimum_size.y = 7
				meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
				details.add_child(meter)
			if row.has("action"):
				var action := Button.new()
				action.text = str(row["action"])
				action.mouse_filter = Control.MOUSE_FILTER_PASS
				action.disabled = not bool(row["action_enabled"])
				action.custom_minimum_size = Vector2(76, 44)
				action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				action.add_theme_font_size_override("font_size", 13)
				var active_style := StyleBoxFlat.new()
				active_style.bg_color = Color("#386b3bc9")
				active_style.border_color = Color("#b49a56")
				active_style.set_border_width_all(1)
				active_style.set_corner_radius_all(9)
				action.add_theme_stylebox_override("normal", active_style)
				content.add_child(action)
				action.pressed.connect(request_item_action.bind(index))
			if fit_card_content:
				content.minimum_size_changed.connect(fit_tile_height.bind(tile, content))
				fit_tile_height.call_deferred(tile, content)
			tiles[index] = tile
			tile.pressed.connect(choose.bind(index))
		sync_selection()
		empty_label.visible = rows.is_empty()

	func fit_tile_height(tile: Button, content: BoxContainer) -> void:
		if is_instance_valid(tile) and is_instance_valid(content):
			tile.custom_minimum_size.y = maxf(float(custom_card_height), content.get_combined_minimum_size().y + 14.0)


# Roadmap: finish gameplay first. Photo rendering is temporary; do not animate
# photo masks further. Prototype Ros in 3D with shared water, wind, vegetation,
# weather and lighting; benchmark on Android before converting the other 19 spots.
# Keep economy, inventory, fish IDs and gameplay rules independent of scene geometry.
const GameCatalog = preload("res://game_catalog.gd")
const NativeSave = preload("res://native_save.gd")
const NATIVE_FIELDS: Array[String] = ["lab_money_cents","lab_xp","active_location_id","selected_bait","selected_depth","bait_stock","feed_stock","feed_index","spin_mode","feeder_mode","spin_rod_index","spin_lure_index","feeder_rod_index","feeder_basket_index","owned_tackle","tackle_selection","tackle_condition","spin_owned","spin_condition","feeder_owned","feeder_condition","keepnet_tier","keepnet","catch_records","player_stats","permit_clock","permit_until","order_active","order_counts","achievement_unlocked","achievement_claimed","artifact_state","research_days","prut_quest","sonar_owned","sonar_active","fish_population","level_location_pass","game_settings","player_name","player_avatar"]
var player_name: String = "Рибалка"
var player_avatar: int = 0
var native_save_enabled: bool = false
var native_save_elapsed: float = 0.0
var native_save_label: Label
var native_save_schema: Dictionary = {}

var catalog = GameCatalog.new()
# Immutable catalog indexes: shared across spots on the same parent water.
var water_pool_cache: Dictionary = {}
var bait_pool_cache: Dictionary = {}
var spin_pool_cache: Dictionary = {}
var fight_ui_elapsed: float = 0.0
const FIGHT_UI_INTERVAL: float = 0.05
# Original search catalog, independent of water rendering.
var artifact_data: Dictionary = {}
var research_data: Dictionary = {}
var research_days: Dictionary = {}
var prut_quest: Dictionary = {}
var research_dialog: MenuPage
var sonar_data: Dictionary = {}
var pricing_data: Dictionary = {}
var settings_data: Dictionary = {}
var game_settings: Dictionary = {}
var settings_dialog: MenuPage
var fps_toggle: CheckButton
var settings_button: Button
var sonar_owned: Array[int] = []
var sonar_active: int = -1
var sonar_dialog: MenuPage
var sonar_list: MenuCards
var sonar_action: Button
var sonar_status: Label
var fish_population: Dictionary = {}
var artifact_state: Dictionary = {"found": {}, "chapter": 0, "magnets": [], "equip": -1, "rope": false, "survey": false, "wear": 100, "collections": [], "misses": [0,0,0,0,0,0,0,0,0,0], "attempts": 0, "museumDay": 0, "museumRepeats": 0, "museumPaid": 0}
var artifact_shop: MenuPage
var artifact_shop_list: MenuCards
var artifact_shop_summary: Label
var artifact_buy_button: Button
var artifact_repair_button: Button
var artifact_journal: MenuPage
var artifact_sector_picker: OptionButton
var artifact_tool_picker: OptionButton
var artifact_search_status: Label
var artifact_search_bar: ProgressBar
var artifact_pull_button: Button
var artifact_album: MenuCards
var artifact_chapter_button: Button
var artifact_collection_button: Button
var artifact_search_held: bool = false
var artifact_search_progress: float = 0.0
var artifact_search_depth: SpinBox
var location_picker: OptionButton
var bait_picker: OptionButton
var selected_bait: String = ""
var bait_stock: Dictionary = {}
# Session-only spin inventory; starter pair granted for testing.
var spin_mode: bool = false
# Session feeder inventory; starter pair granted for testing. Groundbait follows.
var feeder_mode: bool = false
var feeder_row: HBoxContainer
var feeder_rod_picker: OptionButton
var feeder_basket_picker: OptionButton
var feeder_rod_index: int = 0
var feeder_basket_index: int = 0
var feed_picker: OptionButton
var feed_index: int = 0
var feed_stock: Array[int] = [10, 0, 0, 0, 0, 0]
var feed_age: float = 0.0
const FEEDER_KEYS: Array[String] = ["feederRod", "basket"]
var feeder_owned: Dictionary = {"feederRod": [0], "basket": [0]}
var feeder_condition: Dictionary = {"feederRod": {0: 100}, "basket": {0: 100}}
var method_picker: OptionButton
var spin_row: HBoxContainer
var bait_depth_row: HBoxContainer
var spin_rod_picker: OptionButton
var spin_lure_picker: OptionButton
var spin_rod_index: int = 0
var spin_lure_index: int = 0
var spin_distance: float = 1.0
var spin_owned: Dictionary = {"spinRod": [0], "spinLure": [0]}
var spin_condition: Dictionary = {"spinRod": {0: 100}, "spinLure": {0: 100}}
const SPIN_KEYS: Array[String] = ["spinRod", "spinLure"]
var depth_picker: SpinBox
var selected_depth: float = 1.5
const TACKLE_KEYS: Array[String] = ["rod", "reel", "line", "hook", "float"]
const FLOAT_UNLOCK_LEVELS: Array[int] = [1, 1, 8, 18, 35, 60, 1]
var tackle_selection: Dictionary = {"rod": 0, "reel": 0, "line": 0, "hook": 0, "float": 0}
var tackle_button: Button
var tackle_dialog: MenuPage
var equipment_mode_picker: OptionButton
var equipment_mode_buttons: Array[Button] = []
var equipment_main_page: VBoxContainer
var equipment_item_page: VBoxContainer
var equipment_item_title: Label
var equipment_item_list: VBoxContainer
var equipment_tiles: Dictionary = {}
var equipment_titles: Dictionary = {}
var equipment_slot_labels: Dictionary = {}
var equipment_slot_images: Dictionary = {}
var equipment_slot_condition: Dictionary = {}
var fresh_equipment_actions: HBoxContainer
var fresh_equipment_summary: PanelContainer
var equipment_groups: Dictionary = {}
var equipment_special_pickers: Dictionary = {}
var tackle_summary: Label
# LAB condition values are per owned item, independent of scene rendering.
var tackle_condition: Dictionary = {"rod": {0: 100}, "reel": {0: 100}, "line": {0: 100}, "hook": {0: 100}, "float": {0: 100}}
var repair_button: Button
# Session-only keepnet tier; original IDs and capacities from the legacy catalog.
var keepnet_tier: int = 0
var keepnet: Array[Dictionary] = []
var keepnet_button: Button
var catch_dialog: AcceptDialog
var catch_summary: Label
var catch_picture: TextureRect
var catch_release_button: Button
var catch_sale_button: Button
var catch_trophy_button: Button
var catch_sale_is_trophy: bool = false
var catch_sale_confirm: ConfirmationDialog
var catch_pending_index: int = -1
var catch_pending_entry: Dictionary = {}
var keepnet_dialog: MenuPage
var keepnet_list: MenuCards
var keepnet_summary: Label
var keepnet_fill_bar: ProgressBar
var keepnet_filter: OptionButton
var keepnet_selected_detail: Label
var keepnet_visible_indices: Array[int] = []
var keepnet_empty_label: Label
var release_button: Button
var sell_button: Button
var trophy_sale_button: Button
# Original order IDs, repeatable with at most three accepted contracts.
var order_active: Array[int] = []
var order_counts: Dictionary = {}
var order_dialog: MenuPage
var order_confirm: ConfirmationDialog
var order_list: MenuCards
var order_summary: Label
var order_detail: Label
var order_accept_button: Button
var order_cancel_button: Button
var order_deliver_button: Button
var order_ids: Array[int] = []
var pending_order: int = -1
var pending_selection: Array[int] = []
# Separate session economy: never writes to migrated progress.
var lab_money_cents: int = 0
var lab_xp: int = 0
# Session catch records, keyed by original species ID, never by display name.
var catch_records: Dictionary = {}
# Session-only counters; catches/weight/trophies derived from catch_records.
var player_stats: Dictionary = {"visited_0": 1}
var stats_dialog: MenuPage
# Original achievement IDs retained; unsupported milestones remain pending.
var achievement_unlocked: Dictionary = {}
var achievement_claimed: Dictionary = {}
var achievement_dialog: MenuPage
var achievement_list: MenuCards
var achievement_summary: Label
var achievement_claim_button: Button
var achievement_ids: Array[int] = []
var achievement_filter: OptionButton
var medal_dialog: MenuPage
var medal_art: Dictionary = {}
var profile_medal_list: MenuCards
var profile_medal_heading: Label
var profile_medal_ids: Array[int] = []
var profile_name_label: Label
var profile_level_label: Label
var profile_xp_label: Label
var profile_xp_bar: ProgressBar
var profile_balance: Label
var profile_avatar_button: Button
var profile_banner: TextureRect
var home_avatar_picture: TextureRect
var profile_stats_page: VBoxContainer
var profile_records_page: VBoxContainer
var profile_tabs: Array[Button] = []
var profile_stat_values: Dictionary = {}
var profile_records_list: MenuCards
var profile_tab_index: int = 0
var profile_avatar_dialog: MenuPage
var profile_name_dialog: ConfirmationDialog
var profile_name_input: LineEdit
var profile_avatar_choices: Array[Button] = []
var avatar_textures: Dictionary = {}
var round_avatar_textures: Dictionary = {}
var encyclopedia_search: LineEdit
var encyclopedia_water: SwipeWaterPicker
var encyclopedia_progress: ProgressBar
var encyclopedia_saved_scroll: int = 0
var order_filter: OptionButton
var order_filter_buttons: Array[Button] = []
var research_cards: VBoxContainer
var encyclopedia_button: Button
var encyclopedia_dialog: MenuPage
var encyclopedia_list: MenuCards
var encyclopedia_summary: Label
var encyclopedia_detail: Label
var encyclopedia_conditions: Label
var encyclopedia_records: Label
var encyclopedia_entry_title: Label
var encyclopedia_filter: OptionButton
var encyclopedia_browse_page: VBoxContainer
var encyclopedia_entry_page: VBoxContainer
var encyclopedia_entry_image: TextureRect
var encyclopedia_ids: Array[int] = []
# Original simulator permits: three in-game days, 4h48m of active fishing time.
const PERMIT_NAMES: Array[String] = ["Сом", "Білий амур"]
const PERMIT_PRICES: Array[int] = [100000, 70000]
const PERMIT_DURATION: float = 4320.0
var permit_clock: float = 0.0
var permit_until: Dictionary = {}
# Original r247 progression curve and equipment unlocks.
const LAB_MAX_LEVEL: int = 100
const TACKLE_UNLOCK_LEVELS: Array[int] = [1, 1, 8, 18, 35, 60]
const SPIN_UNLOCK_LEVELS: Array[int] = [3, 8, 18, 30, 45, 60]
const FEEDER_UNLOCK_LEVELS: Array[int] = [5, 12, 25, 45]
const BASKET_UNLOCK_LEVELS: Array[int] = [5, 5, 12, 25, 45]
var tackle_pickers: Dictionary = {}
var owned_tackle: Dictionary = {"rod": [0], "reel": [0], "line": [0], "hook": [0], "float": [0]}
var shop_dialog: MenuPage
var shop_balance: Label
var fresh_shop_tabs: Array[Button] = []
var fresh_shop_filter: int = 0
var equipment_active_key: String = ""
var fresh_shop_group: int = 0
var fresh_shop_subtabs: GridContainer
var fresh_shop_subtab_buttons: Dictionary = {}
var equipment_consumable_groups: Dictionary = {}
var equipment_consumable_labels: Dictionary = {}
var equipment_consumable_images: Dictionary = {}
var settings_update_panel: PanelContainer
var settings_preferences: Dictionary = {}
var settings_volume: Dictionary = {}
var fresh_shop_rows: GridContainer
var fresh_shop_tab_bar: HBoxContainer
var fresh_shop_special_bar: HBoxContainer
var fresh_shop_discount: Label
var fresh_shop_products: Array[Dictionary] = []
var fresh_shop_actions: Array[Button] = []
var fresh_fps_buttons: Dictionary = {}
var shop_sonar_link: Button
var shop_search_link: Button
const SHOP_CATEGORY_KEYS: Array[String] = ["rod", "reel", "line", "hook", "float", "spinRod", "spinLure", "feederRod", "basket", "bait", "feed", "keepnet", "permit"]
const SHOP_CATEGORY_LABELS: Array[String] = ["Вудилища", "Котушки", "Волосінь", "Гачки", "Поплавці", "Спінінги", "Приманки", "Фідерні вудилища", "Годівниці", "Наживки", "Прикормка", "Садки", "Ліцензії"]
var resale_dialog: MenuPage
var resale_list: MenuCards
var resale_balance: Label
var resale_sell_button: Button
var resale_items: Array[Dictionary] = []
var photo: Texture2D
var rig_assets: Dictionary = {}
var menu_art: Dictionary = {}
var menu_art_cache: Dictionary = {}
var lab_menu_icons: Dictionary = {}
var equipment_thumbnails: Dictionary = {}
const NativeRig = preload("res://native_rig_3d.gd")
var native_rig: NativeRig
var native_rig_ready: bool = false
const RiverScene = preload("res://river_scene.gd")
var river_scene: RiverScene
var river_scene_ready: bool = false
var river_3d_enabled: bool = false
const WorldFishingRig = preload("res://world_fishing_rig.gd")
var world_fishing_rig: WorldFishingRig
var shared_rig_active: bool = false
var hud_walk_toggle: Button
var hud_camera_toggle: Button
var walk_mode: bool = false
var walk_hint_left := 0.0
var walk_hint_seen := false
var walk_move_touch: int = -1
var walk_look_touch: int = -1
var walk_drag_origin := Vector2.ZERO
var walk_direction := Vector2.ZERO
const WALK_STICK_RADIUS: float = 52.0
const ROS_TRACE_PATH: String = "user://ros-diagnostic.log"
const ROS_PREVIOUS_PATH: String = "user://ros-diagnostic-previous.log"
var ros_trace_active: bool = false
var ros_trace_start: int = 0
var ros_trace_next: int = 0
var ros_trace_sample: bool = false
var ros_trace_count: int = 0
var android_focus_lost: bool = false
var android_app_paused: bool = false
var android_resume_after: int = 0
var android_render_suspended: bool = false
const LabContentRuntime = preload("res://lab_content_runtime.gd")
var lab_content_runtime: LabContentRuntime
var lab_ambient_player: AudioStreamPlayer
var lab_music_player: AudioStreamPlayer
var lab_audio_resources: Dictionary = {}
var river_audio := preload("res://ros_audio.gd").new()
var lab_home_background: Texture2D
var lab_home_atlas: Texture2D
const LabContentDownloader = preload("res://lab_content_downloader.gd")
var lab_content_downloader: LabContentDownloader
var lab_content_panel: VBoxContainer
var lab_content_status: Label
var lab_content_action: Button
var lab_content_cancel: Button
var lab_content_progress: ProgressBar
var lab_content_pending: bool = false
var lab_starting: bool = false
var lab_guard_active: bool = false
var lab_visual_failed: bool = false
const LabUpdater = preload("res://lab_updater.gd")
var lab_updater: LabUpdater
var lab_update_status: Label
var lab_update_check: Button
var lab_update_download: Button
var lab_home_update: Button
var lab_update_dialog: AcceptDialog
var lab_update_message: Label
var lab_update_progress: ProgressBar
var lab_update_action: Button
var lab_update_cancel: Button
var lab_update_offered_code: int = 0
var rig_textures: Dictionary = {}
var rig_visible_last: bool = false
var reel_visual_angle: float = 0.0
var info: Dictionary
var fps_label: Label
var elapsed := 0.0
var frames := 0
# Preview-only casting state: no changes to legacy save or economy.
enum CastState { IDLE, AIMING, IN_WATER, BITE, HOOKED }
# Temporary laboratory timings; original fishing balance will be migrated separately.
const BITE_WINDOW: float = 2.0
var bite_time_left: float = 0.0
var hooked_fish: Dictionary = {}
var hooked_weight: float = 0.0
# Pin the simulation to this cast. Hiding the viewport must not switch a
# hooked fish to the percentage-based photo mode or roll a new catch.
var world_cast: bool = false
const RosSchools = preload("res://ros_schools.gd")
var ros_shoals: RosSchools
const RosDive = preload("res://ros_dive.gd")
var ros_dive: RosDive
var dive_button: Button
var dive_species: HBoxContainer
var dive_nav: VBoxContainer
var dive_free: Button
var dive_controls: HBoxContainer
var dive_readout: Label
var dive_hint: Label
var bite_record := {}
var ros_bait_point := Vector3.INF
var cast_limit_kg: float = 0.0
var drag_percent: int = 60
var drag_row: HBoxContainer
var drag_label: Label
var drag_minus: Button
var drag_plus: Button
var fight_distance: float = 1.0
var fight_tension: float = 0.0
var fight_elapsed: float = 0.0
var reeling: bool = false
var controls_panel: PanelContainer
var fishing_bottom: PanelContainer
var water_title: Label
var water_balance: Label
var water_level: Label
var water_mode: Label
var hud_menu_button: Button
var hud_actions: VBoxContainer
var hud_compact := true
var hud_strip: HBoxContainer
var hud_fold: Button
var strip_walk: Button
var strip_camera: Button
var load_bar_fill: StyleBoxFlat
var hud_river_toggle: Button
var chart_button: Button
var chart_page: MenuPage
var chart_body: VBoxContainer
var weather_choices: Array[Button] = []
var ros_temperature: Label
var ros_metrics: Label
var ros_quality_buttons: Array[Button] = []
const ROS_VIDEO_PATH := "user://ros_video.cfg"
var ros_chart := preload("res://ros_chart.gd").new()
var settings_river_toggle: CheckButton
var hud_depth_row: HBoxContainer
var hud_depth_value: Label
var hud_depth_minus: Button
var hud_depth_plus: Button
var hud_bait: OptionButton
var hud_bait_access: Button
var fishing_choices: MenuCards
var choosing_feed: bool = false
var hud_feed: Button
var hud_dig: Button
var hud_refresh_elapsed: float = 0.0
var home_open: bool = true
var home_panel: Control
var home_profile: Label
var home_balance: Label
var home_xp_bar: ProgressBar
var home_hero: TextureRect
var menu_backdrops: Array[TextureRect] = []
var shared_menu_fade: GradientTexture2D
var home_base_tile: Button
var ranking_dialog: MenuPage
var ranking_records_list: MenuCards
var home_water_dialog: MenuPage
var home_water_carousel: SwipeWaterPicker
var home_water_stage: bool = false
var home_water_group: int = 0
var home_water_ids: Array[int] = []
var home_water_notice: Label
var home_save_dialog: MenuPage
var home_journal_dialog: MenuPage
var journal_cards: Dictionary = {}
var journal_counts: Dictionary = {}
var journal_overview: Label
var journal_routes: Dictionary = {}
var home_buttons: Array[Button] = []
var home_exit_confirm: ConfirmationDialog
var home_banners: Array[TextureRect] = []
var home_xp_text: Label
var home_nav: HBoxContainer
var fishing_setup_dialog: MenuPage
var fishing_setup_button: Button
var mobile_ui_theme: Theme
var interior_ui_theme: Theme
var lab_original_interior_theme: Theme
var settings_content: VBoxContainer
var fishing_status: Label
var last_fishing_status: String = ""
var fight_panel: VBoxContainer
var fight_label: Label
var tension_bar: ProgressBar
var reel_button: Button
var cast_state := CastState.IDLE
var cast_uv := Vector2.ZERO
var cast_endpoint := Vector3.INF
var active_location_id: int = 0
const LOCATION_LEVELS: Array[int] = [1,5,12,20,35,2,4,6,7,10,15,15,20,25,23,28,32,40,45,50]
var level_location_pass: Array[int] = [0]
var water_outline: PackedVector2Array = PackedVector2Array()
var cast_button: Button
var import_button: Button
func _ready():
	if OS.has_feature("android") and FileAccess.file_exists(ROS_TRACE_PATH):
		var previous := FileAccess.open(ROS_PREVIOUS_PATH,FileAccess.WRITE)
		if previous != null:
			previous.store_string(FileAccess.get_file_as_string(ROS_TRACE_PATH))
			previous.flush()
	if not catalog.load_catalog():
		push_error("Catalog or locations missing")
		get_tree().quit(1)
		return
	var run_model_tests: bool = DisplayServer.get_name() == "headless" or OS.has_feature("editor")
	build_fish_pool_index()
	if not load_menu_art():
		push_error("Original menu images missing")
		get_tree().quit(1)
		return
	if not load_original_rig():
		push_error("Original rig assets missing")
		get_tree().quit(1)
		return
	artifact_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/artifact-source-audit.json"))
	if run_model_tests:
		verify_artifact_search_model()
	research_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/research-source-audit.json"))
	if run_model_tests:
		verify_research_model()
	sonar_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sonar-population-source-audit.json"))
	if run_model_tests:
		verify_sonar_population()
	pricing_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/pricing-source-audit.json"))
	if run_model_tests:
		verify_pricing_model()
	settings_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/settings-source-audit.json"))
	game_settings = default_game_settings()
	if run_model_tests:
		verify_settings_model()
	var f = FileAccess.open("res://assets/scene.json", FileAccess.READ)
	assert(f != null)
	info = JSON.parse_string(f.get_as_text())
	photo = catalog.location_texture(active_location_id)
	assert(photo != null)
	water_outline = read_water_outline(catalog.scenes[active_location_id])
	for i in range(catalog.scenes.size()):
		var outline: PackedVector2Array = read_water_outline(catalog.scenes[i])
		assert(outline.size() >= 3, "Missing or unsupported original water outline for location %d" % i)
	if run_model_tests:
		verify_fight_model()
	if run_model_tests:
		verify_fish_pools()
		verify_pool_index()
	if run_model_tests:
		verify_catch_parameters()
	if run_model_tests:
		verify_bait_pools()
	if run_model_tests:
		verify_depth_model()
	if run_model_tests:
		verify_tackle_model()
	if run_model_tests:
		verify_keepnet_model()
	if run_model_tests:
		verify_economy_model()
	if run_model_tests:
		verify_permit_model()
	if run_model_tests:
		verify_catch_records()
		verify_landed_choice()
	if run_model_tests:
		verify_player_stats()
	if run_model_tests:
		verify_achievement_model()
	if run_model_tests:
		verify_order_model()
	if run_model_tests:
		verify_level_model()
	if run_model_tests:
		verify_location_levels()
	if run_model_tests:
		verify_shop_model()
	if run_model_tests:
		verify_resale_model()
	if run_model_tests:
		verify_wear_model()
	if run_model_tests:
		verify_spin_model()
	if run_model_tests:
		verify_spin_inventory()
	if run_model_tests:
		verify_feeder_model()
	if run_model_tests:
		verify_feeder_inventory()
	if run_model_tests:
		verify_groundbait_model()
	if run_model_tests:
		verify_bait_stock_model()
	if run_model_tests:
		verify_keepnet_upgrades()
	for entry in catalog.data.baits:
		bait_stock[str(entry[0])] = 0
	bait_stock[str(catalog.data.baits[0][0])] = 20
	fps_label = Label.new()
	fps_label.position = Vector2(8, 8)
	fps_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	fps_label.add_theme_constant_override("shadow_offset_x", 2)
	fps_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(fps_label)
	apply_game_settings()
	lab_updater = LabUpdater.new()
	add_child(lab_updater)
	lab_updater.initialize()
	setup_legacy_import()
	lab_updater.checked.connect(refresh_lab_update_ui)
	native_rig = NativeRig.new()
	add_child(native_rig)
	native_rig_ready = native_rig.initialize()
	river_scene = RiverScene.new()
	add_child(river_scene)
	river_scene.bind_display(get_photo_rect)
	var ros_photo: Dictionary = catalog.scenes[0]
	river_scene_ready = river_scene.initialize(read_water_outline(ros_photo),Vector2(float(ros_photo["width"]),float(ros_photo["height"])))
	# HUD construction precedes scene initialization. An empty save does
	# not restore a mode or emit a control change on its first visit.
	refresh_river_mode_controls()
	if run_model_tests:
		assert(hud_river_toggle.visible and not settings_river_toggle.disabled, "First Ros visit exposes the mode before any interaction")
		assert(river_scene_ready and river_scene.verify_geometry(), "Ros geometry and original cast-coordinate projection")
		print("ROS_NATIVE_GEOMETRY_PASS")
		assert(river_scene.verify_walk(),"Bank walking, eye height, water boundary and moved-camera casting")
		print("ROS_WALK_PASS")
		var original_snapshot: Dictionary = native_snapshot()
		set_river_mode(true)
		assert(river_3d_enabled and settings_river_toggle.button_pressed and hud_river_toggle.text == "Режим: 3D", "Fishing and settings toggles synchronized")
		set_river_mode(false)
		assert(not river_3d_enabled and not settings_river_toggle.button_pressed and hud_river_toggle.text == "Режим: 2D", "Classic mode restored")
		assert(native_snapshot() == original_snapshot, "View mode does not mutate gameplay or saves")
		print("ROS_MODE_TOGGLE_PASS")
	if run_model_tests:
		assert(native_rig_ready and native_rig.verify_models(), "All original GLB tackle models import")
		print("NATIVE_RIG_IMPORT_PASS 22")
		assert(native_rig.verify_flex_model(), "Native rod bend and projected guide alignment")
		print("NATIVE_RIG_FLEX_PASS")
	if run_model_tests:
		assert(controls_panel.get_combined_minimum_size().x <= 369.0, "Mobile HUD must fit 393px portrait viewport")
		assert(fishing_bottom.get_combined_minimum_size().x <= 365.0, "Bottom HUD must fit portrait viewport")
		assert(hud_depth_minus.get_parent() == hud_depth_plus.get_parent(), "Original depth controls")
		print("MOBILE_HUD_WIDTH_PASS")
		assert(home_buttons.size() == 8 and home_open, "Simplified home menu structure")
		assert(is_instance_valid(home_base_tile) and home_base_tile.disabled and home_base_tile.tooltip_text == "Рибальська база", "Future fishing base is locked")
		assert(equipment_groups.size() == 9 and equipment_special_pickers.size() == 4, "Equipment navigation completeness")
		assert(equipment_visible_for_mode("rod", 0) and not equipment_visible_for_mode("rod", 1) and equipment_visible_for_mode("spinLure", 1) and equipment_visible_for_mode("basket", 2) and not equipment_visible_for_mode("hook", 1), "Equipment mode routing")
		assert(is_instance_valid(home_journal_dialog) and journal_routes.size() == 3 and journal_cards.size() == 4 and not journal_cards.has("Статистика"), "Four journal sections without duplicate profile")
		assert(home_buttons[0].tooltip_text == "Магазин" and home_nav.get_child_count() == 4, "Approved home navigation")
		assert(home_buttons[-2].tooltip_text == "Налаштування" and home_buttons[-1].tooltip_text == "Вихід", "Exit is the final home tile")
		for tile in home_buttons:
			assert(tile.tooltip_text != "Садок", "Keepnet stays in fishing HUD only")
		assert(is_instance_valid(keepnet_button) and is_instance_valid(home_exit_confirm), "Fishing keepnet and exit confirmation retained")
		print("ORIGINAL_HOME_MENU_PASS")
		verify_interior_theme()
		verify_menu_cards()
		verify_menu_art()
		assert(lab_updater.verify_model(), "LAB update manifest validation")
		assert(is_instance_valid(lab_content_panel) and not lab_content_panel.visible, "PCK controls disabled without trusted runtime")
		print("LAB_UPDATER_MODEL_PASS")
	native_save_schema = native_snapshot()
	if run_model_tests:
		verify_native_gameplay_save()
	if run_model_tests:
		verify_legacy_conversion()
	if run_model_tests:
		verify_extended_save_compatibility()
	restore_native_progress()
	# Visual content cannot change inventory, world coordinates or save schema.
	lab_content_runtime = LabContentRuntime.new()
	# Only bundled Vorbis loops for Android. Keep legacy WAV packs disabled.
	add_child(river_audio)
	if not OS.has_feature("android"):
		lab_ambient_player = AudioStreamPlayer.new()
		lab_music_player = AudioStreamPlayer.new()
		add_child(lab_ambient_player)
		add_child(lab_music_player)
	if river_scene_ready and OS.has_feature("android"):
		var visual_pack: Dictionary = lab_content_runtime.prepare(lab_updater.current_code,LabContentRuntime.pinned_key())
		if not visual_pack.is_empty():
			if LabContentRuntime.apply_visual(visual_pack,river_scene.water_material,river_scene.shore_material,river_scene.crown_batch,river_scene.base_crown,river_scene.river_environment,river_scene.river_sun,river_scene):
				# Rebind the day, reflection and underwater light to the
				# newly mounted atmosphere before the first river frame.
				river_scene.weather.setup(river_scene)
				river_scene.sync_surface()
				lab_starting = true
				confirm_lab_visual_ready.call_deferred()
			else:
				reject_lab_visual("visual application failed")
	if river_scene_ready:
		var video := ConfigFile.new()
		var quality := 0
		if video.load(ROS_VIDEO_PATH)==OK:
			var saved_quality: Variant = video.get_value("ros","quality",0)
			if saved_quality is int and saved_quality>=0 and saved_quality<RiverScene.PRESETS.size():
				quality = saved_quality
		select_ros_quality(quality,false)
	initialize_lab_content_ui()
	if OS.has_feature("android"):
		lab_updater.check.call_deferred()
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-home="):
			capture_home_preview.call_deferred(arg.trim_prefix("--capture-home="))

func confirm_lab_visual_ready() -> void:
	# Keep the trial marker through menu/rig setup and real foreground draws.
	if not river_scene_ready or not native_rig_ready:
		reject_lab_visual("scene or tackle unavailable")
		return
	apply_lab_presentation()
	var draws: int = 0
	while draws < 3:
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		draws = draws + 1 if android_render_allowed() else 0
	if not lab_content_runtime.confirm_ready(true):
		reject_lab_visual("startup confirmation failed")
		return
	lab_starting = false
	lab_guard_active = lab_content_runtime.boot.scene_phase() == LabContentRuntime.Boot.Scene.WAITING
	if lab_guard_active:
		lab_content_runtime.boot.record(lab_content_runtime.revision,"menu drawn, awaiting 3D")

func reject_lab_visual(reason: String) -> void:
	lab_visual_failed = true
	lab_starting = false
	lab_guard_active = false
	lab_content_runtime.boot.record(lab_content_runtime.revision,reason)
	lab_content_runtime.boot.reject_boot(lab_content_runtime.revision)
	lab_content_status.text = "Збій ресурсів. Відкрийте гру знову для відновлення."

func guard_lab_scene(wanted: bool) -> bool:
	if lab_guard_active:
		if not lab_content_runtime.observe_scene(wanted,Engine.get_frames_drawn()):
			reject_lab_visual("3D guard unavailable")
		elif lab_content_runtime.boot.scene_phase() == LabContentRuntime.Boot.Scene.VERIFIED:
			lab_guard_active = false
	return wanted and not lab_starting and not lab_visual_failed

func _exit_tree() -> void:
	guard_lab_scene(false)

func apply_lab_presentation() -> void:
	if river_scene_ready:
		river_scene.atmosphere.sync(river_scene)
	if native_rig_ready:
		native_rig.set_reel_body_overrides(lab_content_runtime.visual.get("reel_bodies",{}))
		native_rig.set_rod_body_overrides(lab_content_runtime.visual.get("rod_bodies",{}))
		if is_instance_valid(world_fishing_rig):
			world_fishing_rig.key = ""
	apply_confirmed_menu_icons(lab_content_runtime.visual.get("menu_icons",{}))
	lab_audio_resources = {} if OS.has_feature("android") else lab_content_runtime.visual.get("audio",{})
	lab_home_background = LabContentRuntime.select_home_background(lab_content_runtime.visual,null)
	if is_instance_valid(home_hero):
		home_hero.texture = lab_home_background if lab_home_background != null else photo
	LabContentRuntime.apply_menu_palette(interior_ui_theme,lab_original_interior_theme,lab_content_runtime.visual)
	lab_home_atlas = lab_content_runtime.visual.get("home_atlas")
	for banner in home_banners:
		if is_instance_valid(banner):
			banner.texture = home_banner_texture(str(banner.get_meta("home_banner_key")))

func capture_home_preview(path: String) -> void:
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	var view_size: Vector2 = get_viewport_rect().size
	var last_card: Button = home_buttons[-1]
	var nav_top: float = home_nav.get_global_rect().position.y
	print("HOME_LAYOUT_BOUNDS ", {"balance":home_balance.get_global_rect(), "last_card":last_card.get_global_rect(), "nav_top":nav_top,"viewport":view_size})
	assert(home_balance.size.x >= 40 and home_balance.size.y <= 28, "Balance is one readable line")
	var avatar_image: Image = home_avatar_picture.texture.get_image()
	assert(avatar_image.get_pixel(0, 0).a == 0.0 and avatar_image.get_pixel(72, 72).a > 0.99, "Circular home avatar mask")
	assert(avatar_texture(player_avatar).get_image().get_pixel(0, 0).a > 0.99, "Full profile portrait stays square")
	assert(home_hero.get_parent() == home_panel and home_panel.is_ancestor_of(home_profile) and home_panel.is_ancestor_of(home_balance), "Profile and balance overlay the shared home background")
	assert(home_hero.mouse_filter == Control.MOUSE_FILTER_IGNORE and home_hero.size.is_equal_approx(home_panel.size), "Full screen passive background")
	assert(home_buttons[0].get_global_rect().position.y < 320, "Profile header remains compact")
	assert(last_card.get_global_rect().end.y <= nav_top, "All eight home sections fit above navigation")
	var screenshot: Image = get_viewport().get_texture().get_image()
	var error: Error = screenshot.save_png(path)
	if error != OK:
		push_error("Home preview capture failed")
		get_tree().quit(1)
		return
	print("HOME_VISUAL_CAPTURE_PASS ", screenshot.get_size())
	home_buttons[-1].pressed.emit()
	await get_tree().process_frame
	assert(home_exit_confirm.visible and home_exit_confirm.ok_button_text == "Вийти", "Exit requires confirmation")
	home_exit_confirm.hide()
	open_home_waters()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(home_water_ids.size() == catalog.data.waterNames.size(), "All original waters visible")
	assert(home_water_carousel.photo_paths.size() == home_water_ids.size(), "Original water photographs")
	assert(home_water_carousel.card_info.size() == home_water_ids.size(), "Complete swipe cards")
	assert(home_water_notice.size.y <= 42 and home_water_notice.size.x >= 40, "Water balance remains on one line")
	assert(home_water_carousel.card_fraction() >= 0.97, "Full width water card")
	assert(home_water_carousel.get_global_rect().position.y < 110, "Compact water page header")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("waters.png"))
	var previous_location: int = active_location_id
	var previous_money: int = lab_money_cents
	var tap_width: float = home_water_carousel.size.x * home_water_carousel.card_fraction()
	var tap_local: Vector2 = home_water_carousel.photo_action_rect((home_water_carousel.size.x - tap_width) * 0.5, tap_width).get_center()
	var tap_point: Vector2 = home_water_carousel.get_global_transform_with_canvas() * tap_local
	home_water_carousel.begin_swipe(tap_point)
	home_water_carousel.finish_swipe(tap_point)
	assert(home_water_stage and active_location_id == previous_location and lab_money_cents == previous_money, "Card action opens spots without travel")
	var covered: int = 0
	for water in range(catalog.data.waterNames.size()):
		show_home_water_spots(water)
		covered += home_water_ids.size()
		for id in home_water_ids:
			assert(int(catalog.data.locations[id]["water"]) == water, "Spot belongs to water")
	assert(covered == 20, "All original fishing spots")
	show_home_water_spots(int(catalog.data.locations[active_location_id]["water"]))
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("water-spots.png"))
	back_from_menu(home_water_dialog)
	assert(not home_water_stage and active_location_id == previous_location and lab_money_cents == previous_money, "Browsing never charges travel")
	home_water_dialog.hide()
	assert(home_water_carousel.photo_cache.is_empty(), "Release hidden water previews")
	print("WATER_CAROUSEL_VISUAL_CAPTURE_PASS ", covered)
	open_home_shop()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(shop_balance.size.y <= 38, "Shop balance stays on one line")
	assert(fresh_shop_rows.columns == 2 and fresh_shop_actions.size() == fresh_shop_products.size(), "Each product has its own action")
	assert(shop_dialog.body_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "Hidden scroll indicator with swipe enabled")
	assert(not fresh_shop_subtab_buttons.has(-1), "No all category")
	assert(fresh_shop_rows.get_global_rect().end.x <= view_size.x, "Shop fits portrait width")
	for tab in fresh_shop_tabs:
		assert(tab.size.x >= 48, "Readable category tab")
	var shop_shot: Image = get_viewport().get_texture().get_image()
	if shop_shot.save_png(path.get_base_dir().path_join("shop.png")) != OK:
		push_error("Shop preview capture failed")
		get_tree().quit(1)
		return
	print("SHOP_VISUAL_CAPTURE_PASS ", shop_shot.get_size())
	shop_dialog.hide()
	tackle_button.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(tackle_dialog.visible and equipment_main_page.visible, "Equipment page visible")
	assert(tackle_dialog.body_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "Equipment uses hidden scrollbar")
	for key in equipment_tiles:
		var action: Button = equipment_tiles[key]
		if action.is_visible_in_tree():
			assert(action.size.x >= 76 and action.get_global_rect().end.x <= view_size.x, "Readable equipment action")
	var equipment_shot: Image = get_viewport().get_texture().get_image()
	if equipment_shot.save_png(path.get_base_dir().path_join("equipment.png")) != OK:
		push_error("Equipment preview capture failed")
		get_tree().quit(1)
		return
	print("EQUIPMENT_VISUAL_CAPTURE_PASS ", equipment_shot.get_size())
	tackle_dialog.hide()
	settings_button.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(settings_dialog.visible and lab_update_check.is_visible_in_tree() and lab_update_download.is_visible_in_tree(), "Updater accessible in settings")
	var settings_shot: Image = get_viewport().get_texture().get_image()
	if settings_shot.save_png(path.get_base_dir().path_join("settings.png")) != OK:
		push_error("Settings preview capture failed")
		get_tree().quit(1)
		return
	print("SETTINGS_VISUAL_CAPTURE_PASS ", settings_shot.get_size())
	settings_dialog.hide()
	home_journal_dialog.popup_centered()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(journal_cards.size() == 4 and not journal_cards.has("Статистика"), "Journal excludes profile")
	for key in journal_cards:
		var card: Button = journal_cards[key]
		assert(card.is_visible_in_tree() and card.get_global_rect().end.x <= view_size.x, "Journal card fits")
	var journal_shot: Image = get_viewport().get_texture().get_image()
	if journal_shot.save_png(path.get_base_dir().path_join("journal.png")) != OK:
		push_error("Journal preview capture failed")
		get_tree().quit(1)
		return
	print("JOURNAL_VISUAL_CAPTURE_PASS ", journal_shot.get_size())
	home_journal_dialog.hide()
	encyclopedia_button.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("encyclopedia.png"))
	var expected_species: int = 0
	for fish_entry in catalog.data.fish:
		if fish_entry.get("permit") != "trash" and (catch_records.get(int(fish_entry["id"]), {}) as Dictionary).is_empty():
			expected_species += 1
	assert(encyclopedia_filter.item_count == 3 and encyclopedia_list.item_count == expected_species, "Uncaught species default")
	var swipe_origin: Vector2 = encyclopedia_water.get_global_transform_with_canvas() * (encyclopedia_water.size * 0.5)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = swipe_origin
	touch.pressed = true
	encyclopedia_water._input(touch)
	touch.pressed = false
	touch.position = swipe_origin + Vector2(-80, 0)
	encyclopedia_water._input(touch)
	assert(encyclopedia_water.selected == 1, "Horizontal swipe selects next water")
	for fish_id in encyclopedia_ids:
		assert(fish_matches_water(catalog.data.fish[fish_id], 0), "Water filter updates on swipe")
	touch.pressed = true
	touch.position = swipe_origin
	encyclopedia_water._input(touch)
	touch.pressed = false
	touch.position = swipe_origin + Vector2(0, 80)
	encyclopedia_water._input(touch)
	assert(encyclopedia_water.selected == 1, "Vertical swipe does not change water")
	encyclopedia_water.select(0)
	assert(encyclopedia_list.item_count == expected_species, "All waters restored")
	assert(encyclopedia_list.item_count > 0, "Encyclopedia has entries")
	encyclopedia_list.choose(0)
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	assert(encyclopedia_entry_page.visible and not encyclopedia_browse_page.visible, "Encyclopedia details replace list")
	assert(not encyclopedia_entry_title.text.is_empty() and not encyclopedia_conditions.text.is_empty(), "Original fish data shown")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("encyclopedia-entry.png"))
	show_encyclopedia_page(false)
	assert(encyclopedia_browse_page.visible and not encyclopedia_entry_page.visible, "Return to encyclopedia list")
	print("ENCYCLOPEDIA_VISUAL_CAPTURE_PASS ", expected_species)
	encyclopedia_dialog.hide()
	achievement_filter.select(0)
	refresh_achievements()
	achievement_dialog.popup_centered()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	assert(achievement_filter.item_count == 2, "No public medal or ready tabs")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("achievements.png"))
	achievement_dialog.hide()
	var previous_unlocks: Dictionary = achievement_unlocked.duplicate()
	achievement_unlocked.clear()
	refresh_profile_medals()
	assert(profile_medal_ids.is_empty() and not profile_medal_list.visible, "Locked medals are hidden")
	stats_dialog.popup_centered()
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	assert(profile_tabs.size() == 2 and profile_balance.size.y <= 42, "Profile tabs and compact balance")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("profile.png"))
	var previous_records: Dictionary = catch_records.duplicate(true)
	for entry in catalog.data.fish:
		if entry.get("permit") != "trash" and not catch_records.has(int(entry["id"])):
			record_catch(catch_records, entry, 1200)
			if catch_records.size() >= 6:
				break
	refresh_profile_content()
	select_profile_tab(1)
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	assert(profile_records_page.visible and not profile_stats_page.visible, "Profile records tab")
	assert(profile_records_list.tiles.size() > 0, "Record cards present")
	for tile in profile_records_list.tiles.values():
		var content: Control = tile.get_child(0)
		assert(content.get_global_rect().end.y <= tile.get_global_rect().end.y + 0.5, "Record text fits within card")
		assert(content.get_combined_minimum_size().y <= tile.size.y - 13.0, "Record card reserves text height")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("profile-records.png"))
	catch_records = previous_records
	refresh_profile_content()
	select_profile_tab(0)
	open_profile_avatars()
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	assert(profile_avatar_dialog.visible and profile_avatar_choices.size() == 6, "Tap to choose avatar")
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("profile-avatars.png"))
	back_from_menu(profile_avatar_dialog)
	stats_dialog.hide()
	for medal in catalog.data.themedMedals:
		for id in medal[1]:
			achievement_unlocked[int(id)] = true
	refresh_profile_medals()
	assert(profile_medal_ids.size() == 21 and medal_art.size() == 21, "All original earned medals appear in profile")
	stats_dialog.popup_centered()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("medals.png"))
	stats_dialog.hide()
	achievement_unlocked = previous_unlocks
	refresh_profile_medals()
	refresh_orders()
	order_dialog.popup_centered()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("orders.png"))
	order_dialog.hide()
	research_dialog.popup_centered()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("research.png"))
	print("JOURNAL_DETAIL_VISUAL_CAPTURE_PASS")
	research_dialog.hide()
	home_open = false
	assert(active_location_id==0)
	set_river_mode(true)
	toggle_angler_view()
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	assert(shared_rig_active and river_scene.third_person and world_fishing_rig.angler.is_visible_in_tree())
	assert(hud_camera_toggle.get_global_rect().end.x<=view_size.x+0.5)
	var angler_shot: Image = get_viewport().get_texture().get_image()
	if angler_shot.save_png(path.get_base_dir().path_join("angler.png"))!=OK:
		get_tree().quit(1)
		return
	print("ANGLER_VISUAL_CAPTURE_PASS")
	# Preview-only fixture. Never save it or run it in an exported game.
	if OS.has_feature("editor"):
		native_save_enabled = false
		set_process(false)
		cast_uv = Vector2(0.62,0.46)
		cast_limit_kg = effective_tackle_strength()
		set_cast_state(CastState.IN_WATER)
		bite_time_left = 0.35
		for i in range(150):
			_process(1.0/30.0)
			if cast_state==CastState.BITE:
				break
		assert(cast_state==CastState.BITE and world_cast)
		hooked_fish = catalog.data.fish[0]
		hooked_weight = 0.8
		toggle_cast()
		reeling = true
		for i in range(200):
			_process(1.0/30.0)
			if fight_elapsed>1.5 and world_fishing_rig.marker.global_position.y > -0.018:
				break
		await get_tree().create_timer(0.12).timeout
		await RenderingServer.frame_post_draw
		assert(drag_row.is_visible_in_tree() and reel_button.get_global_rect().end.x<=view_size.x+0.5)
		assert(fishing_bottom.get_global_rect().position.y>controls_panel.get_global_rect().end.y)
		assert(not hud_actions.visible and controls_panel.size.y<80.0,"Clear view of the water while fighting")
		var fight_shot := get_viewport().get_texture().get_image()
		if fight_shot.save_png(path.get_base_dir().path_join("fight.png"))!=OK:
			get_tree().quit(1)
			return
		print("FIGHT_VISUAL_CAPTURE_PASS")
		for i in range(420):
			if cast_state!=CastState.HOOKED:
				break
			if world_fishing_rig.hooked.scoop_s>=0.85:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("ros-net.png"))
				break
			_process(1.0/30.0)
		set_cast_state(CastState.IDLE)
		chart_button.pressed.emit()
		await get_tree().create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		assert(chart_page.visible and ros_chart.size.x>200)
		var chart_shot := get_viewport().get_texture().get_image()
		if chart_shot.save_png(path.get_base_dir().path_join("ros-map.png"))!=OK:
			get_tree().quit(1)
			return
		chart_page.hide()
		_process(1.0/30.0)
		for preset in [1,2,3,4,5]:
			river_scene.weather.select(preset)
			for frame in range(4):
				await RenderingServer.frame_post_draw
			var photo_3d := river_scene.texture().get_image()
			if photo_3d.save_png(path.get_base_dir().path_join("ros-weather-%d.png"%preset))!=OK:
				get_tree().quit(1)
				return
		river_scene.set_third_person(false)
		river_scene.weather.select(0)
		for side in [-1,1]:
			river_scene.return_to_landing()
			var x := 47.95*float(side)
			var z := river_scene.terrain.near_z(x)+1.0
			river_scene.camera.position = Vector3(x,river_scene.ground_height_at(Vector2(x,z))+1.65,z)
			river_scene.walk_yaw = -float(side)*1.105
			river_scene.walk_pitch = -0.105
			river_scene.look_walk(Vector2.ZERO)
			river_scene.mirror_stale = true
			_process(1.0/30.0)
			for frame in range(4):
				await RenderingServer.frame_post_draw
			var bank := "upstream" if side<0 else "downstream"
			river_scene.texture().get_image().save_png(path.get_base_dir().path_join("ros-"+bank+".png"))
		river_scene.return_to_landing()
		toggle_dive()
		for species in range(3):
			choose_dive_species(species)
			for frame in range(15):
				_process(1.0/30.0)
			for frame in range(3):
				await RenderingServer.frame_post_draw
			assert(river_scene.view.get_camera_3d()==ros_dive.camera)
			var capture: Image = get_viewport().get_texture().get_image()
			if capture.save_png(path.get_base_dir().path_join("ros-dive-%d.png"%species))!=OK:
				get_tree().quit(1)
				return
		start_free_dive()
		for frame in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("ros-swim.png"))
		leave_dive()
		# Limit only the preview pool, leaving the encounter and hook set intact.
		var water_id := int(catalog.data.locations[0].water)
		var demo_pool: Array[Dictionary] = [catalog.data.fish[6]]
		bait_pool_cache[water_id][selected_bait] = demo_pool
		cast_uv = Vector2(0.53,0.38)
		cast_limit_kg = 8.0
		set_cast_state(CastState.IN_WATER)
		bite_time_left = 3.8
		var visit := world_fishing_rig.visitor
		for step in range(420):
			_process(1.0/30.0)
			visit.declines = false
			if visit.phase==visit.Phase.INSPECT:
				break
		assert(visit.phase==visit.Phase.INSPECT)
		var body := world_fishing_rig.fish_mesh.mesh
		toggle_dive()
		for step in range(5):
			_process(1.0/30.0)
		for frame in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("ros-inspect.png"))
		for step in range(200):
			if cast_state==CastState.BITE:
				break
			_process(1.0/30.0)
		assert(cast_state==CastState.BITE)
		toggle_cast()
		assert(cast_state==CastState.HOOKED and body==world_fishing_rig.fish_mesh.mesh)
		for step in range(6):
			_process(1.0/30.0)
		for frame in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.get_base_dir().path_join("ros-strike.png"))
		leave_dive()
		print("ROS_UNDERWATER_CAPTURE_PASS")
	get_tree().quit()

# Diagnostic data is local, bounded and independent of the save system.
func ros_trace_mark(stage: String) -> void:
	if not ros_trace_active or ros_trace_count >= 240:
		return
	var file := FileAccess.open(ROS_TRACE_PATH,FileAccess.READ_WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("%d ms | %s" % [Time.get_ticks_msec()-ros_trace_start,stage])
	file.flush()
	ros_trace_count += 1

func ros_trace_tick(wanted: bool) -> void:
	ros_trace_sample = false
	if not OS.has_feature("android"):
		return
	if not wanted:
		if ros_trace_active:
			ros_trace_mark("3D scene left or hidden")
			ros_trace_active = false
		return
	var now: int = Time.get_ticks_msec()
	if not ros_trace_active:
		var file := FileAccess.open(ROS_TRACE_PATH,FileAccess.WRITE)
		if file == null:
			return
		file.store_line("ROS DIAGNOSTICS | " + Time.get_datetime_string_from_system(true) + " UTC | pid=" + str(OS.get_process_id()))
		file.store_line("device=%s android=%s gpu=%s api=%s renderer=%s" % [OS.get_model_name(),OS.get_version(),RenderingServer.get_video_adapter_name(),RenderingServer.get_video_adapter_api_version(),str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))])
		file.store_line("base=%s resources=%s screen=%s" % [str(lab_updater.current_code),str(lab_content_runtime.revision if lab_content_runtime != null else 0),str(get_viewport_rect().size)])
		file.flush()
		file.close()
		ros_trace_active = true
		ros_trace_count = 0
		ros_trace_start = now
		ros_trace_next = now
	if now < ros_trace_next or ros_trace_count >= 230:
		return
	ros_trace_next = now + (500 if now-ros_trace_start < 15000 else 5000)
	ros_trace_sample = true
	ros_trace_mark("frame begin fps=%s static_mem=%s render_mem=%s system_mem=%s" % [str(Engine.get_frames_per_second()),str(Performance.get_monitor(Performance.MEMORY_STATIC)),str(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),str(OS.get_memory_info())])
	ros_trace_mark("textures=%d buffers=%d resources=%d orphans=%d" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])

func ros_log_tail(path: String, limit: int = 12000) -> String:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return ""
	file.seek(maxi(0,file.get_length()-limit))
	return file.get_buffer(limit).get_string_from_utf8()

# Ask Android about this package's own recent process deaths, on demand only.
# Android 11+ supplies these records even when native code died without a Godot log.
# Only extract the crashing thread's symbolic stack, not memory or other logs.
static func ros_proto_varint(data: PackedByteArray, pos: int, end: int) -> Array:
	var value: int = 0
	for shift in range(0,70,7):
		if pos >= end:
			return []
		var octet: int = data[pos]
		pos += 1
		value |= (octet & 127) << shift
		if (octet & 128) == 0:
			return [value,pos]
	return []

static func ros_proto_fields(data: PackedByteArray, start: int, end: int, wanted: Array) -> Array:
	var result: Array = []
	var pos: int = start
	while pos < end:
		var tag: Array = ros_proto_varint(data,pos,end)
		if tag.is_empty():
			break
		pos = int(tag[1])
		var field: int = int(tag[0]) >> 3
		var wire: int = int(tag[0]) & 7
		if field <= 0:
			break
		if wire == 0 or wire == 2:
			var v: Array = ros_proto_varint(data,pos,end)
			if v.is_empty():
				break
			pos = int(v[1])
			if wire == 0:
				if wanted.has(field):
					result.append([field,int(v[0]),0])
			else:
				var size: int = int(v[0])
				if size < 0 or size > end-pos:
					break
				if wanted.has(field):
					result.append([field,pos,size])
				pos += size
		elif wire == 1:
			pos += 8
		elif wire == 5:
			pos += 4
		else:
			break
	return result

static func ros_proto_text(data: PackedByteArray, field: Array) -> String:
	var start: int = int(field[1])
	return data.slice(start,start+mini(int(field[2]),512)).get_string_from_utf8()

static func ros_tombstone_stack(data: PackedByteArray) -> String:
	var root: Array = ros_proto_fields(data,0,data.size(),[6,16])
	var tid: int = -1
	for field in root:
		if int(field[0]) == 6:
			tid = int(field[1])
	var output: PackedStringArray = []
	for field in root:
		if int(field[0]) != 16:
			continue
		var pair: Array = ros_proto_fields(data,int(field[1]),int(field[1])+int(field[2]),[1,2])
		var thread_id: int = -1
		for part in pair:
			if int(part[0]) == 1:
				thread_id = int(part[1])
		if tid < 0 or thread_id != tid:
			continue
		for part in pair:
			if int(part[0]) != 2:
				continue
			var thread: Array = ros_proto_fields(data,int(part[1]),int(part[1])+int(part[2]),[2,4])
			for item in thread:
				if int(item[0]) == 2:
					output.append("Crash thread: "+ros_proto_text(data,item))
				elif int(item[0]) == 4 and output.size() < 25:
					var pc: int = 0
					var symbol: String = ""
					var library: String = ""
					for frame in ros_proto_fields(data,int(item[1]),int(item[1])+int(item[2]),[1,4,6]):
						match int(frame[0]):
							1: pc = int(frame[1])
							4: symbol = ros_proto_text(data,frame)
							6: library = ros_proto_text(data,frame).get_file()
					output.append("pc=0x%x %s %s" % [pc,library,symbol])
		break
	return "\n".join(output) if not output.is_empty() else "Crash thread stack unavailable in retained trace"

func ros_read_native_stack(item: Variant) -> String:
	var stream: Variant = item.getTraceInputStream()
	if JavaClassWrapper.get_exception() != null or stream == null:
		return "Android has no retained native trace"
	var raw: Variant = stream.readNBytes(2097152)
	var failed: bool = JavaClassWrapper.get_exception() != null
	stream.close()
	if failed or not raw is PackedByteArray:
		return "Native trace read unavailable"
	return ros_tombstone_stack(raw)

func ros_android_exit_history() -> String:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return "Android exit history unavailable"
	var runtime = Engine.get_singleton("AndroidRuntime")
	var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if version == null or int(version.SDK_INT) < 30:
		return "Android exit history requires API 30+"
	var context = runtime.getApplicationContext()
	if context == null:
		return "Android context unavailable"
	var manager = context.getSystemService("activity")
	if JavaClassWrapper.get_exception() != null or manager == null:
		return "Android ActivityManager unavailable"
	var package_name = context.getPackageName()
	if JavaClassWrapper.get_exception() != null:
		return "Android package lookup failed"
	var exits = manager.getHistoricalProcessExitReasons(package_name,0,5)
	if JavaClassWrapper.get_exception() != null or exits == null:
		return "Android exit history query failed"
	var count: int = int(exits.size())
	if JavaClassWrapper.get_exception() != null:
		return "Android exit history list unavailable"
	var result: PackedStringArray = ["Current PID: " + str(OS.get_process_id())]
	var stack_read: bool = false
	for i in range(clampi(count,0,5)):
		var item = exits.get(i)
		if JavaClassWrapper.get_exception() != null or item == null:
			continue
		result.append("pid=%s timestamp_ms=%s reason=%s status=%s rss_kb=%s pss_kb=%s description=%s" % [str(item.getPid()),str(item.getTimestamp()),str(item.getReason()),str(item.getStatus()),str(item.getRss()),str(item.getPss()),str(item.getDescription()).left(1000)])
		if JavaClassWrapper.get_exception() != null:
			result.append("Android record incomplete")
			continue
		if not stack_read and int(version.SDK_INT) >= 33 and int(item.getReason()) == 5:
			stack_read = true
			result.append("Native stack for pid="+str(item.getPid())+":\n"+ros_read_native_stack(item))
	if count == 0:
		result.append("No recent process deaths recorded")
	return "\n".join(result)

func ros_copy_diagnostics() -> void:
	var previous: String = ros_log_tail(ROS_PREVIOUS_PATH)
	var latest: String = ros_log_tail(ROS_TRACE_PATH)
	var report: String = "ROS diagnostic report\nPrevious session:\n" + previous
	if latest != previous:
		report += "\nLatest session:\n" + latest
	else:
		report += "\nLatest session: identical to previous (no new 3D trace)"
	if river_scene_ready:
		report += "\n"+river_scene.performance.summary()
	report += "\nAudio driver: " + AudioServer.get_driver_name() + "\nAndroid process exit history:\n" + ros_android_exit_history()
	report += "\nResource update journal:\n" + ros_log_tail(LabContentRuntime.Boot.HEALTH_LOG,5000)
	var logs := DirAccess.open("user://logs")
	if logs != null:
		var names: PackedStringArray = logs.get_files()
		names.sort()
		var previous_log: String = ""
		for filename in names:
			if filename.begins_with("godot") and filename.ends_with(".log") and filename != "godot.log":
				previous_log = filename
		if not previous_log.is_empty():
			report += "\nPrevious engine log:\n" + ros_log_tail("user://logs/"+previous_log)
	report += "\nCurrent engine log:\n" + ros_log_tail("user://logs/godot.log",6000)
	DisplayServer.clipboard_set(report)

func android_render_allowed() -> bool:
	return not OS.has_feature("android") or (not android_focus_lost and not android_app_paused and Time.get_ticks_msec() >= android_resume_after)

func suspend_android_rendering() -> void:
	if android_render_suspended:
		return
	android_render_suspended = true
	leave_dive()
	clear_walk_input()
	guard_lab_scene(false)
	ros_trace_mark("suspending render targets")
	if river_scene_ready:
		river_scene.update_view(false)
	shared_rig_active = false
	if is_instance_valid(world_fishing_rig):
		world_fishing_rig.hide()
	if native_rig_ready:
		native_rig.update_view("",0,0,0.0,Vector2.ZERO,false)
	if is_instance_valid(river_audio):
		river_audio.silence()
	if is_instance_valid(lab_ambient_player):
		lab_ambient_player.stop()
	if is_instance_valid(lab_music_player):
		lab_music_player.stop()
	rig_visible_last = false
	reeling = false
	queue_redraw()
	ros_trace_mark("both render targets suspended")

func _process(delta: float):
	if not android_render_allowed():
		suspend_android_rendering()
		return
	if android_render_suspended:
		android_render_suspended = false
		ros_trace_mark("foreground stabilized; restoring render targets")
		delta = minf(delta, 0.05)
	fight_ui_elapsed += maxf(delta, 0.0)
	var menu_open: bool = permit_clock_paused()
	var rig_visible: bool = not home_open and not menu_open
	if rig_visible != rig_visible_last:
		rig_visible_last = rig_visible
		queue_redraw()
	if rig_visible and reeling and (cast_state == CastState.HOOKED or (spin_mode and cast_state == CastState.IN_WATER)):
		reel_visual_angle = fposmod(reel_visual_angle + deg_to_rad(520.0 + 65.0 * int(tackle_selection["reel"])) * delta, TAU * 5.0)
		queue_redraw()
	var render_river: bool = guard_lab_scene(river_scene_ready and active_location_id == 0 and river_3d_enabled and rig_visible)
	if not render_river:
		leave_dive()
	if walk_mode and (not render_river or cast_state!=CastState.IDLE):
		set_walk_mode(false)
	if walk_mode and render_river:
		if walk_hint_left > 0.0:
			if walk_direction.length_squared() > 0.01 or walk_look_touch != -1:
				walk_hint_left = minf(walk_hint_left,0.34)
			walk_hint_left = maxf(0.0,walk_hint_left-delta)
			if walk_hint_left < 0.4:
				queue_redraw()
		if river_scene.move_walk(walk_direction,delta):
			queue_redraw()
	ros_trace_tick(render_river)
	if ros_trace_sample:
		ros_trace_mark("river viewport begin")
	if river_scene_ready and river_scene.update_view(render_river):
		queue_redraw()
	if ros_trace_sample:
		ros_trace_mark("river viewport complete; audio begin")
	if render_river and not lab_audio_resources.has("ambient"):
		river_audio.mix_scene(delta,volume_percent(float(game_settings.ambientVolume)),river_scene.weather._rain)
	else:
		river_audio.silence()
	if is_instance_valid(lab_ambient_player) and is_instance_valid(lab_music_player):
		LabContentRuntime.sync_loop(lab_ambient_player,lab_audio_resources.get("ambient"),river_scene_ready and active_location_id == 0 and river_3d_enabled and rig_visible,float(game_settings.get("ambientVolume",0.0)))
		LabContentRuntime.sync_loop(lab_music_player,lab_audio_resources.get("music"),home_open and not menu_open,float(game_settings.get("musicVolume",0.0)))
	if ros_trace_sample:
		ros_trace_mark("audio complete; native rig begin")
	var previous_shared: bool = shared_rig_active
	shared_rig_active = false
	if render_river and native_rig_ready:
		if not is_instance_valid(world_fishing_rig):
			world_fishing_rig = WorldFishingRig.new()
			river_scene.world.add_child(world_fishing_rig)
			world_fishing_rig.setup(native_rig,river_scene.camera)
			world_fishing_rig.surface_allowed = river_scene.is_river_water
			world_fishing_rig.bed_depth_at = river_scene.depth_at_world
			world_fishing_rig.water_ripple = river_scene.add_water_ripple

		var world_mode: String = "spin" if spin_mode else "feeder" if feeder_mode else "float"
		var world_rod: int = spin_rod_index if spin_mode else feeder_rod_index if feeder_mode else int(tackle_selection["rod"])
		var active_cast: bool = cast_state in [CastState.IN_WATER,CastState.BITE,CastState.HOOKED]
		var world_point: Vector3 = (cast_endpoint if cast_endpoint.is_finite() else river_scene.uv_to_water(cast_uv)) if active_cast else Vector3.ZERO
		if active_cast:
			var current_point := world_fishing_rig.marker.global_position if world_fishing_rig.cast_started else world_point
			var flow := river_scene.terrain.current(Vector2(current_point.x,current_point.z))
			world_fishing_rig.surface_current_mps = Vector3(flow.x,0.0,flow.y)
		if not is_instance_valid(ros_shoals):
			ros_shoals = RosSchools.new()
			ros_shoals.cover = river_scene.banks.cover
			ros_shoals.ripple = river_scene.add_water_ripple
			river_scene.world.add_child(ros_shoals)
		if not is_same(ros_shoals.records,fish_population.get(0,{}).get("schools")):
			ros_shoals.setup(river_scene.terrain,population_schools(0),fish_pool(0))
		if active_cast and not world_fishing_rig.cast_started:
			ros_shoals.offer(active_catch_pool(),catalog.data.feeds[feed_index].ids if feeder_mode else [])
			world_fishing_rig.leader_m = minf(selected_depth,river_scene.depth_at_world(world_point))
			world_fishing_rig.select_line(int(tackle_selection["line"]),cast_limit_kg)
			world_fishing_rig.select_float(int(tackle_selection["float"]))
			world_fishing_rig.set_drag_fraction(float(drag_percent)/100.0)
		world_fishing_rig.bite_active = cast_state == CastState.BITE
		world_fishing_rig.show_angler(river_scene.third_person)
		world_fishing_rig.bottom_depth_m = depth_limit(active_location_id)
		var was_airborne := world_fishing_rig.airborne
		shared_rig_active = world_fishing_rig.sync(world_mode,world_rod,int(tackle_selection["reel"]),active_cast,world_point,delta,reeling and (cast_state == CastState.HOOKED or (spin_mode and cast_state == CastState.IN_WATER)),walk_mode,river_scene.ground_height_at)
		if active_cast and shared_rig_active:
			world_cast = true
		ros_bait_point = Vector3.INF
		if world_cast and cast_state in [CastState.IN_WATER,CastState.BITE] and not world_fishing_rig.winding_up and not world_fishing_rig.airborne:
			ros_bait_point = world_fishing_rig.marker.global_position
			if world_mode=="float":
				var depth := river_scene.depth_at_world(ros_bait_point)
				ros_bait_point.y = minf(-0.014,maxf(-depth+0.044,minf(0.0,ros_bait_point.y)-selected_depth))
		if was_airborne and not world_fishing_rig.airborne and ros_bait_point.is_finite():
			ros_shoals.splash(ros_bait_point)
		ros_shoals.conditions(river_scene.weather,walk_mode and walk_direction.length_squared()>0.05)
		ros_shoals.moving_spoon = spin_mode and reeling and ros_bait_point.is_finite()
		if ros_bait_point.is_finite() and delta>0 and delta<=WorldFishingRig.Physics.MAX_FRAME:
			present_visit(delta)
		if ros_dive and ros_dive.active:
			track_dive(delta)
		ros_shoals.step(delta,river_scene.camera.global_position,ros_bait_point,river_scene.render_budget.tier>=2)
	elif is_instance_valid(world_fishing_rig):
		world_fishing_rig.hide()
	if previous_shared != shared_rig_active:
		queue_redraw()
	var legacy_rig_visible: bool = rig_visible and not shared_rig_active
	if native_rig_ready and (legacy_rig_visible or native_rig.last_visible):
		var mode: String = "spin" if spin_mode else "feeder" if feeder_mode else "float"
		var rod_index: int = spin_rod_index if spin_mode else feeder_rod_index if feeder_mode else int(tackle_selection["rod"])
		# Preview mapping from LAB tension to original screen-space bend pixels.
		var bend: float = 38.0 * clampf(fight_tension,0.0,1.0) if cast_state == CastState.HOOKED else 0.0
		if cast_state == CastState.BITE:
			bend = 5.0 + 2.0*sin(bite_time_left*16.0)
		if native_rig.update_view(mode, rod_index, int(tackle_selection["reel"]), reel_visual_angle, get_viewport_rect().size, legacy_rig_visible, bend):
			queue_redraw()
	if ros_trace_sample:
		ros_trace_mark("native rig complete")
	if is_instance_valid(lab_content_downloader) and lab_content_panel.is_visible_in_tree():
		refresh_lab_content_controls()
	if is_instance_valid(lab_update_dialog):
		if lab_update_dialog.visible and lab_updater.downloading:
			lab_update_progress.value = lab_updater.download_percent()
		elif home_open and not menu_open and not content_update_busy() and not lab_updater.latest.is_empty() and not lab_updater.busy and not lab_updater.downloading and int(lab_updater.latest["version_code"]) > lab_update_offered_code and OS.has_feature("android"):
			open_lab_update()
	if is_instance_valid(home_panel):
		home_panel.visible = home_open and not menu_open
		if home_panel.visible:
			refresh_home_header()
	if is_instance_valid(controls_panel):
		controls_panel.visible = not home_open and not menu_open and not (ros_dive and ros_dive.active and cast_state==CastState.IDLE)
		refresh_dive_controls(render_river)
		fishing_bottom.visible = controls_panel.visible and not dive_species.visible
		if controls_panel.visible:
			hud_refresh_elapsed += delta
			if hud_refresh_elapsed >= 0.15:
				hud_refresh_elapsed = 0.0
				refresh_original_fishing_hud()
	if not home_open and not menu_open:
		permit_clock += maxf(delta, 0.0) * 0.25
	if is_instance_valid(fishing_status) and cast_button.text != last_fishing_status:
		last_fishing_status = cast_button.text
		fishing_status.text = last_fishing_status
		fishing_status.visible = cast_state == CastState.IDLE and last_fishing_status != cast_prompt()
		refresh_hud_height.call_deferred()
	if rig_visible and (not world_cast or shared_rig_active):
		advance_bite(delta)
		advance_fight(delta)
	elif world_cast and rig_visible and not shared_rig_active:
		set_cast_state(CastState.IDLE)
		cast_button.text = "3D-снасть недоступна. Закиньте знову."
	advance_artifact_search(delta)
	if native_save_enabled:
		native_save_elapsed += delta
		if native_save_elapsed >= 15.0:
			save_native_progress()
	elapsed += delta
	frames += 1
	if elapsed >= 1.0:
		if fps_label.visible:
			fps_label.text = ("%d FPS · %.1f мс" % [roundi(frames/elapsed),1000.0*elapsed/frames])
			if render_river:
				fps_label.text += " · %dp" % river_scene.view.size.y
		elapsed = 0
		frames = 0
func _draw():
	if photo == null:
		return
	var size: Vector2 = get_viewport_rect().size
	var photo_rect: Rect2 = get_photo_rect(size)
	if not (river_scene_ready and river_scene.active and active_location_id==0 and river_3d_enabled):
		draw_texture_rect(photo, photo_rect, false)
	if ros_dive and ros_dive.swim.active and ros_dive.swim.move_id>=0:
		var stick := ros_dive.swim
		draw_circle(stick.origin,stick.STICK,Color("#0d292779"),true,-1,true)
		draw_circle(stick.origin+stick.stick*stick.STICK,17.0,Color("#cfecd1be"),true,-1,true)
	if walk_mode and rig_visible_last and river_scene.active:
		if walk_hint_left>0.0 and game_settings.get("controlHints",true):
			var fade := smoothstep(0.0,0.34,walk_hint_left)
			var font: Font = ThemeDB.fallback_font
			var hint := "Ліворуч — рух   |   Праворуч — огляд"
			var width := font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
			var center := Vector2(size.x*0.5,fishing_bottom.get_global_rect().position.y-21.0)
			draw_rect(Rect2(center-Vector2(width*0.5+10,19),Vector2(width+20,27)),Color(0.025,0.09,0.075,0.56*fade))
			draw_string(font,center-Vector2(width*0.5,0),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(1,1,1,fade))
		if walk_move_touch!=-1:
			draw_circle(walk_drag_origin,WALK_STICK_RADIUS,Color(0.1,0.15,0.1,0.45),true,-1,true)
			draw_circle(walk_drag_origin+Vector2(walk_direction.x,-walk_direction.y)*WALK_STICK_RADIUS,18.0,Color(0.9,0.95,0.9,0.65),true,-1,true)
	if not rig_visible_last or (shared_rig_active and river_scene.active and active_location_id == 0 and river_3d_enabled):
		return
	var tip: Vector2
	if native_rig_ready and native_rig.has_active_model():
		draw_texture_rect(native_rig.texture(), native_rig.composite_rect(size), false)
		tip = native_rig.line_tip(size)
	else:
		tip = draw_original_rig(size)
	if cast_state == CastState.IN_WATER or cast_state == CastState.BITE or cast_state == CastState.HOOKED:
		var point: Vector2 = photo_rect.position + cast_uv * photo_rect.size
		if cast_state == CastState.BITE:
			point.y += 4.0 + 3.0 * sin(bite_time_left * 16.0)
		var line_color := Color(0.9,0.9,0.9,0.65)
		if native_rig_ready and native_rig.has_active_model():
			var route: PackedVector2Array = native_rig.line_route(size)
			if route.size() >= 2:
				route.append(point)
				draw_polyline(route,line_color,0.7,true)
			else:
				draw_line(tip,point,line_color,0.7,true)
		else:
			draw_line(tip,point,line_color,0.7,true)
		draw_circle(point, 6.0, Color.BLACK, true, -1.0, true)
		draw_circle(point, 4.5, Color.WHITE, true, -1.0, true)
		draw_circle(point - Vector2(0, 3), 3.0, Color.RED, true, -1.0, true)

# The legacy outline is in normalized photo coordinates, not viewport coordinates.
# Reject unknown geometry rather than accepting casts on land.
func read_water_outline(scene: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	var raw: Variant = scene.get("poly")
	if not raw is Array:
		return result
	for entry in raw:
		var p: Vector2
		if entry is Array and entry.size() == 2:
			if not (entry[0] is float or entry[0] is int) or not (entry[1] is float or entry[1] is int):
				return PackedVector2Array()
			p = Vector2(float(entry[0]), float(entry[1]))
		elif entry is Dictionary and entry.has("x") and entry.has("y"):
			if not (entry.x is float or entry.x is int) or not (entry.y is float or entry.y is int):
				return PackedVector2Array()
			p = Vector2(float(entry.x), float(entry.y))
		else:
			return PackedVector2Array()
		if not p.is_finite() or p.x < 0.0 or p.x > 1.0 or p.y < 0.0 or p.y > 1.0:
			return PackedVector2Array()
		result.append(p)
	if result.size() < 3 or Geometry2D.triangulate_polygon(result).is_empty():
		return PackedVector2Array()
	return result

func get_photo_rect(viewport_size: Vector2) -> Rect2:
	var scale_factor: float = maxf(viewport_size.x / photo.get_width(), viewport_size.y / photo.get_height())
	var dims: Vector2 = photo.get_size() * scale_factor
	return Rect2((viewport_size - dims) * 0.5, dims)

func set_cast_state(next_state: CastState) -> void:
	if cast_state == CastState.HOOKED and next_state == CastState.IDLE:
		var damage: int = clampi(ceili(fight_elapsed / 8.0), 1, 5)
		damage_equipped(damage)
		if fight_tension >= 1.0:
			wear_item(tackle_condition["line"], int(tackle_selection["line"]), 8)
		update_tackle_summary()
		refresh_spin_inventory()
		refresh_feeder_inventory()
	cast_state = next_state
	if next_state == CastState.IDLE or next_state == CastState.AIMING:
		leave_dive()
		if is_instance_valid(ros_shoals):
			ros_shoals.reserve(null)
		world_cast = false
		cast_endpoint = Vector3.INF
		bite_record = {}
		ros_bait_point = Vector3.INF
		cast_limit_kg = 0.0
	if next_state != CastState.HOOKED:
		load_bar_fill.bg_color = Color("#238365")
	drag_row.visible = world_cast and next_state == CastState.HOOKED
	if is_instance_valid(world_fishing_rig) and (next_state == CastState.IDLE or next_state == CastState.AIMING):
		world_fishing_rig.reset_cast()
	fight_ui_elapsed = 0.0
	refresh_repair_button()
	bite_time_left = 0.0
	reeling = false
	fight_panel.visible = cast_state == CastState.HOOKED or (spin_mode and cast_state == CastState.IN_WATER)
	refresh_hud_height.call_deferred()
	method_picker.disabled = cast_state != CastState.IDLE
	spin_rod_picker.disabled = cast_state != CastState.IDLE
	spin_lure_picker.disabled = cast_state != CastState.IDLE
	feeder_rod_picker.disabled = cast_state != CastState.IDLE
	feeder_basket_picker.disabled = cast_state != CastState.IDLE
	feed_picker.disabled = cast_state != CastState.IDLE
	location_picker.disabled = cast_state != CastState.IDLE
	bait_picker.disabled = cast_state != CastState.IDLE
	depth_picker.editable = cast_state == CastState.IDLE and not feeder_mode
	import_button.disabled = cast_state != CastState.IDLE
	tackle_button.disabled = cast_state != CastState.IDLE
	keepnet_button.disabled = cast_state != CastState.IDLE
	encyclopedia_button.disabled = cast_state != CastState.IDLE
	settings_button.disabled = cast_state != CastState.IDLE
	fishing_setup_button.disabled = cast_state != CastState.IDLE
	match cast_state:
		CastState.IDLE:
			hooked_fish = {}
			hooked_weight = 0.0
			cast_button.text = cast_prompt()
		CastState.AIMING:
			cast_button.text = "Обери точку на воді / Скасувати"
		CastState.IN_WATER:
			hooked_fish = {}
			hooked_weight = 0.0
			bite_time_left = randf_range(3.0, 7.0)
			cast_button.text = "Очікуємо клювання / Витягнути снасть"
			if feeder_mode:
				feed_age = 0.0
				bite_time_left = randf_range(5.0, 10.0)
				cast_button.text = "Фідер на дні / Очікуємо клювання"
			elif spin_mode:
				spin_distance = 1.0
				cast_button.text = "Спінінг / Скасувати проводку"
				update_spin_display()
		CastState.BITE:
			var pool: Array[Dictionary] = active_catch_pool()
			if pool.is_empty():
				set_cast_state(CastState.IDLE)
				cast_button.text = "На цю наживку тут не клює"
				return
			if world_cast and ros_bait_point.is_finite() and not world_fishing_rig.visitor.fish.is_empty():
				var visitor := world_fishing_rig.visitor
				hooked_fish = visitor.fish
				hooked_weight = visitor.mass
				if visitor.school!=null:
					visitor.present(world_fishing_rig.fish_mesh,river_scene.terrain,ros_bait_point,0.0,0.0,true)
					bite_record = visitor.school.q
					ros_shoals.scatter(int(hooked_fish.id),ros_bait_point)
					river_scene.add_water_ripple(world_fishing_rig.marker.global_position,0.24)
			else:
				hooked_fish = choose_catch(pool, active_fishing_depth())
				hooked_weight = sample_weight(hooked_fish, randf())
			bite_time_left = BITE_WINDOW
			cast_button.text = "Клює! Підсікти"
		CastState.HOOKED:
			fight_distance = 1.0
			fight_tension = 0.2
			fight_elapsed = 0.0
			if world_cast:
				if not world_fishing_rig.begin_fight(hooked_fish,hooked_weight):
					set_cast_state(CastState.IDLE)
					cast_button.text = "Не вдалося підсікти / Закинути знову"
					return
				fight_tension = current_load_ratio()
				adjust_drag(0)
			cast_button.text = "Відпустити рибу"
			reel_button.text = "Підмотувати (утримуй)"
			update_fight_display()
	if is_instance_valid(hud_bait_access):
		refresh_original_fishing_hud()
	if cast_state == CastState.IDLE or cast_state == CastState.IN_WATER:
		save_native_progress()
	queue_redraw()

# Original fish.loc references parent water IDs, not individual fishing spots.
func fish_pool(location_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if location_id < 0 or location_id >= catalog.data.locations.size():
		return result
	result.assign(water_pool_cache.get(int(catalog.data.locations[location_id].water), []))
	return result

# Laboratory strict filtering from original fish.baits; no stock consumption yet.
func bait_pool(location_id: int, bait: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if location_id < 0 or location_id >= catalog.data.locations.size():
		return result
	var water: int = int(catalog.data.locations[location_id].water)
	result.assign(bait_pool_cache.get(water, {}).get(bait, []))
	return result

# Pure catalog compatibility and normalized retrieve mechanics.
static func spin_compatible(rod: Array, lure: Array) -> bool:
	return float(lure[1]) >= float(rod[1]) and float(lure[1]) <= float(rod[2])

func spin_pool(location_id: int, lure_index: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if location_id < 0 or location_id >= catalog.data.locations.size() or lure_index < 0 or lure_index >= catalog.data.spinLures.size():
		return result
	var water: int = int(catalog.data.locations[location_id].water)
	result.assign(spin_pool_cache.get(water, {}).get(lure_index, []))
	return result

func active_catch_pool() -> Array[Dictionary]:
	return spin_pool(active_location_id, spin_lure_index) if spin_mode else bait_pool(active_location_id, selected_bait)

static func retrieve_step(distance: float, held: bool, delta: float) -> float:
	return maxf(0.0, distance - maxf(delta, 0.0) * 0.12) if held else distance

func update_spin_display() -> void:
	fight_ui_elapsed = 0.0
	if world_cast:
		fight_label.text = "Волосінь %.1f м  ·  Глибина %.1f м" % [world_fishing_rig.air_line.deployed_m,maxf(0.0,-world_fishing_rig.marker.global_position.y)]
		tension_bar.value = current_load_ratio()*100.0
	else:
		fight_label.text = "Приманка до берега: %d%%" % roundi(spin_distance * 100.0)
		tension_bar.value = (1.0 - spin_distance) * 100.0
	reel_button.text = "Проводка (утримуй)"

func bite_rate() -> float:
	if world_cast and ros_bait_point.is_finite():
		return clampf(lerpf(0.79,1.48,ros_shoals.interest)*ros_shoals.climate,0.44,1.95)
	return 1.0

# Plan once after splash, independent of which camera the player uses.
# A refusal doesn't roll a catch, consume a second bait, or remove stock.
func present_visit(dt: float) -> void:
	var rig := world_fishing_rig
	var visit := rig.visitor
	if visit.fish.is_empty() and cast_state==CastState.IN_WATER:
		if spin_mode and not reeling:
			return
		var pool := active_catch_pool()
		if pool.is_empty():
			return
		var entry := choose_catch(pool,active_fishing_depth())
		visit.begin(entry,sample_weight(entry,randf()),ros_shoals,ros_bait_point,bite_time_left,spin_mode,randf())
		if visit.school!=null:
			ros_shoals.reserve(visit.school)
			rig.show_visitor()
	if visit.school!=null:
		visit.present(rig.fish_mesh,river_scene.terrain,ros_bait_point,bite_time_left,dt,cast_state==CastState.BITE)

func finish_approach() -> void:
	if world_cast and world_fishing_rig.visitor.phase==world_fishing_rig.visitor.Phase.SPIT:
		world_fishing_rig.visitor.retreat()
		world_fishing_rig.fish_mesh.hide()
		ros_shoals.reserve(null)
		bite_time_left = randf_range(2.7,4.1)
		cast_button.text = "Риба відпустила наживку / Витягнути снасть"
		return
	set_cast_state(CastState.BITE)

func advance_spin(delta: float) -> void:
	if not reeling:
		if world_cast and fight_ui_elapsed >= FIGHT_UI_INTERVAL:
			update_spin_display()
		return
	if world_cast:
		var load_state := world_fishing_rig.load_model
		if load_state.wound_m > 0.12 and load_state.tension_n > 0.02 and world_fishing_rig.within_net_reach():
			spin_distance = 0.0
	else:
		spin_distance = retrieve_step(spin_distance, true, delta)
	bite_time_left = maxf(0.0, bite_time_left - delta*bite_rate())
	if spin_distance <= 0.0:
		set_cast_state(CastState.IDLE)
		cast_button.text = "Приманку витягнуто / Закинути знову"
	elif bite_time_left <= 0.0:
		finish_approach()
	elif fight_ui_elapsed >= FIGHT_UI_INTERVAL:
		update_spin_display()

func spin_items(key: String) -> Array:
	return catalog.data.spinRods if key == "spinRod" else catalog.data.spinLures

func spin_price_cents(key: String, index: int) -> int:
	var entry: Array = spin_items(key)[index]
	return roundi(float(entry[3] if key == "spinRod" else entry[2]) * 100.0)

func spin_required_level(key: String, index: int) -> int:
	# Temporary LAB unlock curve, not the original level requirements.
	return SPIN_UNLOCK_LEVELS[index] if key == "spinRod" else 1

static func purchase_special_tackle(owned: Dictionary, key: String, index: int, count: int, level: int, required: int, balance: int, price: int) -> int:
	if not (SPIN_KEYS.has(key) or FEEDER_KEYS.has(key)) or not owned.has(key) or index < 0 or index >= count:
		return -1
	if owned[key].has(index) or level < required or price <= 0 or balance < price:
		return -1
	owned[key].append(index)
	return balance - price

func refresh_spin_inventory() -> void:
	for key in SPIN_KEYS:
		var picker: OptionButton = spin_rod_picker if key == "spinRod" else spin_lure_picker
		for i in range(picker.item_count):
			var entry: Array = spin_items(key)[i]
			var owned: bool = spin_owned[key].has(i)
			var size_text: String = "%d–%d г" % [int(entry[1]), int(entry[2])] if key == "spinRod" else "%d г" % int(entry[1])
			var status: String = "%d%%" % int(spin_condition[key].get(i, 0)) if owned else "Не придбано"
			picker.set_item_text(i, "%s · %s · %s" % [str(entry[0]), size_text, status])
			picker.set_item_disabled(i, not owned or lab_level(lab_xp) < spin_required_level(key, i))

func select_spin_item(index: int, key: String) -> void:
	var picker: OptionButton = spin_rod_picker if key == "spinRod" else spin_lure_picker
	var previous: int = spin_rod_index if key == "spinRod" else spin_lure_index
	if cast_state != CastState.IDLE or not spin_owned[key].has(index) or lab_level(lab_xp) < spin_required_level(key, index):
		picker.select(previous)
		return
	if key == "spinRod":
		spin_rod_index = index
	else:
		spin_lure_index = index
	update_tackle_summary()
	save_native_progress()

func verify_spin_inventory() -> void:
	var rod_prices: Array[int] = [850, 2200, 6500, 15000, 35000, 85000]
	var lure_prices: Array[int] = [65, 95, 160, 85, 130, 240, 320, 55]
	for i in range(rod_prices.size()):
		assert(spin_price_cents("spinRod", i) == rod_prices[i] * 100, "Original rod price")
	for i in range(lure_prices.size()):
		assert(spin_price_cents("spinLure", i) == lure_prices[i] * 100, "Original lure price")
	var sample: Dictionary = {"spinRod": [0], "spinLure": [0]}
	assert(purchase_special_tackle(sample, "spinRod", 1, 6, 1, 5, 220000, 220000) == -1, "Level gate")
	assert(purchase_special_tackle(sample, "spinRod", 1, 6, 5, 5, 219999, 220000) == -1, "Funds gate")
	assert(sample["spinRod"].size() == 1, "Rejected purchase")
	assert(purchase_special_tackle(sample, "spinRod", 1, 6, 5, 5, 220000, 220000) == 0, "Rod purchase")
	assert(purchase_special_tackle(sample, "spinRod", 1, 6, 5, 5, 220000, 220000) == -1, "Duplicate rod")
	assert(purchase_special_tackle(sample, "spinLure", 7, 8, 1, 1, 5500, 5500) == 0, "Lure purchase")
	assert(purchase_special_tackle(sample, "spinLure", 8, 8, 1, 1, 5500, 5500) == -1, "Invalid lure")
	print("SPIN_INVENTORY_PASS")

# Original feeder rod test is in grams; preview uses empty basket weight.
static func feeder_compatible(rod: Array, basket: Array) -> bool:
	return float(basket[1]) >= float(rod[1]) and float(basket[1]) <= float(rod[2])

func active_fishing_depth() -> float:
	if world_cast and is_instance_valid(world_fishing_rig):
		var target: Vector3 = world_fishing_rig.marker.global_position
		var bed: float = world_fishing_rig.water_column(target)
		if feeder_mode:
			return bed
		return minf(bed,maxf(0.0,-target.y) if spin_mode else selected_depth)
	if feeder_mode:
		return depth_limit(active_location_id)
	if spin_mode:
		return minf(1.5, depth_limit(active_location_id))
	return selected_depth

func cast_prompt() -> String:
	if feeder_mode:
		return "Закинути фідер"
	return "Закинути спінінг" if spin_mode else "Закинути вудочку"

func feeder_items(key: String) -> Array:
	return catalog.data.feederRods if key == "feederRod" else catalog.data.baskets

func feeder_price_cents(key: String, index: int) -> int:
	return roundi(float(feeder_items(key)[index][3]) * 100.0)

func feeder_required_level(key: String, index: int) -> int:
	# Temporary unlocks, until the original progression rules are ported.
	if key == "feederRod":
		return FEEDER_UNLOCK_LEVELS[index]
	for rod_index in feeder_owned["feederRod"]:
		if feeder_compatible(catalog.data.feederRods[int(rod_index)], catalog.data.baskets[index]):
			return 1
	return BASKET_UNLOCK_LEVELS[index]

func refresh_feeder_inventory() -> void:
	for key in FEEDER_KEYS:
		var picker: OptionButton = feeder_rod_picker if key == "feederRod" else feeder_basket_picker
		for i in range(picker.item_count):
			var entry: Array = feeder_items(key)[i]
			var owned: bool = feeder_owned[key].has(i)
			var status: String = "%d%%" % int(feeder_condition[key].get(i, 0)) if owned else "Не придбано"
			var name_text: String = "%s · %d–%d г" % [str(entry[0]), int(entry[1]), int(entry[2])] if key == "feederRod" else str(entry[0])
			picker.set_item_text(i, "%s · %s" % [name_text, status])
			picker.set_item_disabled(i, not owned or lab_level(lab_xp) < feeder_required_level(key, i))

func select_feeder_item(index: int, key: String) -> void:
	var picker: OptionButton = feeder_rod_picker if key == "feederRod" else feeder_basket_picker
	var previous: int = feeder_rod_index if key == "feederRod" else feeder_basket_index
	if cast_state != CastState.IDLE or not feeder_owned[key].has(index) or lab_level(lab_xp) < feeder_required_level(key, index):
		picker.select(previous)
		return
	if key == "feederRod":
		feeder_rod_index = index
	else:
		feeder_basket_index = index
	update_tackle_summary()
	save_native_progress()

func verify_feeder_inventory() -> void:
	var prices: Dictionary = {"feederRod": [950, 3200, 11500, 36000], "basket": [80, 120, 260, 450, 750]}
	for key in FEEDER_KEYS:
		assert(feeder_items(key).size() == prices[key].size(), "Feeder catalog count")
		for i in range(feeder_items(key).size()):
			assert(feeder_price_cents(key, i) == int(prices[key][i]) * 100, "Original feeder price")
	var sample: Dictionary = {"feederRod": [0], "basket": [0]}
	assert(purchase_special_tackle(sample, "feederRod", 1, 4, 1, 5, 320000, 320000) == -1, "Feeder level gate")
	assert(purchase_special_tackle(sample, "feederRod", 1, 4, 5, 5, 319999, 320000) == -1, "Feeder funds gate")
	assert(sample["feederRod"].size() == 1, "Rejected feeder purchase")
	assert(purchase_special_tackle(sample, "feederRod", 1, 4, 5, 5, 320000, 320000) == 0, "Feeder purchase")
	assert(purchase_special_tackle(sample, "feederRod", 1, 4, 5, 5, 320000, 320000) == -1, "Duplicate feeder")
	assert(purchase_special_tackle(sample, "basket", 4, 5, 1, 1, 75000, 75000) == 0, "Basket purchase")
	assert(purchase_special_tackle(sample, "basket", 5, 5, 1, 1, 75000, 75000) == -1, "Invalid basket")
	var conditions: Dictionary = {0: 100, 1: 100}
	wear_item(conditions, 1, 8)
	assert(int(conditions[0]) == 100 and int(conditions[1]) == 92, "Independent feeder wear")
	print("FEEDER_INVENTORY_PASS")

# Original portion counts, pack size, prices and species attraction.
# This first pass models only the current cast. Persistent, drifting feed zones
# and in-game clock integration are intentionally deferred until scene work.
func feed_portions() -> int:
	return maxi(1, int(catalog.data.baskets[feeder_basket_index][2]))

func feed_price_cents(index: int) -> int:
	return roundi(float(catalog.data.feeds[index]["cost"]) * 100.0)

static func buy_feed_pack(stock: Array[int], index: int, balance: int, price: int) -> int:
	if index < 0 or index >= stock.size() or price <= 0 or balance < price or stock[index] > 9994:
		return -1
	stock[index] += 5
	return balance - price

static func feed_species_effect(feed: Dictionary, fish_entry: Dictionary, age: float) -> float:
	if fish_entry.get("permit") == "trash" or not feed["ids"].has(fish_entry["id"]):
		return 1.0
	var boost: float = 1.10 if bool(feed.get("premium", false)) else 0.85
	return 1.0 + boost * clampf(age / 12.0, 0.0, 1.0)

func active_feed_effect(entry: Dictionary) -> float:
	if not feeder_mode:
		return 1.0
	return feed_species_effect(catalog.data.feeds[feed_index], entry, feed_age)

func refresh_feed_picker() -> void:
	for i in range(feed_picker.item_count):
		feed_picker.set_item_text(i, "%s · %d порц." % [str(catalog.data.feeds[i]["n"]), feed_stock[i]])

func verify_groundbait_model() -> void:
	var prices: Array[int] = [18, 30, 24, 55, 90, 72]
	assert(catalog.data.feeds.size() == prices.size(), "Original feeds count")
	for i in range(prices.size()):
		assert(feed_price_cents(i) == prices[i] * 100, "Original feed price")
		for id in catalog.data.feeds[i]["ids"]:
			assert(int(id) >= 0 and int(id) < catalog.data.fish.size(), "Valid feed species")
	for basket in catalog.data.baskets:
		assert(int(basket[2]) > 0, "Positive basket portion count")
	var stock: Array[int] = [0]
	assert(buy_feed_pack(stock, 0, 1799, 1800) == -1 and stock[0] == 0, "Insufficient funds")
	assert(buy_feed_pack(stock, 0, 1800, 1800) == 0 and stock[0] == 5, "Five portions")
	assert(buy_feed_pack(stock, -1, 1800, 1800) == -1, "Invalid feed")
	var regular: Dictionary = {"ids": [0]}
	var premium: Dictionary = {"ids": [0], "premium": true}
	assert(is_equal_approx(feed_species_effect(regular, {"id": 0}, 12.0), 1.85), "Regular attraction")
	assert(is_equal_approx(feed_species_effect(premium, {"id": 0}, 12.0), 2.10), "Premium attraction")
	assert(is_equal_approx(feed_species_effect(regular, {"id": 1}, 12.0), 1.0), "Unrelated species")
	assert(is_equal_approx(feed_species_effect(regular, {"id": 0}, 0.0), 1.0), "Attraction ramp")
	assert(is_equal_approx(feed_species_effect(regular, {"id": 0, "permit": "trash"}, 12.0), 1.0), "Trash exclusion")
	print("GROUNDBAIT_MODEL_PASS")

func verify_feeder_model() -> void:
	assert(catalog.data.feederRods.size() == 4 and catalog.data.baskets.size() == 5, "Original feeder catalog")
	var weights: Array[int] = [30, 50, 80, 120, 160]
	for i in range(weights.size()):
		assert(int(catalog.data.baskets[i][1]) == weights[i], "Original basket weight")
	assert(feeder_compatible(catalog.data.feederRods[0], catalog.data.baskets[0]), "Starter feeder")
	assert(feeder_compatible(catalog.data.feederRods[0], catalog.data.baskets[1]), "Compatible basket")
	assert(not feeder_compatible(catalog.data.feederRods[0], catalog.data.baskets[2]), "Heavy basket")
	assert(not feeder_compatible(catalog.data.feederRods[3], catalog.data.baskets[0]), "Light basket")
	for rod in catalog.data.feederRods:
		assert(float(rod[1]) <= float(rod[2]) and float(rod[4]) > 0, "Feeder rod test and strength")
	for i in range(catalog.data.locations.size()):
		assert(depth_limit(i) >= 0.2, "Feeder bottom depth")
	print("FEEDER_MODEL_PASS")

func verify_spin_model() -> void:
	assert(catalog.data.spinRods.size() == 6 and catalog.data.spinLures.size() == 8, "Original spin catalog")
	assert(spin_compatible(catalog.data.spinRods[0], catalog.data.spinLures[0]), "Starter compatibility")
	assert(not spin_compatible(catalog.data.spinRods[0], catalog.data.spinLures[2]), "Overweight lure")
	assert(not spin_compatible(catalog.data.spinRods[5], catalog.data.spinLures[0]), "Underweight lure")
	assert(is_equal_approx(retrieve_step(1.0, false, 3.0), 1.0), "No retrieve while released")
	assert(retrieve_step(1.0, true, 1.0) < 1.0 and is_zero_approx(retrieve_step(0.05, true, 1.0)), "Retrieve distance")
	for i in range(catalog.data.locations.size()):
		for j in range(catalog.data.spinLures.size()):
			for entry in spin_pool(i, j):
				assert(catalog.data.spinLures[j][4].has(entry["id"]), "Lure species compatibility")
	assert(spin_pool(0, -1).is_empty(), "Invalid lure")
	print("SPIN_MODEL_PASS")

func verify_bait_pools() -> void:
	var expected: Array = [
		[15, 12, 9, 9, 7, 6, 3, 1, 1],
		[18, 14, 7, 8, 6, 8, 4, 0, 1],
		[40, 35, 16, 16, 10, 13, 11, 3, 8],
		[15, 13, 3, 4, 1, 5, 0, 0, 0],
		[9, 6, 4, 0, 0, 19, 42, 19, 42]
	]
	assert(catalog.data.baits.size() == 9, "Original bait count")
	for i in range(catalog.data.locations.size()):
		var water_id: int = int(catalog.data.locations[i].water)
		for j in range(catalog.data.baits.size()):
			var bait_name: String = str(catalog.data.baits[j][0])
			assert(bait_pool(i, bait_name).size() == int(expected[water_id][j]), "Bait pool mismatch at spot %d bait %d" % [i, j])
		assert(bait_pool(i, "").is_empty(), "Empty bait accepted")
	print("BAIT_POOLS_PASS")

func verify_fish_pools() -> void:
	var expected: Array[int] = [21, 23, 48, 17, 49]
	for i in range(catalog.data.locations.size()):
		var water_id: int = int(catalog.data.locations[i].water)
		assert(water_id >= 0 and water_id < expected.size(), "Unknown water ID")
		var pool: Array[Dictionary] = fish_pool(i)
		assert(pool.size() == expected[water_id], "Unexpected original fish pool at location %d" % i)
		for entry in pool:
			assert(entry.has("id") and not str(entry.get("n", "")).is_empty(), "Invalid fish record")
	assert(fish_pool(-1).is_empty() and fish_pool(20).is_empty(), "Invalid location accepted")
	print("FISH_POOLS_PASS")

# Provisional sampling rules; original catalog values remain unchanged.
static func rarity_weight(entry: Dictionary) -> float:
	var rarity: float = clampf(float(entry.get("rarity", 1)), 1.0, 5.0)
	return 1.0 / (rarity * rarity)

# Soft preference using original species depth in metres.
# The response curve and fallback limit are provisional laboratory balance.
static func depth_weight(entry: Dictionary, depth: float) -> float:
	var preferred: float = float(entry.depth)
	var tolerance: float = maxf(0.5, preferred * 0.5)
	var mismatch: float = (depth - preferred) / tolerance
	return 0.05 + 0.95 * exp(-0.5 * mismatch * mismatch)

func depth_limit(location_id: int) -> float:
	var metadata: Variant = catalog.data.locations[location_id].get("meta")
	if metadata is Dictionary and metadata.has("max"):
		return maxf(0.2, float(metadata.max))
	return 5.5

func refresh_depth_limit() -> void:
	depth_picker.max_value = depth_limit(active_location_id)
	depth_picker.set_value_no_signal(clampf(selected_depth, depth_picker.min_value, depth_picker.max_value))
	selected_depth = depth_picker.value

func verify_depth_model() -> void:
	for entry in catalog.data.fish:
		var preferred: float = float(entry.depth)
		assert(preferred > 0.0 and is_finite(preferred), "Invalid species depth")
		assert(is_equal_approx(depth_weight(entry, preferred), 1.0), "Preferred depth peak")
		assert(depth_weight(entry, preferred + 1.0) < depth_weight(entry, preferred), "Depth preference")
		assert(depth_weight(entry, preferred + 100.0) >= 0.05, "Soft depth floor")
	for i in range(catalog.data.locations.size()):
		assert(depth_limit(i) >= 0.2, "Invalid location depth limit")
	print("DEPTH_MODEL_PASS")

func choose_catch(pool: Array[Dictionary], depth: float) -> Dictionary:
	var schools: Array = population_schools(active_location_id)
	var by_species: Dictionary = group_schools(schools)
	var aspect: float = population_aspect()
	var total: float = 0.0
	var weights: Array[float] = []
	for entry in pool:
		var proximity: float = school_factor(entry, by_species.get(int(entry["id"]), []), cast_uv, aspect)
		if world_cast and ros_bait_point.is_finite() and entry.get("permit")!="trash":
			proximity = ros_shoals.factor(int(entry.id),ros_bait_point)
		var weight: float = rarity_weight(entry) * depth_weight(entry, depth) * active_feed_effect(entry) * proximity
		weights.append(weight)
		total += weight
	var roll: float = randf() * total
	for i in range(pool.size()):
		var entry: Dictionary = pool[i]
		roll -= weights[i]
		if roll <= 0.0:
			return entry
	return pool.back()

static func sample_weight(entry: Dictionary, roll: float) -> float:
	var average: float = float(entry.avg)
	var maximum: float = float(entry.max)
	var floor_weight: float = average * 0.1
	var exponent: float = (maximum - floor_weight) / (average - floor_weight) - 1.0
	return clampf(floor_weight + (maximum - floor_weight) * pow(clampf(roll, 0.0, 1.0), maxf(exponent, 0.01)), floor_weight, maximum)

static func catch_resistance(entry: Dictionary, weight: float) -> float:
	var relative_weight: float = sqrt(maxf(0.0, weight) / float(entry.avg))
	return clampf(0.08 * float(entry.pull) * relative_weight, 0.015, 0.20)

func verify_catch_parameters() -> void:
	assert(rarity_weight({"rarity": 1}) > rarity_weight({"rarity": 5}), "Rarity ordering")
	for entry in catalog.data.fish:
		assert(float(entry.avg) > 0.0 and float(entry.max) >= float(entry.avg), "Invalid weight parameters")
		assert(float(entry.pull) > 0.0, "Invalid resistance")
		for roll in [0.0, 0.25, 0.5, 0.99, 1.0]:
			var weight: float = sample_weight(entry, roll)
			assert(weight > 0.0 and weight <= float(entry.max), "Weight out of bounds")
		assert(catch_resistance(entry, float(entry.max)) >= catch_resistance(entry, float(entry.avg)), "Resistance ordering")
	print("CATCH_PARAMETERS_PASS")

func advance_bite(delta: float) -> void:
	# Do not generate a bite before the shared-world cast reaches the water.
	if world_cast and cast_state in [CastState.IN_WATER,CastState.BITE]:
		if world_fishing_rig.airborne or world_fishing_rig.winding_up or delta > WorldFishingRig.Physics.MAX_FRAME:
			if spin_mode and fight_ui_elapsed >= FIGHT_UI_INTERVAL:
				fight_label.text = "Закид…"
				tension_bar.value = 0.0
				fight_ui_elapsed = 0.0
			return
		if world_fishing_rig.load_model.broken:
			stat_add(player_stats,"breaks")
			wear_item(tackle_condition["line"],int(tackle_selection["line"]),8)
			update_tackle_summary()
			unlock_ready_achievements()
			set_cast_state(CastState.IDLE)
			cast_button.text = "Волосінь обірвалася / Закинути знову"
			return
	if cast_state != CastState.IN_WATER and cast_state != CastState.BITE:
		return
	if spin_mode and cast_state == CastState.IN_WATER:
		advance_spin(delta)
		return
	if feeder_mode and cast_state == CastState.IN_WATER:
		feed_age += maxf(delta, 0.0)
	bite_time_left = maxf(0.0, bite_time_left - delta*(bite_rate() if cast_state==CastState.IN_WATER else 1.0))
	if bite_time_left <= 0.0:
		if cast_state == CastState.IN_WATER:
			finish_approach()
		else:
			set_cast_state(CastState.IDLE)
			cast_button.text = "Клювання пропущено / Закинути знову"
	elif cast_state == CastState.BITE:
		queue_redraw()

# x is remaining distance, y is line tension, both normalized to 0..1.
static func fight_step(distance: float, tension: float, held: bool, delta: float, pull: float) -> Vector2:
	var distance_rate: float = -0.22 if held else 0.045
	var tension_rate: float = 0.24 + pull if held else -0.40 + pull
	return Vector2(clampf(distance + distance_rate * delta, 0.0, 1.0),
		clampf(tension + tension_rate * delta, 0.0, 1.0))

func verify_fight_model() -> void:
	var held: Vector2 = fight_step(0.7, 0.4, true, 1.0, 0.1)
	var slack: Vector2 = fight_step(0.7, 0.4, false, 1.0, 0.1)
	assert(held.x < 0.7 and held.y > 0.4, "Reeling must approach shore and raise tension")
	assert(slack.x > 0.7 and slack.y < 0.4, "Releasing must lower tension")
	assert(is_equal_approx(fight_step(0.5, 0.99, true, 1.0, 0.1).y, 1.0), "Line break threshold")
	assert(is_zero_approx(fight_step(0.05, 0.1, true, 1.0, 0.0).x), "Landing threshold")
	print("FIGHT_MODEL_PASS")

# Use the catalog's third numeric parameter as relative tackle strength.
# Scaling is temporary; no purchase, wear, or inventory changes.
func tackle_strength(selection: Dictionary) -> float:
	var strength: float = INF
	for key in ["rod", "reel", "line", "hook"]:
		var index: int = int(selection.get(key, 0))
		var choices: Array = catalog.data.gear[key]
		if index < 0 or index >= choices.size():
			return 0.0
		strength = minf(strength, float(choices[index][2]))
	return strength

static func tackle_load(weight: float, strength: float) -> float:
	return clampf(weight / maxf(strength, 0.01), 0.05, 4.0)

func verify_tackle_model() -> void:
	for key in ["rod", "reel", "line", "hook"]:
		assert(catalog.data.gear[key].size() == 6, "Original tackle count")
		var previous: float = 0.0
		for entry in catalog.data.gear[key]:
			assert(float(entry[2]) > previous, "Tackle strength ordering")
			previous = float(entry[2])
	assert(catalog.data.gear["float"].size() == FLOAT_UNLOCK_LEVELS.size(), "Original float catalog count")
	var starter: Dictionary = {"rod": 0, "reel": 0, "line": 0, "hook": 0}
	var best: Dictionary = {"rod": 5, "reel": 5, "line": 5, "hook": 5}
	var mixed: Dictionary = best.duplicate()
	mixed["line"] = 0
	assert(is_equal_approx(tackle_strength(starter), 2.0), "Starter strength")
	assert(is_equal_approx(tackle_strength(best), 55.0), "Maximum strength")
	assert(is_equal_approx(tackle_strength(mixed), 2.0), "Weakest link")
	assert(tackle_load(5.0, 2.0) > tackle_load(5.0, 55.0), "Stronger tackle reduces load")
	print("TACKLE_MODEL_PASS")

func advance_fight(delta: float) -> void:
	if cast_state != CastState.HOOKED:
		return
	var landed: bool = false
	if world_cast:
		var fish := world_fishing_rig.hooked
		if fish == null:
			set_cast_state(CastState.IDLE)
			cast_button.text = "Снасть втрачено / Закинути знову"
			return
		fight_elapsed = fish.elapsed_s
		fight_tension = current_load_ratio()
		landed = fish.landed
	else:
		fight_elapsed += delta
		var load_factor: float = tackle_load(hooked_weight, effective_tackle_strength())
		var base_pull: float = catch_resistance(hooked_fish, hooked_weight) * (0.6 + 0.8 * load_factor)
		var pull: float = base_pull * (1.0 + 0.4 * sin(fight_elapsed * 2.4))
		var result: Vector2 = fight_step(fight_distance, fight_tension, reeling, delta, pull)
		fight_distance = result.x
		fight_tension = result.y
		landed = fight_distance <= 0.0
	if fight_tension >= 1.0:
		stat_add(player_stats, "breaks")
		track_lost_fish(player_stats)
		unlock_ready_achievements()
		set_cast_state(CastState.IDLE)
		cast_button.text = "Волосінь обірвалася / Закинути знову"
	elif landed:
		var caught_name: String = str(hooked_fish.get("n", "Риба"))
		var weight_text: String = "%d г" % maxi(1, roundi(hooked_weight * 1000.0)) if hooked_weight < 1.0 else "%.2f кг" % hooked_weight
		var trophy_text: String = " • Трофей!" if hooked_weight >= float(hooked_fish.trophy) else ""
		var grams: int = maxi(1, roundi(hooked_weight * 1000.0))
		var previous: Dictionary = catch_records.get(int(hooked_fish["id"]), {})
		var old_grams: int = int(previous.get("max_grams", 0))
		var earned_xp: int = mini(catch_xp(hooked_fish, grams, old_grams), maxi(0, lab_xp_threshold(LAB_MAX_LEVEL) - lab_xp))
		var new_record: bool = record_catch(catch_records, hooked_fish, grams)
		if world_cast and not bite_record.is_empty() and int(bite_record.id)==int(hooked_fish.id):
			bite_record.stock = maxf(0.12,float(bite_record.stock)-0.30)
		else:
			deplete_school(hooked_fish, cast_uv)
		var old_level: int = lab_level(lab_xp)
		lab_xp += earned_xp
		var leveled_up: bool = lab_level(lab_xp) > old_level
		var allowed: bool = can_keep_current_catch(hooked_fish)
		var is_trash: bool = hooked_fish.get("permit") == "trash"
		track_catch_milestones(is_trash, hooked_weight)
		if not is_trash:
			stat_add(player_stats, "caught_" + current_method_key())
			if grams < 20:
				stat_add(player_stats, "tiny")
			if grams >= roundi(float(hooked_fish["trophy"]) * 1000.0):
				player_stats["trophy_" + current_method_key()] = 1
				if not spin_mode and not feeder_mode and int(tackle_selection["rod"]) == 0:
					stat_add(player_stats, "starter_trophy")
		else:
			stat_add(player_stats, "trash")
			stat_add(player_stats, "trash_" + str(int(hooked_fish["id"])))
		var disposition: Dictionary = resolve_landed_catch(hooked_fish, hooked_weight, allowed, is_trash)
		var stored: bool = bool(disposition["stored"])
		var research_message: String = str(disposition["research_message"])
		var overflow: Dictionary = disposition["overflow"]
		# IDLE clears hooked_fish. Retain the landed species for the result dialog.
		var landed_entry: Dictionary = hooked_fish.duplicate(true)
		unlock_ready_achievements()
		set_cast_state(CastState.IDLE)
		if stored:
			cast_button.text = "%s — %s%s / У садку · +%d XP" % [caught_name, weight_text, trophy_text, earned_xp]
		elif is_trash:
			cast_button.text = "%s / Не зараховано" % caught_name
		elif not allowed:
			cast_button.text = "%s — %s / Випущено · +%d XP" % [caught_name, weight_text, earned_xp]
		elif not overflow.is_empty():
			cast_button.text = "%s — %s%s / Садок заповнений · +%d XP" % [caught_name, weight_text, trophy_text, earned_xp]
		else:
			cast_button.text = "%s — %s / Не вмістилась, випущено · +%d XP" % [caught_name, weight_text, earned_xp]
		if not research_message.is_empty():
			cast_button.text += " · " + research_message
		if new_record:
			cast_button.text += " · Рекорд!"
		if leveled_up:
			refresh_tackle_unlocks()
			refresh_spin_inventory()
			refresh_feeder_inventory()
			cast_button.text += " · Рівень %d!" % lab_level(lab_xp)
		show_landed_catch(landed_entry, cast_button.text, stored, overflow)
	elif fight_ui_elapsed >= FIGHT_UI_INTERVAL:
		update_fight_display()

# Keep landing rewards separate from the final catch action.
# Preserve durable storage for fish that fit; hold overflow only until a choice.
func resolve_landed_catch(entry: Dictionary, weight: float, allowed: bool, is_trash: bool) -> Dictionary:
	var stored: bool = false
	var overflow: Dictionary = {}
	if allowed:
		stored = store_catch(entry, weight)
		if not stored and not is_trash:
			overflow = {"id": int(entry["id"]), "grams": maxi(1, roundi(weight * 1000.0)), "lawful_at_capture": true, "location": active_location_id}
	else:
		update_keepnet()
	var research_message: String = ""
	if not stored and overflow.is_empty() and not is_trash:
		research_message = track_release(entry, maxi(1, roundi(weight * 1000.0)), active_location_id, true)
	return {"stored": stored, "research_message": research_message, "overflow": overflow}

func current_load_ratio() -> float:
	var current := world_fishing_rig.load_model
	if current.broken or current.line_break_n <= 0.0:
		return 1.0
	return clampf(current.tension_n/current.line_break_n,0.0,1.0)

func adjust_drag(change: int) -> void:
	if not world_cast or cast_state != CastState.HOOKED:
		return
	drag_percent = clampi(drag_percent+change,20,100)
	world_fishing_rig.set_drag_fraction(float(drag_percent)/100.0)
	drag_label.text = "Фрикціон  %d%%" % drag_percent
	drag_minus.disabled = drag_percent == 20
	drag_plus.disabled = drag_percent == 100

func update_fight_display() -> void:
	fight_ui_elapsed = 0.0
	if world_cast:
		var current := world_fishing_rig.load_model
		var hint: String = "Підмотуй"
		var fish := world_fishing_rig.hooked
		if fish.netting:
			hint = "Заводь у підсак"
		elif fight_tension >= 0.8:
			hint = "Послаб фрикціон"
		elif world_fishing_rig.hooked.running_drag:
			hint = "Сходить волосінь"
		elif fish.sprinting:
			hint = "Ривок"
		elif fish.stamina<0.28 and not fish.passive:
			hint = "Риба втомилась"
		elif reeling:
			hint = "Підмотування"
		fight_label.text = "%.1f м  ·  %.1f Н  ·  %s" % [world_fishing_rig.air_line.deployed_m,current.tension_n,hint]
		load_bar_fill.bg_color = Color("#b9412f") if fight_tension>=0.8 else (Color("#b87c17") if fight_tension>=0.6 else Color("#238365"))
		tension_bar.value = fight_tension*100.0
		return
	fight_label.text = "До берега: %d%% | %s" % [roundi(fight_distance * 100.0),
		"Послаб натяг!" if fight_tension >= 0.75 else "Контролюй волосінь"]
	tension_bar.value = fight_tension * 100.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		ros_trace_mark("application focus out" if what == NOTIFICATION_APPLICATION_FOCUS_OUT else "application paused")
		if OS.has_feature("android"):
			if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
				android_focus_lost = true
			else:
				android_app_paused = true
			suspend_android_rendering()
		reeling = false
		save_native_progress()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if OS.has_feature("android"):
			if what == NOTIFICATION_APPLICATION_FOCUS_IN:
				android_focus_lost = false
			else:
				android_app_paused = false
			android_resume_after = Time.get_ticks_msec() + 300
			ros_trace_mark("application focus in" if what == NOTIFICATION_APPLICATION_FOCUS_IN else "application resumed")
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if catch_pending_index == -2:
			finish_landed_choice()
		save_native_progress()

func toggle_cast() -> void:
	if walk_mode or (ros_dive and ros_dive.active and cast_state==CastState.IDLE):
		return
	if cast_state == CastState.IDLE:
		if active_lowest_condition() <= 0:
			cast_button.text = "Спорядження потребує ремонту"
			return
		if feeder_mode and (not feeder_owned["feederRod"].has(feeder_rod_index) or not feeder_owned["basket"].has(feeder_basket_index)):
			cast_button.text = "Придбай фідерне спорядження"
			return
		if feeder_mode and feed_stock[feed_index] < feed_portions():
			cast_button.text = "Не вистачає прикормки / Відкрий магазин"
			return
		if feeder_mode and not feeder_compatible(catalog.data.feederRods[feeder_rod_index], catalog.data.baskets[feeder_basket_index]):
			cast_button.text = "Вага годівниці поза тестом фідера"
			return
		if spin_mode and (not spin_owned["spinRod"].has(spin_rod_index) or not spin_owned["spinLure"].has(spin_lure_index)):
			cast_button.text = "Придбай спінінгове спорядження"
			return
		if spin_mode and not spin_compatible(catalog.data.spinRods[spin_rod_index], catalog.data.spinLures[spin_lure_index]):
			cast_button.text = "Вага приманки поза тестом спінінга"
			return
		if not spin_mode and int(bait_stock.get(selected_bait, 0)) <= 0:
			cast_button.text = "Наживка закінчилась / Накопай хробаків" if selected_bait == WORM_BAIT else "Наживка закінчилась / Відкрий магазин"
			return
		if keepnet_mass(keepnet) >= keepnet_capacity_g():
			cast_button.text = "Садок повний / Звільни місце"
			return
		if active_catch_pool().is_empty():
			cast_button.text = "На цю наживку тут не клює / Зміни наживку"
			return
		set_cast_state(CastState.AIMING)
	elif cast_state == CastState.BITE:
		set_cast_state(CastState.HOOKED)
	else:
		if cast_state == CastState.HOOKED:
			track_lost_fish(player_stats)
			unlock_ready_achievements()
		set_cast_state(CastState.IDLE)

func clear_walk_input() -> void:
	walk_move_touch = -1
	walk_look_touch = -1
	walk_direction = Vector2.ZERO
	queue_redraw()

func set_walk_mode(enabled: bool) -> void:
	if enabled:
		leave_dive()
	var wanted: bool = enabled and river_mode_available() and river_3d_enabled and cast_state==CastState.IDLE and not home_open and not permit_clock_paused()
	if wanted and not river_scene.begin_walk():
		wanted = false
	if wanted and not walk_mode and not walk_hint_seen and game_settings.get("controlHints",true):
		walk_hint_left = 3.2
		walk_hint_seen = true
	elif not wanted:
		walk_hint_left = 0.0
	walk_mode = wanted
	clear_walk_input()
	refresh_river_mode_controls()

# Start touches only on the unobstructed scene (_unhandled_input), but
# receive captured drag/release even when a finger crosses a HUD control.
func _input(event: InputEvent) -> void:
	if ros_dive and ros_dive.swim.active and ros_dive.swim.capture(event):
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if not walk_mode:
		return
	if event is InputEventScreenDrag:
		if event.index==walk_move_touch:
			var drag: Vector2 = (event.position-walk_drag_origin)/WALK_STICK_RADIUS
			walk_direction = Vector2(drag.x,-drag.y).limit_length(1.0)
		elif event.index==walk_look_touch:
			river_scene.look_walk(event.relative*0.004)
		else:
			return
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed:
		if event.index==walk_move_touch:
			walk_move_touch = -1
			walk_direction = Vector2.ZERO
		elif event.index==walk_look_touch:
			walk_look_touch = -1
		else:
			return
		queue_redraw()
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if ros_dive and ros_dive.active and cast_state==CastState.IDLE:
		if ros_dive.swim.active and event is InputEventScreenTouch and event.pressed:
			ros_dive.swim.press(event.index,event.position,get_viewport_rect().size.x)
			get_viewport().set_input_as_handled()
			queue_redraw()
		return
	if walk_mode:
		if event is InputEventScreenTouch and event.pressed:
			if event.position.x<get_viewport_rect().size.x*0.5 and walk_move_touch==-1:
				walk_move_touch = event.index
				walk_drag_origin = event.position
				walk_direction = Vector2.ZERO
			elif event.position.x>=get_viewport_rect().size.x*0.5 and walk_look_touch==-1:
				walk_look_touch = event.index
			queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if home_open or permit_clock_paused() or cast_state not in [CastState.IDLE, CastState.AIMING, CastState.BITE]:
		return
	var point: Vector2
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
	else:
		return
	var size := get_viewport_rect().size
	if size.x <= 0 or size.y <= 0 or not Rect2(Vector2.ZERO, size).has_point(point):
		return
	# A strike is a timing input. It does not select a second cast point.
	if cast_state == CastState.BITE and world_cast:
		toggle_cast()
		get_viewport().set_input_as_handled()
		return
	var photo_rect: Rect2 = get_photo_rect(size)
	var uv: Vector2 = (point - photo_rect.position) / photo_rect.size
	var endpoint := Vector3.INF
	if river_scene_ready and river_3d_enabled and active_location_id==0:
		endpoint = river_scene.screen_water_point(uv)
		uv = river_scene.gameplay_uv(endpoint)
	if not uv.is_finite() or water_outline.size() < 3 or not Geometry2D.is_point_in_polygon(uv, water_outline):
		cast_button.text = "Потрібно закинути у воду" if cast_state == CastState.IDLE else "Потрібно закинути у воду / Скасувати"
		get_viewport().set_input_as_handled()
		return
	if cast_state == CastState.BITE:
		toggle_cast()
		get_viewport().set_input_as_handled()
		return
	if cast_state == CastState.IDLE:
		toggle_cast()
		if cast_state != CastState.AIMING:
			get_viewport().set_input_as_handled()
			return
	# Check both stocks before mutating either.
	if feeder_mode and feed_stock[feed_index] < feed_portions():
		set_cast_state(CastState.IDLE)
		cast_button.text = "Не вистачає прикормки"
		get_viewport().set_input_as_handled()
		return
	if not spin_mode and not consume_bait(bait_stock, selected_bait):
		set_cast_state(CastState.IDLE)
		cast_button.text = "Наживка закінчилась"
		get_viewport().set_input_as_handled()
		return
	if feeder_mode:
		feed_stock[feed_index] -= feed_portions()
		stat_add(player_stats, "feed", feed_portions())
		refresh_feed_picker()
	# The final legal cast uses the pre-cast strength. A wear charge that
	# reaches 0% requires repair on the next cast, not a zero-force break.
	cast_limit_kg = effective_tackle_strength()
	damage_equipped(1)
	update_tackle_summary()
	refresh_spin_inventory()
	refresh_feeder_inventory()
	refresh_bait_picker()
	cast_uv = uv
	cast_endpoint = endpoint
	stat_add(player_stats, "casts")
	stat_add(player_stats, "casts_" + current_method_key())
	unlock_ready_achievements()
	set_cast_state(CastState.IN_WATER)
	get_viewport().set_input_as_handled()


# Prototype migration UI. Runtime progress is loaded independently of the scene preview.
const LegacySave = preload("res://legacy_save.gd")
const MigrationState = preload("res://migration_state.gd")
var migration = MigrationState.new()
var import_picker: FileDialog
var import_confirm: ConfirmationDialog
var import_status: Label
var progress_status: Label
var selected_save_path := ""
var selected_save_hash := ""

func setup_legacy_import():
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var panel := PanelContainer.new()
	controls_panel = panel
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = 12
	panel.offset_bottom = 136
	panel.grow_vertical = Control.GROW_DIRECTION_END
	mobile_ui_theme = build_mobile_theme()
	interior_ui_theme = build_original_interior_theme()
	lab_original_interior_theme = interior_ui_theme.duplicate(true)
	panel.theme = build_fishing_hud_theme()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var hud := VBoxContainer.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hud)
	var bottom := VBoxContainer.new()
	fishing_bottom = PanelContainer.new()
	overlay.add_child(fishing_bottom)
	fishing_bottom.theme = panel.theme
	fishing_bottom.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	fishing_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	fishing_bottom.offset_left = 14
	fishing_bottom.offset_right = -14
	fishing_bottom.offset_bottom = -14
	fishing_bottom.offset_top = -62
	fishing_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fishing_bottom.add_child(bottom)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fishing_setup_dialog = MenuPage.new()
	fishing_setup_dialog.title = "Наживки та прикормка"
	fishing_setup_dialog.ok_button_text = "Готово"
	add_child(fishing_setup_dialog)
	var column := VBoxContainer.new()
	fishing_setup_dialog.add_child(column)
	location_picker = OptionButton.new()
	location_picker.custom_minimum_size.y = 44
	location_picker.tooltip_text = "Водойми · доступ за рівнем гравця"
	for i in range(catalog.scenes.size()):
		location_picker.add_item(catalog.location_name(i), i)
	location_picker.item_selected.connect(select_fishing_location)
	var location_row := HBoxContainer.new()
	column.add_child(location_row)
	location_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Location changes remain accessible from the original menu.
	column.add_child(location_picker)
	method_picker = OptionButton.new()
	method_picker.add_item("Вудочка")
	method_picker.add_item("Спінінг")
	method_picker.add_item("Фідер")
	method_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location_row.add_child(method_picker)
	location_row.hide()
	location_picker.hide()
	method_picker.select(0)
	method_picker.item_selected.connect(select_method)
	location_picker.select(active_location_id)
	refresh_location_unlocks()
	bait_picker = OptionButton.new()
	bait_picker.custom_minimum_size.y = 44
	for entry in catalog.data.baits:
		bait_picker.add_item(str(entry[0]))
	bait_picker.select(0)
	selected_bait = str(catalog.data.baits[0][0])
	refresh_bait_picker()
	bait_picker.item_selected.connect(func(index: int):
		selected_bait = str(catalog.data.baits[index][0])
		cast_button.text = "Закинути вудочку"
		save_native_progress()
	)
	bait_depth_row = HBoxContainer.new()
	column.add_child(bait_depth_row)
	bait_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bait_depth_row.add_child(bait_picker)
	depth_picker = SpinBox.new()
	depth_picker.min_value = 0.2
	depth_picker.step = 0.05
	depth_picker.custom_minimum_size.x = 85
	depth_picker.suffix = "м"
	depth_picker.tooltip_text = "Глибина ловлі"
	refresh_depth_limit()
	depth_picker.value_changed.connect(func(value: float):
		selected_depth = value
		save_native_progress()
	)
	bait_depth_row.add_child(depth_picker)
	spin_row = HBoxContainer.new()
	column.add_child(spin_row)
	spin_rod_picker = OptionButton.new()
	spin_lure_picker = OptionButton.new()
	for entry in catalog.data.spinRods:
		spin_rod_picker.add_item("%s · %d–%d г" % [str(entry[0]), int(entry[1]), int(entry[2])])
	for entry in catalog.data.spinLures:
		spin_lure_picker.add_item("%s · %d г" % [str(entry[0]), int(entry[1])])
	spin_rod_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_lure_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_row.add_child(spin_rod_picker)
	spin_row.add_child(spin_lure_picker)
	spin_rod_picker.select(0)
	spin_lure_picker.select(0)
	spin_rod_picker.item_selected.connect(select_spin_item.bind("spinRod"))
	spin_lure_picker.item_selected.connect(select_spin_item.bind("spinLure"))
	refresh_spin_inventory()
	spin_row.hide()
	feeder_row = HBoxContainer.new()
	column.add_child(feeder_row)
	feeder_rod_picker = OptionButton.new()
	feeder_basket_picker = OptionButton.new()
	for entry in catalog.data.feederRods:
		feeder_rod_picker.add_item("%s · %d–%d г" % [str(entry[0]), int(entry[1]), int(entry[2])])
	for entry in catalog.data.baskets:
		feeder_basket_picker.add_item(str(entry[0]))
	feeder_rod_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feeder_basket_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feeder_row.add_child(feeder_rod_picker)
	feeder_row.add_child(feeder_basket_picker)
	feeder_rod_picker.select(0)
	feeder_basket_picker.select(0)
	feeder_rod_picker.item_selected.connect(select_feeder_item.bind("feederRod"))
	feeder_basket_picker.item_selected.connect(select_feeder_item.bind("basket"))
	refresh_feeder_inventory()
	feed_picker = OptionButton.new()
	feed_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry in catalog.data.feeds:
		feed_picker.add_item(str(entry["n"]))
	feed_picker.select(0)
	feed_picker.item_selected.connect(func(index: int):
		if cast_state == CastState.IDLE:
			feed_index = index
			save_native_progress()
	)
	bait_depth_row.add_child(feed_picker)
	feed_picker.hide()
	refresh_feed_picker()
	feeder_row.hide()
	bait_depth_row.hide()
	fishing_choices = MenuCards.new()
	column.add_child(fishing_choices)
	fishing_choices.item_selected.connect(select_fishing_consumable)
	dive_button = _dive_tool(overlay,"Під воду",toggle_dive)
	dive_button.custom_minimum_size.x = 98
	dive_button.hide()
	dive_species = HBoxContainer.new()
	overlay.add_child(dive_species)
	dive_species.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dive_species.offset_left = 12
	dive_species.offset_right = -12
	dive_species.offset_top = 12
	dive_species.offset_bottom = 56
	for strip: Control in [controls_panel,dive_species]:
		strip.resized.connect(position_fps_label)
		strip.visibility_changed.connect(position_fps_label)
	position_fps_label()
	for index in range(3):
		_dive_tool(dive_species,RosDive.NAMES[index],choose_dive_species.bind(index))
	_dive_tool(dive_species,"На берег",toggle_dive)
	dive_species.hide()
	dive_nav = VBoxContainer.new()
	overlay.add_child(dive_nav)
	dive_nav.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dive_nav.offset_left = 12
	dive_nav.offset_right = -12
	dive_nav.offset_bottom = -14
	dive_nav.offset_top = -58
	dive_nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dive_free = _dive_tool(dive_nav,"Вільна камера",start_free_dive)
	dive_hint = Label.new()
	dive_hint.text = "Ліворуч — рух     •     Праворуч — огляд"
	dive_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dive_hint.add_theme_font_size_override("font_size",13)
	dive_hint.add_theme_constant_override("outline_size",4)
	dive_nav.add_child(dive_hint)
	dive_controls = HBoxContainer.new()
	dive_nav.add_child(dive_controls)
	_dive_tool(dive_controls,"Вище",move_dive_depth.bind(-0.35))
	dive_readout = Label.new()
	dive_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dive_readout.add_theme_font_size_override("font_size",13)
	dive_readout.add_theme_constant_override("outline_size",4)
	dive_readout.custom_minimum_size.x = 120.0
	dive_controls.add_child(dive_readout)
	_dive_tool(dive_controls,"Глибше",move_dive_depth.bind(0.35))
	dive_nav.hide()
	hud_strip = HBoxContainer.new()
	hud_strip.hide()
	hud.add_child(hud_strip)
	for title in ["Карта","Ходити","За спину","Панель"]:
		var tool := Button.new()
		tool.text = title
		tool.custom_minimum_size.y = 44
		tool.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tool.add_theme_font_size_override("font_size",14)
		tool.add_theme_stylebox_override("normal",mobile_style(Color("#16322ac9"),Color("#9bb7a678"),10))
		hud_strip.add_child(tool)
		match title:
			"Карта":
				tool.pressed.connect(func(): chart_button.pressed.emit())
			"Ходити":
				strip_walk = tool
				tool.pressed.connect(func(): set_walk_mode(not walk_mode))
			"За спину":
				strip_camera = tool
				tool.pressed.connect(toggle_angler_view)
			"Панель":
				tool.pressed.connect(func():
					hud_compact = false
					refresh_original_fishing_hud()
				)
	var top_row := HBoxContainer.new()
	hud.add_child(top_row)
	var info_card := PanelContainer.new()
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(info_card)
	var info_column := VBoxContainer.new()
	info_card.add_child(info_column)
	water_title = Label.new()
	water_title.add_theme_font_size_override("font_size",17)
	water_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_column.add_child(water_title)
	water_mode = Label.new()
	water_mode.add_theme_font_size_override("font_size",12)
	info_column.add_child(water_mode)
	water_balance = Label.new()
	water_balance.add_theme_font_size_override("font_size",18)
	info_column.add_child(water_balance)
	water_level = Label.new()
	water_level.add_theme_font_size_override("font_size",12)
	info_column.add_child(water_level)
	hud_fold = Button.new()
	hud_fold.text = "Згорнути"
	hud_fold.custom_minimum_size.y = 44
	hud_fold.hide()
	hud_fold.pressed.connect(func():
		hud_compact = true
		refresh_original_fishing_hud()
	)
	info_column.add_child(hud_fold)
	var quick := VBoxContainer.new()
	hud_actions = quick
	quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(quick)
	var equipment_row := HBoxContainer.new()
	quick.add_child(equipment_row)
	fishing_setup_button = Button.new()
	fishing_setup_button.text = "Снасті"
	fishing_setup_button.custom_minimum_size.y = 42
	fishing_setup_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equipment_row.add_child(fishing_setup_button)
	fishing_setup_button.pressed.connect(func():
		if cast_state == CastState.IDLE:
			tackle_button.pressed.emit()
	)
	# Existing navigation actions are reused by the home menu.
	var nav := HBoxContainer.new()
	hud.add_child(nav)
	setup_tackle_picker(nav)
	setup_encyclopedia(nav)
	setup_game_settings(nav)
	nav.hide()
	setup_keepnet(quick)
	hud_river_toggle = Button.new()
	hud_river_toggle.text = "2D / 3D"
	hud_river_toggle.custom_minimum_size.y = 44
	hud_river_toggle.pressed.connect(func(): set_river_mode(not river_3d_enabled))
	var map_row := HBoxContainer.new()
	quick.add_child(map_row)
	hud_river_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_river_toggle.add_theme_font_size_override("font_size",14)
	map_row.add_child(hud_river_toggle)
	chart_button = Button.new()
	chart_button.text = "Карта"
	chart_button.add_theme_font_size_override("font_size",14)
	chart_button.custom_minimum_size = Vector2(79,44)
	map_row.add_child(chart_button)
	chart_page = MenuPage.new()
	chart_page.title = "Рось · Біла Церква"
	add_child(chart_page)
	chart_body = VBoxContainer.new()
	chart_page.add_child(chart_body)
	var sheet := FreshUI.panel()
	chart_body.add_child(sheet)
	var stack := VBoxContainer.new()
	sheet.add_child(stack)
	stack.add_child(FreshUI.label("Карта глибин",17,Color("#f4dfb1")))
	ros_chart.custom_minimum_size = Vector2(230,253)
	stack.add_child(ros_chart)
	stack.add_child(FreshUI.label("Жовта мітка показує твоє місце, стрілки — напрямок течії. Глибини змодельовані для гри.",13,Color("#ccd7cb")))
	var weather_panel := FreshUI.panel()
	chart_body.add_child(weather_panel)
	var weather_content := VBoxContainer.new()
	weather_panel.add_child(weather_content)
	ros_temperature = FreshUI.label("",16,Color("#f4dfb1"))
	weather_content.add_child(ros_temperature)
	var grid := GridContainer.new()
	grid.columns = 3
	weather_content.add_child(grid)
	var modes := ButtonGroup.new()
	for i in range(RiverScene.RosWeather.LABELS.size()):
		var preset := FreshUI.button(RiverScene.RosWeather.LABELS[i],false,44)
		preset.toggle_mode = true
		preset.button_group = modes
		preset.button_pressed = i==0
		preset.add_theme_font_size_override("font_size",13)
		preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preset.pressed.connect(func():
			river_scene.weather.select(i)
			refresh_ros_temperature()
		)
		weather_choices.append(preset)
		grid.add_child(preset)
	weather_content.add_child(FreshUI.label("На клювання впливають температура води, світло й дощ. Цикл «Авто» триває 4 хвилини.",13,Color("#ccd7cb")))
	add_quality_switch(chart_body)
	ros_metrics = FreshUI.label("",12,Color("#ccd7cb"))
	chart_body.add_child(ros_metrics)
	var reset_spot := FreshUI.button("Повернутися до стартового місця",false,44)
	chart_body.add_child(reset_spot)
	reset_spot.pressed.connect(func():
		if cast_state==CastState.IDLE:
			river_scene.return_to_landing()
			chart_page.hide()
			queue_redraw()
	)
	chart_button.pressed.connect(func():
		if not river_mode_available() or not river_3d_enabled or cast_state != CastState.IDLE:
			return
		set_walk_mode(false)
		ros_chart.locate(river_scene)
		ros_metrics.visible = bool(game_settings["showFPS"])
		ros_metrics.text = river_scene.performance.summary()
		refresh_ros_temperature()
		chart_page.popup_centered()
	)
	hud_walk_toggle = Button.new()
	hud_walk_toggle.text = "Ходити"
	hud_walk_toggle.custom_minimum_size = Vector2(92,44)
	hud_walk_toggle.add_theme_font_size_override("font_size",14)
	hud_walk_toggle.hide()
	hud_walk_toggle.pressed.connect(func(): set_walk_mode(not walk_mode))
	var travel_row := HBoxContainer.new()
	quick.add_child(travel_row)
	hud_walk_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	travel_row.add_child(hud_walk_toggle)
	hud_camera_toggle = Button.new()
	hud_camera_toggle.custom_minimum_size = Vector2(92,44)
	hud_camera_toggle.hide()
	hud_camera_toggle.add_theme_font_size_override("font_size",14)
	hud_camera_toggle.pressed.connect(toggle_angler_view)
	travel_row.add_child(hud_camera_toggle)
	setup_catch_dialog()
	hud_menu_button = Button.new()
	hud_menu_button.text = "Меню"
	hud_menu_button.add_theme_font_size_override("font_size",13)
	hud_menu_button.custom_minimum_size = Vector2(64,44)
	equipment_row.add_child(hud_menu_button)
	hud_menu_button.pressed.connect(func():
		if cast_state == CastState.IDLE:
			home_open = true
			save_native_progress()
	)
	cast_button = Button.new()
	cast_button.text = "Закинути вудочку"
	cast_button.custom_minimum_size.y = 48
	cast_button.pressed.connect(toggle_cast)
	bottom.add_child(cast_button)
	cast_button.hide()
	fishing_status = Label.new()
	fishing_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fishing_status.add_theme_font_size_override("font_size", 12)
	fishing_status.hide()
	bottom.add_child(fishing_status)
	fight_panel = VBoxContainer.new()
	fight_panel.hide()
	bottom.add_child(fight_panel)
	fight_label = Label.new()
	fight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fight_label.add_theme_font_size_override("font_size",14)
	fight_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fight_panel.add_child(fight_label)
	tension_bar = ProgressBar.new()
	tension_bar.max_value = 100.0
	tension_bar.custom_minimum_size.y = 24
	fight_panel.add_child(tension_bar)
	drag_row = HBoxContainer.new()
	drag_row.hide()
	fight_panel.add_child(drag_row)
	drag_minus = Button.new()
	drag_minus.custom_minimum_size = Vector2(52,44)
	drag_minus.text = "−"
	drag_minus.pressed.connect(adjust_drag.bind(-10))
	drag_row.add_child(drag_minus)
	drag_label = Label.new()
	drag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drag_label.add_theme_font_size_override("font_size",15)
	drag_row.add_child(drag_label)
	drag_plus = Button.new()
	drag_plus.custom_minimum_size = Vector2(52,44)
	drag_plus.text = "+"
	drag_plus.pressed.connect(adjust_drag.bind(10))
	drag_row.add_child(drag_plus)
	reel_button = Button.new()
	reel_button.text = "Підмотувати (утримуй)"
	reel_button.custom_minimum_size.y = 48
	reel_button.button_down.connect(func(): reeling = true)
	reel_button.button_up.connect(func(): reeling = false)
	fight_panel.add_child(reel_button)
	setup_original_bottom_controls(bottom)
	var button := Button.new()
	import_button = button
	button.text = "Перенести прогрес старої гри"
	button.custom_minimum_size.y = 48
	home_save_dialog = MenuPage.new()
	home_save_dialog.title = "Збереження"
	home_save_dialog.ok_button_text = "Закрити"
	add_child(home_save_dialog)
	var save_column := VBoxContainer.new()
	home_save_dialog.add_child(save_column)
	save_column.add_child(button)
	import_status = Label.new()
	import_status.text = "Обери ua-fishing-save.json. Стара гра не змінюється."
	import_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_column.add_child(import_status)
	var paste_save := Button.new()
	paste_save.text = "Вставити JSON з буфера обміну"
	paste_save.custom_minimum_size.y = 44
	save_column.add_child(paste_save)
	paste_save.pressed.connect(import_clipboard_save)
	progress_status = Label.new()
	progress_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_column.add_child(progress_status)
	native_save_label = Label.new()
	native_save_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_column.add_child(native_save_label)
	var save_now := Button.new()
	save_now.text = "Зберегти прогрес"
	save_now.custom_minimum_size.y = 44
	save_column.add_child(save_now)
	save_now.pressed.connect(save_native_progress)
	migration.restore()
	refresh_progress_status()
	import_picker = FileDialog.new()
	import_picker.access = FileDialog.ACCESS_FILESYSTEM
	import_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_picker.use_native_dialog = true
	import_picker.filters = PackedStringArray(["*.json ; Збереження JSON ; application/json"])
	add_child(import_picker)
	import_picker.file_selected.connect(preview_legacy_import)
	button.pressed.connect(func(): import_picker.popup_centered_ratio(0.85))
	import_confirm = ConfirmationDialog.new()
	import_confirm.title = "Підтвердити перенесення"
	import_confirm.ok_button_text = "Перенести"
	import_confirm.cancel_button_text = "Скасувати"
	import_confirm.dialog_autowrap = true
	add_child(import_confirm)
	import_confirm.get_cancel_button().custom_minimum_size.y = 44
	import_confirm.confirmed.connect(archive_legacy_import)
	setup_original_home(overlay)
	setup_lab_update_dialog()
	compact_mobile_controls(hud)
	compact_mobile_controls(bottom)
	# These controls have fixed, short captions. Preserve their glyphs and
	# intrinsic width instead of clipping to the generic tile dimensions.
	for fixed: Button in [hud_walk_toggle,hud_camera_toggle,hud_depth_minus,hud_depth_plus,hud_menu_button]:
		fixed.clip_text = false
		fixed.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	hud_depth_value.autowrap_mode = TextServer.AUTOWRAP_OFF
	var rim := Color("#86aa99")
	tension_bar.add_theme_stylebox_override("background",mobile_style(Color("#10291fee"),Color("#517262"),0))
	load_bar_fill = mobile_style(Color("#238365"),Color.TRANSPARENT,0)
	tension_bar.add_theme_stylebox_override("fill",load_bar_fill)
	tension_bar.add_theme_constant_override("outline_size",3)
	tension_bar.add_theme_color_override("font_outline_color",Color("#102419"))
	reel_button.add_theme_stylebox_override("normal",mobile_style(Color("#195642f2"),rim))
	reel_button.add_theme_stylebox_override("pressed",mobile_style(Color("#297959"),Color("#e5ce91")))
	for control: Button in [drag_minus,drag_plus]:
		control.add_theme_stylebox_override("normal",mobile_style(Color("#142e26e8"),rim))
		control.add_theme_font_size_override("font_size",18)
	refresh_original_fishing_hud()
	for child in get_children():
		if child is MenuPage:
			prepare_menu_page(child, overlay)
		elif child is AcceptDialog and not child is FileDialog:
			prepare_mobile_dialog(child)
	panel.minimum_size_changed.connect(func(): refresh_hud_height.call_deferred())
	fishing_bottom.minimum_size_changed.connect(func(): refresh_hud_height.call_deferred())
	refresh_hud_height.call_deferred()

func select_method(index: int) -> void:
	if cast_state != CastState.IDLE:
		return
	spin_mode = index == 1
	feeder_mode = index == 2
	bait_depth_row.hide()
	depth_picker.visible = not feeder_mode
	depth_picker.editable = not feeder_mode
	spin_row.hide()
	feeder_row.hide()
	feed_picker.visible = feeder_mode
	refresh_feed_picker()
	refresh_feeder_inventory()
	refresh_spin_inventory()
	update_tackle_summary()
	cast_button.text = cast_prompt()
	save_native_progress()

func setup_tackle_picker(column: Control) -> void:
	tackle_button = Button.new()
	tackle_button.text = "Спорядження"
	tackle_button.custom_minimum_size.y = 44
	tackle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(tackle_button)
	tackle_dialog = MenuPage.new()
	tackle_dialog.title = "Спорядження"
	tackle_dialog.ok_button_text = "Готово"
	add_child(tackle_dialog)
	var equipment_root := VBoxContainer.new()
	tackle_dialog.add_child(equipment_root)
	var choices_column := VBoxContainer.new()
	equipment_root.add_child(choices_column)
	equipment_main_page = choices_column
	equipment_item_page = VBoxContainer.new()
	equipment_root.add_child(equipment_item_page)
	equipment_item_title = FreshUI.label("", 18)
	equipment_item_title.add_theme_font_override("font", home_bold_font())
	equipment_item_page.add_child(equipment_item_title)
	equipment_item_list = VBoxContainer.new()
	equipment_item_page.add_child(equipment_item_list)
	equipment_item_page.hide()
	equipment_mode_picker = OptionButton.new()
	equipment_mode_picker.custom_minimum_size.y = 48
	for title in ["Вудочка", "Спінінг", "Фідер"]:
		equipment_mode_picker.add_item(title)
	choices_column.add_child(equipment_mode_picker)
	equipment_mode_picker.hide()
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 5)
	choices_column.add_child(modes)
	var mode_art := ["grod-0", "spinRod-0", "feederRod-0"]
	for i in range(equipment_mode_picker.item_count):
		var button := FreshUI.button(equipment_mode_picker.get_item_text(i), false, 59)
		button.toggle_mode = true
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		button.icon = menu_icon(mode_art[i])
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width", 28)
		modes.add_child(button)
		equipment_mode_buttons.append(button)
		button.pressed.connect(choose_equipment_mode.bind(i))
	equipment_mode_picker.item_selected.connect(func(index: int):
		if cast_state == CastState.IDLE:
			method_picker.select(index)
			select_method(index)
		refresh_equipment_mode()
	)
	add_equipment_special(choices_column, "spinRod", "Спінінгове вудилище", spin_rod_picker)
	add_equipment_special(choices_column, "spinLure", "Приманка", spin_lure_picker)
	add_equipment_special(choices_column, "feederRod", "Фідерне вудилище", feeder_rod_picker)
	add_equipment_special(choices_column, "basket", "Годівниця", feeder_basket_picker)
	var labels: Dictionary = {"rod": "Вудочка", "reel": "Котушка", "line": "Волосінь", "hook": "Гачок", "float": "Поплавець"}
	for key in TACKLE_KEYS:
		var group := VBoxContainer.new()
		choices_column.add_child(group)
		equipment_groups[key] = group
		var picker := OptionButton.new()
		picker.custom_minimum_size.y = 44
		for i in range(catalog.data.gear[key].size()):
			var entry: Array = catalog.data.gear[key][i]
			picker.add_item("%s · рів. %d" % [str(entry[0]), tackle_required_level(key, i)])
		tackle_pickers[key] = picker
		picker.select(int(tackle_selection[key]))
		picker.item_selected.connect(select_tackle.bind(key))
		group.add_child(picker)
		picker.hide()
		add_equipment_tile(group, key, str(labels[key]))
		equipment_thumbnails[key] = equipment_slot_images[key]
	add_equipment_consumable(choices_column, "bait", "Наживка")
	add_equipment_consumable(choices_column, "feed", "Прикормка")
	fresh_equipment_summary = FreshUI.panel(Color("#6e6240"))
	choices_column.add_child(fresh_equipment_summary)
	var status := VBoxContainer.new()
	status.add_theme_constant_override("separation", 4)
	fresh_equipment_summary.add_child(status)
	tackle_summary = FreshUI.label("", 13, Color("#e8cb74"))
	status.add_child(tackle_summary)
	repair_button = FreshUI.button("Ремонт", false, 43)
	status.add_child(repair_button)
	repair_button.pressed.connect(repair_equipped)
	fresh_equipment_actions = HBoxContainer.new()
	choices_column.add_child(fresh_equipment_actions)
	setup_shop()
	setup_artifact_shop()
	setup_sonar_shop(choices_column)
	var open_resale := FreshUI.button("Продати спорядження", true, 44)
	open_resale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fresh_equipment_actions.add_child(open_resale)
	setup_resale()
	open_resale.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		tackle_dialog.hide()
		refresh_resale()
		resale_dialog.popup_centered()
	)
	update_tackle_summary()
	tackle_dialog.about_to_popup.connect(func(): show_equipment_items(false))
	tackle_button.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		refresh_tackle_unlocks()
		refresh_spin_inventory()
		refresh_feeder_inventory()
		update_tackle_summary()
		refresh_equipment_mode()
		tackle_dialog.popup_centered()
	)
	refresh_tackle_unlocks()

func add_equipment_special(column: VBoxContainer, key: String, title: String, source: OptionButton) -> void:
	var group := VBoxContainer.new()
	column.add_child(group)
	equipment_groups[key] = group
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 48
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(picker)
	equipment_special_pickers[key] = {"picker": picker, "source": source}
	picker.hide()
	add_equipment_tile(group, key, title)
	picker.item_selected.connect(func(index: int):
		if cast_state == CastState.IDLE:
			source.select(index)
			source.item_selected.emit(index)
		refresh_equipment_mode()
	)

static func equipment_visible_for_mode(key: String, mode: int) -> bool:
	match mode:
		0: return key in TACKLE_KEYS
		1: return key in ["spinRod", "spinLure", "reel", "line"]
		2: return key in ["feederRod", "basket", "reel", "line", "hook"]
	return false

func refresh_equipment_mode() -> void:
	if not is_instance_valid(equipment_mode_picker):
		return
	var mode: int = 1 if spin_mode else 2 if feeder_mode else 0
	equipment_mode_picker.select(mode)
	for i in range(equipment_mode_buttons.size()):
		equipment_mode_buttons[i].set_pressed_no_signal(i == mode)
	for key in equipment_groups:
		var group: Control = equipment_groups[key]
		group.visible = equipment_visible_for_mode(str(key), mode)
	var sequence: Array[String] = []
	match mode:
		0: sequence.assign(["rod","reel","line","hook","float"])
		1: sequence.assign(["spinRod","reel","line","spinLure"])
		2: sequence.assign(["feederRod","reel","line","hook","basket"])
	for key in equipment_consumable_groups:
		var group: Control = equipment_consumable_groups[key]
		group.visible = mode != 1 and (key == "bait" or mode == 2)
	for i in range(sequence.size()):
		var group: Control = equipment_groups[sequence[i]]
		group.get_parent().move_child(group, 2 + i)
	for key in equipment_special_pickers:
		var picker: OptionButton = equipment_special_pickers[key]["picker"]
		var source: OptionButton = equipment_special_pickers[key]["source"]
		picker.clear()
		for i in range(source.item_count):
			picker.add_item(source.get_item_text(i), source.get_item_id(i))
			picker.set_item_disabled(i, source.is_item_disabled(i))
		picker.select(source.selected)
	refresh_equipment_tiles()

func choose_equipment_mode(index: int) -> void:
	equipment_mode_picker.select(index)
	equipment_mode_picker.item_selected.emit(index)

func add_equipment_tile(parent: Container, key: String, title: String) -> void:
	var card := FreshUI.panel(Color("#887747"))
	card.add_theme_stylebox_override("panel", FreshUI.surface(Color("#19291f"), Color("#887747"), 9, 6))
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 61
	row.add_theme_constant_override("separation", 7)
	card.add_child(row)
	var picture := FreshUI.picture(null, 62, 54)
	row.add_child(picture)
	equipment_slot_images[key] = picture
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)
	var heading := FreshUI.label(title, 13)
	heading.add_theme_font_override("font", home_bold_font())
	info.add_child(heading)
	var current := FreshUI.label("", 12, Color("#d0d4cd"))
	info.add_child(current)
	equipment_slot_labels[key] = current
	var state := FreshUI.label("", 10, Color("#a9c78e"))
	info.add_child(state)
	equipment_slot_condition[key] = state
	var button := FreshUI.button("Обрати", true, 36)
	button.custom_minimum_size.x = 76
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)
	equipment_tiles[key] = button
	equipment_titles[key] = title
	button.pressed.connect(open_equipment_items.bind(key))

func equipment_item_picker(key: String) -> OptionButton:
	if key == "bait":
		return bait_picker
	if key == "feed":
		return feed_picker
	if tackle_pickers.has(key):
		return tackle_pickers[key] as OptionButton
	return equipment_special_pickers[key]["picker"] as OptionButton

func refresh_equipment_tiles() -> void:
	for key in equipment_tiles:
		var picker := equipment_item_picker(str(key))
		var current: Label = equipment_slot_labels[key]
		var state: Label = equipment_slot_condition[key]
		var picture: TextureRect = equipment_slot_images[key]
		if picker.selected < 0:
			current.text = "Не обрано"
			state.text = ""
			picture.texture = null
			continue
		var parts: PackedStringArray = picker.get_item_text(picker.selected).split(" · ")
		current.text = parts[0]
		var details := PackedStringArray()
		for i in range(1, parts.size()):
			details.append(parts[i])
		state.text = " · ".join(details)
		var art_key: String = ("g" + str(key) + "-" if TACKLE_KEYS.has(key) else str(key) + "-") + str(picker.selected)
		picture.texture = menu_icon(art_key)
	for key in equipment_consumable_groups:
		var picker := equipment_item_picker(str(key))
		var label: Label = equipment_consumable_labels[key]
		var image: TextureRect = equipment_consumable_images[key]
		label.text = picker.get_item_text(picker.selected) if picker.selected >= 0 else "Не обрано"
		image.texture = menu_icon(equipment_art_key(str(key), picker.selected)) if picker.selected >= 0 else null

func equipment_art_key(key: String, index: int) -> String:
	if key == "bait":
		return "b" + str(index)
	if key == "feed":
		return "feed-" + str(index)
	return ("g" + key + "-" if TACKLE_KEYS.has(key) else key + "-") + str(index)

func add_equipment_consumable(parent: VBoxContainer, key: String, title: String) -> void:
	var card := FreshUI.panel(Color("#887747"))
	parent.add_child(card)
	equipment_consumable_groups[key] = card
	equipment_titles[key] = title
	var row := HBoxContainer.new()
	card.add_child(row)
	var image := FreshUI.picture(null, 62, 54)
	row.add_child(image)
	equipment_consumable_images[key] = image
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(info)
	info.add_child(FreshUI.label(title, 13))
	var label := FreshUI.label("", 12, Color("#d0d4cd"))
	info.add_child(label)
	equipment_consumable_labels[key] = label
	var action := FreshUI.button("Обрати", true, 36)
	action.custom_minimum_size.x = 76
	action.autowrap_mode = TextServer.AUTOWRAP_OFF
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(action)
	action.pressed.connect(open_equipment_items.bind(key))

func show_equipment_items(active: bool) -> void:
	equipment_main_page.visible = not active
	equipment_item_page.visible = active
	if not active:
		equipment_active_key = ""
		refresh_equipment_mode()
	if is_instance_valid(tackle_dialog.body_scroll):
		tackle_dialog.body_scroll.set_deferred("scroll_vertical", 0)

func open_equipment_items(key: String) -> void:
	if cast_state != CastState.IDLE:
		return
	equipment_active_key = key
	show_equipment_items(true)
	render_equipment_items()

func equipment_has_item(key: String, index: int) -> bool:
	if TACKLE_KEYS.has(key):
		return owned_tackle[key].has(index)
	if SPIN_KEYS.has(key):
		return spin_owned[key].has(index)
	if FEEDER_KEYS.has(key):
		return feeder_owned[key].has(index)
	if key == "bait":
		return int(bait_stock.get(str(catalog.data.baits[index][0]), 0)) > 0
	if key == "feed":
		return int(feed_stock[index]) > 0
	return false

func render_equipment_items() -> void:
	var key: String = equipment_active_key
	var picker := equipment_item_picker(key)
	equipment_item_title.text = str(equipment_titles[key])
	for child in equipment_item_list.get_children():
		equipment_item_list.remove_child(child)
		child.queue_free()
	for i in range(picker.item_count):
		if not equipment_has_item(key, i):
			continue
		var card := FreshUI.panel(Color("#91a95b") if i == picker.selected else Color("#887747"))
		equipment_item_list.add_child(card)
		var row := HBoxContainer.new()
		card.add_child(row)
		var art_key: String = equipment_art_key(key, i)
		row.add_child(FreshUI.picture(menu_icon(art_key), 60, 55))
		var info := FreshUI.label(picker.get_item_text(i).replace(" · ", "\n"), 12)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(info)
		var button := FreshUI.button("Обрано" if i == picker.selected else "Обрати", true, 36)
		button.custom_minimum_size.x = 76
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.disabled = picker.is_item_disabled(i) or i == picker.selected
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
		button.pressed.connect(apply_equipment_item.bind(key, i))
	if equipment_item_list.get_child_count() == 0:
		equipment_item_list.add_child(FreshUI.label("Немає в наявності. Завітай до магазину.", 13))
	allow_menu_drag(equipment_item_list)

func apply_equipment_item(key: String, index: int) -> void:
	var picker := equipment_item_picker(key)
	if cast_state != CastState.IDLE or index < 0 or index >= picker.item_count or picker.is_item_disabled(index):
		return
	picker.select(index)
	picker.item_selected.emit(index)
	refresh_equipment_tiles()
	show_equipment_items(false)

func select_tackle(index: int, key: String) -> void:
	if cast_state != CastState.IDLE or not TACKLE_KEYS.has(key):
		return
	if not tackle_unlocked(index, lab_xp, key) or not owned_tackle[key].has(index):
		var picker: OptionButton = tackle_pickers[key]
		picker.select(int(tackle_selection[key]))
		return
	tackle_selection[key] = index
	update_tackle_summary()
	save_native_progress()

func update_tackle_summary() -> void:
	tackle_summary.text = "Рів. %d · Міцність %.1f · Стан %d%%" % [lab_level(lab_xp), effective_tackle_strength(), active_lowest_condition()]
	tackle_button.text = "Снасті · %d%%" % active_lowest_condition()
	for key in equipment_thumbnails:
		var thumb: TextureRect = equipment_thumbnails[key]
		thumb.texture = menu_icon("g"+str(key)+"-"+str(tackle_selection[key]))
	refresh_repair_button()
	refresh_equipment_mode()
	queue_redraw()

# Provisional wear/repair coefficients, not the original game's balance.
static func wear_item(conditions: Dictionary, index: int, amount: int) -> void:
	if conditions.has(index) and amount > 0:
		conditions[index] = maxi(0, int(conditions[index]) - amount)

static func condition_factor(value: int) -> float:
	return float(clampi(value, 0, 100)) / 100.0

static func item_repair_cost(price: int, condition: int, ordinary: bool = true) -> int:
	# Original r247: 35% of base price, ordinary gear has a 20 UAH minimum
	# full restoration basis; round each item's repair up to whole hryvnias.
	var basis: int = maxi(price, 0) * 35
	if ordinary:
		basis = maxi(basis, 200000)
	return ceili(float(basis * (100 - clampi(condition, 0, 100))) / 1000000.0) * 100

func lowest_condition() -> int:
	var result: int = 100
	for key in TACKLE_KEYS:
		result = mini(result, int(tackle_condition[key].get(int(tackle_selection[key]), 0)))
	return result

func active_lowest_condition() -> int:
	if feeder_mode:
		var result: int = mini(int(feeder_condition["feederRod"].get(feeder_rod_index, 0)), int(feeder_condition["basket"].get(feeder_basket_index, 0)))
		for key in ["reel", "line", "hook"]:
			result = mini(result, int(tackle_condition[key].get(int(tackle_selection[key]), 0)))
		return result
	if not spin_mode:
		return lowest_condition()
	var common: int = mini(int(tackle_condition["reel"].get(int(tackle_selection["reel"]), 0)), int(tackle_condition["line"].get(int(tackle_selection["line"]), 0)))
	return mini(common, mini(int(spin_condition["spinRod"].get(spin_rod_index, 0)), int(spin_condition["spinLure"].get(spin_lure_index, 0))))

func effective_tackle_strength() -> float:
	var result: float = float(catalog.data.spinRods[spin_rod_index][4]) * condition_factor(int(spin_condition["spinRod"].get(spin_rod_index, 0))) if spin_mode else INF
	if feeder_mode:
		result = float(catalog.data.feederRods[feeder_rod_index][4]) * condition_factor(int(feeder_condition["feederRod"].get(feeder_rod_index, 0)))
	for key in TACKLE_KEYS:
		if key == "float" or ((spin_mode or feeder_mode) and key == "rod") or (spin_mode and key == "hook"):
			continue
		var index: int = int(tackle_selection[key])
		var condition: int = int(tackle_condition[key].get(index, 0))
		result = minf(result, float(catalog.data.gear[key][index][2]) * condition_factor(condition))
	return result

func damage_equipped(amount: int) -> void:
	if feeder_mode:
		wear_item(feeder_condition["feederRod"], feeder_rod_index, amount)
		wear_item(feeder_condition["basket"], feeder_basket_index, amount)
	if spin_mode:
		wear_item(spin_condition["spinRod"], spin_rod_index, amount)
		wear_item(spin_condition["spinLure"], spin_lure_index, amount)
	for key in TACKLE_KEYS:
		if ((spin_mode or feeder_mode) and key in ["rod", "float"]) or (spin_mode and key == "hook"):
			continue
		wear_item(tackle_condition[key], int(tackle_selection[key]), amount)

func equipped_repair_cost() -> int:
	var total: int = 0
	if feeder_mode:
		total += item_repair_cost(feeder_price_cents("feederRod", feeder_rod_index), int(feeder_condition["feederRod"].get(feeder_rod_index, 0)), false)
	if spin_mode:
		total += item_repair_cost(spin_price_cents("spinRod", spin_rod_index), int(spin_condition["spinRod"].get(spin_rod_index, 0)), false)
	for key in TACKLE_KEYS:
		if ((spin_mode or feeder_mode) and key in ["rod", "float"]) or (spin_mode and key == "hook"):
			continue
		var index: int = int(tackle_selection[key])
		total += item_repair_cost(gear_price_cents(key, index), int(tackle_condition[key].get(index, 0)))
	return total

func refresh_repair_button() -> void:
	var cost: int = equipped_repair_cost()
	repair_button.text = "Ремонт комплекту · %.2f грн" % (float(cost) / 100.0)
	repair_button.disabled = active_lowest_condition() >= 100 or lab_money_cents < cost or cast_state != CastState.IDLE

func repair_equipped() -> void:
	if cast_state != CastState.IDLE or active_lowest_condition() >= 100:
		return
	var cost: int = equipped_repair_cost()
	if lab_money_cents < cost:
		return
	lab_money_cents -= cost
	if cost > 0:
		stat_add(player_stats, "paid_repairs")
	unlock_ready_achievements()
	if feeder_mode:
		feeder_condition["feederRod"][feeder_rod_index] = 100
		feeder_condition["basket"][feeder_basket_index] = 100
	if spin_mode:
		spin_condition["spinRod"][spin_rod_index] = 100
		spin_condition["spinLure"][spin_lure_index] = 100
	for key in TACKLE_KEYS:
		if ((spin_mode or feeder_mode) and key in ["rod", "float"]) or (spin_mode and key == "hook"):
			continue
		tackle_condition[key][int(tackle_selection[key])] = 100
	refresh_spin_inventory()
	refresh_feeder_inventory()
	refresh_tackle_unlocks()
	update_tackle_summary()
	update_keepnet()

func verify_wear_model() -> void:
	var sample: Dictionary = {0: 100, 1: 50}
	wear_item(sample, 1, 8)
	assert(int(sample[1]) == 42 and int(sample[0]) == 100, "Independent condition")
	wear_item(sample, 1, 100)
	assert(int(sample[1]) == 0, "Wear floor")
	wear_item(sample, 0, -5)
	wear_item(sample, 2, 5)
	assert(int(sample[0]) == 100 and not sample.has(2), "Invalid wear")
	assert(is_equal_approx(condition_factor(50), 0.5), "Strength factor")
	assert(item_repair_cost(40000, 0) == 14000 and item_repair_cost(40000, 50) == 7000, "Original repair price")
	assert(item_repair_cost(40000, 100) == 0 and item_repair_cost(0, 0) == 2000, "Starter minimum")
	assert(item_repair_cost(0, 99) == 100 and item_repair_cost(95000, 99, false) == 400, "Round up per item")
	print("WEAR_MODEL_PASS")

static func lab_xp_threshold(level: int) -> int:
	var bounded: int = clampi(level, 1, LAB_MAX_LEVEL)
	return 50 * (bounded - 1) * bounded

static func lab_level(xp: int) -> int:
	var level: int = 1
	while level < LAB_MAX_LEVEL and xp >= lab_xp_threshold(level + 1):
		level += 1
	return level

static func tackle_required_level(key: String, index: int) -> int:
	var levels: Array[int] = FLOAT_UNLOCK_LEVELS if key == "float" else TACKLE_UNLOCK_LEVELS
	return levels[index] if index >= 0 and index < levels.size() else 101

static func tackle_unlocked(index: int, xp: int, key: String = "rod") -> bool:
	return TACKLE_KEYS.has(key) and lab_level(xp) >= tackle_required_level(key, index)

func refresh_tackle_unlocks() -> void:
	refresh_location_unlocks()
	for key in TACKLE_KEYS:
		var picker: OptionButton = tackle_pickers[key]
		for i in range(picker.item_count):
			var owned: bool = owned_tackle[key].has(i)
			var entry: Array = catalog.data.gear[key][i]
			var status: String = " · %d%%" % int(tackle_condition[key].get(i, 0)) if owned else " · Не придбано"
			picker.set_item_text(i, "%s · рів. %d%s" % [str(entry[0]), tackle_required_level(key, i), status])
			picker.set_item_disabled(i, not tackle_unlocked(i, lab_xp, key) or not owned)
	refresh_equipment_tiles()

# Pure purchase transaction: no dependency on camera, scene or UI.
# Wallet is stored in integer cents. Returns -1 on rejection without mutation.
static func purchase_tackle(owned: Dictionary, key: String, index: int, xp: int, balance: int, price: int) -> int:
	if not TACKLE_KEYS.has(key) or not owned.has(key) or not tackle_unlocked(index, xp, key):
		return -1
	if price < 0 or balance < price or owned[key].has(index):
		return -1
	owned[key].append(index)
	return balance - price

func gear_price_cents(key: String, index: int) -> int:
	return roundi(float(catalog.data.gear[key][index][1]) * 100.0)

# Resale uses half the original base price, rounded down to whole hryvnias.
# Starter and equipped tackle are never eligible. No scene dependencies.
static func resale_value_cents(price: int) -> int:
	return maxi(0, floori(float(price) / 200.0) * 100)

static func resale_eligible(owned: Dictionary, equipped: Dictionary, key: String, index: int) -> bool:
	return TACKLE_KEYS.has(key) and index > 0 and index < (FLOAT_UNLOCK_LEVELS.size() if key == "float" else TACKLE_UNLOCK_LEVELS.size()) and owned.has(key) and equipped.has(key) and owned[key].has(index) and int(equipped[key]) != index

static func sell_tackle(owned: Dictionary, equipped: Dictionary, key: String, index: int, price: int) -> int:
	if not resale_eligible(owned, equipped, key, index) or price <= 0:
		return -1
	var value: int = resale_value_cents(price)
	if value <= 0:
		return -1
	owned[key].erase(index)
	return value

func verify_resale_model() -> void:
	var sample: Dictionary = {"rod": [0, 1, 2]}
	var equipped: Dictionary = {"rod": 2}
	assert(resale_value_cents(45000) == 22500, "Half price")
	assert(resale_value_cents(10100) == 5000, "Whole hryvnia rounding")
	assert(sell_tackle(sample, equipped, "rod", 0, 10000) == -1, "Starter protected")
	assert(sell_tackle(sample, equipped, "rod", 2, 10000) == -1, "Equipped protected")
	assert(sell_tackle(sample, equipped, "rod", 3, 10000) == -1, "Unowned protected")
	assert(sell_tackle(sample, equipped, "rod", 1, -1) == -1, "Invalid price")
	assert(sample["rod"].size() == 3, "Rejected sale mutated inventory")
	assert(sell_tackle(sample, equipped, "rod", 1, 45000) == 22500, "Valid resale")
	assert(not sample["rod"].has(1), "Sold gear removed")
	assert(sell_tackle(sample, equipped, "rod", 1, 45000) == -1, "Duplicate sale")
	assert(purchase_tackle(sample, "rod", 1, lab_xp_threshold(5), 45000, 45000) == 0, "Repurchase")
	assert(sample["rod"].has(1), "Repurchase ownership")
	print("RESALE_MODEL_PASS")

func setup_resale() -> void:
	resale_dialog = MenuPage.new()
	resale_dialog.title = "Продати спорядження"
	resale_dialog.ok_button_text = "Закрити"
	add_child(resale_dialog)
	var column := VBoxContainer.new()
	resale_dialog.add_child(column)
	resale_balance = Label.new()
	column.add_child(resale_balance)
	resale_list = MenuCards.new()
	configure_menu_icon_list(resale_list)
	resale_list.custom_minimum_size = Vector2(300, 200)
	column.add_child(resale_list)
	resale_sell_button = Button.new()
	resale_sell_button.text = "Продати вибране"
	resale_sell_button.disabled = true
	column.add_child(resale_sell_button)
	resale_list.item_selected.connect(func(_index: int): refresh_resale_button())
	resale_list.selection_cleared.connect(refresh_resale_button)
	resale_sell_button.pressed.connect(sell_selected_tackle)

func refresh_resale() -> void:
	resale_balance.text = "Баланс: %.2f грн · Продаж за півціни" % (float(lab_money_cents) / 100.0)
	resale_items.clear()
	resale_list.clear()
	var labels: Dictionary = {"rod": "Вудочка", "reel": "Котушка", "line": "Волосінь", "hook": "Гачок", "float": "Поплавець"}
	for key in TACKLE_KEYS:
		for i in range(catalog.data.gear[key].size()):
			if not resale_eligible(owned_tackle, tackle_selection, key, i):
				continue
			var entry: Array = catalog.data.gear[key][i]
			resale_items.append({"key": key, "index": i})
			resale_list.add_item("%s: %s · %.2f грн" % [labels[key], str(entry[0]), float(resale_value_cents(gear_price_cents(key, i))) / 100.0], menu_icon("g"+key+"-"+str(i)))
	if resale_items.is_empty():
		resale_list.add_item("Немає спорядження для продажу", null, false)
	refresh_resale_button()

func refresh_resale_button() -> void:
	resale_sell_button.disabled = true
	resale_sell_button.text = "Продати вибране"
	var selected: PackedInt32Array = resale_list.get_selected_items()
	if selected.is_empty() or selected[0] >= resale_items.size():
		return
	var row: Dictionary = resale_items[selected[0]]
	var key: String = str(row["key"])
	var index: int = int(row["index"])
	resale_sell_button.disabled = cast_state != CastState.IDLE or not resale_eligible(owned_tackle, tackle_selection, key, index)
	resale_sell_button.text = "Продати · +%.2f грн" % (float(resale_value_cents(gear_price_cents(key, index))) / 100.0)

func sell_selected_tackle() -> void:
	if cast_state != CastState.IDLE:
		return
	var selected: PackedInt32Array = resale_list.get_selected_items()
	if selected.is_empty() or selected[0] >= resale_items.size():
		return
	var row: Dictionary = resale_items[selected[0]]
	var key: String = str(row["key"])
	var index: int = int(row["index"])
	var value: int = sell_tackle(owned_tackle, tackle_selection, key, index, gear_price_cents(key, index))
	if value < 0:
		return
	tackle_condition[key].erase(index)
	lab_money_cents += value
	unlock_ready_achievements()
	refresh_resale()
	refresh_tackle_unlocks()
	update_tackle_summary()
	update_keepnet()

func verify_shop_model() -> void:
	assert(SHOP_CATEGORY_KEYS.size() == 13, "Separate product categories")
	assert(shop_group_categories(0) == [0,1,2,3,4,9,10] and shop_group_categories(1) == [5,1,2,6] and shop_group_categories(2) == [7,8,1,2,3,9,10] and shop_group_categories(3) == [11,12], "Stable 0.42.7 shop group routing")
	for i in range(SHOP_CATEGORY_KEYS.size()):
		for j in range(SHOP_CATEGORY_KEYS.size()):
			assert(shop_category_matches(i, SHOP_CATEGORY_KEYS[j]) == (i == j), "Exclusive shop category")
	assert(not shop_category_matches(-1, "rod") and not shop_category_matches(99, "rod"), "Invalid shop category")
	for key in TACKLE_KEYS:
		assert(gear_price_cents(key, 0) == 0, "Free starter gear")
		for i in range(1, catalog.data.gear[key].size()):
			assert(gear_price_cents(key, i) >= 0 if key == "float" else gear_price_cents(key, i) > 0, "Invalid catalog price")
	var sample: Dictionary = {"rod": [0], "line": [0]}
	var xp: int = lab_xp_threshold(5)
	assert(purchase_tackle(sample, "rod", 2, 0, 50000, 45000) == -1, "Locked purchase")
	assert(purchase_tackle(sample, "rod", 1, xp, 44999, 45000) == -1, "Insufficient funds")
	assert(sample["rod"].size() == 1, "Rejected purchase mutated inventory")
	assert(purchase_tackle(sample, "rod", 1, xp, 45000, 45000) == 0, "Exact balance purchase")
	assert(sample["rod"].has(1), "Ownership missing")
	assert(purchase_tackle(sample, "rod", 1, xp, 50000, 45000) == -1, "Duplicate purchase")
	assert(purchase_tackle(sample, "line", 1, xp, 50000, -1) == -1, "Negative price")
	assert(purchase_tackle(sample, "line", 6, xp, 50000, 0) == -1, "Invalid index")
	var float_stock: Dictionary = {"float": [0]}
	assert(not tackle_unlocked(5, 0, "float") and tackle_unlocked(6, 0, "float"), "Original seventh float unlock")
	assert(purchase_tackle(float_stock, "float", 6, 0, 5000, 5000) == 0, "Seventh float purchase")
	assert(sell_tackle(float_stock, {"float": 0}, "float", 6, 5000) == 2500, "Seventh float resale")
	print("SHOP_MODEL_PASS")

# Inventory transactions are independent of scene geometry.
static func consume_bait(stock: Dictionary, name: String) -> bool:
	var count: int = int(stock.get(name, 0))
	if count <= 0:
		return false
	stock[name] = count - 1
	return true

# Original 0.42.7 buyBait/dig: bait packs of ten, free worms in batches of five.
const WORM_BAIT: String = "Хробак"
const WORM_LIMIT: int = 50
const BAIT_PACK_SIZE: int = 10

static func purchase_bait(stock: Dictionary, name: String, balance: int, price: int) -> int:
	if name == WORM_BAIT or not stock.has(name) or price <= 0 or balance < price or int(stock[name]) > 9999 - BAIT_PACK_SIZE:
		return -1
	stock[name] = int(stock[name]) + BAIT_PACK_SIZE
	return balance - price

static func dig_worms(stock: Dictionary, stats: Dictionary) -> int:
	var count: int = clampi(int(stock.get(WORM_BAIT, 0)), 0, WORM_LIMIT)
	var added: int = mini(5, WORM_LIMIT - count)
	stock[WORM_BAIT] = count + added
	if added > 0:
		stat_add(stats, "worms", added)
	return added

func dig_at_water() -> void:
	if home_open or permit_clock_paused() or cast_state != CastState.IDLE:
		return
	var added: int = dig_worms(bait_stock, player_stats)
	var count: int = int(bait_stock[WORM_BAIT])
	if added > 0:
		cast_button.text = "Накопано хробаків: +%d шт. · у запасі %d / 50" % [added, count]
	else:
		cast_button.text = "Запас хробаків: %d / 50 шт. · інвентар повний" % count
	unlock_ready_achievements()
	refresh_bait_picker()
	refresh_original_fishing_hud()
	save_native_progress()

func bait_price_cents(index: int) -> int:
	return roundi(float(catalog.data.baits[index][1]) * 100.0)

func bait_pack_price_cents(index: int) -> int:
	# The original discounts the total pack, then rounds once.
	return discounted_price(bait_price_cents(index) * BAIT_PACK_SIZE)

func refresh_bait_picker() -> void:
	for i in range(bait_picker.item_count):
		var name: String = str(catalog.data.baits[i][0])
		bait_picker.set_item_text(i, "%s · %d шт." % [name, int(bait_stock.get(name, 0))])

func verify_bait_stock_model() -> void:
	var prices: Array[int] = [200, 300, 100, 200, 400, 1200, 1000, 700, 800]
	assert(catalog.data.baits.size() == prices.size(), "Bait price count")
	for i in range(prices.size()):
		assert(bait_price_cents(i) == prices[i], "Original bait price")
	var sample: Dictionary = {"test": 1}
	assert(consume_bait(sample, "test") and int(sample["test"]) == 0, "Consume one")
	assert(not consume_bait(sample, "test"), "Empty stock")
	assert(not consume_bait(sample, "unknown"), "Unknown bait")
	assert(purchase_bait(sample, "test", 199, 200) == -1 and int(sample["test"]) == 0, "Insufficient funds")
	assert(purchase_bait(sample, "test", 200, 200) == 0 and int(sample["test"]) == 10, "Original pack purchase")
	assert(purchase_bait(sample, "unknown", 200, 200) == -1, "Unknown purchase")
	assert(purchase_bait(sample, "test", 200, -1) == -1, "Negative price")
	assert(purchase_bait({"test": 9999}, "test", 200, 200) == -1, "Stock cap")
	assert(purchase_bait({"test": 9990}, "test", 200, 200) == -1, "No partial packs")
	var worms: Dictionary = {WORM_BAIT: 0}
	var counters: Dictionary = {}
	assert(purchase_bait(worms, WORM_BAIT, 5000, 2000) == -1 and worms[WORM_BAIT] == 0, "Worms are not sold")
	assert(dig_worms(worms, counters) == 5 and counters["worms"] == 5, "Free five worms")
	worms[WORM_BAIT] = 47
	assert(dig_worms(worms, counters) == 3 and worms[WORM_BAIT] == 50, "Partial dig at cap")
	assert(dig_worms(worms, counters) == 0 and counters["worms"] == 8, "Full inventory does not award progress")
	worms[WORM_BAIT] = 60
	assert(dig_worms(worms, counters) == 0 and worms[WORM_BAIT] == 50, "Legacy worm cap on digging")
	assert(shop_price_at_level(300 * BAIT_PACK_SIZE, lab_xp_threshold(100)) == 2700, "Round discount on whole pack")
	print("BAIT_STOCK_PASS")
	print("ORIGINAL_WORM_DIG_PASS")

func setup_shop() -> void:
	shop_dialog = MenuPage.new()
	shop_dialog.title = "Магазин"
	add_child(shop_dialog)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	shop_dialog.add_child(column)
	shop_balance = FreshUI.label("", 15, Color("#f4d76b"))
	shop_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	shop_balance.add_theme_font_override("font", home_bold_font())
	column.add_child(shop_balance)
	var group_heading := FreshUI.label("Спосіб ловлі", 12, Color("#f4dfb1"))
	group_heading.add_theme_font_override("font", home_bold_font())
	column.add_child(group_heading)
	fresh_shop_tab_bar = HBoxContainer.new()
	fresh_shop_tab_bar.add_theme_constant_override("separation", 4)
	column.add_child(fresh_shop_tab_bar)
	for i in range(4):
		var tab := FreshUI.button(["Вудочка", "Спінінг", "Фідер", "Загальне"][i], false, 44)
		tab.toggle_mode = true
		tab.custom_minimum_size.x = 48
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.autowrap_mode = TextServer.AUTOWRAP_OFF
		tab.add_theme_font_size_override("font_size", 12)
		tab.add_theme_font_override("font", home_bold_font())
		var active_style := FreshUI.surface(Color("#386b3b"), Color("#e0c780"), 9, 6, 0.75)
		active_style.set_border_width_all(2)
		tab.add_theme_stylebox_override("pressed", active_style)
		fresh_shop_tab_bar.add_child(tab)
		fresh_shop_tabs.append(tab)
		tab.pressed.connect(select_shop_group.bind(i))
	column.add_child(menu_section_rule())
	var category_heading := FreshUI.label("Категорії товарів", 12, Color("#f4dfb1"))
	category_heading.add_theme_font_override("font", home_bold_font())
	column.add_child(category_heading)
	fresh_shop_subtabs = GridContainer.new()
	fresh_shop_subtabs.columns = 3
	fresh_shop_subtabs.add_theme_constant_override("h_separation", 4)
	fresh_shop_subtabs.add_theme_constant_override("v_separation", 4)
	column.add_child(fresh_shop_subtabs)
	column.add_child(menu_section_rule())
	fresh_shop_discount = FreshUI.label("", 11, Color("#f4dfb1"))
	column.add_child(fresh_shop_discount)
	fresh_shop_rows = GridContainer.new()
	fresh_shop_rows.columns = 2
	fresh_shop_rows.add_theme_constant_override("h_separation", 5)
	fresh_shop_rows.add_theme_constant_override("v_separation", 5)
	column.add_child(fresh_shop_rows)
	fresh_shop_special_bar = HBoxContainer.new()
	fresh_shop_special_bar.add_theme_constant_override("separation", 5)
	column.add_child(fresh_shop_special_bar)
	shop_sonar_link = fresh_shop_special("Ехолоти", "Пошук риби", menu_icon("sonar-0"))
	fresh_shop_special_bar.add_child(shop_sonar_link)
	shop_sonar_link.pressed.connect(func():
		shop_dialog.hide()
		refresh_sonar_shop()
		sonar_dialog.popup_centered()
	)
	shop_search_link = fresh_shop_special("Пошукове", "Спорядження", menu_icon("search-0"))
	fresh_shop_special_bar.add_child(shop_search_link)
	shop_search_link.pressed.connect(func():
		shop_dialog.hide()
		refresh_artifact_shop()
		artifact_shop.popup_centered()
	)
	select_shop_group(0)

func menu_section_rule() -> HSeparator:
	var rule := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color("#b49a5688")
	line.thickness = 1
	rule.add_theme_stylebox_override("separator", line)
	rule.add_theme_constant_override("separation", 8)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule

func fresh_shop_special(title: String, subtitle: String, art: Texture2D) -> Button:
	var tile := FreshUI.button("", false, 67)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size.x = 145
	tile.add_theme_stylebox_override("normal", FreshUI.surface(Color("#243123"), Color("#b49a56"), 9, 5))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 5
	row.offset_right = -5
	row.offset_top = 5
	row.offset_bottom = -5
	row.add_child(FreshUI.picture(art, 47, 48))
	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.alignment = BoxContainer.ALIGNMENT_CENTER
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_theme_constant_override("separation", 1)
	row.add_child(text_column)
	var heading := FreshUI.label(title, 13)
	heading.add_theme_font_override("font", home_bold_font())
	text_column.add_child(heading)
	text_column.add_child(FreshUI.label(subtitle, 11, Color("#c7c8b9")))
	tile.tooltip_text = title
	return tile

func add_mobile_filter_tabs(parent: Container, picker: OptionButton, captions: Array) -> void:
	picker.hide()
	var row := HBoxContainer.new()
	parent.add_child(row)
	var buttons: Array[Button] = []
	for i in range(captions.size()):
		var button := shop_tile(str(captions[i]))
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 13)
		row.add_child(button)
		buttons.append(button)
		button.pressed.connect(select_mobile_filter.bind(picker, i, buttons))
	for i in range(buttons.size()):
		buttons[i].set_pressed_no_signal(i == picker.selected)

func select_mobile_filter(picker: OptionButton, index: int, buttons: Array[Button]) -> void:
	picker.select(index)
	for i in range(buttons.size()):
		buttons[i].set_pressed_no_signal(i == index)
	picker.item_selected.emit(index)

func style_illustrated_tile(button: Button, artwork: Texture2D) -> void:
	if artwork == null:
		return
	button.icon = artwork
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 46)
	button.custom_minimum_size.y = 64
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING

func shop_tile(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 48
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return button

func select_shop_group(index: int) -> void:
	if index < 0 or index >= fresh_shop_tabs.size():
		return
	fresh_shop_group = index
	for i in range(fresh_shop_tabs.size()):
		fresh_shop_tabs[i].set_pressed_no_signal(i == index)
	for child in fresh_shop_subtabs.get_children():
		fresh_shop_subtabs.remove_child(child)
		child.queue_free()
	fresh_shop_subtab_buttons.clear()
	var categories: Array[int] = shop_group_categories(index)
	for id in categories:
		var caption: String = SHOP_CATEGORY_LABELS[id]
		if id == 7:
			caption = "Фідери"
		var tab := FreshUI.button(caption, false, 34)
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 11)
		tab.add_theme_stylebox_override("normal", FreshUI.surface(Color("#142119"), Color("#887747"), 8, 5, 0.56))
		tab.add_theme_stylebox_override("pressed", FreshUI.surface(Color("#304a2d"), Color("#d4b85d"), 8, 5, 0.72))
		fresh_shop_subtabs.add_child(tab)
		fresh_shop_subtab_buttons[id] = tab
		tab.pressed.connect(open_shop_category.bind(id))
	fresh_shop_special_bar.visible = index == 3
	allow_menu_drag(fresh_shop_subtabs)
	open_shop_category(categories[0])

func open_shop_category(index: int) -> void:
	if not shop_group_categories(fresh_shop_group).has(index):
		return
	fresh_shop_filter = index
	for id in fresh_shop_subtab_buttons:
		var tab: Button = fresh_shop_subtab_buttons[id]
		tab.set_pressed_no_signal(id == index)
	refresh_shop()
	if is_instance_valid(shop_dialog.body_scroll):
		shop_dialog.body_scroll.set_deferred("scroll_vertical", 0)

static func shop_group_categories(group: int) -> Array[int]:
	match group:
		0: return [0,1,2,3,4,9,10]
		1: return [5,1,2,6]
		2: return [7,8,1,2,3,9,10]
		3: return [11,12]
	return []



func refresh_shop() -> void:
	if not is_instance_valid(fresh_shop_rows):
		return
	shop_balance.text = "%.2f грн" % (float(lab_money_cents) / 100.0)
	fresh_shop_discount.text = "Рівень %d  ·  Знижка %d%%" % [lab_level(lab_xp), discount_percent(lab_xp)]
	fresh_shop_products.clear()
	fresh_shop_actions.clear()
	for child in fresh_shop_rows.get_children():
		fresh_shop_rows.remove_child(child)
		child.queue_free()
	var labels: Dictionary = {"rod": "Вудочка", "reel": "Котушка", "line": "Волосінь", "hook": "Гачок", "float": "Поплавець"}
	for key in TACKLE_KEYS:
		for i in range(catalog.data.gear[key].size()):
			var entry: Array = catalog.data.gear[key][i]
			var price: int = discounted_price(gear_price_cents(key, i))
			var status: String = " · Є" if owned_tackle[key].has(i) else " · Рів. %d" % tackle_required_level(key, i)
			add_fresh_shop_product(key, i, "%s: %s · %.2f грн%s" % [labels[key], str(entry[0]), float(price) / 100.0, status], menu_icon("g"+key+"-"+str(i)))
	for i in range(catalog.data.baits.size()):
		var bait_name: String = str(catalog.data.baits[i][0])
		if bait_name == WORM_BAIT:
			continue
		add_fresh_shop_product("bait", i, "Наживка: %s · %.2f грн/10 шт. · Є %d" % [bait_name, float(bait_pack_price_cents(i)) / 100.0, int(bait_stock[bait_name])], menu_icon("b"+str(i)))
	for key in SPIN_KEYS:
		for i in range(spin_items(key).size()):
			var entry: Array = spin_items(key)[i]
			var label: String = "Спінінг" if key == "spinRod" else "Приманка"
			var status: String = " · Є" if spin_owned[key].has(i) else " · Рів. %d" % spin_required_level(key, i)
			add_fresh_shop_product(key, i, "%s: %s · %.2f грн%s" % [label, str(entry[0]), float(discounted_price(spin_price_cents(key, i))) / 100.0, status], menu_icon(key+"-"+str(i)))
	for key in FEEDER_KEYS:
		for i in range(feeder_items(key).size()):
			var entry: Array = feeder_items(key)[i]
			var label: String = "Фідер" if key == "feederRod" else "Годівниця"
			var status: String = " · Є" if feeder_owned[key].has(i) else " · Рів. %d" % feeder_required_level(key, i)
			add_fresh_shop_product(key, i, "%s: %s · %.2f грн%s" % [label, str(entry[0]), float(discounted_price(feeder_price_cents(key, i))) / 100.0, status], menu_icon(key+"-"+str(i)))
	for i in range(catalog.data.feeds.size()):
		add_fresh_shop_product("feed", i, "Прикормка: %s · %.2f грн/5 порц. · Є %d" % [str(catalog.data.feeds[i]["n"]), float(discounted_price(feed_price_cents(i))) / 100.0, feed_stock[i]], menu_icon("feed-"+str(i)))
	for i in range(PERMIT_NAMES.size()):
		add_fresh_shop_product("permit", i, "Дозвіл: %s · %.2f грн · %s" % [PERMIT_NAMES[i], float(PERMIT_PRICES[i]) / 100.0, permit_status(i)])
	# The starter keepnet is already equipped and never listed for purchase.
	for i in range(keepnet_tier + 1, catalog.data.keepnets.size()):
		var entry: Array = catalog.data.keepnets[i]
		add_fresh_shop_product("keepnet", i, "Садок: %s · %d кг · %.2f грн · Рів. %d" % [str(entry[0]), int(entry[1]), float(discounted_price(keepnet_price_cents(i))) / 100.0, int(catalog.data.keepnetLevels[i])], menu_icon("k"+str(i)))
	for product in fresh_shop_products:
		render_fresh_shop_product(product)
	if fresh_shop_rows.get_child_count() == 0:
		fresh_shop_rows.add_child(FreshUI.label("У цій категорії немає товарів", 14))
	allow_menu_drag(fresh_shop_rows)

func fresh_shop_matches(key: String) -> bool:
	var id: int = SHOP_CATEGORY_KEYS.find(key)
	return id >= 0 and shop_group_categories(fresh_shop_group).has(id) and id == fresh_shop_filter

func add_fresh_shop_product(key: String, index: int, caption: String, texture: Texture2D = null) -> void:
	if fresh_shop_matches(key):
		fresh_shop_products.append({"key":key, "index":index, "caption":caption, "art":texture})

func render_fresh_shop_product(product: Dictionary) -> void:
	var row_data := {"key":str(product["key"]), "index":int(product["index"])}
	var card := FreshUI.panel(Color("#887747"))
	card.add_theme_stylebox_override("panel", FreshUI.surface(Color("#19291f"), Color("#887747"), 9, 6))
	card.custom_minimum_size = Vector2(160, 122)
	fresh_shop_rows.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var art: Texture2D = product["art"] as Texture2D
	var picture := FreshUI.picture(art, 56, 64)
	row.add_child(picture)
	if art == null:
		var glyph := HomeGlyph.new()
		glyph.kind = "book"
		picture.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override("separation", 1)
	row.add_child(details)
	var parts: PackedStringArray = str(product["caption"]).split(" · ")
	var title := FreshUI.label(parts[0], 12)
	title.add_theme_font_override("font", home_bold_font())
	details.add_child(title)
	var price_text: String = ""
	for i in range(1, parts.size()):
		if parts[i].contains("грн"):
			price_text = parts[i]
		else:
			details.add_child(FreshUI.label(parts[i], 10, Color("#bdc4be")))
	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 3)
	content.add_child(bottom)
	var price := FreshUI.label(price_text, 11, Color("#f4d76b"))
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(price)
	var buy := FreshUI.button("Купити", true, 44)
	buy.autowrap_mode = TextServer.AUTOWRAP_OFF
	buy.custom_minimum_size.x = 60
	buy.add_theme_font_size_override("font_size", 11)
	buy.disabled = not can_buy_shop_row(row_data)
	buy.text = shop_action_caption(row_data)
	buy.tooltip_text = buy.text
	bottom.add_child(buy)
	fresh_shop_actions.append(buy)
	buy.pressed.connect(buy_shop_product.bind(row_data))


func shop_action_caption(row: Dictionary) -> String:
	if can_buy_shop_row(row):
		return "Купити"
	var key: String = str(row["key"])
	var index: int = int(row["index"])
	var required: int = 0
	var cost: int = 0
	if TACKLE_KEYS.has(key):
		if owned_tackle[key].has(index):
			return "Уже є"
		required = tackle_required_level(key, index)
		cost = discounted_price(gear_price_cents(key, index))
	elif SPIN_KEYS.has(key):
		if spin_owned[key].has(index):
			return "Уже є"
		required = spin_required_level(key, index)
		cost = discounted_price(spin_price_cents(key, index))
	elif FEEDER_KEYS.has(key):
		if feeder_owned[key].has(index):
			return "Уже є"
		required = feeder_required_level(key, index)
		cost = discounted_price(feeder_price_cents(key, index))
	elif key == "keepnet":
		if index <= keepnet_tier:
			return "Уже є"
		required = int(catalog.data.keepnetLevels[index])
		cost = discounted_price(keepnet_price_cents(index))
	elif key == "permit":
		if has_permit(permit_until, PERMIT_NAMES[index], permit_clock):
			return "Активний"
		cost = PERMIT_PRICES[index]
	elif key == "bait":
		cost = bait_pack_price_cents(index)
	elif key == "feed":
		cost = discounted_price(feed_price_cents(index))
	if lab_level(lab_xp) < required:
		return "Рівень %d" % required
	if lab_money_cents < cost:
		return "Бракує коштів"
	return "Недоступно"

static func shop_category_matches(category: int, key: String) -> bool:
	return category >= 0 and category < SHOP_CATEGORY_KEYS.size() and SHOP_CATEGORY_KEYS[category] == key





func can_buy_shop_row(row: Dictionary) -> bool:
	if row.is_empty():
		return false
	var key: String = str(row["key"])
	var index: int = int(row["index"])
	if key == "permit":
		return not (cast_state != CastState.IDLE or has_permit(permit_until, PERMIT_NAMES[index], permit_clock) or lab_money_cents < PERMIT_PRICES[index])
	elif key == "feed":
		return not (cast_state != CastState.IDLE or lab_money_cents < discounted_price(feed_price_cents(index)) or feed_stock[index] > 9994)
	elif FEEDER_KEYS.has(key):
		return not (cast_state != CastState.IDLE or feeder_owned[key].has(index) or lab_level(lab_xp) < feeder_required_level(key, index) or lab_money_cents < discounted_price(feeder_price_cents(key, index)))
	elif SPIN_KEYS.has(key):
		return not (cast_state != CastState.IDLE or spin_owned[key].has(index) or lab_level(lab_xp) < spin_required_level(key, index) or lab_money_cents < discounted_price(spin_price_cents(key, index)))
	elif key == "keepnet":
		return not (cast_state != CastState.IDLE or not can_upgrade_keepnet(index))
	elif key == "bait":
		var bait_name: String = str(catalog.data.baits[index][0])
		return not (cast_state != CastState.IDLE or bait_name == WORM_BAIT or int(bait_stock[bait_name]) > 9999 - BAIT_PACK_SIZE or lab_money_cents < bait_pack_price_cents(index))
	else:
		return not (cast_state != CastState.IDLE or owned_tackle[key].has(index) or not tackle_unlocked(index, lab_xp, key) or lab_money_cents < discounted_price(gear_price_cents(key, index)))
	return false

func buy_shop_product(row: Dictionary) -> void:
	if cast_state != CastState.IDLE or not can_buy_shop_row(row):
		return
	var key: String = str(row["key"])
	var index: int = int(row["index"])
	var remaining: int
	if key == "permit":
		remaining = purchase_permit(permit_until, index, permit_clock, lab_money_cents)
	elif key == "feed":
		remaining = buy_feed_pack(feed_stock, index, lab_money_cents, discounted_price(feed_price_cents(index)))
	elif FEEDER_KEYS.has(key):
		remaining = purchase_special_tackle(feeder_owned, key, index, feeder_items(key).size(), lab_level(lab_xp), feeder_required_level(key, index), lab_money_cents, discounted_price(feeder_price_cents(key, index)))
		if remaining >= 0:
			feeder_condition[key][index] = 100
			if key == "feederRod":
				player_stats["feeder_purchased"] = 1
	elif SPIN_KEYS.has(key):
		remaining = purchase_special_tackle(spin_owned, key, index, spin_items(key).size(), lab_level(lab_xp), spin_required_level(key, index), lab_money_cents, discounted_price(spin_price_cents(key, index)))
		if remaining >= 0:
			spin_condition[key][index] = 100
			if key == "spinRod":
				player_stats["spin_purchased"] = 1
	elif key == "keepnet":
		if not can_upgrade_keepnet(index):
			return
		remaining = lab_money_cents - discounted_price(keepnet_price_cents(index))
		keepnet_tier = index
	elif key == "bait":
		var bait_name: String = str(catalog.data.baits[index][0])
		remaining = purchase_bait(bait_stock, bait_name, lab_money_cents, bait_pack_price_cents(index))
	else:
		remaining = purchase_tackle(owned_tackle, key, index, lab_xp, lab_money_cents, discounted_price(gear_price_cents(key, index)))
	if remaining < 0:
		return
	if TACKLE_KEYS.has(key):
		tackle_condition[key][index] = 100
	lab_money_cents = remaining
	unlock_ready_achievements()
	refresh_feed_picker()
	refresh_feeder_inventory()
	refresh_spin_inventory()
	refresh_bait_picker()
	refresh_shop()
	refresh_tackle_unlocks()
	update_keepnet()

func verify_level_model() -> void:
	assert(lab_level(0) == 1 and lab_level(-1) == 1, "Starting level")
	for level in range(2, LAB_MAX_LEVEL + 1):
		assert(lab_level(lab_xp_threshold(level) - 1) == level - 1, "Level boundary")
		assert(lab_level(lab_xp_threshold(level)) == level, "Level threshold")
	assert(lab_level(100000000) == LAB_MAX_LEVEL, "Level cap")
	assert(tackle_unlocked(0, 0) and tackle_unlocked(1, 0) and not tackle_unlocked(2, 0), "Starter unlock")
	assert(lab_xp_threshold(5) == 1000 and lab_xp_threshold(50) == 122500 and lab_xp_threshold(100) == 495000, "Original XP thresholds")
	for i in range(2, TACKLE_UNLOCK_LEVELS.size()):
		var threshold: int = lab_xp_threshold(TACKLE_UNLOCK_LEVELS[i])
		assert(not tackle_unlocked(i, threshold - 1) and tackle_unlocked(i, threshold), "Unlock boundary")
	assert(not tackle_unlocked(-1, 0) and not tackle_unlocked(6, 100000000), "Invalid gear")
	print("LEVEL_MODEL_PASS")

static func keepnet_mass(entries: Array[Dictionary]) -> int:
	var grams: int = 0
	for entry in entries:
		grams += int(entry["grams"])
	return grams

static func append_keepnet(entries: Array[Dictionary], fish_entry: Dictionary, grams: int, capacity: int) -> bool:
	if grams <= 0 or keepnet_mass(entries) + grams > capacity:
		return false
	entries.append({"id": int(fish_entry["id"]), "name": str(fish_entry["n"]),
		"grams": grams, "trophy": float(grams) / 1000.0 >= float(fish_entry["trophy"])})
	return true

func keepnet_capacity_g() -> int:
	return roundi(float(catalog.data.keepnets[keepnet_tier][1]) * 1000.0)

func keepnet_price_cents(index: int) -> int:
	return roundi(float(catalog.data.keepnets[index][2]) * 100.0)

static func valid_keepnet_upgrade(current: int, target: int, level: int, required: int, balance: int, price: int) -> bool:
	return target > current and target < 5 and level >= required and price >= 0 and balance >= price

func can_upgrade_keepnet(index: int) -> bool:
	if index <= keepnet_tier or index >= catalog.data.keepnets.size():
		return false
	return valid_keepnet_upgrade(keepnet_tier, index, lab_level(lab_xp), int(catalog.data.keepnetLevels[index]), lab_money_cents, discounted_price(keepnet_price_cents(index)))

func verify_keepnet_upgrades() -> void:
	var capacities: Array[int] = [30, 60, 120, 250, 500]
	var prices: Array[int] = [0, 120000, 450000, 1500000, 4500000]
	assert(catalog.data.keepnets.size() == 5 and catalog.data.keepnetLevels.size() == 5, "Keepnet catalog")
	for i in range(5):
		assert(int(catalog.data.keepnets[i][1]) == capacities[i] and keepnet_price_cents(i) == prices[i], "Original keepnet data")
		if i > 0:
			var required: int = int(catalog.data.keepnetLevels[i])
			assert(valid_keepnet_upgrade(0, i, required, required, prices[i], prices[i]), "Exact purchase")
			assert(not valid_keepnet_upgrade(0, i, required - 1, required, prices[i], prices[i]), "Level gate")
			assert(not valid_keepnet_upgrade(0, i, required, required, prices[i] - 1, prices[i]), "Funds gate")
			assert(not valid_keepnet_upgrade(i, i, required, required, prices[i], prices[i]), "Duplicate gate")
	assert(keepnet_capacity_g() == 30000, "Starter capacity")
	assert(not valid_keepnet_upgrade(0, 5, 100, 1, 10000000, 0), "Invalid tier")
	print("KEEPNET_UPGRADES_PASS")

func verify_keepnet_model() -> void:
	var sample: Dictionary = {"id": 0, "n": "Test", "trophy": 1.5}
	var entries: Array[Dictionary] = []
	assert(append_keepnet(entries, sample, 1000, 2000), "First catch")
	assert(not append_keepnet(entries, sample, 1001, 2000), "Capacity overflow")
	assert(append_keepnet(entries, sample, 1000, 2000), "Exact capacity")
	assert(keepnet_mass(entries) == 2000 and entries.size() == 2, "Keepnet accounting")
	entries.remove_at(0)
	assert(keepnet_mass(entries) == 1000, "Release accounting")
	entries.clear()
	assert(not append_keepnet(entries, sample, 0, 2000), "Invalid weight")
	assert(append_keepnet(entries, sample, 1500, 2000) and bool(entries[0]["trophy"]), "Trophy marker")
	var mixed: Array[Dictionary] = [{"trophy":false}, {"trophy":true}, {"trophy":false}, {"trophy":true}]
	assert(filtered_keepnet_indices(mixed, 0) == [0,1,2,3], "All keepnet indices")
	assert(filtered_keepnet_indices(mixed, 1) == [0,2], "Ordinary keepnet indices")
	assert(filtered_keepnet_indices(mixed, 2) == [1,3], "Trophy keepnet indices")
	print("KEEPNET_MODEL_PASS")

# Original r247 market and trophy prices, using integer cents for the wallet.
# Simulator restrictions, not real fishing regulations.
static func permit_remaining(until: Dictionary, name: String, clock: float) -> float:
	return maxf(0.0, float(until.get(name, 0.0)) - clock)

static func has_permit(until: Dictionary, name: String, clock: float) -> bool:
	return PERMIT_NAMES.has(name) and permit_remaining(until, name, clock) > 0.0

static func purchase_permit(until: Dictionary, index: int, clock: float, balance: int) -> int:
	if index < 0 or index >= PERMIT_NAMES.size():
		return -1
	var name: String = PERMIT_NAMES[index]
	var cost: int = PERMIT_PRICES[index]
	if has_permit(until, name, clock) or balance < cost:
		return -1
	until[name] = clock + PERMIT_DURATION
	return balance - cost

static func can_keep_fish(entry: Dictionary, until: Dictionary = {}, clock: float = 0.0, release_water: bool = false) -> bool:
	if release_water or float(entry.get("price", 0)) <= 0.0:
		return false
	var requirement: Variant = entry.get("permit")
	return requirement == null or requirement == "" or has_permit(until, str(requirement), clock)

func is_release_water(location_id: int) -> bool:
	# Original questWater() uses the stable parent water ID 3.
	return location_id >= 0 and location_id < catalog.data.locations.size() and int(catalog.data.locations[location_id]["water"]) == 3

func can_keep_current_catch(entry: Dictionary) -> bool:
	return can_keep_fish(entry, permit_until, permit_clock, is_release_water(active_location_id))

func permit_clock_paused() -> bool:
	if not is_instance_valid(shop_dialog):
		return true
	return (is_instance_valid(chart_page) and chart_page.visible) or (is_instance_valid(catch_dialog) and catch_dialog.visible) or shop_dialog.visible or tackle_dialog.visible or resale_dialog.visible or keepnet_dialog.visible or encyclopedia_dialog.visible or stats_dialog.visible or (is_instance_valid(profile_avatar_dialog) and profile_avatar_dialog.visible) or (is_instance_valid(profile_name_dialog) and profile_name_dialog.visible) or achievement_dialog.visible or (is_instance_valid(medal_dialog) and medal_dialog.visible) or order_dialog.visible or order_confirm.visible or artifact_shop.visible or artifact_journal.visible or research_dialog.visible or sonar_dialog.visible or settings_dialog.visible or fishing_setup_dialog.visible or home_save_dialog.visible or home_water_dialog.visible or (is_instance_valid(home_journal_dialog) and home_journal_dialog.visible) or import_picker.visible or import_confirm.visible or (is_instance_valid(lab_update_dialog) and lab_update_dialog.visible)

func permit_status(index: int) -> String:
	var name: String = PERMIT_NAMES[index]
	var minutes: int = ceili(permit_remaining(permit_until, name, permit_clock))
	if minutes <= 0:
		return "Поновити" if permit_until.has(name) else "Не придбано"
	return "%d дн. %d год. %d хв." % [floori(float(minutes) / 1440.0), floori(float(minutes % 1440) / 60.0), minutes % 60]

func verify_permit_model() -> void:
	var until: Dictionary = {}
	var catfish: Dictionary = {"permit": "Сом", "price": 180}
	assert(not can_keep_fish(catfish, until), "Permit required")
	assert(purchase_permit(until, 0, 0.0, 99999) == -1 and until.is_empty(), "Funds gate")
	assert(purchase_permit(until, 0, 0.0, 100000) == 0, "Permit purchase")
	assert(can_keep_fish(catfish, until, 4319.0), "Active permit")
	assert(not can_keep_fish(catfish, until, 4320.0), "Expired permit")
	assert(not can_keep_fish(catfish, until, 0.0, true), "Release-only water")
	assert(purchase_permit(until, 0, 100.0, 100000) == -1, "No active renewal")
	assert(purchase_permit(until, 0, 4320.0, 100000) == 0, "Renew expired")
	assert(purchase_permit(until, 1, 0.0, 70000) == 0, "Amur permit")
	assert(purchase_permit(until, 2, 0.0, 100000) == -1, "Invalid plan")
	assert(not can_keep_fish({"permit": "release", "price": 100}, until), "Protected fish")
	assert(sale_value_cents(catfish, 1000, true) == 18000, "Lawful catch sale after expiry")
	assert(sale_value_cents(catfish, 1000) == 0, "Unverified catch sale")
	assert(sale_value_cents({"permit": "release", "price": 100}, 1000, true) == 0, "Protected sale")
	assert(catalog.data.fish[9]["permit"] == PERMIT_NAMES[0] and catalog.data.fish[10]["permit"] == PERMIT_NAMES[1], "Original permit species")
	print("PERMIT_MODEL_PASS")

static func catch_xp(entry: Dictionary, grams: int, previous_grams: int = 0) -> int:
	if grams <= 0:
		return 0
	if entry.get("permit") == "trash":
		return 1
	var weight: float = float(grams) / 1000.0
	var trophy: float = float(entry["trophy"])
	var ratio: float = weight / maxf(0.05, trophy)
	var rarity_bonus: int = 12 if float(entry["avg"]) >= 2.0 else 6 if float(entry["avg"]) >= 1.0 else 0
	var earned: int = clampi(roundi(5.0 + 25.0 * ratio + float(entry["price"]) / 25.0 + 5.0 * (float(entry["pull"]) - 0.4) + rarity_bonus), 5, 100)
	if previous_grams <= 0:
		earned += 50
	if grams > previous_grams:
		earned += 25
	if weight >= trophy:
		earned += clampi(roundi(100.0 * ratio), 100, 500)
	return earned

static func sale_value_cents(entry: Dictionary, grams: int, lawful_at_capture: bool = false) -> int:
	var requirement: Variant = entry.get("permit")
	var eligible: bool = can_keep_fish(entry) or (lawful_at_capture and PERMIT_NAMES.has(str(requirement)))
	if grams <= 0 or not eligible:
		return 0
	return maxi(1, roundi(float(entry["price"]) * float(grams) / 1000.0)) * 100

static func trophy_value_cents(entry: Dictionary, grams: int, lawful_at_capture: bool = false) -> int:
	if sale_value_cents(entry, grams, lawful_at_capture) <= 0:
		return 0
	var weight: float = float(grams) / 1000.0
	var threshold: float = float(entry.get("trophy", 0.0))
	if threshold <= 0.0 or weight < threshold:
		return 0
	return maxi(0, roundi(weight * float(entry["price"]) * (2.0 + minf(4.0, weight / threshold)))) * 100

func keepnet_item_trophy_value(item: Dictionary) -> int:
	var id: int = int(item["id"])
	if id < 0 or id >= catalog.data.fish.size():
		return 0
	return trophy_value_cents(catalog.data.fish[id], int(item["grams"]), bool(item.get("lawful_at_capture", false)))

func keepnet_sale_value() -> int:
	var total: int = 0
	for entry in keepnet:
		if keepnet_item_trophy_value(entry) > 0:
			continue
		var id: int = int(entry["id"])
		if id >= 0 and id < catalog.data.fish.size():
			total += sale_value_cents(catalog.data.fish[id], int(entry["grams"]), bool(entry.get("lawful_at_capture", false)))
	return total

func verify_economy_model() -> void:
	var sample: Dictionary = {"price": 35}
	assert(sale_value_cents(sample, 1000) == 3500, "One kg sale")
	assert(sale_value_cents(sample, 250) == 900, "Original whole hryvnia rounding")
	assert(sale_value_cents(sample, 1) == 100, "Minimum market price")
	var trophy_sample: Dictionary = {"price": 35, "trophy": 2.0}
	assert(trophy_value_cents(trophy_sample, 1999) == 0, "Below trophy threshold")
	assert(trophy_value_cents(trophy_sample, 2000) == 21000, "Original trophy appraisal")
	var appraisal_item: Dictionary = {"id": 0, "grams": 2000, "lawful_at_capture": true}
	var appraisal_entries: Array[Dictionary] = [appraisal_item.duplicate(true)]
	assert(take_landed_sale(appraisal_entries, 0, appraisal_item, trophy_sample, true) == 21000 and appraisal_entries.is_empty(), "Immediate trophy appraisal transaction")
	assert(take_landed_sale(appraisal_entries, 0, appraisal_item, trophy_sample, true) == 0, "No duplicate trophy sale")
	assert(trophy_value_cents(trophy_sample, 10000) == 210000, "Appraisal multiplier cap")
	assert(trophy_value_cents({"price": 35, "trophy": 2.0, "permit": "release"}, 2000, true) == 0, "Protected trophy")
	assert(sale_value_cents(sample, 0) == 0, "Invalid sale")
	assert(sale_value_cents({"price": 100, "permit": "release"}, 1000) == 0, "Protected fish sale")
	assert(sale_value_cents({"price": 100, "permit": "Сом"}, 1000) == 0, "Permit required")
	assert(catch_xp({"permit": "trash"}, 1000) == 1, "Trash XP")
	var xp_sample: Dictionary = {"price": 35, "avg": 1.0, "trophy": 2.0, "pull": 0.4}
	assert(catch_xp(xp_sample, 1000, 0) == 100, "New species and record XP")
	assert(catch_xp(xp_sample, 1000, 1000) == 25, "Repeated catch XP")
	assert(catch_xp(xp_sample, 2000, 1000) == 162, "Trophy and record XP")
	assert(catch_xp(xp_sample, 0) == 0, "Invalid catch XP")
	for entry in catalog.data.fish:
		assert(float(entry["price"]) >= 0.0, "Negative catalog price")
		if entry.get("permit") != null and entry.get("permit") != "":
			assert(not can_keep_fish(entry), "Restricted fish")
	print("ECONOMY_MODEL_PASS")

func sell_all_fish() -> void:
	if cast_state != CastState.IDLE or keepnet.is_empty():
		return
	var value: int = keepnet_sale_value()
	if value <= 0:
		return
	var remaining: Array[Dictionary] = []
	var sold: int = 0
	for item in keepnet:
		var id: int = int(item["id"])
		if keepnet_item_trophy_value(item) > 0 or id < 0 or id >= catalog.data.fish.size():
			remaining.append(item)
		elif sale_value_cents(catalog.data.fish[id], int(item["grams"]), bool(item.get("lawful_at_capture", false))) > 0:
			sold += 1
		else:
			remaining.append(item)
	keepnet = remaining
	lab_money_cents += value
	stat_add(player_stats, "sold", sold)
	stat_add(player_stats, "fish_income_cents", value)
	unlock_ready_achievements()
	update_keepnet()
	cast_button.text = "Улов продано · +%.2f грн" % (float(value) / 100.0)

func refresh_trophy_sale_button() -> void:
	trophy_sale_button.disabled = true
	trophy_sale_button.text = "Продати вибраний трофей"
	var index: int = selected_keepnet_index()
	if index < 0:
		return
	var value: int = keepnet_item_trophy_value(keepnet[index])
	if value > 0 and cast_state == CastState.IDLE:
		trophy_sale_button.disabled = false
		trophy_sale_button.text = "Оцінка трофея · %.0f грн" % (float(value) / 100.0)

func sell_selected_trophy() -> void:
	if cast_state != CastState.IDLE:
		return
	var index: int = selected_keepnet_index()
	if index < 0:
		return
	var value: int = keepnet_item_trophy_value(keepnet[index])
	if value <= 0:
		return
	keepnet.remove_at(index)
	lab_money_cents += value
	stat_add(player_stats, "sold")
	stat_add(player_stats, "fish_income_cents", value)
	unlock_ready_achievements()
	update_keepnet()

func store_catch(fish_entry: Dictionary, weight: float) -> bool:
	if not can_keep_current_catch(fish_entry):
		return false
	var stored: bool = append_keepnet(keepnet, fish_entry, maxi(1, roundi(weight * 1000.0)), keepnet_capacity_g())
	if stored:
		keepnet.back()["lawful_at_capture"] = true
		keepnet.back()["location"] = active_location_id
	update_keepnet()
	return stored

# Record successful landings once, regardless of keep/release outcome.
static func record_catch(records: Dictionary, entry: Dictionary, grams: int) -> bool:
	var id: int = int(entry.get("id", -1))
	if id < 0 or grams <= 0 or entry.get("permit") == "trash":
		return false
	var item: Dictionary = records.get(id, {"count": 0, "max_grams": 0, "total_grams": 0, "trophies": 0})
	var best: bool = grams > int(item["max_grams"])
	item["count"] = int(item["count"]) + 1
	item["max_grams"] = maxi(grams, int(item["max_grams"]))
	item["total_grams"] = int(item["total_grams"]) + grams
	if grams >= roundi(float(entry["trophy"]) * 1000.0):
		item["trophies"] = int(item["trophies"]) + 1
	records[id] = item
	return best

func verify_landed_choice() -> void:
	var entries: Array[Dictionary] = [{"id": 1, "grams": 200}, {"id": 2, "grams": 400}]
	var expected: Dictionary = entries[1].duplicate(true)
	assert(take_landed_choice(entries, 0, expected).is_empty(), "Cannot release another fish")
	assert(take_landed_choice(entries, 1, expected) == expected, "Release exact landed catch")
	assert(entries.size() == 1 and int(entries[0]["id"]) == 1, "Earlier catch preserved")
	assert(take_landed_choice(entries, 1, expected).is_empty(), "No duplicate release")
	var sale_entries: Array[Dictionary] = [{"id": 1, "grams": 200}, {"id": 2, "grams": 400}]
	var sale_item: Dictionary = sale_entries[1].duplicate(true)
	assert(take_landed_sale(sale_entries, 0, sale_item, {"price": 35}) == 0, "No sale of earlier fish")
	assert(take_landed_sale(sale_entries, 1, sale_item, {"price": 35, "permit": "release"}) == 0, "No protected sale")
	assert(take_landed_sale(sale_entries, 1, sale_item, {"price": 35}) == 1400, "Direct sale at market price")
	assert(sale_entries.size() == 1 and int(sale_entries[0]["id"]) == 1, "Other fish preserved")
	assert(take_landed_sale(sale_entries, 1, sale_item, {"price": 35}) == 0, "No duplicate sale")
	# Reproduce the IDLE transition: the active catch is cleared before display.
	var active_entry: Dictionary = {"id": 2, "permit": "release"}
	var landed_entry: Dictionary = active_entry.duplicate(true)
	active_entry = {}
	assert(landed_picture_key(landed_entry, {}, 103) == "f2", "Landed species survives IDLE reset")
	assert(landed_picture_key(active_entry, {"id": 2}, 103) == "f2", "Stored catch supplies missing picture ID")
	assert(landed_picture_key({}, {}, 103).is_empty(), "Missing catch metadata cannot break result dialog")
	assert(landed_picture_key({"id": 103}, {}, 103).is_empty(), "Out-of-range catch ID has no image")
	print("LANDED_CHOICE_PASS")

func verify_catch_records() -> void:
	var records: Dictionary = {}
	var sample: Dictionary = {"id": 9, "trophy": 2.0, "permit": "Сом"}
	assert(record_catch(records, sample, 1000), "First record")
	assert(not record_catch(records, sample, 900), "Smaller fish")
	assert(record_catch(records, sample, 2000), "New trophy record")
	assert(not record_catch(records, sample, 2000), "Equal record")
	assert(int(records[9]["count"]) == 4 and int(records[9]["total_grams"]) == 5900, "Catch accounting")
	assert(int(records[9]["max_grams"]) == 2000 and int(records[9]["trophies"]) == 2, "Record and trophies")
	assert(not record_catch(records, {"id": 21, "permit": "trash"}, 1000), "Trash excluded")
	assert(not record_catch(records, sample, 0), "Invalid weight")
	assert(not records.has(21) and int(records[9]["count"]) == 4, "Rejected records")
	assert(catalog.data.fish.size() == 103, "Original encyclopedia catalog")
	print("CATCH_RECORDS_PASS")

static func stat_add(stats: Dictionary, key: String, amount: int = 1) -> void:
	if amount > 0:
		stats[key] = int(stats.get(key, 0)) + amount

func current_method_key() -> String:
	if spin_mode:
		return "spin"
	return "feeder" if feeder_mode else "float"

static func catch_totals(records: Dictionary) -> Dictionary:
	var total: Dictionary = {"count": 0, "grams": 0, "trophies": 0, "best_grams": 0, "best_id": -1}
	for id in records:
		var item: Dictionary = records[id]
		total["count"] += int(item["count"])
		total["grams"] += int(item["total_grams"])
		total["trophies"] += int(item["trophies"])
		if int(item["max_grams"]) > int(total["best_grams"]):
			total["best_grams"] = int(item["max_grams"])
			total["best_id"] = int(id)
	return total

func player_stats_text() -> String:
	var totals: Dictionary = lifetime_catch_totals()
	var best: String = "—"
	var best_id: int = int(totals["best_id"])
	if best_id >= 0 and best_id < catalog.data.fish.size():
		best = "%s · %.3f кг" % [str(catalog.data.fish[best_id]["n"]), float(totals["best_grams"]) / 1000.0]
	var output: PackedStringArray = PackedStringArray([
		"Рівень %d · XP %d" % [lab_level(lab_xp), lab_xp],
		"Баланс: %.2f грн" % (float(lab_money_cents) / 100.0),
		"Закидань: %d · Спіймано: %d" % [int(player_stats.get("casts", 0)), int(totals["count"])],
		"Загальна вага: %.3f кг · Видів: %d" % [float(totals["grams"]) / 1000.0, catch_records.size()],
		"Трофеїв: %d · Рекорд: %s" % [int(totals["trophies"]), best],
		"Відпущено: %d · Продано: %d" % [int(player_stats.get("released", 0)), int(player_stats.get("sold", 0))],
		"Обривів: %d · Сміття: %d" % [int(player_stats.get("breaks", 0)), int(player_stats.get("trash", 0))],
		"Виручка за рибу: %.2f грн" % (float(player_stats.get("fish_income_cents", 0)) / 100.0)
	])
	var labels: Dictionary = {"float": "Вудочка", "spin": "Спінінг", "feeder": "Фідер"}
	for key in ["float", "spin", "feeder"]:
		output.append("%s: %d риб / %d закидань" % [labels[key], int(player_stats.get("caught_" + key, 0)), int(player_stats.get("casts_" + key, 0))])
	return "\n".join(output)

func verify_player_stats() -> void:
	var stats: Dictionary = {}
	stat_add(stats, "casts")
	stat_add(stats, "casts")
	stat_add(stats, "casts", -1)
	stat_add(stats, "fish_income_cents", 3500)
	assert(int(stats["casts"]) == 2 and int(stats["fish_income_cents"]) == 3500, "Stat increments")
	var records: Dictionary = {}
	var empty: Dictionary = catch_totals(records)
	assert(int(empty["count"]) == 0 and int(empty["best_id"]) == -1, "Empty statistics")
	record_catch(records, {"id": 0, "trophy": 2.0}, 1000)
	record_catch(records, {"id": 0, "trophy": 2.0}, 2200)
	record_catch(records, {"id": 9, "trophy": 3.0}, 3500)
	var totals: Dictionary = catch_totals(records)
	assert(int(totals["count"]) == 3 and int(totals["grams"]) == 6700, "Aggregate catches")
	assert(int(totals["trophies"]) == 2 and int(totals["best_id"]) == 9 and int(totals["best_grams"]) == 3500, "Aggregate records")
	print("PLAYER_STATS_PASS")

func track_release(entry: Dictionary, grams: int, location: int, fresh_catch: bool = false) -> String:
	stat_add(player_stats, "released")
	if grams >= roundi(float(entry["trophy"]) * 1000.0):
		stat_add(player_stats, "released_trophies")
	if entry.get("permit") == "release":
		stat_add(player_stats, "protected_released")
	if location >= 0 and location < catalog.data.locations.size() and is_release_water(location):
		stat_add(player_stats, "prut_released")
	# Only newly landed, automatically released fish earn research rewards.
	# Releasing stored fish later cannot generate another reward.
	return grant_research_release(entry, grams, location) if fresh_catch else ""

# Negative progress means the original mechanic is not connected yet.
func achievement_progress(id: int, totals: Dictionary) -> float:
	match id:
		13:
			# Free LAB starter pairs are still present; actual purchase is tracked separately.
			return float(int(player_stats.get("spin_purchased", 0) > 0) + int(player_stats.get("feeder_purchased", 0) > 0))
		18, 19, 20, 21, 22:
			var n: int = 0
			for fish_id in catalog.data.achievementFishIds:
				var entry: Dictionary = catalog.data.fish[int(fish_id)]
				if catch_records.has(int(fish_id)) and fish_matches_water(entry, id - 18):
					n += 1
			return float(n)
		23, 35:
			return float(player_stats.get("precision", 0))
		24:
			return float(player_stats.get("low_line", 0))
		25, 36:
			return float(player_stats.get("best_streak", 0))
		38:
			return float(unique_stat_count(player_stats, "bait_", catalog.data.baits.size()))
		42:
			return float(unique_stat_count(player_stats, "visited_", 20))
		53:
			return float(unique_stat_count(player_stats, "water_", 5))
		54:
			return float(unique_stat_count(player_stats, "spot_", 20))
		60:
			return float(player_stats.get("best_trash_streak", 0))
		66:
			return float(bait_stock.get("Хробак", 0))
		69:
			return float(player_stats.get("lost", 0))
		70, 71, 73, 74:
			var names: Dictionary = {70: "Сом", 71: "Щука", 73: "Короп", 74: "Товстолобик"}
			var best: int = 0
			for entry in catalog.data.fish:
				if str(entry["n"]) == names[id]:
					best = maxi(best, int(catch_records.get(int(entry["id"]), {}).get("max_grams", 0)))
			return float(best) / 1000.0
		87:
			return float(sonar_owned.size())
		88, 89, 90:
			return float(artifact_state["found"].size())
		91, 92:
			return float(artifact_state["collections"].size())
		93, 94:
			var n: int = 0
			for item in artifact_data["artifacts"]:
				if bool(item["metal"]) == (id == 93) and artifact_state["found"].has(int(item["id"])):
					n += 1
			return float(n)
		95:
			return float(artifact_state["chapter"])
		96:
			return float(int(lab_level(lab_xp) == 100) + int(achievement_progress(17, totals) >= float(catalog.data.achievements[17][2])) + int(artifact_state["found"].size() == 30))
		98:
			return float(player_stats.get("trash_22", 0))
		99:
			return float(int(unique_stat_count(player_stats, "water_", 5) == 5) + int(int(player_stats.get("worms", 0)) >= 100) + int(int(player_stats.get("released", 0)) >= 10))
		0, 1, 2, 3, 77, 78:
			return float(totals["count"])
		4, 5, 16:
			return float(catch_records.size())
		6, 7, 37:
			return float(totals["trophies"])
		8, 9, 75, 76:
			return float(totals["grams"]) / 1000.0
		10, 83:
			return float(int(player_stats.get("legacy_income_cents", 0)) + int(player_stats.get("fish_income_cents", 0)) + int(player_stats.get("order_income_cents", 0)) + int(player_stats.get("artifact_income_cents", 0)) + int(player_stats.get("research_income_cents", 0))) / 100.0
		11, 12, 84:
			return float(player_stats.get("orders_completed", 0))
		85:
			return float(order_counts.size())
		14, 15:
			return float(lab_level(lab_xp))
		17:
			var found: int = 0
			for fish_id in catalog.data.achievementFishIds:
				if catch_records.has(int(fish_id)):
					found += 1
			return float(found)
		26:
			return float(player_stats.get("starter_trophy", 0))
		27:
			return float(mini(int(player_stats.get("caught_float", 0)), mini(int(player_stats.get("caught_spin", 0)), int(player_stats.get("caught_feeder", 0)))))
		28, 29:
			return float(player_stats.get("caught_float", 0))
		30, 31:
			return float(player_stats.get("caught_spin", 0))
		32, 33:
			return float(player_stats.get("caught_feeder", 0))
		34:
			return float(int(int(player_stats.get("trophy_float", 0)) > 0) + int(int(player_stats.get("trophy_spin", 0)) > 0) + int(int(player_stats.get("trophy_feeder", 0)) > 0))
		44, 45:
			return float(player_stats.get("released", 0))
		46:
			return float(player_stats.get("released_trophies", 0))
		47:
			return float(player_stats.get("prut_released", 0))
		55:
			return float(player_stats.get("protected_released", 0))
		58:
			return float(player_stats.get("breaks", 0))
		59:
			return float(player_stats.get("trash", 0))
		61:
			return float(player_stats.get("tiny", 0))
		62, 81, 82:
			return float(lab_money_cents) / 100.0
		63:
			return float(player_stats.get("trash_21", 0))
		64:
			return float(player_stats.get("trash_23", 0))
		65:
			return float(player_stats.get("paid_repairs", 0))
		67, 68:
			return float(player_stats.get("feed", 0))
		72:
			return float(totals["best_grams"]) / 1000.0
		79, 80:
			var found: int = 0
			for fish_id in catalog.data.achievementFishIds:
				if catch_records.has(int(fish_id)) and int(catalog.data.fish[int(fish_id)]["rarity"]) >= (4 if id == 79 else 5):
					found += 1
			return float(found)
		86:
			return float(keepnet_tier)
	return -1.0

func unlock_ready_achievements() -> void:
	var totals: Dictionary = lifetime_catch_totals()
	for id in range(catalog.data.achievements.size()):
		if not achievement_unlocked.has(id) and achievement_progress(id, totals) >= float(catalog.data.achievements[id][2]):
			achievement_unlocked[id] = true

static func claim_achievement_once(claimed: Dictionary, unlocked: Dictionary, id: int, entry: Array) -> Dictionary:
	if id < 0 or entry.size() < 5 or claimed.has(id) or not unlocked.has(id):
		return {}
	claimed[id] = true
	return {"xp": int(entry[3]), "cents": roundi(float(entry[4]) * 100.0)}

func verify_achievement_model() -> void:
	assert(catalog.data.achievements.size() >= 100, "Original achievement catalog")
	var first: Array = catalog.data.achievements[0]
	assert(str(first[0]) == "Перша риба" and int(first[2]) == 1, "Original first achievement")
	var claimed: Dictionary = {}
	var unlocked: Dictionary = {0: true}
	assert(claim_achievement_once(claimed, unlocked, 1, first).is_empty(), "Locked claim")
	var reward: Dictionary = claim_achievement_once(claimed, unlocked, 0, first)
	assert(int(reward["xp"]) == 40 and int(reward["cents"]) == 2000, "Original rewards")
	assert(claim_achievement_once(claimed, unlocked, 0, first).is_empty(), "Duplicate claim")
	assert(achievement_progress(56, catch_totals({})) < 0, "Unported mechanics disabled")
	assert(achievement_progress(0, catch_totals({})) == 0, "Empty progress")
	var counters: Dictionary = {}
	track_streak(counters, false)
	track_streak(counters, false)
	track_lost_fish(counters)
	assert(counters["streak"] == 0 and counters["best_streak"] == 2 and counters["lost"] == 1, "Fishing streak reset")
	track_streak(counters, true)
	track_streak(counters, true)
	track_streak(counters, false)
	assert(counters["trash_streak"] == 0 and counters["best_trash_streak"] == 2, "Trash streak reset")
	assert(unique_stat_count({"water_0":1, "water_1":1, "water_2":0}, "water_", 5) == 2, "Unique counters")
	assert(achievement_progress(87, catch_totals({})) == 0 and achievement_progress(95, catch_totals({})) == 0, "Empty expedition milestones")
	print("ACHIEVEMENT_MODEL_PASS")

func setup_achievements(column: VBoxContainer) -> void:
	var open_button := Button.new()
	open_button.text = "Досягнення"
	journal_routes["Досягнення"] = open_button
	column.add_child(open_button)
	achievement_dialog = MenuPage.new()
	achievement_dialog.title = "Досягнення"
	achievement_dialog.ok_button_text = "Закрити"
	add_child(achievement_dialog)
	var content := VBoxContainer.new()
	achievement_dialog.add_child(content)
	achievement_summary = FreshUI.label("", 13, Color("#e8cb74"))
	content.add_child(achievement_summary)
	achievement_filter = OptionButton.new()
	for title in ["У процесі","Отримані"]:
		achievement_filter.add_item(title)
	achievement_filter.select(0)
	content.add_child(achievement_filter)
	add_mobile_filter_tabs(content, achievement_filter, ["У процесі","Отримані"])
	achievement_filter.item_selected.connect(func(_index: int): refresh_achievements())
	medal_dialog = MenuPage.new()
	medal_dialog.title = "Тематична медаль"
	add_child(medal_dialog)
	achievement_list = MenuCards.new()
	achievement_list.custom_card_height = 142
	achievement_list.custom_minimum_size = Vector2(300, 220)
	content.add_child(achievement_list)
	achievement_claim_button = FreshUI.button("Отримати нагороду", true, 44)
	achievement_claim_button.disabled = true
	content.add_child(achievement_claim_button)
	achievement_list.item_selected.connect(func(_index: int): refresh_achievement_claim_button())
	achievement_list.selection_cleared.connect(refresh_achievement_claim_button)
	achievement_claim_button.pressed.connect(claim_selected_achievement)
	open_button.pressed.connect(func():
		encyclopedia_dialog.hide()
		refresh_achievements()
		achievement_dialog.popup_centered()
	)

func refresh_achievements() -> void:
	unlock_ready_achievements()
	var totals: Dictionary = lifetime_catch_totals()
	achievement_list.clear()
	achievement_ids.clear()
	achievement_summary.text = "Отримано %d/%d" % [achievement_claimed.size(), catalog.data.achievements.size()]
	achievement_claim_button.visible = achievement_filter.selected == 0
	for id in range(catalog.data.achievements.size()):
		var entry: Array = catalog.data.achievements[id]
		var progress: float = achievement_progress(id, totals)
		var claimed: bool = achievement_claimed.has(id)
		var done: bool = achievement_unlocked.has(id) and not claimed
		if achievement_filter.selected == 0 and claimed:
			continue
		if achievement_filter.selected == 1 and not claimed:
			continue
		var meta: Dictionary = catalog.data.achievementMeta[id]
		var hidden: bool = not str(meta.get("hint","")).is_empty() and not claimed and not done
		var description: String = str(meta["hint"]) if hidden else str(entry[1])
		var status: String = "Отримано" if claimed else "Нагорода доступна" if done else "Прихована умова" if hidden else "Ще не перенесено" if progress < 0 else "%.1f/%.1f" % [minf(progress,float(entry[2])),float(entry[2])]
		achievement_ids.append(id)
		var row: int = achievement_list.add_item("%s · %s · %s · %d XP / %d грн" % [str(entry[0]),description,status,int(entry[3]),int(entry[4])])
		if not hidden and progress >= 0:
			achievement_list.set_item_progress(row, float(entry[2]) if claimed else progress, float(entry[2]))
	refresh_achievement_claim_button()

static func themed_medal_progress(medal: Array, claimed: Dictionary) -> int:
	var count: int = 0
	for id in medal[1]:
		if claimed.has(int(id)):
			count += 1
	return count

func avatar_texture(index: int) -> Texture2D:
	if avatar_textures.has(index):
		return avatar_textures[index] as Texture2D
	var skies: Array[String] = ["#b89158","#748c8c","#a37a63","#68806a","#65788e","#c2a36d"]
	var shores: Array[String] = ["#314a39","#29464b","#483d35","#304c36","#263c52","#455237"]
	var hats: Array[String] = ["#222c22","#38444c","#574433","#576044","#334052","#63543a"]
	var ix: int = clampi(index, 0, skies.size() - 1)
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="144" height="144" viewBox="0 0 144 144"><rect width="144" height="144" fill="%s"/><circle cx="111" cy="30" r="17" fill="#ecd59c" opacity=".8"/><path d="M0 55 Q30 29 57 58 T144 48 V144 H0Z" fill="%s"/><path d="M0 81 Q53 71 144 79 V144 H0Z" fill="#405b58"/><path d="M0 102 H144 M10 115 H100 M58 91 H139" stroke="#c3c4a1" opacity=".35" stroke-width="2"/><path d="M22 144 Q21 105 48 91 L51 73 L67 73 L74 92 Q100 99 104 144Z" fill="#1b2823"/><path d="M44 63 Q43 44 60 44 Q79 45 78 67 L72 83 Q63 91 54 81Z" fill="#b18b65"/><path d="M40 59 Q37 39 58 37 Q78 36 81 56 L95 61 Q91 66 43 65Z" fill="%s"/><path d="M67 122 Q93 100 113 98" stroke="#1b2823" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M83 135 Q119 48 138 11" stroke="#c8ab6b" stroke-width="2.5" fill="none"/><path d="M138 11 Q142 51 141 78" stroke="#e6d7a7" stroke-width=".8" fill="none"/></svg>' % [skies[ix], shores[ix], hats[ix]]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	var texture := ImageTexture.create_from_image(image)
	avatar_textures[index] = texture
	return texture

# Cache circular alpha masks only for the compact home header.
# Keep square portraits in the full profile and avatar picker.
func round_avatar_texture(index: int) -> Texture2D:
	if round_avatar_textures.has(index):
		return round_avatar_textures[index] as Texture2D
	var original: Texture2D = avatar_texture(index)
	if original == null:
		return null
	var image: Image = original.get_image()
	if image == null or image.is_empty():
		return original
	image.convert(Image.FORMAT_RGBA8)
	var center := Vector2(float(image.get_width()), float(image.get_height())) * 0.5
	var radius: float = minf(center.x, center.y) - 0.5
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel: Color = image.get_pixel(x, y)
			var distance: float = (Vector2(x + 0.5, y + 0.5) - center).length()
			pixel.a *= clampf(radius + 0.5 - distance, 0.0, 1.0)
			image.set_pixel(x, y, pixel)
	var texture := ImageTexture.create_from_image(image)
	round_avatar_textures[index] = texture
	return texture

func setup_player_profile() -> void:
	stats_dialog = MenuPage.new()
	stats_dialog.title = "Профіль"
	add_child(stats_dialog)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	stats_dialog.add_child(body)
	var hero := PanelContainer.new()
	hero.custom_minimum_size.y = 114
	hero.clip_contents = true
	hero.add_theme_stylebox_override("panel", FreshUI.surface(Color("#18291e"), Color("#887747"), 12, 8))
	body.add_child(hero)
	profile_banner = FreshUI.picture(photo, 0, 0)
	profile_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	profile_banner.modulate = Color(0.38,0.42,0.39)
	hero.add_child(profile_banner)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 9)
	hero.add_child(head)
	profile_avatar_button = FreshUI.button("", false, 92)
	profile_avatar_button.custom_minimum_size.x = 92
	profile_avatar_button.expand_icon = true
	profile_avatar_button.icon = avatar_texture(player_avatar)
	head.add_child(profile_avatar_button)
	profile_avatar_button.pressed.connect(open_profile_avatars)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(info)
	var name_row := HBoxContainer.new()
	info.add_child(name_row)
	profile_name_label = FreshUI.label(player_name, 18)
	profile_name_label.add_theme_font_override("font", home_bold_font())
	profile_name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	profile_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(profile_name_label)
	var edit := FreshUI.button("✎", false, 30)
	edit.custom_minimum_size.x = 32
	name_row.add_child(edit)
	edit.pressed.connect(open_profile_name)
	profile_level_label = FreshUI.label("", 16, Color("#e8cb74"))
	info.add_child(profile_level_label)
	profile_xp_bar = ProgressBar.new()
	profile_xp_bar.show_percentage = false
	profile_xp_bar.custom_minimum_size.y = 8
	profile_xp_bar.add_theme_stylebox_override("background", FreshUI.surface(Color("#353e34"), Color("#353e34"), 4, 0))
	profile_xp_bar.add_theme_stylebox_override("fill", FreshUI.surface(Color("#9cbd69"), Color("#a4c66e"), 4, 0))
	info.add_child(profile_xp_bar)
	profile_xp_label = FreshUI.label("", 11, Color("#d0d2ca"))
	info.add_child(profile_xp_label)
	profile_balance = FreshUI.label("", 13, Color("#e8cb74"))
	profile_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(profile_balance)
	var tabs := HBoxContainer.new()
	body.add_child(tabs)
	for index in range(2):
		var tab := FreshUI.button(["Статистика", "Рекорди"][index], false, 42)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.pressed.connect(select_profile_tab.bind(index))
		profile_tabs.append(tab)
		tabs.add_child(tab)
	var swipe := ProfileSwipeArea.new()
	swipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swipe.swiped.connect(func(direction: int): select_profile_tab(clampi(profile_tab_index + direction, 0, 1)))
	body.add_child(swipe)
	profile_stats_page = VBoxContainer.new()
	swipe.add_child(profile_stats_page)
	var stats_panel := FreshUI.panel(Color("#887747"))
	profile_stats_page.add_child(stats_panel)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats)
	stats.add_child(FreshUI.label("Загальна статистика", 18, Color("#e8cb74")))
	for entry in [["count","Усього спіймано риб","fish"],["weight","Загальна вага улову","fish"],["income","Виручка за рибу","coin"],["waters","Відвідано водойм","water"],["species","Відкрито видів риб","fish"],["trophies","Трофеїв","trophy"],["tasks","Виконано досягнень","trophy"],["casts","Закидань","fish"],["released","Відпущено","fish"],["sold","Продано","coin"],["breaks","Обривів","fish"],["trash","Сміття","fish"],["float","Вудочка","fish"],["spin","Спінінг","fish"],["feeder","Фідер","fish"]]:
		var row := HBoxContainer.new()
		stats.add_child(row)
		var glyph := HomeGlyph.new()
		glyph.kind = str(entry[2])
		glyph.custom_minimum_size = Vector2(19,20)
		row.add_child(glyph)
		var title := FreshUI.label(str(entry[1]), 13)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var value := FreshUI.label("—", 13)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		profile_stat_values[entry[0]] = value
	profile_records_page = VBoxContainer.new()
	swipe.add_child(profile_records_page)
	profile_records_page.add_child(FreshUI.label("Найбільші улови за видами", 18, Color("#e8cb74")))
	profile_records_list = MenuCards.new()
	profile_records_list.wide_cards = true
	profile_records_list.custom_card_height = 96
	profile_records_list.fit_card_content = true
	profile_records_page.add_child(profile_records_list)
	profile_medal_heading = FreshUI.label("Мої медалі", 18, Color("#e8cb74"))
	body.add_child(profile_medal_heading)
	profile_medal_list = MenuCards.new()
	profile_medal_list.wide_cards = false
	profile_medal_list.custom_card_height = 142
	body.add_child(profile_medal_list)
	profile_medal_list.item_selected.connect(func(index: int):
		if index >= 0 and index < profile_medal_ids.size():
			open_medal_detail(profile_medal_ids[index])
	)
	stats_dialog.about_to_popup.connect(refresh_profile_medals)
	profile_avatar_dialog = MenuPage.new()
	profile_avatar_dialog.title = "Обрати аватар"
	add_child(profile_avatar_dialog)
	var avatars := VBoxContainer.new()
	profile_avatar_dialog.add_child(avatars)
	var grid := GridContainer.new()
	grid.columns = 3
	avatars.add_child(grid)
	for index in range(6):
		var button := FreshUI.button("", false, 100)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.expand_icon = true
		button.icon = avatar_texture(index)
		button.pressed.connect(choose_profile_avatar.bind(index))
		profile_avatar_choices.append(button)
		grid.add_child(button)
	profile_name_dialog = ConfirmationDialog.new()
	profile_name_dialog.title = "Ім’я гравця"
	profile_name_dialog.ok_button_text = "Зберегти"
	profile_name_dialog.cancel_button_text = "Скасувати"
	add_child(profile_name_dialog)
	profile_name_input = LineEdit.new()
	profile_name_input.max_length = 24
	profile_name_input.custom_minimum_size = Vector2(250,44)
	profile_name_dialog.add_child(profile_name_input)
	profile_name_dialog.confirmed.connect(commit_profile_name)
	select_profile_tab(0)

func select_profile_tab(index: int) -> void:
	profile_tab_index = clampi(index,0,1)
	for i in range(profile_tabs.size()):
		profile_tabs[i].set_pressed_no_signal(i == profile_tab_index)
		var active: bool = i == profile_tab_index
		profile_tabs[i].add_theme_stylebox_override("normal", FreshUI.surface(Color("#265c28") if active else Color("#1c2920"), Color("#9db16b") if active else Color("#555d4c"), 8))
	profile_stats_page.visible = profile_tab_index == 0
	profile_records_page.visible = profile_tab_index == 1

func open_profile_avatars() -> void:
	for i in range(profile_avatar_choices.size()):
		profile_avatar_choices[i].add_theme_stylebox_override("normal", FreshUI.surface(Color("#202721"), Color("#d6ba63") if i == player_avatar else Color("#555d4c"), 12, 4))
	stats_dialog.hide()
	profile_avatar_dialog.popup_centered()

func choose_profile_avatar(index: int) -> void:
	if index < 0 or index >= 6:
		return
	player_avatar = index
	save_native_progress()
	profile_avatar_dialog.hide()
	stats_dialog.popup_centered()

func open_profile_name() -> void:
	profile_name_input.text = player_name
	profile_name_dialog.popup_centered(Vector2i(290,150))
	profile_name_input.grab_focus()
	profile_name_input.select_all()

func commit_profile_name() -> void:
	var name_value: String = profile_name_input.text.strip_edges()
	if name_value.is_empty():
		return
	player_name = name_value.left(24)
	save_native_progress()
	refresh_profile_content()

func refresh_profile_content() -> void:
	var level: int = lab_level(lab_xp)
	var base: int = lab_xp_threshold(level)
	var goal: int = lab_xp_threshold(mini(level + 1, LAB_MAX_LEVEL))
	profile_name_label.text = player_name
	profile_avatar_button.icon = avatar_texture(player_avatar)
	profile_banner.texture = photo
	profile_level_label.text = "Рівень %d" % level
	profile_xp_bar.max_value = maxi(1, goal - base)
	profile_xp_bar.value = goal - base if level >= LAB_MAX_LEVEL else lab_xp - base
	profile_xp_label.text = "%d / %d XP" % [lab_xp, goal]
	profile_balance.text = "%.2f грн" % (float(lab_money_cents) / 100.0)
	var totals: Dictionary = lifetime_catch_totals()
	var species: int = 0
	for entry in catalog.data.fish:
		if entry.get("permit") != "trash":
			species += 1
	var visited_waters: Dictionary = {}
	for id in range(catalog.data.locations.size()):
		if int(player_stats.get("visited_" + str(id),0)) > 0:
			visited_waters[int(catalog.data.locations[id]["water"])] = true
	visited_waters[int(catalog.data.locations[active_location_id]["water"])] = true
	var values: Dictionary = {"count": str(totals["count"]), "weight": "%.3f кг" % (float(totals["grams"])/1000.0), "income": "%.2f грн" % (float(player_stats.get("fish_income_cents",0))/100.0), "waters": "%d/%d" % [visited_waters.size(),catalog.data.waterNames.size()], "species": "%d/%d" % [catch_records.size(),species], "trophies": str(totals["trophies"]), "tasks": "%d/%d" % [achievement_unlocked.size(), catalog.data.achievements.size()]}
	for key in ["casts","released","sold","breaks","trash"]:
		values[key] = str(player_stats.get(key,0))
	for key in ["float","spin","feeder"]:
		values[key] = "%d / %d" % [int(player_stats.get("caught_" + key,0)),int(player_stats.get("casts_" + key,0))]
	for key in profile_stat_values:
		profile_stat_values[key].text = str(values.get(key,"—"))
	populate_personal_records(profile_records_list)
	if is_instance_valid(home_avatar_picture):
		home_avatar_picture.texture = round_avatar_texture(player_avatar)

func populate_personal_records(list: MenuCards) -> void:
	list.clear()
	var ids: Array = catch_records.keys()
	ids.sort_custom(func(a: Variant,b: Variant): return int(catch_records[a]["max_grams"]) > int(catch_records[b]["max_grams"]))
	for id in ids:
		var entry: Dictionary = catalog.data.fish[int(id)]
		var record: Dictionary = catch_records[id]
		var title: String = "%s · %.3f кг · Спіймано: %d  |  Трофеїв: %d" % [str(entry["n"]),float(record["max_grams"])/1000.0,int(record["count"]),int(record["trophies"])]
		list.add_item(title, menu_icon("f" + str(id)))

func refresh_profile_medals() -> void:
	unlock_ready_achievements()
	refresh_profile_content()
	profile_medal_list.clear()
	profile_medal_ids.clear()
	for id in range(catalog.data.themedMedals.size()):
		var medal: Array = catalog.data.themedMedals[id]
		if themed_medal_progress(medal, achievement_unlocked) != medal[1].size():
			continue
		profile_medal_ids.append(id)
		profile_medal_list.add_item(str(medal[0]), themed_medal_texture(id))
	profile_medal_heading.visible = not profile_medal_ids.is_empty()
	profile_medal_list.visible = not profile_medal_ids.is_empty()

func earned_medal_count() -> int:
	var count: int = 0
	for medal in catalog.data.themedMedals:
		if themed_medal_progress(medal,achievement_unlocked) == medal[1].size():
			count += 1
	return count

func themed_medal_texture(id: int) -> Texture2D:
	if medal_art.has(id):
		return medal_art[id] as Texture2D
	var encoded: String = str(catalog.data.themedMedals[id][2]).get_slice(",",1)
	var image := Image.new()
	if image.load_svg_from_buffer(Marshalls.base64_to_raw(encoded)) != OK:
		return null
	var texture := ImageTexture.create_from_image(image)
	medal_art[id] = texture
	return texture

func open_medal_detail(index: int) -> void:
	if index < 0 or index >= catalog.data.themedMedals.size():
		return
	var medal: Array = catalog.data.themedMedals[index]
	if themed_medal_progress(medal, achievement_unlocked) != medal[1].size():
		return
	var lines := PackedStringArray([str(medal[0]), "Медаль отримано", ""])
	for id_value in medal[1]:
		var id: int = int(id_value)
		var entry: Array = catalog.data.achievements[id]
		var meta: Dictionary = catalog.data.achievementMeta[id]
		var hidden: bool = not str(meta.get("hint","")).is_empty() and not achievement_unlocked.has(id) and not achievement_claimed.has(id)
		lines.append(("%s · %s\n%s\n" % [str(entry[0]),"Отримано" if achievement_claimed.has(id) else "Готово" if achievement_unlocked.has(id) else "У процесі",str(meta["hint"]) if hidden else str(entry[1])]))
	medal_dialog.dialog_text = "\n".join(lines)
	stats_dialog.hide()
	medal_dialog.popup_centered()

func refresh_achievement_claim_button() -> void:
	achievement_claim_button.disabled = true
	var selected: PackedInt32Array = achievement_list.get_selected_items()
	if selected.is_empty() or selected[0] >= achievement_ids.size():
		return
	var id: int = achievement_ids[selected[0]]
	achievement_claim_button.disabled = not achievement_unlocked.has(id) or achievement_claimed.has(id) or cast_state != CastState.IDLE

func claim_selected_achievement() -> void:
	if cast_state != CastState.IDLE or achievement_filter.selected != 0:
		return
	var selected: PackedInt32Array = achievement_list.get_selected_items()
	if selected.is_empty() or selected[0] >= achievement_ids.size():
		return
	var id: int = achievement_ids[selected[0]]
	var reward: Dictionary = claim_achievement_once(achievement_claimed, achievement_unlocked, id, catalog.data.achievements[id])
	if reward.is_empty():
		return
	lab_xp = mini(lab_xp_threshold(LAB_MAX_LEVEL), lab_xp + int(reward["xp"]))
	lab_money_cents += int(reward["cents"])
	refresh_tackle_unlocks()
	refresh_spin_inventory()
	refresh_feeder_inventory()
	update_tackle_summary()
	update_keepnet()
	refresh_achievements()

func setup_encyclopedia(row: HBoxContainer) -> void:
	encyclopedia_button = Button.new()
	encyclopedia_button.text = "Риби"
	encyclopedia_button.custom_minimum_size.y = 44
	row.add_child(encyclopedia_button)
	encyclopedia_dialog = MenuPage.new()
	encyclopedia_dialog.title = "Енциклопедія риб"
	encyclopedia_dialog.ok_button_text = "Закрити"
	add_child(encyclopedia_dialog)
	var root := VBoxContainer.new()
	encyclopedia_dialog.add_child(root)
	var column := VBoxContainer.new()
	root.add_child(column)
	encyclopedia_browse_page = column
	encyclopedia_entry_page = VBoxContainer.new()
	root.add_child(encyclopedia_entry_page)
	var back := Button.new()
	back.text = "← Назад до риб"
	back.custom_minimum_size.y = 44
	encyclopedia_entry_page.add_child(back)
	back.pressed.connect(func(): show_encyclopedia_page(false))
	back.hide()
	encyclopedia_entry_image = TextureRect.new()
	encyclopedia_entry_image.custom_minimum_size.y = 150
	encyclopedia_entry_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	encyclopedia_entry_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	encyclopedia_entry_page.add_child(encyclopedia_entry_image)
	encyclopedia_entry_page.hide()
	encyclopedia_summary = FreshUI.label("", 14, Color("#e8cb74"))
	column.add_child(encyclopedia_summary)
	encyclopedia_progress = ProgressBar.new()
	encyclopedia_progress.custom_minimum_size.y = 10
	encyclopedia_progress.show_percentage = false
	column.add_child(encyclopedia_progress)
	encyclopedia_search = LineEdit.new()
	encyclopedia_search.placeholder_text = "Пошук за назвою риби"
	encyclopedia_search.custom_minimum_size.y = 42
	encyclopedia_search.clear_button_enabled = true
	column.add_child(encyclopedia_search)
	encyclopedia_water = SwipeWaterPicker.new()
	encyclopedia_water.names.append("Усі водойми")
	for water in catalog.data.waterNames:
		encyclopedia_water.names.append(str(water))
	column.add_child(encyclopedia_water)
	encyclopedia_filter = OptionButton.new()
	encyclopedia_filter.add_item("Не спіймані")
	encyclopedia_filter.add_item("Спіймані")
	encyclopedia_filter.add_item("Трофеї")
	column.add_child(encyclopedia_filter)
	add_mobile_filter_tabs(column, encyclopedia_filter, ["Не спіймані", "Спіймані", "Трофеї"])
	encyclopedia_list = MenuCards.new()
	encyclopedia_list.wide_cards = false
	encyclopedia_list.custom_card_height = 152
	configure_menu_icon_list(encyclopedia_list)
	encyclopedia_list.custom_minimum_size = Vector2(280, 300)
	column.add_child(encyclopedia_list)
	encyclopedia_entry_title = FreshUI.label("", 22, Color("#e8cb74"))
	encyclopedia_entry_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	encyclopedia_entry_page.add_child(encyclopedia_entry_title)
	encyclopedia_detail = encyclopedia_section("Характеристики")
	encyclopedia_conditions = encyclopedia_section("Де і на що ловити")
	encyclopedia_records = encyclopedia_section("Мої рекорди")
	setup_player_profile()
	setup_achievements(column)
	setup_artifact_journal(column)
	setup_research_dialog(column)
	# These existing signal routes are exposed only through the journal.
	for route in journal_routes.values():
		route.hide()
	encyclopedia_list.item_selected.connect(show_encyclopedia_entry)
	encyclopedia_filter.item_selected.connect(func(_index: int): refresh_encyclopedia())
	encyclopedia_search.text_changed.connect(func(_value: String): refresh_encyclopedia())
	encyclopedia_water.item_selected.connect(func(_index: int): refresh_encyclopedia())
	encyclopedia_dialog.about_to_popup.connect(func(): show_encyclopedia_page(false))
	encyclopedia_button.pressed.connect(func():
		if cast_state == CastState.IDLE:
			refresh_encyclopedia()
			encyclopedia_dialog.popup_centered()
	)

func encyclopedia_section(caption: String) -> Label:
	var panel := FreshUI.panel()
	encyclopedia_entry_page.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(FreshUI.label(caption, 15, Color("#e8cb74")))
	var body := FreshUI.label("", 14)
	column.add_child(body)
	return body

func show_encyclopedia_page(detail: bool) -> void:
	encyclopedia_browse_page.visible = not detail
	encyclopedia_entry_page.visible = detail
	if not detail:
		encyclopedia_list.deselect_all()
	if is_instance_valid(encyclopedia_dialog.body_scroll):
		encyclopedia_dialog.body_scroll.set_deferred("scroll_vertical", 0 if detail else encyclopedia_saved_scroll)

func refresh_encyclopedia() -> void:
	encyclopedia_list.clear()
	encyclopedia_ids.clear()
	var species_count: int = 0
	var found: int = 0
	var trophy_count: int = 0
	for entry in catalog.data.fish:
		if entry.get("permit") == "trash":
			continue
		species_count += 1
		var id: int = int(entry["id"])
		var record: Dictionary = catch_records.get(id, {})
		var trophies: int = int(record.get("trophies", 0))
		if not record.is_empty():
			found += 1
		trophy_count += trophies
		if not encyclopedia_search.text.strip_edges().is_empty() and not str(entry["n"]).to_lower().contains(encyclopedia_search.text.strip_edges().to_lower()):
			continue
		if encyclopedia_water.selected > 0 and not fish_matches_water(entry, encyclopedia_water.selected - 1):
			continue
		if encyclopedia_filter.selected == 0 and not record.is_empty():
			continue
		if encyclopedia_filter.selected == 1 and record.is_empty():
			continue
		if encyclopedia_filter.selected == 2 and trophies == 0:
			continue
		var status: String = " · Не спіймано" if record.is_empty() else " · %.3f кг" % (float(record["max_grams"]) / 1000.0)
		if trophies > 0:
			status += " · Трофей"
		encyclopedia_ids.append(id)
		var row: int = encyclopedia_list.add_item(str(entry["n"]) + status, menu_icon("f"+str(id)))
		encyclopedia_list.set_item_dimmed(row, record.is_empty())
	encyclopedia_summary.text = "Відкрито видів %d/%d · Трофеїв %d" % [found, species_count, trophy_count]
	encyclopedia_progress.max_value = maxi(1,species_count)
	encyclopedia_progress.value = found
	if is_instance_valid(encyclopedia_list.empty_label):
		encyclopedia_list.empty_label.text = "Риб за цими фільтрами не знайдено"

func show_encyclopedia_entry(index: int) -> void:
	if index < 0 or index >= encyclopedia_ids.size():
		return
	var id: int = encyclopedia_ids[index]
	var entry: Dictionary = catalog.data.fish[id]
	var record: Dictionary = catch_records.get(id, {})
	var bait_names: PackedStringArray = PackedStringArray()
	for bait in entry.get("baits", []):
		bait_names.append(str(bait))
	var restriction: String = ""
	var permit: String = str(entry.get("permit", ""))
	if permit == "release":
		restriction = "\nОбов’язково відпустити"
	elif PERMIT_NAMES.has(permit):
		restriction = "\nПотрібен дозвіл"
	var waters := PackedStringArray()
	for water in range(catalog.data.waterNames.size()):
		if fish_matches_water(entry, water):
			waters.append(str(catalog.data.waterNames[water]))
	encyclopedia_entry_title.text = str(entry["n"])
	encyclopedia_detail.text = "Середня вага: %.2f кг\nМаксимальна вага: %.2f кг\nТрофей від: %.2f кг\nГлибина: %.2f м" % [
		float(entry["avg"]), float(entry["max"]), float(entry["trophy"]), float(entry["depth"])]
	encyclopedia_conditions.text = "Водойми: %s\nНаживки: %s%s" % [
		", ".join(waters) if not waters.is_empty() else "—", ", ".join(bait_names) if not bait_names.is_empty() else "—", restriction]
	encyclopedia_records.text = "Ще не спіймано" if record.is_empty() else "Спіймано: %d\nРекорд: %.3f кг\nТрофеїв: %d" % [
		int(record.get("count", 0)), float(record.get("max_grams", 0)) / 1000.0, int(record.get("trophies", 0))]
	encyclopedia_saved_scroll = encyclopedia_dialog.body_scroll.scroll_vertical
	encyclopedia_entry_image.texture = menu_icon("f"+str(id))
	show_encyclopedia_page(true)

# Select whole fish, smallest non-trophies first, then trophies.
static func order_pool(entries: Array[Dictionary], fish_id: int, min_grams: int) -> Array[int]:
	var indices: Array[int] = []
	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		if int(entry["id"]) == fish_id and int(entry["grams"]) > 0 and int(entry["grams"]) >= min_grams:
			indices.append(i)
	indices.sort_custom(func(a: int, b: int):
		var ta: bool = bool(entries[a]["trophy"])
		var tb: bool = bool(entries[b]["trophy"])
		if ta != tb:
			return not ta
		var wa: int = int(entries[a]["grams"])
		var wb: int = int(entries[b]["grams"])
		return a < b if wa == wb else wa < wb
	)
	return indices

static func order_selection(entries: Array[Dictionary], order: Dictionary) -> Dictionary:
	var picked: Array[int] = []
	var goal: int = 0
	var grams: int = 0
	var by_weight: bool = order.has("kg")
	var min_grams: int = roundi(float(order.get("min", 0.0)) * 1000.0)
	if order.has("mix"):
		for part in order["mix"]:
			var count: int = int(part[1])
			goal += count
			var pool: Array[int] = order_pool(entries, int(part[0]), min_grams)
			for i in range(mini(count, pool.size())):
				picked.append(pool[i])
	else:
		goal = roundi(float(order["kg"]) * 1000.0) if by_weight else int(order["count"])
		for index in order_pool(entries, int(order["fish"]), min_grams):
			if (grams if by_weight else picked.size()) >= goal:
				break
			picked.append(index)
			grams += int(entries[index]["grams"])
	if order.has("mix"):
		for index in picked:
			grams += int(entries[index]["grams"])
	var progress: int = grams if by_weight else picked.size()
	var trophy: bool = false
	for index in picked:
		trophy = trophy or bool(entries[index]["trophy"])
	return {"picked": picked, "grams": grams, "goal": goal, "progress": progress, "ready": goal > 0 and progress >= goal, "trophy": trophy}

func order_valid(id: int) -> bool:
	return id >= 0 and id < catalog.data.orders.size() and not catalog.data.orders[id]["waters"].is_empty()

static func accept_order_id(active: Array[int], id: int, valid: bool, level: int, required: int) -> bool:
	if id < 0 or not valid or level < required or active.has(id) or active.size() >= 3:
		return false
	active.append(id)
	return true

func selected_order_id() -> int:
	var selected: PackedInt32Array = order_list.get_selected_items()
	return -1 if selected.is_empty() else order_ids[selected[0]]

func order_payout(order: Dictionary, picked: Array) -> int:
	var value: int = roundi(float(order["bonus"]) * 100.0)
	for index in picked:
		var item: Dictionary = keepnet[int(index)]
		value += sale_value_cents(catalog.data.fish[int(item["id"])], int(item["grams"]), bool(item.get("lawful_at_capture", false)))
	return value

func setup_orders(column: VBoxContainer) -> void:
	var open_button := Button.new()
	open_button.text = "Торгові замовлення"
	column.add_child(open_button)
	open_button.hide()
	order_dialog = MenuPage.new()
	order_dialog.title = "Торгові замовлення"
	order_dialog.ok_button_text = "Закрити"
	add_child(order_dialog)
	var content := VBoxContainer.new()
	order_dialog.add_child(content)
	order_summary = FreshUI.label("", 14, Color("#e8cb74"))
	content.add_child(order_summary)
	order_filter = OptionButton.new()
	order_filter.add_item("Доступні")
	order_filter.add_item("Активні")
	content.add_child(order_filter)
	add_mobile_filter_tabs(content, order_filter, ["Доступні","Активні"])
	order_filter.item_selected.connect(func(_index: int): refresh_orders())
	order_list = MenuCards.new()
	order_list.custom_card_height = 160
	order_list.custom_minimum_size = Vector2(300, 170)
	content.add_child(order_list)
	order_detail = Label.new()
	order_detail.custom_minimum_size.x = 300
	order_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(order_detail)
	var order_actions := HBoxContainer.new()
	content.add_child(order_actions)
	order_accept_button = FreshUI.button("Прийняти", true, 44)
	order_cancel_button = FreshUI.button("Скасувати", false, 44)
	order_deliver_button = FreshUI.button("Здати", true, 44)
	for button in [order_accept_button, order_cancel_button, order_deliver_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		order_actions.add_child(button)
	order_confirm = ConfirmationDialog.new()
	order_confirm.title = "Трофей у замовленні"
	order_confirm.ok_button_text = "Здати з трофеєм"
	add_child(order_confirm)
	order_confirm.confirmed.connect(func():
		var id: int = pending_order
		pending_order = -1
		deliver_order(id, true)
	)
	order_confirm.canceled.connect(func():
		pending_order = -1
		pending_selection.clear()
	)
	order_list.item_selected.connect(func(_index: int): refresh_order_detail())
	order_list.selection_cleared.connect(refresh_order_detail)
	order_accept_button.pressed.connect(func():
		var id: int = selected_order_id()
		if cast_state == CastState.IDLE and order_valid(id):
			if accept_order_id(order_active, id, true, lab_level(lab_xp), int(catalog.data.orders[id]["level"])):
				refresh_orders(id)
				save_native_progress()
	)
	order_cancel_button.pressed.connect(func():
		var id: int = selected_order_id()
		if cast_state == CastState.IDLE and order_active.has(id):
			order_active.erase(id)
			refresh_orders(id)
			save_native_progress()
	)
	order_deliver_button.pressed.connect(func(): deliver_order(selected_order_id()))
	open_button.pressed.connect(func():
		if cast_state == CastState.IDLE:
			keepnet_dialog.hide()
			refresh_orders()
			order_dialog.popup_centered()
	)

func refresh_orders(selected_id: int = -1) -> void:
	order_list.clear()
	order_ids.clear()
	for order in catalog.data.orders:
		var id: int = int(order["id"])
		if not order_valid(id):
			continue
		if (order_filter.selected == 1) != order_active.has(id):
			continue
		var q: Dictionary = order_selection(keepnet, order)
		var status: String = "Рів. %d" % int(order["level"]) if lab_level(lab_xp) < int(order["level"]) else "Готове" if bool(q["ready"]) else "Доступне"
		if order_active.has(id):
			status = "Прийнято · " + status
		order_ids.append(id)
		var names := PackedStringArray()
		var fish_id: int = int(order.get("fish",-1))
		if order.has("mix"):
			for part in order["mix"]:
				names.append("%s ×%d" % [str(catalog.data.fish[int(part[0])]["n"]),int(part[1])])
			fish_id = int(order["mix"][0][0])
		else:
			names.append(str(catalog.data.fish[fish_id]["n"]))
		var goal_text: String = "%.2f/%.2f кг" % [float(q["progress"])/1000.0,float(q["goal"])/1000.0] if order.has("kg") else "%d/%d шт." % [int(q["progress"]),int(q["goal"])]
		var row: int = order_list.add_item("%s · %s · %s · %s · +%d грн / %d XP" % [str(order["title"]),", ".join(names),status,goal_text,int(order["bonus"]),int(order["xp"])],menu_icon("f"+str(fish_id)))
		order_list.set_item_progress(row,float(q["progress"]),float(q["goal"]))
		if id == selected_id:
			order_list.select(order_ids.size() - 1)
	order_summary.text = "Активні %d/3 · Виконано %d" % [order_active.size(), int(player_stats.get("orders_completed", 0))]
	refresh_order_detail()

func refresh_order_detail() -> void:
	var id: int = selected_order_id()
	order_accept_button.disabled = true
	order_cancel_button.disabled = true
	order_deliver_button.disabled = true
	if not order_valid(id):
		order_detail.text = "Обери замовлення"
		return
	var order: Dictionary = catalog.data.orders[id]
	var q: Dictionary = order_selection(keepnet, order)
	var parts: PackedStringArray = []
	if order.has("mix"):
		for part in order["mix"]:
			parts.append("%s × %d" % [str(catalog.data.fish[int(part[0])]["n"]), int(part[1])])
	else:
		parts.append(str(catalog.data.fish[int(order["fish"])]["n"]))
		if order.has("min"):
			parts.append("від %.2f кг кожна" % float(order["min"]))
	var progress: String = "%.3f/%.3f кг" % [float(q["progress"]) / 1000.0, float(q["goal"]) / 1000.0] if order.has("kg") else "%d/%d шт." % [int(q["progress"]), int(q["goal"])]
	order_detail.text = "%s\n%s · Бонус %d грн + вартість риби · %d XP\nЗдано раніше: %d" % [", ".join(parts), progress, int(order["bonus"]), int(order["xp"]), int(order_counts.get(id, 0))]
	var level_ok: bool = lab_level(lab_xp) >= int(order["level"])
	order_accept_button.disabled = not level_ok or order_active.has(id) or order_active.size() >= 3
	order_cancel_button.disabled = not order_active.has(id)
	order_deliver_button.disabled = not level_ok or not order_active.has(id) or not bool(q["ready"])
	order_deliver_button.text = "Здати з трофеєм" if bool(q["trophy"]) else "Здати"

func deliver_order(id: int, confirmed: bool = false) -> void:
	if cast_state != CastState.IDLE or not order_valid(id) or not order_active.has(id):
		return
	var order: Dictionary = catalog.data.orders[id]
	if lab_level(lab_xp) < int(order["level"]):
		return
	var q: Dictionary = order_selection(keepnet, order)
	if not bool(q["ready"]):
		return
	var picked: Array[int] = q["picked"]
	var pay: int = order_payout(order, picked)
	if bool(q["trophy"]) and not confirmed:
		pending_order = id
		pending_selection.assign(picked)
		var difference: int = 0
		for index in picked:
			var item: Dictionary = keepnet[index]
			var appraisal: int = keepnet_item_trophy_value(item)
			var market: int = sale_value_cents(catalog.data.fish[int(item["id"])], int(item["grams"]), bool(item.get("lawful_at_capture", false)))
			difference += maxi(0, appraisal - market)
		order_confirm.dialog_text = "У замовлення піде трофей. Окрема оцінка трофеїв на %.0f грн вища за продаж на вагу (без бонусу). Здати за %.0f грн та %d XP?" % [float(difference) / 100.0, float(pay) / 100.0, int(order["xp"])]
		order_confirm.popup_centered()
		return
	if confirmed and picked != pending_selection:
		pending_selection.clear()
		refresh_orders(id)
		return
	pending_selection.clear()
	var remaining: Array[Dictionary] = []
	for i in range(keepnet.size()):
		if not picked.has(i):
			remaining.append(keepnet[i])
	keepnet = remaining
	lab_money_cents += pay
	lab_xp = mini(lab_xp_threshold(LAB_MAX_LEVEL), lab_xp + int(order["xp"]))
	order_active.erase(id)
	order_counts[id] = int(order_counts.get(id, 0)) + 1
	stat_add(player_stats, "orders_completed")
	stat_add(player_stats, "order_income_cents", pay)
	unlock_ready_achievements()
	refresh_tackle_unlocks()
	refresh_spin_inventory()
	refresh_feeder_inventory()
	update_tackle_summary()
	update_keepnet()
	refresh_orders(id)

func verify_order_model() -> void:
	assert(catalog.data.orders.size() == 28, "Original order catalog")
	for i in range(catalog.data.orders.size()):
		assert(int(catalog.data.orders[i]["id"]) == i, "Original order IDs")
	var active: Array[int] = []
	assert(not accept_order_id(active, 0, true, 1, 2), "Level gate")
	assert(accept_order_id(active, 0, true, 1, 1), "Accept")
	assert(not accept_order_id(active, 0, true, 1, 1), "Duplicate")
	assert(accept_order_id(active, 1, true, 1, 1) and accept_order_id(active, 2, true, 1, 1), "Three orders")
	assert(not accept_order_id(active, 3, true, 1, 1), "Active cap")
	var sample: Array[Dictionary] = [
		{"id": 0, "grams": 2000, "trophy": true},
		{"id": 0, "grams": 1100, "trophy": false},
		{"id": 0, "grams": 1000, "trophy": false},
		{"id": 1, "grams": 300, "trophy": false}]
	var q: Dictionary = order_selection(sample, {"fish": 0, "kg": 2})
	assert(bool(q["ready"]) and q["picked"] == [2, 1] and not bool(q["trophy"]), "Prefer ordinary fish")
	assert(not bool(order_selection(sample, {"fish": 0, "count": 2, "min": 1.5})["ready"]), "Minimum weight")
	assert(bool(order_selection(sample, {"mix": [[0, 2], [1, 1]]})["ready"]), "Mixed order")
	assert(not bool(order_selection(sample, {"mix": [[0, 2], [1, 2]]})["ready"]), "Missing species count")
	print("ORDER_MODEL_PASS")

# Keep the existing durable landing transaction; allow immediate release from
# the catch window without recording the landing or awarding XP again.
func setup_catch_dialog() -> void:
	catch_dialog = AcceptDialog.new()
	catch_dialog.title = "Улов"
	catch_dialog.ok_button_text = "Продовжити"
	add_child(catch_dialog)
	var column := VBoxContainer.new()
	catch_dialog.add_child(column)
	catch_picture = TextureRect.new()
	catch_picture.custom_minimum_size = Vector2(120, 100)
	catch_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	catch_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(catch_picture)
	catch_summary = Label.new()
	catch_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	catch_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	catch_summary.custom_minimum_size.x = 240
	column.add_child(catch_summary)
	catch_release_button = Button.new()
	catch_release_button.text = "Випустити рибу"
	catch_release_button.custom_minimum_size.y = 44
	column.add_child(catch_release_button)
	catch_release_button.pressed.connect(release_landed_catch)
	catch_sale_button = Button.new()
	catch_sale_button.custom_minimum_size.y = 44
	column.add_child(catch_sale_button)
	catch_sale_button.pressed.connect(confirm_landed_sale)
	catch_trophy_button = Button.new()
	catch_trophy_button.custom_minimum_size.y = 44
	column.add_child(catch_trophy_button)
	catch_trophy_button.pressed.connect(confirm_landed_trophy)
	catch_sale_confirm = ConfirmationDialog.new()
	catch_sale_confirm.title = "Продаж риби"
	catch_sale_confirm.ok_button_text = "Продати"
	catch_sale_confirm.cancel_button_text = "Скасувати"
	catch_dialog.add_child(catch_sale_confirm)
	catch_sale_confirm.confirmed.connect(sell_landed_catch)
	catch_dialog.confirmed.connect(finish_landed_choice)
	catch_dialog.close_requested.connect(finish_landed_choice)

func finish_landed_choice() -> void:
	if catch_pending_index == -2:
		release_landed_catch()
	else:
		clear_landed_choice()

func clear_landed_choice() -> void:
	catch_sale_is_trophy = false
	catch_pending_index = -1
	catch_pending_entry = {}

static func take_landed_choice(entries: Array[Dictionary], index: int, expected: Dictionary) -> Dictionary:
	if index < 0 or index >= entries.size() or expected.is_empty() or entries[index] != expected:
		return {}
	var item: Dictionary = entries[index]
	entries.remove_at(index)
	return item

static func take_landed_sale(entries: Array[Dictionary], index: int, expected: Dictionary, entry: Dictionary, appraisal: bool = false) -> int:
	var grams: int = int(expected.get("grams", 0))
	var lawful: bool = bool(expected.get("lawful_at_capture", false))
	var value: int = trophy_value_cents(entry, grams, lawful) if appraisal else sale_value_cents(entry, grams, lawful)
	if value <= 0 or take_landed_choice(entries, index, expected).is_empty():
		return 0
	return value

func landed_sale_value() -> int:
	var id: int = int(catch_pending_entry.get("id", -1))
	if id < 0 or id >= catalog.data.fish.size():
		return 0
	if catch_pending_index != -2 and (catch_pending_index < 0 or catch_pending_index >= keepnet.size() or keepnet[catch_pending_index] != catch_pending_entry):
		return 0
	return sale_value_cents(catalog.data.fish[id], int(catch_pending_entry["grams"]), bool(catch_pending_entry.get("lawful_at_capture", false)))

func landed_trophy_value() -> int:
	if landed_sale_value() <= 0:
		return 0
	return keepnet_item_trophy_value(catch_pending_entry)

func confirm_landed_trophy() -> void:
	var value: int = landed_trophy_value()
	if value <= 0 or not catch_dialog.visible:
		return
	catch_sale_is_trophy = true
	var entry: Dictionary = catalog.data.fish[int(catch_pending_entry["id"])]
	catch_sale_confirm.dialog_text = "Продати трофей %s за %.0f грн?" % [str(entry["n"]), float(value) / 100.0]
	catch_sale_confirm.popup_centered()

func confirm_landed_sale() -> void:
	catch_sale_is_trophy = false
	var value: int = landed_sale_value()
	if value <= 0 or not catch_dialog.visible:
		return
	var entry: Dictionary = catalog.data.fish[int(catch_pending_entry["id"])]
	catch_sale_confirm.dialog_text = "Продати %s за %.0f грн?" % [str(entry["n"]), float(value) / 100.0]
	catch_sale_confirm.popup_centered()

func sell_landed_catch() -> void:
	if not catch_dialog.visible or landed_sale_value() <= 0:
		return
	var entry: Dictionary = catalog.data.fish[int(catch_pending_entry["id"])]
	var value: int = 0
	if catch_pending_index == -2:
		value = landed_trophy_value() if catch_sale_is_trophy else landed_sale_value()
	else:
		value = take_landed_sale(keepnet, catch_pending_index, catch_pending_entry, entry, catch_sale_is_trophy)
	if value <= 0:
		return
	clear_landed_choice()
	catch_sale_button.hide()
	catch_trophy_button.hide()
	catch_release_button.hide()
	catch_dialog.ok_button_text = "Продовжити"
	lab_money_cents += value
	stat_add(player_stats, "sold")
	stat_add(player_stats, "fish_income_cents", value)
	unlock_ready_achievements()
	update_keepnet()
	cast_button.text = "%s — продано за %.0f грн" % [str(entry["n"]), float(value) / 100.0]
	catch_summary.text = cast_button.text
	save_native_progress()

func release_landed_catch() -> void:
	var item: Dictionary = catch_pending_entry.duplicate(true) if catch_pending_index == -2 else take_landed_choice(keepnet, catch_pending_index, catch_pending_entry)
	clear_landed_choice()
	catch_release_button.hide()
	catch_sale_button.hide()
	catch_trophy_button.hide()
	catch_dialog.ok_button_text = "Продовжити"
	if item.is_empty():
		return
	var entry: Dictionary = catalog.data.fish[int(item["id"])]
	var message := track_release(entry, int(item["grams"]), int(item.get("location", -1)), true)
	unlock_ready_achievements()
	update_keepnet()
	cast_button.text = "%s — випущено" % str(entry["n"])
	if not message.is_empty():
		cast_button.text += " · " + message
	catch_summary.text = cast_button.text
	save_native_progress()

static func landed_picture_key(entry: Dictionary, pending: Dictionary, species_count: int) -> String:
	var id: int = int(entry.get("id", pending.get("id", -1)))
	return "f" + str(id) if id >= 0 and id < species_count else ""

func show_landed_catch(entry: Dictionary, result_text: String, stored: bool, overflow: Dictionary = {}) -> void:
	clear_landed_choice()
	if stored and entry.get("permit") != "trash" and not keepnet.is_empty():
		catch_pending_index = keepnet.size() - 1
		catch_pending_entry = keepnet.back().duplicate(true)
	elif not overflow.is_empty():
		catch_pending_index = -2 # Legal catch outside the full keepnet, never persisted as stored.
		catch_pending_entry = overflow.duplicate(true)
	catch_release_button.visible = not catch_pending_entry.is_empty()
	var sale_value: int = landed_sale_value()
	catch_sale_button.visible = sale_value > 0
	catch_sale_button.text = "Продати · %.0f грн" % (float(sale_value) / 100.0)
	var appraisal: int = landed_trophy_value()
	catch_trophy_button.visible = appraisal > 0
	catch_trophy_button.text = "Оцінка трофея · %.0f грн" % (float(appraisal) / 100.0)
	catch_dialog.ok_button_text = "Залишити в садку" if catch_pending_index >= 0 else ("Випустити" if catch_pending_index == -2 else "Продовжити")
	if catch_pending_index == -2:
		catch_release_button.hide()
	var picture_key: String = landed_picture_key(entry, catch_pending_entry, catalog.data.fish.size())
	catch_picture.texture = menu_icon(picture_key) if not picture_key.is_empty() else null
	catch_picture.visible = catch_picture.texture != null
	catch_summary.text = result_text
	catch_dialog.popup_centered()

func setup_keepnet(row: Container) -> void:
	keepnet_button = Button.new()
	keepnet_button.custom_minimum_size.y = 44
	keepnet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(keepnet_button)
	keepnet_dialog = MenuPage.new()
	keepnet_dialog.title = "Садок"
	keepnet_dialog.ok_button_text = "Закрити"
	add_child(keepnet_dialog)
	var column := VBoxContainer.new()
	keepnet_dialog.add_child(column)
	keepnet_summary = Label.new()
	column.add_child(keepnet_summary)
	keepnet_fill_bar = ProgressBar.new()
	keepnet_fill_bar.custom_minimum_size.y = 22
	keepnet_fill_bar.show_percentage = true
	column.add_child(keepnet_fill_bar)
	keepnet_filter = OptionButton.new()
	keepnet_filter.custom_minimum_size.y = 48
	for title in ["Звичайна риба", "Трофеї"]:
		keepnet_filter.add_item(title)
	column.add_child(keepnet_filter)
	add_mobile_filter_tabs(column, keepnet_filter, ["Звичайні", "Трофеї"])
	keepnet_filter.item_selected.connect(func(_index: int): refresh_keepnet_list())
	keepnet_empty_label = Label.new()
	keepnet_empty_label.text = "У цій категорії поки немає риби"
	keepnet_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(keepnet_empty_label)
	keepnet_list = MenuCards.new()
	configure_menu_icon_list(keepnet_list)
	keepnet_list.custom_minimum_size = Vector2(280, 220)
	column.add_child(keepnet_list)
	keepnet_selected_detail = Label.new()
	keepnet_selected_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(keepnet_selected_detail)
	release_button = Button.new()
	release_button.text = "Випустити вибрану рибу"
	release_button.disabled = true
	column.add_child(release_button)
	keepnet_list.item_selected.connect(func(index: int):
		release_button.disabled = selected_keepnet_index() < 0 or cast_state != CastState.IDLE
		keepnet_selected_detail.text = keepnet_list.get_item_text(index)
		refresh_trophy_sale_button()
	)
	keepnet_list.selection_cleared.connect(func():
		release_button.disabled = true
		keepnet_selected_detail.text = "Обери рибу для окремої дії"
		refresh_trophy_sale_button()
	)
	release_button.pressed.connect(release_selected_fish)
	sell_button = Button.new()
	style_primary_action(sell_button)
	sell_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(sell_button)
	sell_button.pressed.connect(sell_all_fish)
	trophy_sale_button = Button.new()
	column.add_child(trophy_sale_button)
	trophy_sale_button.pressed.connect(sell_selected_trophy)
	setup_orders(column)
	keepnet_button.pressed.connect(func():
		update_keepnet()
		keepnet_dialog.popup_centered()
	)
	update_keepnet()

func update_keepnet() -> void:
	var kg: float = float(keepnet_mass(keepnet)) / 1000.0
	var capacity_kg: float = float(keepnet_capacity_g()) / 1000.0
	keepnet_button.text = "Садок %.1f/%.0f" % [kg, capacity_kg]
	var value: int = keepnet_sale_value()
	var trophy_total: int = 0
	var trophy_count: int = 0
	for item in keepnet:
		trophy_total += keepnet_item_trophy_value(item)
		if bool(item.get("trophy", false)):
			trophy_count += 1
	keepnet_summary.text = "%s\nРиб: %d · Трофеїв: %d\n%.3f / %.0f кг · Улов: %.0f грн\nБаланс: %.2f грн" % [str(catalog.data.keepnets[keepnet_tier][0]), keepnet.size(), trophy_count, kg, capacity_kg, float(value + trophy_total) / 100.0, float(lab_money_cents) / 100.0]
	keepnet_fill_bar.max_value = maxf(1.0, capacity_kg)
	keepnet_fill_bar.value = kg
	sell_button.text = "Продати звичайну рибу · %.0f грн" % (float(value) / 100.0)
	sell_button.disabled = keepnet.is_empty() or value <= 0 or cast_state != CastState.IDLE
	refresh_keepnet_list()
	if cast_state == CastState.IDLE:
		save_native_progress()

static func filtered_keepnet_indices(entries: Array[Dictionary], filter: int) -> Array[int]:
	var result: Array[int] = []
	for i in range(entries.size()):
		var trophy: bool = bool(entries[i].get("trophy", false))
		if filter == 0 or (filter == 1 and not trophy) or (filter == 2 and trophy):
			result.append(i)
	return result

func selected_keepnet_index() -> int:
	var selected: PackedInt32Array = keepnet_list.get_selected_items()
	if selected.is_empty() or selected[0] >= keepnet_visible_indices.size():
		return -1
	var index: int = keepnet_visible_indices[selected[0]]
	return index if index >= 0 and index < keepnet.size() else -1

func refresh_keepnet_list() -> void:
	keepnet_list.clear()
	keepnet_visible_indices = filtered_keepnet_indices(keepnet, keepnet_filter.selected + 1)
	release_button.disabled = true
	for index in keepnet_visible_indices:
		var entry: Dictionary = keepnet[index]
		var fish_id: int = int(entry["id"])
		var trophy_text: String = " · Трофей" if bool(entry["trophy"]) else ""
		var value: int = keepnet_item_trophy_value(entry)
		if value <= 0 and fish_id >= 0 and fish_id < catalog.data.fish.size():
			value = sale_value_cents(catalog.data.fish[fish_id], int(entry["grams"]), bool(entry.get("lawful_at_capture", false)))
		keepnet_list.add_item("%s · %.3f кг%s · %.0f грн" % [str(entry["name"]), float(entry["grams"]) / 1000.0, trophy_text, float(value) / 100.0], menu_icon("f"+str(fish_id)))
	keepnet_empty_label.visible = keepnet_visible_indices.is_empty()
	keepnet_list.visible = not keepnet_visible_indices.is_empty()
	keepnet_selected_detail.text = "" if keepnet_visible_indices.is_empty() else "Обери рибу для окремої дії"
	keepnet_selected_detail.visible = not keepnet_visible_indices.is_empty()
	refresh_trophy_sale_button()

func release_selected_fish() -> void:
	if cast_state != CastState.IDLE:
		return
	var index: int = selected_keepnet_index()
	if index >= 0 and index < keepnet.size():
		var item: Dictionary = keepnet[index]
		track_release(catalog.data.fish[int(item["id"])], int(item["grams"]), int(item.get("location", -1)))
		keepnet.remove_at(index)
		unlock_ready_achievements()
		update_keepnet()
		cast_button.text = "Закинути вудочку"

# Alternative to Android's native file picker, which can return an
# inaccessible filesystem path instead of the granted document URI.
func import_clipboard_save() -> void:
	var raw: PackedByteArray = DisplayServer.clipboard_get().to_utf8_buffer()
	var result: Dictionary = LegacySave.parse(raw)
	if not result.ok:
		import_status.text = "Буфер обміну: " + str(result.error)
		return
	var path: String = "user://legacy-import-" + str(result.sha256) + ".json"
	if FileAccess.file_exists(path):
		if LegacySave.read_bytes(path) != raw:
			import_status.text = "Не вдалося перевірити локальну копію."
			return
	else:
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out == null:
			import_status.text = "Не вдалося створити локальну копію."
			return
		out.store_buffer(raw)
		out.flush()
		out.close()
		if LegacySave.read_bytes(path) != raw:
			import_status.text = "Не вдалося перевірити локальну копію."
			return
	preview_legacy_import(path)

func preview_legacy_import(path: String):
	selected_save_path = ""
	selected_save_hash = ""
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null:
		import_status.text = "Android не дозволив прочитати файл. Відкрий JSON у редакторі, скопіюй весь текст і натисни «Вставити JSON з буфера обміну»."
		return
	var bytes: int = source.get_length()
	source.close()
	if bytes == 0:
		import_status.text = "Файл має 0 байт або Android не передав вміст. Перевір розмір у файловому менеджері або скористайся вставленням JSON."
		return
	var result := LegacySave.preview(path)
	if not result.ok:
		import_status.text = result.error
		return
	selected_save_path = path
	selected_save_hash = result.sha256
	import_confirm.dialog_text = LegacySave.summary(result.data).replace(" | ", "\n") + "\n\nСтворимо архів і резервну копію. Прогрес Godot буде замінено підтримуваними даними. Стара гра не зміниться."
	var available := get_viewport_rect().size
	var dialog_width := mini(360, maxi(240, floori(available.x - 36.0)))
	var dialog_height := mini(380, floori(available.y * 0.8))
	import_confirm.popup_centered(Vector2i(dialog_width, dialog_height))

func archive_legacy_import():
	if selected_save_path.is_empty():
		return
	var result: Dictionary = migration.activate(selected_save_path, selected_save_hash)
	selected_save_path = ""
	selected_save_hash = ""
	if not result.ok:
		import_status.text = result.error
		return
	refresh_progress_status()
	if not native_save_enabled:
		import_status.text = "Архів збережено. Автозапис Godot заблокований; імпорт не застосовано."
		return
	var candidate: Dictionary = convert_legacy_progress(result["data"])
	if candidate.is_empty() or not validate_native_state(candidate):
		import_status.text = "Архів збережено. Несумісні дані; поточний прогрес не змінено."
		return
	var previous: Dictionary = native_snapshot()
	var backup_raw: String = NativeSave.encode(previous)
	var root: String = "user://native_before_import"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) != OK:
		import_status.text = "Не вдалося створити резервну копію. Імпорт скасовано."
		return
	var backup_path: String = root.path_join(backup_raw.sha256_text() + ".json")
	if FileAccess.file_exists(backup_path):
		if NativeSave.read_raw(backup_path) != backup_raw:
			import_status.text = "Резервна копія пошкоджена. Імпорт скасовано."
			return
	elif not NativeSave.write_verified(backup_path, backup_raw):
		import_status.text = "Не вдалося перевірити резервну копію. Імпорт скасовано."
		return
	if not NativeSave.save(candidate):
		import_status.text = "Не вдалося записати новий прогрес. Архів збережено."
		return
	native_save_enabled = false
	if not apply_native_state(candidate):
		NativeSave.save(previous)
		apply_native_state(previous)
		native_save_enabled = true
		import_status.text = "Конвертація не застосована."
		return
	native_save_enabled = true
	save_native_progress()
	import_status.text = "Підтримуваний прогрес перенесено. Решта даних збережена в архіві."

func release_ros_details() -> void:
	if not river_scene_ready or cast_state!=CastState.IDLE:
		return
	leave_dive()
	shared_rig_active = false
	ros_bait_point = Vector3.INF
	if ros_dive!=null:
		ros_dive.observer.free()
		ros_dive = null
	if is_instance_valid(ros_shoals):
		ros_shoals.free()
		ros_shoals = null
	if is_instance_valid(world_fishing_rig):
		world_fishing_rig.free()
		world_fishing_rig = null
	river_scene.park_location()

func show_location_preview(id: int, texture: Texture2D = null):
	if texture == null:
		texture = catalog.location_texture(id)
	if texture != null:
		photo = texture
		if id!=0 and river_scene_ready and not river_scene.parked:
			release_ros_details()
		if is_instance_valid(home_hero) and lab_home_background==null:
			home_hero.texture = photo
		if is_instance_valid(profile_banner):
			profile_banner.texture = photo
		for backdrop in menu_backdrops:
			if is_instance_valid(backdrop):
				backdrop.texture = photo
		active_location_id = id
		if depth_picker != null:
			refresh_depth_limit()
		water_outline = read_water_outline(catalog.scenes[id])
		if cast_state == CastState.IDLE and cast_button != null:
			cast_button.text = "Закинути вудочку"
		queue_redraw()
		save_native_progress()

func refresh_progress_status():
	var state: Dictionary = migration.snapshot()
	progress_status.text = "Архів старої гри: відсутній." if state.is_empty() else "Архів старої гри: " + LegacySave.summary(state)


# Native gameplay state is independent of immutable imported legacy archives.
func native_snapshot() -> Dictionary:
	var state: Dictionary = {}
	for key in NATIVE_FIELDS:
		var value: Variant = get(key)
		state[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	return state

static func valid_native_int(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high

static func valid_native_number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high

func validate_native_inventory(owned: Dictionary, condition: Dictionary, selections: Dictionary, sizes: Dictionary) -> bool:
	for key in sizes:
		if not owned.get(key) is Array or not condition.get(key) is Dictionary:
			return false
		var items: Array = owned[key]
		var wear: Dictionary = condition[key]
		var count: int = int(sizes[key])
		if items.is_empty() or items.size() > count or wear.size() != items.size() or not valid_native_int(selections.get(key), 0, count - 1) or not items.has(selections.get(key)):
			return false
		var seen: Dictionary = {}
		for id in items:
			if not valid_native_int(id, 0, count - 1) or seen.has(id) or not valid_native_int(wear.get(id), 0, 100):
				return false
			seen[id] = true
	return true


func validate_native_state(state: Dictionary) -> bool:
	if not state.get("player_name") is String or str(state["player_name"]).strip_edges().is_empty() or str(state["player_name"]).length() > 24 or not valid_native_int(state.get("player_avatar"), 0, 5):
		return false
	if not valid_game_settings(state.get("game_settings")):
		return false
	if not validate_sonar_population(state.get("sonar_owned"), state.get("sonar_active"), state.get("fish_population")):
		return false
	if not validate_research_state(state.get("research_days"), state.get("prut_quest")):
		return false
	if not validate_artifact_state(state.get("artifact_state")):
		return false
	for key in NATIVE_FIELDS:
		if not state.has(key) or typeof(state[key]) != typeof(native_save_schema[key]):
			return false
	if not valid_native_int(state["lab_money_cents"], 0, 1000000000000000) or not valid_native_int(state["lab_xp"], 0, lab_xp_threshold(100)):
		return false
	if not valid_native_int(state["active_location_id"], 0, catalog.data.locations.size() - 1):
		return false
	var seen_locations: Dictionary = {}
	for id in state["level_location_pass"]:
		if not valid_native_int(id, 0, catalog.data.locations.size() - 1) or seen_locations.has(id):
			return false
		seen_locations[id] = true
	if not valid_native_int(state["keepnet_tier"], 0, catalog.data.keepnets.size() - 1) or not valid_native_number(state["selected_depth"], 0.2, 100.0):
		return false
	if state["spin_mode"] and state["feeder_mode"]:
		return false
	if not valid_native_number(state["permit_clock"], 0.0, 1.0e12):
		return false
	for key in state["permit_until"]:
		if not PERMIT_NAMES.has(key) or not valid_native_number(state["permit_until"][key], 0.0, 1.0e12):
			return false
	if state["bait_stock"].size() != catalog.data.baits.size() or not state["bait_stock"].has(state["selected_bait"]):
		return false
	for bait in catalog.data.baits:
		if not valid_native_int(state["bait_stock"].get(str(bait[0])), 0, 9999):
			return false
	if state["feed_stock"].size() != catalog.data.feeds.size() or not valid_native_int(state["feed_index"], 0, catalog.data.feeds.size() - 1):
		return false
	for amount in state["feed_stock"]:
		if not valid_native_int(amount, 0, 9999):
			return false
	var sizes: Dictionary = {}
	for key in TACKLE_KEYS:
		sizes[key] = catalog.data.gear[key].size()
	if not validate_native_inventory(state["owned_tackle"], state["tackle_condition"], state["tackle_selection"], sizes):
		return false
	if not validate_native_inventory(state["spin_owned"], state["spin_condition"], {"spinRod": state["spin_rod_index"], "spinLure": state["spin_lure_index"]}, {"spinRod": catalog.data.spinRods.size(), "spinLure": catalog.data.spinLures.size()}):
		return false
	if not validate_native_inventory(state["feeder_owned"], state["feeder_condition"], {"feederRod": state["feeder_rod_index"], "basket": state["feeder_basket_index"]}, {"feederRod": catalog.data.feederRods.size(), "basket": catalog.data.baskets.size()}):
		return false
	var mass: int = 0
	for item in state["keepnet"]:
		if not item is Dictionary or not valid_native_int(item.get("id"), 0, catalog.data.fish.size() - 1) or not valid_native_int(item.get("grams"), 1, 500000):
			return false
		if not item.get("name") is String or not item.get("trophy") is bool:
			return false
		if item.has("lawful_at_capture") and not item["lawful_at_capture"] is bool:
			return false
		if item.has("location") and not valid_native_int(item["location"], -1, catalog.data.locations.size() - 1):
			return false
		if sale_value_cents(catalog.data.fish[int(item["id"])], int(item["grams"]), bool(item.get("lawful_at_capture", false))) <= 0:
			return false
		mass += int(item["grams"])
	if mass > roundi(float(catalog.data.keepnets[int(state["keepnet_tier"])][1]) * 1000.0):
		return false
	for id in state["catch_records"]:
		var item: Variant = state["catch_records"][id]
		if not valid_native_int(id, 0, catalog.data.fish.size() - 1) or not item is Dictionary:
			return false
		if catalog.data.fish[id].get("permit") == "trash":
			return false
		for key in ["count", "max_grams", "total_grams", "trophies"]:
			if not valid_native_int(item.get(key), 0, 1000000000000000):
				return false
		if item["count"] < 1 or item["max_grams"] < 1 or item["total_grams"] < item["max_grams"] or item["trophies"] > item["count"]:
			return false
	for key in state["player_stats"]:
		if not key is String or not valid_native_int(state["player_stats"][key], 0, 1000000000000000):
			return false
	if state["order_active"].size() > 3:
		return false
	var active: Dictionary = {}
	for id in state["order_active"]:
		if not valid_native_int(id, 0, catalog.data.orders.size() - 1) or active.has(id):
			return false
		active[id] = true
	for id in state["order_counts"]:
		if not valid_native_int(id, 0, catalog.data.orders.size() - 1) or not valid_native_int(state["order_counts"][id], 1, 1000000000):
			return false
	for key in ["achievement_unlocked", "achievement_claimed"]:
		for id in state[key]:
			if not valid_native_int(id, 0, catalog.data.achievements.size() - 1) or not state[key][id] is bool or not state[key][id]:
				return false
	for id in state["achievement_claimed"]:
		if not state["achievement_unlocked"].has(id):
			return false
	return true

func apply_native_state(state: Dictionary) -> bool:
	# Additive schema upgrade for existing native LAB saves.
	state = state.duplicate(true)
	if not state.has("player_name"):
		state["player_name"] = "Рибалка"
	if not state.has("player_avatar"):
		state["player_avatar"] = 0
	for key in ["artifact_state", "research_days", "prut_quest", "sonar_owned", "sonar_active", "fish_population"]:
		if not state.has(key):
			var default_value: Variant = native_save_schema[key]
			state[key] = default_value.duplicate(true) if default_value is Dictionary or default_value is Array else default_value
	if not state.has("game_settings"):
		state["game_settings"] = native_save_schema["game_settings"].duplicate(true)
	# Pre-level-gating LAB saves retain their current location, even below its new unlock.
	if not state.has("level_location_pass"):
		state["level_location_pass"] = [state.get("active_location_id", 0)]
	# Existing LAB saves predate float inventory; upgrade only missing entries.
	for key in ["owned_tackle", "tackle_selection", "tackle_condition"]:
		if state.get(key) is Dictionary and not state[key].has("float"):
			var default_float: Variant = native_save_schema[key]["float"]
			state[key]["float"] = default_float.duplicate(true) if default_float is Dictionary or default_float is Array else default_float
	if not validate_native_state(state):
		return false
	# UI refresh invokes save hooks. Never commit a partially applied snapshot.
	var was_enabled: bool = native_save_enabled
	native_save_enabled = false
	for key in NATIVE_FIELDS:
		var value: Variant = state[key]
		# Retain the target typed arrays even if an older decoder returns plain arrays.
		if value is Array:
			var target: Array = get(key)
			target.assign(value)
		elif value is Dictionary:
			set(key, value.duplicate(true))
		else:
			set(key, value)
	apply_game_settings()
	location_picker.select(active_location_id)
	show_location_preview(active_location_id)
	for i in range(catalog.data.baits.size()):
		if str(catalog.data.baits[i][0]) == selected_bait:
			bait_picker.select(i)
			break
	for key in TACKLE_KEYS:
		var picker: OptionButton = tackle_pickers[key]
		picker.select(int(tackle_selection[key]))
	spin_rod_picker.select(spin_rod_index)
	spin_lure_picker.select(spin_lure_index)
	feeder_rod_picker.select(feeder_rod_index)
	feeder_basket_picker.select(feeder_basket_index)
	feed_picker.select(feed_index)
	var method: int = 1 if spin_mode else 2 if feeder_mode else 0
	method_picker.select(method)
	select_method(method)
	refresh_bait_picker()
	refresh_tackle_unlocks()
	refresh_spin_inventory()
	refresh_feeder_inventory()
	refresh_feed_picker()
	refresh_depth_limit()
	update_tackle_summary()
	update_keepnet()
	native_save_enabled = was_enabled
	return true

func restore_native_progress() -> void:
	var result: Dictionary = NativeSave.load()
	var status: String = str(result["status"])
	if status == "missing":
		native_save_enabled = true
		save_native_progress()
	elif status in ["primary", "backup", "checkpoint"] and apply_native_state(result["state"]):
		native_save_enabled = true
		native_save_label.text = "Прогрес відновлено з резервної копії." if status != "primary" else "Прогрес Godot завантажено."
	else:
		native_save_enabled = false
		native_save_label.text = "Збереження несумісне або пошкоджене. Автозапис заблоковано."

func save_native_progress() -> bool:
	if not native_save_enabled:
		return false
	native_save_elapsed = 0.0
	var state: Dictionary = native_snapshot()
	if validate_native_state(state) and NativeSave.save(state):
		native_save_label.text = "Прогрес Godot збережено."
		return true
	native_save_label.text = "Не вдалося записати прогрес Godot."
	return false

func verify_native_gameplay_save() -> void:
	var initial: Dictionary = native_snapshot()
	assert(validate_native_state(initial), "Initial native state")
	var sample: Dictionary = initial.duplicate(true)
	sample["lab_money_cents"] = 12345
	sample["player_name"] = "Тестовий рибалка"
	sample["player_avatar"] = 4
	sample["lab_xp"] = 1000
	sample["bait_stock"][selected_bait] = 17
	sample["feed_stock"][0] = 8
	sample["permit_until"]["Сом"] = 4320.0
	sample["order_active"].append(0)
	sample["achievement_unlocked"][0] = true
	sample["achievement_claimed"][0] = true
	record_catch(sample["catch_records"], catalog.data.fish[0], 500)
	assert(append_keepnet(sample["keepnet"], catalog.data.fish[0], 500, 30000), "Test catch")
	var decoded: Dictionary = NativeSave.decode(NativeSave.encode(sample))
	assert(validate_native_state(decoded), "Encoded gameplay state")
	assert(apply_native_state(decoded), "Restore gameplay state")
	assert(native_snapshot() == sample, "Complete state round trip")
	var broken: Dictionary = sample.duplicate(true)
	broken["lab_money_cents"] = -1
	assert(not apply_native_state(broken) and lab_money_cents == 12345, "Rejected state is non-mutating")
	assert(apply_native_state(initial), "Restore clean test state")
	var old_schema: Dictionary = initial.duplicate(true)
	old_schema.erase("level_location_pass")
	old_schema["active_location_id"] = 19
	assert(apply_native_state(old_schema), "Upgrade old native location access")
	assert(level_location_pass.has(19) and location_allowed(19, 0, 0, level_location_pass), "Preserve old current location")
	assert(apply_native_state(initial), "Restore after location upgrade")
	print("NATIVE_GAMEPLAY_SAVE_PASS")

# Legacy saves contain maximum weights, not per-species lifetime counts.
# Aggregate offsets retain known totals without inventing detailed catch history.
func lifetime_catch_totals() -> Dictionary:
	var totals: Dictionary = catch_totals(catch_records)
	totals["count"] += int(player_stats.get("legacy_count_offset", 0))
	totals["grams"] += int(player_stats.get("legacy_grams_offset", 0))
	totals["trophies"] += int(player_stats.get("legacy_trophy_offset", 0))
	return totals

static func legacy_count(value: Variant, ceiling: int = 1000000000) -> int:
	if not LegacySave.number(value) or float(value) < 0.0:
		return 0
	return int(minf(floor(float(value)), float(ceiling)))

static func legacy_amount(value: Variant, scale: float) -> int:
	if not LegacySave.number(value) or float(value) < 0.0:
		return 0
	return roundi(minf(float(value) * scale, 1000000000000000.0))

func convert_legacy_progress(old: Dictionary) -> Dictionary:
	var state: Dictionary = native_save_schema.duplicate(true)
	state["lab_money_cents"] = legacy_amount(old.get("money"), 100.0)
	state["active_location_id"] = int(old["loc"])
	state["level_location_pass"] = []
	var passes: Variant = old.get("levelLocationPass", [old["loc"]])
	if passes is Array:
		for value in passes:
			if LegacySave.index_in(value, LOCATION_LEVELS.size()) and not state["level_location_pass"].has(int(value)):
				state["level_location_pass"].append(int(value))
	# Preserve the imported current location even after travelling away.
	if not state["level_location_pass"].has(int(old["loc"])):
		state["level_location_pass"].append(int(old["loc"]))
	state["selected_depth"] = clampf(float(old.get("depth", 1.5)), 0.3, 6.0) if LegacySave.number(old.get("depth")) else 1.5
	state["keepnet_tier"] = int(old.get("keepnet", 0)) if LegacySave.index_in(old.get("keepnet", 0), catalog.data.keepnets.size()) else 0
	if state["bait_stock"].has(old.get("selected", "")):
		state["selected_bait"] = old["selected"]
	for bait in state["bait_stock"]:
		var stock: int = legacy_count(old["bait"].get(bait, 0), 100000)
		if stock > 9999:
			return {}
		state["bait_stock"][bait] = stock
	for i in range(catalog.data.feeds.size()):
		var feeds: Variant = old.get("groundbait", [])
		var amount: int = legacy_count(feeds[i], 100000) if feeds is Array and i < feeds.size() else 0
		if amount > 9999:
			return {}
		state["feed_stock"][i] = amount
	state["feed_index"] = int(old["feedMix"]) if LegacySave.index_in(old.get("feedMix"), catalog.data.feeds.size()) else 0
	var conditions: Variant = old.get("condition", {})
	for key in TACKLE_KEYS:
		if key == "float" and (not old["items"].has(key) or not old["owned"].has(key) or not old["wear"].has(key)):
			continue
		var items: Array[int] = []
		var wear: Dictionary = {}
		var selected: int = int(old["items"][key])
		for value in old["owned"][key]:
			var id: int = int(value)
			if not items.has(id):
				items.append(id)
		if not items.has(selected):
			items.append(selected)
		for id in items:
			var value: Variant = 100
			if conditions is Dictionary and conditions.get(key) is Dictionary:
				value = conditions[key].get(str(id), 100)
			if id == selected:
				value = old["wear"][key]
			wear[id] = clampi(roundi(float(value)), 0, 100) if LegacySave.number(value) else 100
		state["owned_tackle"][key] = items
		state["tackle_selection"][key] = selected
		state["tackle_condition"][key] = wear
	# The LAB grants starter spin/feeder pairs. Preserve owned rods and baskets
	# where representable; old lure quantities and separate kits remain archived.
	for spec in [["spinOwned", "spinWear", "spinRod", "spin_owned", "spin_condition", "spin_rod_index", catalog.data.spinRods.size()], ["feederOwned", "feederWear", "feederRod", "feeder_owned", "feeder_condition", "feeder_rod_index", catalog.data.feederRods.size()], ["basketOwned", "", "basket", "feeder_owned", "feeder_condition", "feeder_basket_index", catalog.data.baskets.size()]]:
		var source: Variant = old.get(spec[0], [])
		if not source is Array or source.is_empty():
			continue
		var ids: Array[int] = []
		var wear: Dictionary = {}
		for value in source:
			if not LegacySave.index_in(value, int(spec[6])):
				return {}
			var id: int = int(value)
			if ids.has(id):
				continue
			ids.append(id)
			var values: Variant = old.get(spec[1], [])
			wear[id] = clampi(roundi(float(values[id])), 0, 100) if values is Array and id < values.size() and LegacySave.number(values[id]) else 100
		state[spec[3]][spec[2]] = ids
		state[spec[4]][spec[2]] = wear
		var chosen: Variant = old.get(spec[2], ids[0])
		state[spec[5]] = int(chosen) if LegacySave.index_in(chosen, int(spec[6])) and ids.has(int(chosen)) else ids[0]
	state["permit_clock"] = maxf(0.0, float(old.get("permitClock", 0))) if LegacySave.number(old.get("permitClock")) else 0.0
	var until: Variant = old.get("permitUntil")
	for name in PERMIT_NAMES:
		if until is Dictionary:
			if LegacySave.number(until.get(name)) and float(until[name]) >= 0:
				state["permit_until"][name] = float(until[name])
		elif old["permits"].has(name):
			state["permit_until"][name] = state["permit_clock"] + PERMIT_DURATION
	for id in range(catalog.data.fish.size()):
		var entry: Dictionary = catalog.data.fish[id]
		var weight: Variant = old["records"].get(str(id))
		if entry.get("permit") != "trash" and LegacySave.number(weight) and float(weight) > 0:
			record_catch(state["catch_records"], entry, maxi(1, legacy_amount(weight, 1000.0)))
	for item in old["bag"]:
		if not LegacySave.index_in(item["id"], catalog.data.fish.size()):
			return {}
		var entry: Dictionary = catalog.data.fish[int(item["id"])]
		var grams: int = maxi(1, legacy_amount(item["w"], 1000.0))
		if sale_value_cents(entry, grams, true) <= 0:
			return {}
		if not append_keepnet(state["keepnet"], entry, grams, roundi(float(catalog.data.keepnets[state["keepnet_tier"]][1]) * 1000.0)):
			return {}
		state["keepnet"].back()["lawful_at_capture"] = true
		state["keepnet"].back()["location"] = int(item["loc"]) if LegacySave.index_in(item.get("loc"), catalog.data.locations.size()) else -1
	var totals: Dictionary = catch_totals(state["catch_records"])
	var stats: Dictionary = state["player_stats"]
	stats["legacy_count_offset"] = maxi(0, legacy_count(old.get("caught")) - int(totals["count"]))
	stats["legacy_grams_offset"] = maxi(0, legacy_amount(old.get("total"), 1000.0) - int(totals["grams"]))
	stats["legacy_trophy_offset"] = maxi(0, legacy_count(old.get("trophyCount")) - int(totals["trophies"]))
	stats["legacy_income_cents"] = legacy_amount(old.get("earned"), 100.0)
	stats.erase("visited_0")
	stats["visited_" + str(int(old["loc"]))] = 1
	for pair in [["spinOwned", "spin_purchased"], ["feederOwned", "feeder_purchased"]]:
		var owned: Variant = old.get(pair[0], [])
		if owned is Array and not owned.is_empty():
			stats[pair[1]] = 1
	if LegacySave.number(old.get("xp")):
		state["lab_xp"] = legacy_count(old["xp"], lab_xp_threshold(100))
	else:
		state["lab_xp"] = mini(lab_xp_threshold(100), roundi(5.0 * legacy_count(old.get("caught")) + 2.0 * legacy_amount(old.get("total"), 1000.0) / 1000.0 + 75.0 * state["catch_records"].size() + 100.0 * int(totals["trophies"])))
	var counters: Variant = old.get("achievementStats", {})
	if counters is Dictionary:
		var mapping: Dictionary = {"released": "released", "releaseTrophy": "released_trophies", "prutReleased": "prut_released", "protectedReleased": "protected_released", "lineBreaks": "breaks", "trash": "trash", "cans": "trash_21", "anchors": "trash_23", "repairs": "paid_repairs", "feed": "feed", "tiny": "tiny", "starterTrophy": "starter_trophy"}
		mapping.merge({"precision":"precision", "lowLine":"low_line", "streak":"streak", "bestStreak":"best_streak", "trashStreak":"trash_streak", "bestTrashStreak":"best_trash_streak", "lost":"lost", "boots":"trash_22", "worms":"worms", "night":"night", "rain":"rain", "fogDawnTrophy":"fog_dawn_trophy", "dawn":"dawn", "dusk":"dusk", "clear":"clear", "fog":"fog", "cloud":"cloud", "midnightTrophy":"midnight_trophy"})
		for key in mapping:
			stats[mapping[key]] = legacy_count(counters.get(key))
		for spec in [["visited", "visited_", 20], ["spots", "spot_", 20], ["waters", "water_", 5], ["baits", "bait_", catalog.data.baits.size()], ["dawnWaters", "dawn_water_", 5]]:
			var values: Variant = counters.get(spec[0], [])
			if values is Array:
				for value in values:
					if LegacySave.index_in(value, int(spec[2])):
						stats[str(spec[1]) + str(int(value))] = 1
		stats["best_streak"] = maxi(int(stats["best_streak"]), int(stats["streak"]))
		stats["best_trash_streak"] = maxi(int(stats["best_trash_streak"]), int(stats["trash_streak"]))
		for i in range(3):
			var method: String = ["float", "spin", "feeder"][i]
			for key in ["modes", "trophyModes"]:
				var values: Variant = counters.get(key)
				if values is Array and i < values.size():
					stats[("caught_" if key == "modes" else "trophy_") + method] = legacy_count(values[i])
	var orders: Variant = old.get("orderState", {})
	if orders is Dictionary:
		stats["orders_completed"] = legacy_count(orders.get("completed"))
		var active: Variant = orders.get("active", [])
		if active is Array:
			for value in active:
				if LegacySave.index_in(value, catalog.data.orders.size()) and order_valid(int(value)) and not state["order_active"].has(int(value)) and state["order_active"].size() < 3 and (int(value) != 19 or orders.get("catalogVersion") == 2):
					state["order_active"].append(int(value))
		var counts: Variant = orders.get("counts", {})
		if counts is Dictionary:
			for id in range(catalog.data.orders.size()):
				var n: int = legacy_count(counts.get(str(id)))
				if n > 0:
					state["order_counts"][id] = n
	for key in ["achievementUnlocked", "achievementClaims"]:
		var ids: Variant = old.get(key, [])
		if ids is Array:
			for value in ids:
				if LegacySave.index_in(value, catalog.data.achievements.size()):
					state["achievement_unlocked"][int(value)] = true
					if key == "achievementClaims":
						state["achievement_claimed"][int(value)] = true
	state["artifact_state"] = convert_legacy_artifacts(old.get("artifacts"), float(state["permit_clock"]))
	convert_legacy_research(old, state)
	convert_legacy_sonar_population(old, state)
	state["game_settings"] = import_game_settings(old)
	return state

# Reproduce the legacy normalization of the expedition, without paying any
# rewards again. Original income is already included in legacy earned totals.
func convert_legacy_artifacts(source: Variant, clock: float) -> Dictionary:
	var result: Dictionary = native_save_schema["artifact_state"].duplicate(true)
	if not source is Dictionary:
		return result
	var found: Variant = source.get("found", {})
	if found is Dictionary:
		for item in artifact_data["artifacts"]:
			var id: int = int(item["id"])
			var n: int = legacy_count(found.get(str(id), found.get(id, 0)), 999)
			if n > 0:
				result["found"][id] = n if int(item["rarity"]) < 2 and not bool(item["story"]) else 1
	var requested: int = legacy_count(source.get("chapter"), 5)
	var done: int = 0
	while done < requested and artifact_chapter_ready(done, result["found"]):
		done += 1
	result["chapter"] = done
	var magnets: Variant = source.get("magnets", [])
	if magnets is Array:
		for id in magnets:
			if LegacySave.index_in(id, 4) and not result["magnets"].has(int(id)):
				result["magnets"].append(int(id))
	if done == 5:
		result["magnets"].append(4)
	var equipped: Variant = source.get("equip", -1)
	if LegacySave.index_in(equipped, 5) and result["magnets"].has(int(equipped)):
		result["equip"] = int(equipped)
	result["rope"] = source.get("rope", false) == true
	result["survey"] = source.get("survey", false) == true
	var wear: Variant = source.get("wear", 100)
	result["wear"] = roundi(clampf(float(wear), 0.0, 100.0)) if LegacySave.number(wear) else 100
	var collections: Variant = source.get("collections", [])
	if collections is Array:
		for id in collections:
			if not LegacySave.index_in(id, 5) or result["collections"].has(int(id)):
				continue
			var complete: bool = true
			for item in artifact_data["artifacts"]:
				if int(item["c"]) == int(id) and not result["found"].has(int(item["id"])):
					complete = false
			if complete:
				result["collections"].append(int(id))
	var misses: Variant = source.get("misses", [])
	if misses is Array:
		for i in range(mini(10, misses.size())):
			result["misses"][i] = legacy_count(misses[i], 8)
	result["attempts"] = legacy_count(source.get("attempts"), 1000000000000000)
	result["museumDay"] = floori(clock / 1440.0)
	var old_day: Variant = source.get("museumDay", -1)
	if LegacySave.number(old_day) and float(old_day) == float(result["museumDay"]):
		result["museumRepeats"] = legacy_count(source.get("museumRepeats"), 120)
	result["museumPaid"] = legacy_count(source.get("museumPaid"), 1000000000000000)
	return result

func verify_legacy_conversion() -> void:
	var old: Dictionary = {"money": 123456.0, "xp": 1200.0, "loc": 5.0, "items": {}, "wear": {}, "owned": {}, "bait": {"Хробак": 17.0}, "records": {"0": 1.25}, "bag": [{"id": 0.0, "w": 1.25, "loc": 0.0}], "permits": [], "caught": 20.0, "total": 15.0, "achievementClaims": [0.0], "achievementUnlocked": [0.0], "orderState": {"catalogVersion": 2, "active": [0.0], "completed": 3.0, "counts": {"0": 3.0}}}
	for key in TACKLE_KEYS:
		old["items"][key] = 0.0
		old["wear"][key] = 75.0
		old["owned"][key] = [0.0]
	var state: Dictionary = convert_legacy_progress(old)
	assert(validate_native_state(state), "Converted state validation")
	assert(state["level_location_pass"].has(5), "Imported current location pass")
	assert(state["lab_money_cents"] == 12345600 and state["lab_xp"] == 1200, "Preserve money and XP")
	assert(state["tackle_condition"]["rod"][0] == 75, "Preserve wear")
	assert(state["keepnet"][0]["grams"] == 1250 and state["catch_records"][0]["max_grams"] == 1250, "Preserve bag and record")
	assert(state["player_stats"]["legacy_count_offset"] == 19 and state["player_stats"]["legacy_grams_offset"] == 13750, "Preserve lifetime totals")
	assert(state["achievement_claimed"].has(0) and state["order_counts"][0] == 3, "Preserve claims and orders")
	assert(validate_native_state(NativeSave.decode(NativeSave.encode(state))), "Converted disk round trip")
	var old_artifacts: Dictionary = {"found": {"0": 4.0, "1": 2.0, "2": 1.0, "3": 1.0, "4": 8.0, "5": 2.0}, "chapter": 1.0, "magnets": [0.0, 1.0, 1.0, 4.0], "equip": 1.0, "rope": true, "survey": true, "wear": 62.0, "collections": [0.0, 1.0], "misses": [7.0, 2.0], "attempts": 35.0, "museumDay": 2.0, "museumRepeats": 9.0, "museumPaid": 2100.0}
	old["artifacts"] = old_artifacts
	old["permitClock"] = 2885.0
	old["earned"] = 4200.0
	var converted: Dictionary = convert_legacy_progress(old)
	assert(validate_native_state(converted), "Imported artifact state")
	var expedition: Dictionary = converted["artifact_state"]
	assert(expedition["chapter"] == 1 and expedition["collections"] == [0], "Preserve completed chapter and valid collection")
	assert(expedition["magnets"] == [0, 1] and expedition["equip"] == 1, "Preserve gear, reject unearned reward")
	assert(expedition["found"][0] == 4 and expedition["found"][4] == 1 and expedition["found"][5] == 1, "Original rarity limits")
	assert(expedition["wear"] == 62 and expedition["rope"] and expedition["survey"], "Preserve search kit")
	assert(expedition["museumRepeats"] == 9 and expedition["museumPaid"] == 2100 and expedition["misses"][0] == 7, "Preserve museum and pity counters")
	assert(converted["lab_money_cents"] == 12345600 and converted["player_stats"]["legacy_income_cents"] == 420000, "No duplicate reward")
	var expired: Dictionary = convert_legacy_artifacts(old_artifacts, 4320.0)
	assert(expired["museumDay"] == 3 and expired["museumRepeats"] == 0, "Previous day repeats reset")
	var finished: Dictionary = old_artifacts.duplicate(true)
	finished["chapter"] = 5
	finished["equip"] = 4
	for id in range(30):
		finished["found"][str(id)] = 1
	var complete: Dictionary = convert_legacy_artifacts(finished, 2885.0)
	assert(complete["chapter"] == 5 and complete["magnets"].has(4) and complete["equip"] == 4, "Keep unique story reward")
	assert(validate_artifact_state(complete), "Completed expedition validation")
	assert(validate_native_state(NativeSave.decode(NativeSave.encode(converted))), "Imported expedition disk round trip")
	old["owned"]["float"] = [0.0, 6.0]
	old["items"]["float"] = 6.0
	old["wear"]["float"] = 62.0
	var float_import: Dictionary = convert_legacy_progress(old)
	assert(validate_native_state(float_import) and float_import["tackle_selection"]["float"] == 6 and float_import["tackle_condition"]["float"][6] == 62, "Legacy float ownership and condition")
	# Exercise the later modules together using the same old save format.
	old["sonarOwned"] = [0.0, 2.0, 2.0]
	old["sonarActive"] = 2.0
	old["researchDays"] = {"1":{"day":2.0,"count":3.0}, "2":{"day":1.0,"count":4.0}, "3":{"day":2.0,"count":2.0}}
	old["levelLocationPass"] = [19.0, 19.0, 2.0]
	old["frameRate"] = 30.0
	old["vibrate"] = false
	old["musicVolume"] = 0.25
	old["permitUntil"] = {"Сом": 5000.0}
	old["population"] = {"0":{"at":2000.0,"schools":[{"id":0.0,"x":0.5,"y":0.5,"stock":0.45,"angle":1.25}]}}
	old["achievementStats"] = {"visited":[0.0,5.0,19.0],"waters":[0.0,2.0],"spots":[0.0,5.0],"baits":[0.0,1.0],"streak":5.0,"bestStreak":9.0,"lost":3.0}
	var full: Dictionary = convert_legacy_progress(old)
	assert(validate_native_state(full), "Combined legacy progress validates")
	assert(full["sonar_owned"] == [0,2] and full["sonar_active"] == 2, "Preserve sonar purchase and selection")
	assert(full["research_days"].has(1) and full["research_days"][1]["count"] == 3 and not full["research_days"].has(2), "Preserve current research only")
	assert(full["prut_quest"]["count"] == 2 and full["prut_quest"]["day"] == 2, "Preserve old Prut count")
	assert(full["level_location_pass"].has(19) and full["level_location_pass"].has(5), "Preserve legacy location access")
	assert(full["game_settings"]["frameRate"] == 30 and not full["game_settings"]["vibrate"] and is_equal_approx(float(full["game_settings"]["musicVolume"]), 0.25), "Preserve settings")
	assert(full["permit_until"]["Сом"] == 5000.0, "Preserve exact permit expiry")
	assert(full["fish_population"].has(0), "Imported population location exists")
	assert(full["fish_population"][0]["schools"].size() == 1 and is_equal_approx(float(full["fish_population"][0]["schools"][0]["stock"]), 0.45), "Preserve population stock")
	assert(full["player_stats"]["best_streak"] == 9 and full["player_stats"]["lost"] == 3 and unique_stat_count(full["player_stats"], "visited_", 20) == 3, "Preserve achievement statistics")
	assert(full["lab_money_cents"] == 12345600 and full["lab_xp"] == 1200, "No rewards on migration")
	assert(NativeSave.decode(NativeSave.encode(full)) == full, "Combined native encode/decode")
	assert(convert_legacy_progress(old) == full, "Repeat conversion does not accumulate rewards")
	print("LEGACY_EXTENDED_CONVERSION_PASS")
	print("LEGACY_ARTIFACT_CONVERSION_PASS")
	print("LEGACY_CONVERSION_PASS")

func validate_artifact_state(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for key in ["found", "chapter", "magnets", "equip", "rope", "survey", "wear", "collections", "misses", "attempts", "museumDay", "museumRepeats", "museumPaid"]:
		if not value.has(key):
			return false
	if not value["found"] is Dictionary or not value["magnets"] is Array or not value["collections"] is Array or not value["misses"] is Array:
		return false
	if not value["rope"] is bool or not value["survey"] is bool or not valid_native_int(value["wear"], 0, 100):
		return false
	if not valid_native_int(value["chapter"], 0, 5) or not valid_native_int(value["equip"], -1, 4):
		return false
	if value["equip"] != -1 and not value["magnets"].has(value["equip"]):
		return false
	var seen: Dictionary = {}
	for id in value["magnets"]:
		if not valid_native_int(id, 0, 4) or seen.has(id) or (id == 4 and value["chapter"] != 5):
			return false
		seen[id] = true
	for id in value["found"]:
		if not valid_native_int(id, 0, 29) or not valid_native_int(value["found"][id], 1, 999):
			return false
	if value["misses"].size() != 10:
		return false
	for n in value["misses"]:
		if not valid_native_int(n, 0, 8):
			return false
	for key in ["attempts", "museumDay", "museumRepeats", "museumPaid"]:
		if not valid_native_int(value[key], 0, 1000000000000000):
			return false
	seen.clear()
	for id in value["collections"]:
		if not valid_native_int(id, 0, 4) or seen.has(id):
			return false
		seen[id] = true
	return true

# Model reproduces the original sector/tool/depth/rarity selection, including
# guaranteed new discovery after seven misses if an undiscovered item remains.
static func artifact_roll(items: Array, found: Dictionary, sector: int, method: int, depth_band: int, power: float, misses: int, chance_roll: float, weighted_roll: float) -> int:
	var pool: Array = []
	var missing: Array = []
	for item in items:
		var id: int = int(item["id"])
		if int(item["c"]) != sector or bool(item["metal"]) != (method == 0):
			continue
		if not found.has(id):
			missing.append(item)
		if not found.has(id) or (int(item["rarity"]) < 2 and not bool(item["story"])):
			pool.append(item)
	var forced: bool = not missing.is_empty() and misses >= 7
	if pool.is_empty() or (not forced and chance_roll >= minf(0.72, (0.29 + depth_band * 0.035) * power)):
		return -1
	var candidates: Array = missing if forced else pool
	var weights: Array[float] = []
	var sum: float = 0.0
	for item in candidates:
		var weight: float = [1.0, 0.65, 0.38, 0.22, 0.12][int(item["rarity"])]
		weight *= 0.28 if found.has(int(item["id"])) else 1.0
		weight *= 1.9 if int(item["j"]) % 3 == depth_band else 0.8
		weights.append(weight)
		sum += weight
	var roll: float = clampf(weighted_roll, 0.0, 1.0) * sum
	for i in range(candidates.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return int(candidates[i]["id"])
	return int(candidates.back()["id"])

func artifact_purchase_price(id: int) -> int:
	if lab_level(lab_xp) < 50:
		return -1
	if id == 5:
		return -1 if artifact_state["rope"] else discounted_price(15000)
	if id == 6:
		return -1 if artifact_state["survey"] else discounted_price(52000)
	if id < 0 or id >= 4 or artifact_state["magnets"].has(id):
		return -1
	var entry: Dictionary = artifact_data["magnets"][id]
	return discounted_price(int(entry["price"]) * 100) if lab_level(lab_xp) >= int(entry["level"]) else -1

func artifact_shop_action() -> void:
	if cast_state != CastState.IDLE or lab_level(lab_xp) < 50:
		return
	var selected: PackedInt32Array = artifact_shop_list.get_selected_items()
	if selected.is_empty():
		return
	var id: int = selected[0]
	if id < 5 and artifact_state["magnets"].has(id):
		if lab_level(lab_xp) < int(artifact_data["magnets"][id]["level"]):
			return
		artifact_state["equip"] = id
	else:
		var price: int = artifact_purchase_price(id)
		if price < 0 or lab_money_cents < price:
			return
		lab_money_cents -= price
		if id == 5:
			artifact_state["rope"] = true
		elif id == 6:
			artifact_state["survey"] = true
		else:
			artifact_state["magnets"].append(id)
			artifact_state["equip"] = id
	update_keepnet()
	refresh_artifact_shop(id)
	save_native_progress()

func artifact_repair_cost() -> int:
	return (100 - int(artifact_state["wear"])) * 400

func setup_artifact_shop() -> void:
	artifact_shop = MenuPage.new()
	artifact_shop.title = "Пошукове спорядження"
	artifact_shop.ok_button_text = "Закрити"
	add_child(artifact_shop)
	var column := VBoxContainer.new()
	artifact_shop.add_child(column)
	artifact_shop_summary = Label.new()
	column.add_child(artifact_shop_summary)
	artifact_shop_list = MenuCards.new()
	configure_menu_icon_list(artifact_shop_list)
	artifact_shop_list.custom_minimum_size = Vector2(320, 200)
	column.add_child(artifact_shop_list)
	artifact_buy_button = Button.new()
	column.add_child(artifact_buy_button)
	artifact_buy_button.pressed.connect(artifact_shop_action)
	artifact_shop_list.item_selected.connect(func(_i: int): refresh_artifact_action())
	artifact_shop_list.selection_cleared.connect(refresh_artifact_action)
	artifact_repair_button = Button.new()
	column.add_child(artifact_repair_button)
	artifact_repair_button.pressed.connect(func():
		if cast_state != CastState.IDLE or lab_level(lab_xp) < 50 or (artifact_state["magnets"].is_empty() and not artifact_state["survey"]):
			return
		var price: int = artifact_repair_cost()
		if price <= 0 or lab_money_cents < price:
			return
		lab_money_cents -= price
		artifact_state["wear"] = 100
		update_keepnet()
		refresh_artifact_shop()
		save_native_progress()
	)

func refresh_artifact_shop(selected: int = -1) -> void:
	artifact_shop_summary.text = "Рівень %d · Баланс %.0f грн · Стан %d%%" % [lab_level(lab_xp), float(lab_money_cents) / 100.0, int(artifact_state["wear"])]
	artifact_shop_list.clear()
	for i in range(5):
		var entry: Dictionary = artifact_data["magnets"][i]
		var status: String = "Активний" if int(artifact_state["equip"]) == i else "Є" if artifact_state["magnets"].has(i) else "За сюжетом" if i == 4 else "%.0f грн" % (float(discounted_price(int(entry["price"]) * 100)) / 100.0)
		artifact_shop_list.add_item("%s · р. %d · %s" % [str(entry["n"]), int(entry["level"]), status], menu_icon("search-"+str(5 if i == 4 else i)))
	artifact_shop_list.add_item("Пошуковий трос · " + ("Є" if artifact_state["rope"] else "%.0f грн" % (float(discounted_price(15000)) / 100.0)), menu_icon("search-4"))
	artifact_shop_list.add_item("Пошуковий гак · " + ("Є" if artifact_state["survey"] else "%.0f грн" % (float(discounted_price(52000)) / 100.0)), menu_icon("search-6"))
	if selected >= 0 and selected < artifact_shop_list.item_count:
		artifact_shop_list.select(selected)
	artifact_repair_button.text = "Відновити комплект · %.0f грн" % (float(artifact_repair_cost()) / 100.0)
	artifact_repair_button.disabled = lab_level(lab_xp) < 50 or artifact_repair_cost() <= 0 or lab_money_cents < artifact_repair_cost() or (artifact_state["magnets"].is_empty() and not artifact_state["survey"])
	refresh_artifact_action()

func refresh_artifact_action() -> void:
	artifact_buy_button.disabled = true
	artifact_buy_button.text = "Придбати / обрати"
	var selected: PackedInt32Array = artifact_shop_list.get_selected_items()
	if selected.is_empty():
		return
	var id: int = selected[0]
	if id < 5 and artifact_state["magnets"].has(id):
		artifact_buy_button.text = "Обрати магніт"
		artifact_buy_button.disabled = int(artifact_state["equip"]) == id or lab_level(lab_xp) < int(artifact_data["magnets"][id]["level"])
		return
	var price: int = artifact_purchase_price(id)
	if price >= 0:
		artifact_buy_button.text = "Придбати · %.0f грн" % (float(price) / 100.0)
		artifact_buy_button.disabled = lab_money_cents < price

func verify_artifact_search_model() -> void:
	assert(artifact_data["artifacts"].size() == 30 and artifact_data["magnets"].size() == 5, "Original artifact catalog")
	var items: Array = artifact_data["artifacts"]
	assert(artifact_roll(items, {}, 0, 0, 0, 1.0, 0, 0.9, 0.0) == -1, "Ordinary miss")
	assert(artifact_roll(items, {}, 0, 0, 0, 1.0, 7, 0.99, 0.0) == 0, "Guaranteed discovery")
	assert(artifact_roll(items, {}, 0, 1, 0, 1.12, 7, 0.99, 0.0) == 3, "Nonmetal search")
	assert(artifact_roll(items, {3: 1}, 0, 1, 0, 1.12, 7, 0.99, 0.0) == -1, "No guarantee after collection complete")
	assert(artifact_roll(items, {5: 1, 0: 1, 1: 1, 2: 1}, 0, 0, 0, 1.0, 7, 0.99, 0.0) == 4, "Force missing rare artifact")
	assert(validate_artifact_state(artifact_state), "Native artifact state")
	assert(artifact_data["museum"]["first"].size() == 5 and artifact_data["museum"]["repeat"].size() == 2 and artifact_data["museum"]["reduced"].size() == 2, "Original museum reward tables")
	var sample: Dictionary = artifact_state.duplicate(true)
	assert(museum_award(sample, 0, true, 0, artifact_data["museum"]) == int(artifact_data["museum"]["first"][0]), "First find reward")
	sample["museumRepeats"] = int(artifact_data["museum"]["limit"])
	assert(museum_award(sample, 0, false, 0, artifact_data["museum"]) == int(artifact_data["museum"]["reduced"][0]), "Repeat limit")
	assert(museum_award(sample, 0, false, 1, artifact_data["museum"]) == int(artifact_data["museum"]["repeat"][0]), "Daily reset")
	assert(museum_award(sample, 1, false, 1, artifact_data["museum"]) == 65, "Uncommon repeat")
	assert(museum_award(sample, 4, true, 1, artifact_data["museum"]) == 1100, "Legendary first find")
	assert(museum_award(sample, 4, false, 1, artifact_data["museum"]) == 28, "Original repeat fallback")
	assert(not artifact_chapter_ready(0, {0: 1, 1: 1, 2: 1}), "Story item required")
	assert(artifact_chapter_ready(0, {0: 1, 1: 1, 5: 1}), "Chapter ready")
	print("ARTIFACT_SEARCH_MODEL_PASS")

# Temporary journal-based pull control; actual cast geometry will be supplied
# by the 3D water scene. All economic and collection rules are independent.
func artifact_sector_unlocked(sector: int) -> bool:
	return sector >= 0 and sector < 5 and int(artifact_state["chapter"]) >= sector and lab_level(lab_xp) >= int(artifact_data["chapters"][sector]["level"])

func artifact_tool_ready(method: int) -> bool:
	if not artifact_state["rope"]:
		return false
	if method == 1:
		return bool(artifact_state["survey"])
	var id: int = int(artifact_state["equip"])
	return method == 0 and id >= 0 and artifact_state["magnets"].has(id) and lab_level(lab_xp) >= int(artifact_data["magnets"][id]["level"])

func artifact_search_allowed(sector: int, method: int) -> bool:
	return cast_state == CastState.IDLE and artifact_sector_unlocked(sector) and int(artifact_data["chapters"][sector]["spot"]) == active_location_id and int(artifact_state["wear"]) >= 2 and artifact_tool_ready(method)

static func museum_award(state: Dictionary, rarity: int, first: bool, day: int, prices: Dictionary) -> int:
	if int(state["museumDay"]) != day:
		state["museumDay"] = day
		state["museumRepeats"] = 0
	var pay: int = 0
	if first:
		pay = int(prices["first"][rarity])
	else:
		var values: Array = prices["repeat"] if int(state["museumRepeats"]) < int(prices["limit"]) else prices["reduced"]
		pay = int(values[rarity]) if rarity >= 0 and rarity < values.size() and int(values[rarity]) > 0 else int(prices["reduced"][0])
		state["museumRepeats"] = int(state["museumRepeats"]) + 1
	state["museumPaid"] = int(state["museumPaid"]) + pay
	return pay

func artifact_chapter_ready(sector: int, found: Dictionary) -> bool:
	var count: int = 0
	for item in artifact_data["artifacts"]:
		if int(item["c"]) != sector:
			continue
		var has_item: bool = found.has(int(item["id"]))
		if bool(item["story"]) and not has_item:
			return false
		if has_item:
			count += 1
	return count >= 3

func artifact_collection_ready(sector: int) -> bool:
	for item in artifact_data["artifacts"]:
		if int(item["c"]) == sector and not artifact_state["found"].has(int(item["id"])):
			return false
	return true

func grant_artifact_reward(pay: int, xp: int) -> void:
	lab_money_cents += pay * 100
	lab_xp = mini(lab_xp_threshold(100), lab_xp + xp)
	stat_add(player_stats, "artifact_income_cents", pay * 100)
	unlock_ready_achievements()
	refresh_tackle_unlocks()
	refresh_spin_inventory()
	refresh_feeder_inventory()
	update_tackle_summary()
	update_keepnet()
	save_native_progress()

func artifact_selected_sector() -> int:
	return artifact_sector_picker.get_selected_id()

func refresh_artifact_journal() -> void:
	var sector: int = artifact_selected_sector()
	artifact_album.clear()
	for item in artifact_data["artifacts"]:
		if int(item["c"]) != sector:
			continue
		var id: int = int(item["id"])
		var n: int = int(artifact_state["found"].get(id, 0))
		artifact_album.add_item(("%s × %d" % [str(item["n"]), n]) if n > 0 else ("? · Металева" if item["metal"] else "? · Неметалева"), menu_icon("artifact-"+str(id)) if n > 0 else null)
	var chapter: Dictionary = artifact_data["chapters"][sector]
	var here: bool = active_location_id == int(chapter["spot"])
	artifact_search_status.text = "%s · Рівень %d\n%s · Стан %d%%" % [str(chapter["n"]), int(chapter["level"]), catalog.location_name(int(chapter["spot"])), int(artifact_state["wear"])]
	if not here:
		artifact_search_status.text += "\nОбери потрібну локацію"
	elif not artifact_sector_unlocked(sector):
		artifact_search_status.text += "\nРозділ ще заблоковано"
	elif not artifact_tool_ready(artifact_tool_picker.selected):
		artifact_search_status.text += "\nПотрібен готовий пошуковий комплект"
	artifact_pull_button.disabled = not artifact_search_allowed(sector, artifact_tool_picker.selected)
	artifact_chapter_button.disabled = not artifact_sector_unlocked(sector) or int(artifact_state["chapter"]) != sector or not artifact_chapter_ready(sector, artifact_state["found"]) or not here
	artifact_chapter_button.text = "Завершити розділ · %d грн" % int(chapter["pay"])
	artifact_collection_button.disabled = not here or not artifact_sector_unlocked(sector) or not artifact_collection_ready(sector) or artifact_state["collections"].has(sector)
	artifact_collection_button.text = "Нагорода колекції · %d грн" % int(artifact_data["collectionPay"][sector])

func reset_artifact_search() -> void:
	artifact_search_held = false
	artifact_search_progress = 0.0
	artifact_search_bar.value = 0.0

func setup_artifact_journal(column: VBoxContainer) -> void:
	var open_button := Button.new()
	open_button.text = "Таємниці Карпат"
	journal_routes["Артефакти"] = open_button
	column.add_child(open_button)
	artifact_journal = MenuPage.new()
	artifact_journal.title = "Таємниці Карпат · пошук"
	artifact_journal.ok_button_text = "Закрити"
	add_child(artifact_journal)
	var content := VBoxContainer.new()
	artifact_journal.add_child(content)
	artifact_sector_picker = OptionButton.new()
	for i in range(5):
		artifact_sector_picker.add_item(str(artifact_data["chapters"][i]["sector"]), i)
	content.add_child(artifact_sector_picker)
	artifact_tool_picker = OptionButton.new()
	artifact_tool_picker.add_item("Магніт")
	artifact_tool_picker.add_item("Пошуковий гак")
	content.add_child(artifact_tool_picker)
	artifact_search_depth = SpinBox.new()
	artifact_search_depth.min_value = 0.3
	artifact_search_depth.max_value = 6.0
	artifact_search_depth.step = 0.1
	artifact_search_depth.value = 1.5
	artifact_search_depth.suffix = "м"
	content.add_child(artifact_search_depth)
	artifact_search_status = Label.new()
	artifact_search_status.custom_minimum_size.x = 300
	artifact_search_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(artifact_search_status)
	artifact_search_bar = ProgressBar.new()
	artifact_search_bar.max_value = 1.0
	artifact_search_bar.show_percentage = true
	content.add_child(artifact_search_bar)
	artifact_pull_button = Button.new()
	artifact_pull_button.text = "Утримуй · тягнути комплект"
	content.add_child(artifact_pull_button)
	artifact_pull_button.button_down.connect(func(): artifact_search_held = true)
	artifact_pull_button.button_up.connect(func(): artifact_search_held = false)
	artifact_album = MenuCards.new()
	artifact_album.wide_cards = false
	configure_menu_icon_list(artifact_album)
	artifact_album.custom_minimum_size = Vector2(300, 120)
	content.add_child(artifact_album)
	artifact_chapter_button = Button.new()
	content.add_child(artifact_chapter_button)
	artifact_chapter_button.pressed.connect(claim_artifact_chapter)
	artifact_collection_button = Button.new()
	content.add_child(artifact_collection_button)
	artifact_collection_button.pressed.connect(claim_artifact_collection)
	artifact_sector_picker.item_selected.connect(func(_i: int):
		reset_artifact_search()
		refresh_artifact_journal()
	)
	artifact_tool_picker.item_selected.connect(func(_i: int):
		reset_artifact_search()
		refresh_artifact_journal()
	)
	artifact_search_depth.value_changed.connect(func(_v: float): reset_artifact_search())
	artifact_journal.visibility_changed.connect(func():
		if not artifact_journal.visible:
			reset_artifact_search()
	)
	open_button.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		encyclopedia_dialog.hide()
		reset_artifact_search()
		refresh_artifact_journal()
		artifact_journal.popup_centered()
	)

func advance_artifact_search(delta: float) -> void:
	if not is_instance_valid(artifact_journal) or not artifact_journal.visible or not artifact_search_held:
		return
	var sector: int = artifact_selected_sector()
	var method: int = artifact_tool_picker.selected
	if not artifact_search_allowed(sector, method):
		reset_artifact_search()
		return
	# LAB duration: water scene will provide cast distance and bottom depth.
	artifact_search_progress = minf(1.0, artifact_search_progress + maxf(0.0, delta) / clampf(5.0 + artifact_search_depth.value * 0.35, 4.0, 13.0))
	artifact_search_bar.value = artifact_search_progress
	if artifact_search_progress >= 1.0:
		complete_artifact_search(sector, method)

func complete_artifact_search(sector: int, method: int) -> void:
	if not artifact_search_allowed(sector, method) or artifact_search_progress < 1.0:
		return
	var depth: float = artifact_search_depth.value
	var band: int = 0 if depth < 1.1 else 1 if depth < 2.5 else 2
	var power: float = float(artifact_data["magnets"][int(artifact_state["equip"])]["power"]) if method == 0 else 1.12
	var key: int = sector * 2 + method
	var id: int = artifact_roll(artifact_data["artifacts"], artifact_state["found"], sector, method, band, power, int(artifact_state["misses"][key]), randf(), randf())
	artifact_state["attempts"] = int(artifact_state["attempts"]) + 1
	artifact_state["wear"] = int(artifact_state["wear"]) - 2
	permit_clock += 12.0
	var message: String = "Нічого не знайдено"
	if id >= 0:
		var item: Dictionary = artifact_data["artifacts"][id]
		var first: bool = not artifact_state["found"].has(id)
		artifact_state["found"][id] = mini(999, int(artifact_state["found"].get(id, 0)) + 1)
		artifact_state["misses"][key] = 0 if first else mini(8, int(artifact_state["misses"][key]) + 1)
		var pay: int = museum_award(artifact_state, int(item["rarity"]), first, floori(permit_clock / 1440.0), artifact_data["museum"])
		var xp: int = 45 + int(item["rarity"]) * 35 if first else 0
		grant_artifact_reward(pay, xp)
		message = "%s · +%d грн · +%d XP" % [str(item["n"]), pay, xp]
	else:
		artifact_state["misses"][key] = mini(8, int(artifact_state["misses"][key]) + 1)
		save_native_progress()
	reset_artifact_search()
	refresh_artifact_journal()
	artifact_search_status.text += "\n" + message

func claim_artifact_chapter() -> void:
	var sector: int = artifact_selected_sector()
	if cast_state != CastState.IDLE or not artifact_sector_unlocked(sector) or int(artifact_state["chapter"]) != sector or int(artifact_data["chapters"][sector]["spot"]) != active_location_id or not artifact_chapter_ready(sector, artifact_state["found"]):
		return
	reset_artifact_search()
	artifact_state["chapter"] = sector + 1
	if sector == 4:
		artifact_state["magnets"].append(4)
		artifact_state["equip"] = 4
		artifact_state["wear"] = 100
	var chapter: Dictionary = artifact_data["chapters"][sector]
	grant_artifact_reward(int(chapter["pay"]), int(chapter["xp"]))
	refresh_artifact_journal()

func claim_artifact_collection() -> void:
	var sector: int = artifact_selected_sector()
	if cast_state != CastState.IDLE or not artifact_sector_unlocked(sector) or int(artifact_data["chapters"][sector]["spot"]) != active_location_id or not artifact_collection_ready(sector) or artifact_state["collections"].has(sector):
		return
	reset_artifact_search()
	artifact_state["collections"].append(sector)
	grant_artifact_reward(int(artifact_data["collectionPay"][sector]), 200 + sector * 200)
	refresh_artifact_journal()

func research_day() -> int:
	return floori(permit_clock / 1440.0)

static func prut_today(state: Dictionary, day: int) -> Dictionary:
	if state.get("day", -1) == day:
		return state.duplicate(true)
	return {"day": day, "count": 0, "species": [], "spots": [], "paidReleases": 0}

static func research_progress(days: Dictionary, water: int, day: int, goal: int) -> int:
	var item: Dictionary = days.get(water, {})
	return clampi(int(item.get("count", 0)), 0, goal) if item.get("day", -1) == day else 0

static func prut_task_value(state: Dictionary, key: String) -> int:
	return int(state["count"]) if key == "count" else state[key].size()

static func apply_prut_release(state: Dictionary, day: int, id: int, location: int, rarity: int, trophy: bool, tasks: Array) -> Dictionary:
	var q: Dictionary = prut_today(state, day)
	var before: Dictionary = q.duplicate(true)
	var base: int = [20, 25, 30, 40, 50][clampi(rarity - 1, 0, 4)]
	if trophy:
		base += 10
	var pay: int = floori(float(base) / 2.0) if int(q["paidReleases"]) >= 8 else base
	q["paidReleases"] = mini(8, int(q["paidReleases"]) + 1)
	q["count"] = mini(3, int(q["count"]) + 1)
	if not q["species"].has(id):
		q["species"].append(id)
	if not q["spots"].has(location):
		q["spots"].append(location)
	var xp: int = 0
	var completed: Array[String] = []
	for task in tasks:
		var key: String = str(task["key"])
		var goal: int = int(task["goal"])
		if prut_task_value(before, key) < goal and prut_task_value(q, key) >= goal:
			pay += int(task["pay"])
			xp += int(task["xp"])
			completed.append(str(task["name"]))
	return {"state": q, "pay": pay, "xp": xp, "completed": completed}

func grant_research_release(entry: Dictionary, grams: int, location: int) -> String:
	if location < 0 or location >= catalog.data.locations.size() or grams <= 0 or entry.get("permit") == "trash":
		return ""
	var water: int = int(catalog.data.locations[location]["water"])
	if not fish_matches_water(entry, water):
		return ""
	var day: int = research_day()
	var pay: int = 0
	var xp: int = 0
	var message: String = ""
	if water == 3:
		var result: Dictionary = apply_prut_release(prut_quest, day, int(entry["id"]), location, int(entry.get("rarity", 1)), grams >= roundi(float(entry["trophy"]) * 1000.0), research_data["tables"]["prutTasks"])
		prut_quest = result["state"]
		pay = int(result["pay"])
		xp = int(result["xp"])
		message = "Прут +%d грн" % pay
		if not result["completed"].is_empty():
			message += " · Завдання: " + ", ".join(PackedStringArray(result["completed"]))
	else:
		if entry.get("permit") != "release" or not research_data["plans"].has(str(water)):
			return ""
		var plan: Dictionary = research_data["plans"][str(water)]
		var goal: int = int(plan["goal"])
		var count: int = research_progress(research_days, water, day, goal)
		if count >= goal:
			return ""
		count += 1
		research_days[water] = {"day": day, "count": count}
		if count == goal:
			pay = int(plan["pay"])
			message = "Звіт про відпускання +%d грн" % pay
		else:
			message = "Спостереження %d/%d" % [count, goal]
	lab_money_cents += pay * 100
	var gained: int = mini(xp, maxi(0, lab_xp_threshold(100) - lab_xp))
	lab_xp += gained
	if gained > 0:
		message += " · +%d XP" % gained
	stat_add(player_stats, "research_income_cents", pay * 100)
	# The enclosing landing transaction saves after release and gear wear.
	return message

func validate_research_state(days: Variant, quest: Variant) -> bool:
	if not days is Dictionary or not quest is Dictionary:
		return false
	for water in days:
		if not water is int or not research_data["plans"].has(str(water)):
			return false
		var item: Variant = days[water]
		if not item is Dictionary or not valid_native_int(item.get("day"), 0, 1000000000) or not valid_native_int(item.get("count"), 0, int(research_data["plans"][str(water)]["goal"])):
			return false
	if quest.is_empty():
		return true
	for key in ["day", "count", "paidReleases", "species", "spots"]:
		if not quest.has(key):
			return false
	if not valid_native_int(quest["day"], 0, 1000000000) or not valid_native_int(quest["count"], 0, 3) or not valid_native_int(quest["paidReleases"], 0, 8):
		return false
	if not quest["species"] is Array or not quest["spots"] is Array:
		return false
	var seen: Dictionary = {}
	for id in quest["species"]:
		if not valid_native_int(id, 0, catalog.data.fish.size() - 1) or seen.has(id):
			return false
		var entry: Dictionary = catalog.data.fish[id]
		if entry.get("permit") == "trash" or not fish_matches_water(entry, 3):
			return false
		seen[id] = true
	seen.clear()
	for id in quest["spots"]:
		if not valid_native_int(id, 0, catalog.data.locations.size() - 1) or seen.has(id) or not is_release_water(id):
			return false
		seen[id] = true
	return true

func convert_legacy_research(old: Dictionary, state: Dictionary) -> void:
	var day: int = floori(float(state["permit_clock"]) / 1440.0)
	var previous: Variant = old.get("researchDays", {})
	if previous is Dictionary:
		for key in research_data["plans"]:
			var item: Variant = previous.get(key)
			if item is Dictionary and item.get("day") == day:
				state["research_days"][int(key)] = {"day": day, "count": legacy_count(item.get("count"), int(research_data["plans"][key]["goal"]))}
	var quest: Variant = old.get("prutQuest")
	if quest is Dictionary and quest.get("day") == day:
		var q: Dictionary = prut_today({}, day)
		q["count"] = legacy_count(quest.get("count"), 3)
		q["paidReleases"] = legacy_count(quest.get("paidReleases"), 8)
		var species: Variant = quest.get("species", [])
		if species is Array:
			for value in species:
				if LegacySave.index_in(value, catalog.data.fish.size()):
					var id: int = int(value)
					if catalog.data.fish[id].get("permit") != "trash" and fish_matches_water(catalog.data.fish[id], 3) and not q["species"].has(id):
						q["species"].append(id)
		var spots: Variant = quest.get("spots", [])
		if spots is Array:
			for value in spots:
				if LegacySave.index_in(value, catalog.data.locations.size()) and is_release_water(int(value)) and not q["spots"].has(int(value)):
					q["spots"].append(int(value))
		state["prut_quest"] = q
	elif previous is Dictionary:
		var old_prut: Variant = previous.get("3")
		if old_prut is Dictionary and old_prut.get("day") == day:
			var q: Dictionary = prut_today({}, day)
			q["count"] = legacy_count(old_prut.get("count"), 3)
			state["prut_quest"] = q

func setup_research_dialog(column: VBoxContainer) -> void:
	var button := Button.new()
	button.text = "Дослідницькі завдання"
	journal_routes["Дослідницькі завдання"] = button
	column.add_child(button)
	research_dialog = MenuPage.new()
	research_dialog.title = "Дослідження"
	add_child(research_dialog)
	research_cards = VBoxContainer.new()
	research_cards.add_theme_constant_override("separation",8)
	research_dialog.add_child(research_cards)
	research_dialog.about_to_popup.connect(refresh_research_cards)
	button.pressed.connect(func():
		encyclopedia_dialog.hide()
		research_dialog.popup_centered()
	)

func refresh_research_cards() -> void:
	for child in research_cards.get_children():
		research_cards.remove_child(child)
		child.queue_free()
	research_cards.add_child(FreshUI.label("Ігрова доба %d · Винагороди автоматичні" % (research_day()+1),14,Color("#e8cb74")))
	research_cards.add_child(FreshUI.label("Відпускай випадково спійману рибу з позначкою «Лише відпустити» на відповідній водоймі. Завдання оновлюються кожну ігрову добу.",12))
	for key in ["1","2","4"]:
		var plan: Dictionary = research_data["plans"][key]
		var count: int = research_progress(research_days,int(key),research_day(),int(plan["goal"]))
		add_research_card(str(catalog.data.waterNames[int(key)]),"Спіймай і відпусти %d риби з позначкою «Лише відпустити»" % int(plan["goal"]),count,int(plan["goal"]),"%d грн" % int(plan["pay"]))
	research_cards.add_child(FreshUI.label("Прут · заповідна водойма",18,Color("#e8cb74")))
	research_cards.add_child(FreshUI.label("Усю рибу на Пруті відпускаємо. За перші 8 відпускань — повна виплата, далі половина. Завдання мають окремі нагороди.",12))
	var q: Dictionary = prut_today(prut_quest,research_day())
	for task in research_data["tables"]["prutTasks"]:
		var n: int = prut_task_value(q,str(task["key"]))
		add_research_card(str(task["name"]),str(task["desc"]),n,int(task["goal"]),"%d грн · %d XP" % [int(task["pay"]),int(task["xp"])])
	research_cards.add_child(FreshUI.label("Повних виплат: %d/8" % int(q["paidReleases"]),13))
	allow_menu_drag(research_cards)

func add_research_card(title: String, description: String, count: int, goal: int, reward: String) -> void:
	var panel := FreshUI.panel(Color("#91a95b") if count >= goal else Color("#887747"))
	research_cards.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",5)
	panel.add_child(body)
	var heading := FreshUI.label(title,16)
	heading.add_theme_font_override("font",home_bold_font())
	body.add_child(heading)
	body.add_child(FreshUI.label(description,12))
	var meter := ProgressBar.new()
	meter.max_value = goal
	meter.value = mini(count,goal)
	meter.show_percentage = false
	meter.custom_minimum_size.y = 9
	body.add_child(meter)
	body.add_child(FreshUI.label("%d/%d · %s" % [mini(count,goal),goal,"Нагороду отримано" if count >= goal else reward],13,Color("#e8cb74")))

func verify_research_model() -> void:
	assert(research_data["plans"].size() == 3 and research_data["spots"].size() == 20, "Original research catalog")
	for spot in research_data["spots"]:
		assert(is_release_water(int(spot["id"])) == bool(spot["releaseOnly"]), "Original Prut restrictions")
	var tasks: Array = research_data["tables"]["prutTasks"]
	var a: Dictionary = apply_prut_release({}, 0, 1, 3, 1, false, tasks)
	assert(a["pay"] == 20 and a["xp"] == 0, "First Prut release")
	var b: Dictionary = apply_prut_release(a["state"], 0, 2, 14, 2, true, tasks)
	assert(b["pay"] == 235 and b["xp"] == 100, "Two spots bonus")
	var c: Dictionary = apply_prut_release(b["state"], 0, 3, 14, 3, false, tasks)
	assert(c["pay"] == 630 and c["xp"] == 300, "Three fish and species bonuses")
	var q: Dictionary = c["state"]
	q["paidReleases"] = 8
	var d: Dictionary = apply_prut_release(q, 0, 3, 14, 5, true, tasks)
	assert(d["pay"] == 30 and d["xp"] == 0, "Reduced repeat reward")
	var next: Dictionary = apply_prut_release(d["state"], 1, 3, 14, 5, true, tasks)
	assert(next["pay"] == 60 and next["state"]["count"] == 1, "Daily reset")
	assert(research_progress({1: {"day": 0, "count": 3}}, 1, 1, 3) == 0, "Research daily reset")
	assert(validate_research_state({}, {}), "Empty research state")
	print("RESEARCH_MODEL_PASS")

# Sonar inventory is persistent. Its actual scan will use this same population
# and the water scene's bottom/habitat adapter, never fabricated fish markers.
func sonar_price(id: int) -> int:
	return discounted_price(int(sonar_data["sonars"][id]["cost"]) * 100)

static func can_buy_sonar(owned: Array, id: int, level: int, balance: int, levels: Array, price: int) -> bool:
	return id >= 0 and id < levels.size() and not owned.has(id) and level >= int(levels[id]) and price >= 0 and balance >= price

func setup_sonar_shop(column: VBoxContainer) -> void:
	var button := Button.new()
	button.text = "Ехолоти"
	column.add_child(button)
	button.hide()
	sonar_dialog = MenuPage.new()
	sonar_dialog.title = "Ехолоти · спорядження"
	sonar_dialog.ok_button_text = "Закрити"
	add_child(sonar_dialog)
	var content := VBoxContainer.new()
	sonar_dialog.add_child(content)
	sonar_status = Label.new()
	sonar_status.custom_minimum_size.x = 320
	sonar_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(sonar_status)
	sonar_list = MenuCards.new()
	configure_menu_icon_list(sonar_list)
	sonar_list.custom_minimum_size = Vector2(320, 130)
	content.add_child(sonar_list)
	sonar_action = Button.new()
	content.add_child(sonar_action)
	sonar_list.item_selected.connect(func(_i: int): refresh_sonar_action())
	sonar_list.selection_cleared.connect(refresh_sonar_action)
	sonar_action.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		var selected: PackedInt32Array = sonar_list.get_selected_items()
		if selected.is_empty():
			return
		var id: int = selected[0]
		if sonar_owned.has(id):
			sonar_active = id
		elif can_buy_sonar(sonar_owned, id, lab_level(lab_xp), lab_money_cents, sonar_data["levels"], sonar_price(id)):
			lab_money_cents -= sonar_price(id)
			sonar_owned.append(id)
			sonar_active = id
		else:
			return
		unlock_ready_achievements()
		update_keepnet()
		refresh_sonar_shop(id)
		save_native_progress()
	)
	button.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		tackle_dialog.hide()
		refresh_sonar_shop()
		sonar_dialog.popup_centered()
	)

func refresh_sonar_shop(selected: int = -1) -> void:
	sonar_list.clear()
	for id in range(3):
		var model: Dictionary = sonar_data["sonars"][id]
		var status: String = "Активний" if sonar_active == id else "Є" if sonar_owned.has(id) else "%.0f грн" % (float(sonar_price(id)) / 100.0)
		sonar_list.add_item("%s · р. %d · %s" % [str(model["name"]), int(sonar_data["levels"][id]), status], menu_icon("sonar-"+str(id)))
	if selected >= 0 and selected < 3:
		sonar_list.select(selected)
	refresh_sonar_action()

func refresh_sonar_action() -> void:
	sonar_status.text = "Баланс %.0f грн · Рівень %d" % [float(lab_money_cents) / 100.0, lab_level(lab_xp)]
	sonar_action.disabled = true
	sonar_action.text = "Придбати / обрати"
	var selected: PackedInt32Array = sonar_list.get_selected_items()
	if selected.is_empty():
		return
	var id: int = selected[0]
	sonar_status.text += "\n" + str(sonar_data["sonars"][id]["info"])
	if sonar_owned.has(id):
		sonar_action.text = "Обрати"
		sonar_action.disabled = sonar_active == id
	else:
		sonar_action.text = "Придбати · %.0f грн" % (float(sonar_price(id)) / 100.0)
		sonar_action.disabled = not can_buy_sonar(sonar_owned, id, lab_level(lab_xp), lab_money_cents, sonar_data["levels"], sonar_price(id))

func population_aspect() -> float:
	return maxf(0.01, float(photo.get_width()) / float(photo.get_height())) if photo != null else 1.0

static func school_distance(a: Vector2, b: Vector2, aspect: float) -> float:
	var ratio: float = sqrt(maxf(0.01, aspect))
	return Vector2((a.x - b.x) * ratio, (a.y - b.y) / ratio).length()

static func school_factor(entry: Dictionary, schools: Array, point: Vector2, aspect: float, spot_density: float = 1.0) -> float:
	if entry.get("permit") == "trash":
		return 1.0
	var rare: bool = int(entry.get("rarity", 1)) >= 4
	var density: float = 0.14 if rare else 0.10
	var radius: float = 0.105 if rare else 0.075
	for q in schools:
		if int(q["id"]) != int(entry["id"]):
			continue
		var d: float = school_distance(Vector2(float(q["x"]), float(q["y"])), point, aspect)
		density += 1.35 * float(q["stock"]) * exp(-0.5 * pow(d / radius, 2.0))
	return clampf(density * spot_density, 0.05, 3.5)

static func school_point(poly: PackedVector2Array) -> Vector2:
	var bounds := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bounds = bounds.expand(p)
	for i in range(100):
		var p := bounds.position + Vector2(randf(), randf()) * bounds.size
		if Geometry2D.is_point_in_polygon(p, poly):
			return p
	return poly[0]

func population_schools(location: int) -> Array:
	var poly: PackedVector2Array = water_outline if location == active_location_id else read_water_outline(catalog.scenes[location])
	if poly.size() < 3:
		return []
	var state: Dictionary = fish_population.get(location, {"at": permit_clock, "schools": []})
	var schools: Array = state["schools"]
	var seen: Dictionary = {}
	for q in schools:
		seen[int(q["id"])] = true
		var p := Vector2(float(q["x"]), float(q["y"]))
		if not Geometry2D.is_point_in_polygon(p, poly):
			p = school_point(poly)
			q["x"] = p.x
			q["y"] = p.y
	for entry in fish_pool(location):
		var id: int = int(entry["id"])
		if entry.get("permit") == "trash" or seen.has(id):
			continue
		# Neutral spot density until the original habitat/spot adapter is ported.
		var count: int = 2 if int(entry.get("rarity", 1)) <= 2 else 1
		for i in range(count):
			if schools.size() >= 256:
				break
			var p: Vector2 = school_point(poly)
			schools.append({"id": id, "x": p.x, "y": p.y, "stock": randf_range(0.72, 1.0), "angle": randf() * TAU})
	var elapsed_minutes: float = maxf(0.0, permit_clock - float(state["at"]))
	if elapsed_minutes >= 3.0:
		var dt: float = minf(120.0, elapsed_minutes)
		var movement: float = minf(0.16, dt * 0.0038)
		var ratio: float = sqrt(population_aspect())
		for q in schools:
			q["stock"] = minf(1.0, float(q["stock"]) + elapsed_minutes * 0.0025)
			var angle: float = float(q["angle"]) + randf_range(-0.5, 0.5) * 0.85 * sqrt(dt / 3.0)
			var start := Vector2(float(q["x"]), float(q["y"]))
			var step := Vector2(cos(angle) / ratio, sin(angle) * ratio) * movement
			var next: Vector2 = start + step
			if not Geometry2D.is_point_in_polygon(next, poly):
				angle += PI * 0.85
				next = start - step * 0.6
			if Geometry2D.is_point_in_polygon(next, poly):
				q["x"] = next.x
				q["y"] = next.y
			q["angle"] = fposmod(angle, TAU)
		state["at"] = permit_clock
	state["schools"] = schools
	fish_population[location] = state
	return schools

func deplete_school(entry: Dictionary, point: Vector2) -> void:
	if entry.get("permit") == "trash":
		return
	var schools: Array = population_schools(active_location_id)
	var chosen: Dictionary = {}
	var best: float = 0.0
	var aspect: float = population_aspect()
	for q in schools:
		if int(q["id"]) != int(entry["id"]):
			continue
		var d: float = school_distance(Vector2(float(q["x"]), float(q["y"])), point, aspect)
		var value: float = float(q["stock"]) * exp(-0.5 * pow(d / 0.075, 2.0))
		if value > best:
			best = value
			chosen = q
	if not chosen.is_empty() and best > 0.045:
		chosen["stock"] = maxf(0.12, float(chosen["stock"]) - 0.30)
		var p := Vector2(float(chosen["x"]), float(chosen["y"]))
		var angle: float = (p - point).angle() + randf_range(-0.35, 0.35)
		var next: Vector2 = p + Vector2(cos(angle) * 0.025, sin(angle) * 0.015)
		if Geometry2D.is_point_in_polygon(next, water_outline):
			chosen["x"] = next.x
			chosen["y"] = next.y

func validate_sonar_population(owned: Variant, active: Variant, population: Variant) -> bool:
	if not owned is Array or not valid_native_int(active, -1, 2) or not population is Dictionary or owned.size() > 3:
		return false
	var seen: Dictionary = {}
	for id in owned:
		if not valid_native_int(id, 0, 2) or seen.has(id):
			return false
		seen[id] = true
	if (active == -1 and not owned.is_empty()) or (active >= 0 and not owned.has(active)):
		return false
	for location in population:
		if not valid_native_int(location, 0, catalog.data.locations.size() - 1):
			return false
		var state: Variant = population[location]
		if not state is Dictionary or not valid_native_number(state.get("at"), 0.0, 1.0e12) or not state.get("schools") is Array or state["schools"].size() > 256:
			return false
		for q in state["schools"]:
			if not q is Dictionary or not valid_native_int(q.get("id"), 0, catalog.data.fish.size() - 1):
				return false
			var entry: Dictionary = catalog.data.fish[q["id"]]
			if entry.get("permit") == "trash" or not fish_matches_water(entry, int(catalog.data.locations[location]["water"])):
				return false
			if not valid_native_number(q.get("x"), 0.0, 1.0) or not valid_native_number(q.get("y"), 0.0, 1.0) or not valid_native_number(q.get("stock"), 0.12, 1.0) or not valid_native_number(q.get("angle"), -TAU, TAU):
				return false
	return true

func convert_legacy_sonar_population(old: Dictionary, state: Dictionary) -> void:
	var owned: Variant = old.get("sonarOwned", [])
	if owned is Array:
		for value in owned:
			if LegacySave.index_in(value, 3) and not state["sonar_owned"].has(int(value)):
				state["sonar_owned"].append(int(value))
	var active: Variant = old.get("sonarActive", -1)
	if LegacySave.index_in(active, 3) and state["sonar_owned"].has(int(active)):
		state["sonar_active"] = int(active)
	elif not state["sonar_owned"].is_empty():
		state["sonar_active"] = int(state["sonar_owned"].max())
	var source: Variant = old.get("population", {})
	if not source is Dictionary:
		return
	for location in range(catalog.data.locations.size()):
		var p: Variant = source.get(str(location))
		if not p is Dictionary or not LegacySave.number(p.get("at")) or not p.get("schools") is Array:
			continue
		var schools: Array = []
		for q in p["schools"]:
			if schools.size() >= 256:
				break
			if not q is Dictionary or not LegacySave.index_in(q.get("id"), catalog.data.fish.size()):
				continue
			var id: int = int(q["id"])
			var entry: Dictionary = catalog.data.fish[id]
			if entry.get("permit") == "trash" or not fish_matches_water(entry, int(catalog.data.locations[location]["water"])):
				continue
			if not valid_native_number(q.get("x"), 0.0, 1.0) or not valid_native_number(q.get("y"), 0.0, 1.0) or not LegacySave.number(q.get("stock")) or not LegacySave.number(q.get("angle")):
				continue
			schools.append({"id": id, "x": float(q["x"]), "y": float(q["y"]), "stock": clampf(float(q["stock"]), 0.12, 1.0), "angle": fposmod(float(q["angle"]), TAU)})
		if not schools.is_empty():
			state["fish_population"][location] = {"at": clampf(float(p["at"]), 0.0, float(state["permit_clock"])), "schools": schools}

func verify_sonar_population() -> void:
	assert(fish_matches_water({"loc":[0.0, 3.0]}, 0) and not fish_matches_water({"loc":[0.0, 3.0]}, 2), "Numeric JSON habitat IDs")
	assert(sonar_data["sonars"].size() == 3 and sonar_data["levels"].size() == 3, "Original sonar model count")
	var expected_levels: Array[int] = [15, 35, 55]
	for i in range(expected_levels.size()):
		assert(float(sonar_data["levels"][i]) == float(expected_levels[i]), "Original sonar unlock level %d" % i)
	assert(not can_buy_sonar([], 0, 14, 800000, sonar_data["levels"], 800000), "Sonar level lock")
	assert(can_buy_sonar([], 0, 15, 800000, sonar_data["levels"], 800000), "Sonar purchase")
	assert(not can_buy_sonar([0], 0, 100, 800000, sonar_data["levels"], 800000), "Duplicate sonar")
	var entry: Dictionary = catalog.data.fish[0]
	var schools: Array = [{"id": 0, "x": 0.5, "y": 0.5, "stock": 1.0, "angle": 0.0}]
	var near: float = school_factor(entry, schools, Vector2(0.5, 0.5), 1.0)
	var far: float = school_factor(entry, schools, Vector2(0.0, 0.0), 1.0)
	schools[0]["stock"] = 0.12
	assert(near > far and school_factor(entry, schools, Vector2(0.5, 0.5), 1.0) < near, "Population affects catch weights")
	assert(validate_sonar_population([], -1, {}) and not validate_sonar_population([0], 2, {}), "Sonar state validation")
	print("SONAR_POPULATION_MODEL_PASS")

static func location_allowed(id: int, xp: int, current: int, passes: Array) -> bool:
	return id >= 0 and id < LOCATION_LEVELS.size() and (lab_level(xp) >= LOCATION_LEVELS[id] or id == current or passes.has(id))

func refresh_location_unlocks() -> void:
	if not is_instance_valid(location_picker):
		return
	for id in range(location_picker.item_count):
		var allowed: bool = location_allowed(id, lab_xp, active_location_id, level_location_pass)
		var cost: int = travel_price(active_location_id, id)
		var suffix: String = " · Закрито" if not allowed else " · Тут" if id == active_location_id else " · %.0f грн" % (float(cost) / 100.0)
		location_picker.set_item_text(id, "%s · рів. %d%s" % [catalog.location_name(id), LOCATION_LEVELS[id], suffix])
		location_picker.set_item_disabled(id, not allowed)
	location_picker.select(active_location_id)

func select_fishing_location(id: int, ready_photo: Texture2D = null) -> void:
	if cast_state != CastState.IDLE or not location_allowed(id, lab_xp, active_location_id, level_location_pass):
		location_picker.select(active_location_id)
		return
	if id == active_location_id:
		return
	var cost: int = travel_price(active_location_id, id)
	if cost < 0 or lab_money_cents < cost:
		location_picker.select(active_location_id)
		cast_button.text = "Недостатньо грошей на поїздку"
		return
	# Retain the checked texture across charging and switching the background.
	var destination: Texture2D = ready_photo if ready_photo!=null else catalog.location_texture(id)
	if destination == null:
		location_picker.select(active_location_id)
		return
	var same_water: bool = int(catalog.data.locations[id]["water"]) == int(catalog.data.locations[active_location_id]["water"])
	lab_money_cents -= cost
	permit_clock += 15.0 if same_water else 90.0
	player_stats["visited_" + str(id)] = 1
	show_location_preview(id,destination)
	unlock_ready_achievements()
	refresh_location_unlocks()
	update_keepnet()
	save_native_progress()

func verify_location_levels() -> void:
	assert(LOCATION_LEVELS.size() == catalog.data.locations.size(), "Original location count")
	for id in range(LOCATION_LEVELS.size()):
		var required: int = LOCATION_LEVELS[id]
		assert(location_allowed(id, lab_xp_threshold(required), -1, []), "Location unlock threshold")
		if required > 1:
			assert(not location_allowed(id, lab_xp_threshold(required) - 1, -1, []), "Location level guard")
		assert(location_allowed(id, 0, -1, [id]), "Legacy location pass")
	assert(not location_allowed(-1, 495000, -1, []) and not location_allowed(20, 495000, 20, [20]), "Invalid location rejection")
	print("LOCATION_LEVEL_MODEL_PASS")

static func discount_percent(xp: int) -> int:
	return mini(10, floori(float(lab_level(xp)) / 10.0))

static func shop_price_at_level(base_cents: int, xp: int) -> int:
	return maxi(0, ceili(float(base_cents) * float(100 - discount_percent(xp)) / 10000.0) * 100)

func discounted_price(base_cents: int) -> int:
	return shop_price_at_level(base_cents, lab_xp)

func travel_price(from: int, to: int) -> int:
	if from < 0 or to < 0 or from >= LOCATION_LEVELS.size() or to >= LOCATION_LEVELS.size():
		return -1
	return int(pricing_data["tariffs"][from][to]) * 100

func verify_pricing_model() -> void:
	assert(pricing_data["tariffs"].size() == 20 and pricing_data["discounts"].size() == 100, "Original pricing catalog")
	var samples: Array[int] = [200, 1800, 6500, 70000, 800000]
	for row in pricing_data["discounts"]:
		var xp: int = lab_xp_threshold(int(row["level"]))
		assert(discount_percent(xp) == int(row["percent"]), "Original discount")
		for i in range(samples.size()):
			assert(shop_price_at_level(samples[i], xp) == int(row["prices"][i]) * 100, "Original rounded price")
	for from in range(20):
		for to in range(20):
			var same: bool = int(catalog.data.locations[from]["water"]) == int(catalog.data.locations[to]["water"])
			assert(travel_price(from, to) >= 0 and (not same or travel_price(from, to) == 0), "Original travel tariff")
	assert(travel_price(0, 1) == 35000 and travel_price(0, 4) == 120000 and travel_price(4, 0) == 0, "Original destinations")
	print("PRICING_MODEL_PASS")

static func unique_stat_count(stats: Dictionary, prefix: String, size: int) -> int:
	var n: int = 0
	for i in range(size):
		if int(stats.get(prefix + str(i), 0)) > 0:
			n += 1
	return n

static func track_lost_fish(stats: Dictionary) -> void:
	stat_add(stats, "lost")
	stats["streak"] = 0

static func track_streak(stats: Dictionary, trash: bool) -> void:
	if trash:
		stat_add(stats, "trash_streak")
		stats["best_trash_streak"] = maxi(int(stats.get("best_trash_streak", 0)), int(stats["trash_streak"]))
	else:
		stats["trash_streak"] = 0
		stat_add(stats, "streak")
		stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), int(stats["streak"]))

func track_catch_milestones(trash: bool, weight: float) -> void:
	track_streak(player_stats, trash)
	if trash:
		return
	var strength: float = effective_tackle_strength()
	if strength > 0.0 and weight >= strength * 0.9:
		stat_add(player_stats, "precision")
	if int(tackle_condition["line"].get(int(tackle_selection["line"]), 100)) <= 10:
		stat_add(player_stats, "low_line")
	player_stats["spot_" + str(active_location_id)] = 1
	player_stats["water_" + str(int(catalog.data.locations[active_location_id]["water"]))] = 1
	if not spin_mode:
		for i in range(catalog.data.baits.size()):
			if str(catalog.data.baits[i][0]) == selected_bait:
				player_stats["bait_" + str(i)] = 1
				break

# Presentation preferences remain independent of 2D/3D scene geometry.
# Keep legacy audio, haptic and hint preferences until their runtime adapters
# are connected. No inactive control is presented as a working feature.
const FRAME_RATES := [30,45,60,90,120,144,165,240,0]

func default_game_settings() -> Dictionary:
	var result: Dictionary = settings_data["defaults"].duplicate(true)
	var rate: int = int(result.get("frameRate", 60))
	result["frameRate"] = rate if rate in FRAME_RATES else 60
	result["showFPS"] = false
	return result

func valid_game_settings(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if not value.get("frameRate") is int or not int(value["frameRate"]) in FRAME_RATES or not value.get("showFPS") is bool:
		return false
	for key in ["controlHints", "vibrate", "online"]:
		if not value.get(key) is bool:
			return false
	for key in ["ambientVolume", "effectsVolume", "musicVolume"]:
		if not valid_native_number(value.get(key), 0.0, 100.0):
			return false
	return true

func import_game_settings(old: Dictionary) -> Dictionary:
	var result: Dictionary = default_game_settings()
	var rate: Variant = old.get("frameRate", result["frameRate"])
	if LegacySave.number(rate) and float(rate) == floorf(float(rate)) and int(rate) in FRAME_RATES:
		result["frameRate"] = int(rate)
	for key in ["controlHints", "vibrate", "online"]:
		if old.get(key) is bool:
			result[key] = old[key]
	for key in ["ambientVolume", "effectsVolume", "musicVolume"]:
		if LegacySave.number(old.get(key)) and float(old[key]) >= 0.0 and float(old[key]) <= 100.0:
			result[key] = float(old[key])
	return result

# Legacy sliders stored 0..1. LAB uses integer percentages and an
# explicit 1 means 1%, so leave integer settings unchanged.
static func volume_percent(value: float) -> float:
	return value*100.0 if value>0.0 and value<1.0 else clampf(value,0,100)

func apply_game_settings() -> void:
	Engine.max_fps = int(game_settings["frameRate"])
	if is_instance_valid(fps_label):
		fps_label.visible = bool(game_settings["showFPS"])
		if is_instance_valid(dive_species):
			position_fps_label()
	for rate in fresh_fps_buttons:
		var button: Button = fresh_fps_buttons[rate]
		button.set_pressed_no_signal(int(rate) == int(game_settings["frameRate"]))
	if is_instance_valid(fps_toggle):
		fps_toggle.set_pressed_no_signal(bool(game_settings["showFPS"]))
	for key in settings_volume:
		var slider: HSlider = settings_volume[key]
		slider.set_value_no_signal(volume_percent(float(game_settings[key])))
	for key in settings_preferences:
		var toggle: CheckButton = settings_preferences[key]
		toggle.set_pressed_no_signal(bool(game_settings[key]))

func refresh_ros_temperature() -> void:
	ros_temperature.text = "Час і погода   ·   Вода %.1f °C" % river_scene.weather.temperature

func add_quality_switch(column: VBoxContainer) -> void:
	var button := FreshUI.button("Графіка Росі · Авто",false,44)
	column.add_child(button)
	ros_quality_buttons.append(button)
	button.pressed.connect(func():
		if river_scene_ready:
			select_ros_quality((river_scene.quality_index+1)%RiverScene.PRESETS.size(),true)
	)

func select_ros_quality(index: int, persist: bool) -> void:
	river_scene.set_quality(index)
	for button in ros_quality_buttons:
		button.text = "Графіка Росі · "+RiverScene.PRESETS[river_scene.quality_index]
	if persist:
		var video := ConfigFile.new()
		video.set_value("ros","quality",river_scene.quality_index)
		if video.save(ROS_VIDEO_PATH)!=OK:
			push_warning("Не вдалося зберегти якість графіки Росі.")

func setup_game_settings(row: HBoxContainer) -> void:
	settings_button = Button.new()
	settings_button.text = "⚙"
	settings_button.custom_minimum_size.y = 44
	settings_button.tooltip_text = "Налаштування"
	row.add_child(settings_button)
	settings_dialog = MenuPage.new()
	settings_dialog.title = "Налаштування та сервіс"
	add_child(settings_dialog)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	settings_dialog.add_child(column)
	settings_content = column
	var graphics := FreshUI.panel()
	column.add_child(graphics)
	var graphics_body := VBoxContainer.new()
	graphics.add_child(graphics_body)
	var graphics_title := FreshUI.label("Графіка", 17)
	graphics_title.add_theme_font_override("font", home_bold_font())
	graphics_body.add_child(graphics_title)
	graphics_body.add_child(FreshUI.label("Частота кадрів", 13, Color("#bfc4c1")))
	var rates := GridContainer.new()
	rates.columns = 3
	graphics_body.add_child(rates)
	for rate in FRAME_RATES:
		var option := FreshUI.button("Без ліміту" if rate == 0 else str(rate), false, 42)
		option.toggle_mode = true
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rates.add_child(option)
		fresh_fps_buttons[rate] = option
		option.pressed.connect(set_fresh_fps.bind(rate))
	fps_toggle = CheckButton.new()
	fps_toggle.text = "Показувати FPS"
	fps_toggle.custom_minimum_size.y = 44
	graphics_body.add_child(fps_toggle)
	fps_toggle.toggled.connect(func(enabled: bool):
		game_settings["showFPS"] = enabled
		apply_game_settings()
		save_native_progress()
	)
	settings_river_toggle = CheckButton.new()
	settings_river_toggle.text = "3D Рось · лабораторія"
	settings_river_toggle.button_pressed = river_3d_enabled
	settings_river_toggle.custom_minimum_size.y = 44
	graphics_body.add_child(settings_river_toggle)
	settings_river_toggle.toggled.connect(set_river_mode)
	add_quality_switch(graphics_body)
	if OS.has_feature("android"):
		var diagnostic := FreshUI.button("Копіювати звіт про виліт", false, 44)
		graphics_body.add_child(diagnostic)
		diagnostic.pressed.connect(func():
			ros_copy_diagnostics()
			diagnostic.text = "Звіт скопійовано"
		)
	var sound := FreshUI.panel()
	column.add_child(sound)
	var sound_body := VBoxContainer.new()
	sound.add_child(sound_body)
	sound_body.add_child(FreshUI.label("Звук і керування", 17))
	for key in ["musicVolume","ambientVolume","effectsVolume"]:
		var caption: String = {"musicVolume":"Музика","ambientVolume":"Звуки природи","effectsVolume":"Ефекти"}[key]
		var line := HBoxContainer.new()
		sound_body.add_child(line)
		var label := FreshUI.label(caption, 12)
		label.custom_minimum_size.x = 110
		line.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size = Vector2(100, 44)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(slider)
		settings_volume[key] = slider
		slider.value_changed.connect(set_saved_volume.bind(key))
	for key in ["vibrate","controlHints"]:
		var toggle := CheckButton.new()
		toggle.text = "Вібрація" if key == "vibrate" else "Підказки"
		toggle.custom_minimum_size.y = 44
		sound_body.add_child(toggle)
		settings_preferences[key] = toggle
		toggle.toggled.connect(set_saved_preference.bind(key))
	sound_body.add_child(FreshUI.label("Звуки річки й дощу працюють у 3D на Росі. У меню та під час паузи вони стихають.", 11, Color("#bfc4c1")))
	var saves := FreshUI.panel()
	column.add_child(saves)
	var save_body := VBoxContainer.new()
	saves.add_child(save_body)
	save_body.add_child(FreshUI.label("Збереження", 17))
	var save_now := FreshUI.button("Зберегти прогрес", true)
	save_body.add_child(save_now)
	save_now.pressed.connect(save_native_progress)
	var imports := FreshUI.button("Перенесення та імпорт")
	save_body.add_child(imports)
	imports.pressed.connect(func():
		settings_dialog.hide()
		home_save_dialog.popup_centered()
	)
	var updates := FreshUI.panel(Color("#b49a56"))
	settings_update_panel = updates
	column.add_child(updates)
	var update_body := VBoxContainer.new()
	updates.add_child(update_body)
	update_body.add_child(FreshUI.label("Оновлення гри", 17, Color("#e8cb74")))
	lab_update_status = FreshUI.label("Поточна версія: " + lab_updater.current_name, 13)
	update_body.add_child(lab_update_status)
	lab_update_check = FreshUI.button("Перевірити оновлення", true, 44)
	update_body.add_child(lab_update_check)
	lab_update_check.pressed.connect(func():
		if not content_update_busy():
			lab_updater.check()
	)
	lab_update_download = FreshUI.button("Оновити гру", true, 44)
	update_body.add_child(lab_update_download)
	lab_update_download.disabled = true
	lab_update_download.pressed.connect(open_lab_update)
	lab_content_panel = VBoxContainer.new()
	update_body.add_child(lab_content_panel)
	lab_content_panel.hide()
	lab_content_panel.add_child(FreshUI.label("Оновлення ресурсів без APK", 15))
	lab_content_status = FreshUI.label("Ресурси вбудовані в APK.", 13)
	lab_content_panel.add_child(lab_content_status)
	lab_content_action = FreshUI.button("Перевірити ресурси", true, 44)
	lab_content_panel.add_child(lab_content_action)
	lab_content_action.pressed.connect(on_lab_content_action)
	lab_content_progress = ProgressBar.new()
	lab_content_progress.max_value = 100.0
	lab_content_panel.add_child(lab_content_progress)
	lab_content_cancel = FreshUI.button("Скасувати", false, 44)
	lab_content_panel.add_child(lab_content_cancel)
	lab_content_cancel.pressed.connect(func():
		if is_instance_valid(lab_content_downloader):
			lab_content_downloader.cancel()
	)
	settings_button.pressed.connect(func():
		if cast_state == CastState.IDLE:
			apply_game_settings()
			lab_update_download.disabled = lab_updater.latest.is_empty() or lab_updater.busy or lab_updater.downloading
			settings_dialog.popup_centered()
	)
	apply_game_settings()

func set_saved_volume(value: float, key: String) -> void:
	game_settings[key] = value
	save_native_progress()

func set_saved_preference(value: bool, key: String) -> void:
	game_settings[key] = value
	save_native_progress()

func set_fresh_fps(rate: int) -> void:
	game_settings["frameRate"] = rate
	apply_game_settings()
	save_native_progress()

func verify_settings_model() -> void:
	assert(valid_game_settings(game_settings), "Original settings defaults")
	var sample: Dictionary = import_game_settings({"frameRate": 30.0, "vibrate": false, "musicVolume": 0.2})
	assert(valid_game_settings(sample) and sample["frameRate"] == 30 and not sample["vibrate"] and is_equal_approx(float(sample["musicVolume"]), 0.2), "Imported preferences")
	assert(import_game_settings({"frameRate": -99})["frameRate"] == game_settings["frameRate"], "Invalid FPS fallback")
	var invalid: Dictionary = sample.duplicate(true)
	invalid["frameRate"] = -1
	assert(not valid_game_settings(invalid), "Reject invalid settings")
	print("SETTINGS_MODEL_PASS")

func verify_extended_save_compatibility() -> void:
	var initial: Dictionary = native_snapshot()
	var sample: Dictionary = initial.duplicate(true)
	sample["lab_money_cents"] = 99999999
	sample["lab_xp"] = lab_xp_threshold(100)
	sample["owned_tackle"]["float"].append(6)
	sample["tackle_condition"]["float"][6] = 42
	sample["tackle_selection"]["float"] = 6
	sample["sonar_owned"].append(2)
	sample["sonar_active"] = 2
	sample["research_days"][1] = {"day":0, "count":3}
	sample["prut_quest"] = {"day":0, "count":2, "species":[], "spots":[3], "paidReleases":2}
	sample["fish_population"][0] = {"at":0.0, "schools":[{"id":0,"x":0.5,"y":0.5,"stock":0.42,"angle":1.0}]}
	sample["level_location_pass"].append(19)
	sample["game_settings"]["frameRate"] = 30
	sample["game_settings"]["showFPS"] = true
	sample["artifact_state"]["found"][0] = 1
	sample["achievement_unlocked"][0] = true
	sample["achievement_claimed"][0] = true
	assert(validate_native_state(sample), "Extended native state")
	assert(apply_native_state(NativeSave.decode(NativeSave.encode(sample))), "Extended restore")
	assert(native_snapshot() == sample, "All extended fields round trip")
	# Re-applying a save must never credit rewards, re-buy items, or age permits.
	assert(apply_native_state(sample) and native_snapshot() == sample, "Idempotent restore")
	var cases: Array[Dictionary] = []
	var bad: Dictionary = sample.duplicate(true)
	bad["sonar_active"] = 0
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["research_days"][1]["count"] = 4
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["fish_population"][0]["schools"][0]["stock"] = -1.0
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["level_location_pass"].append(19)
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["game_settings"]["frameRate"] = -10
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["tackle_selection"]["float"] = 2
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["achievement_unlocked"].erase(0)
	cases.append(bad)
	bad = sample.duplicate(true)
	bad["achievement_claimed"][0] = 1
	cases.append(bad)
	for candidate in cases:
		assert(not apply_native_state(candidate) and native_snapshot() == sample, "Rejected extended state leaves live progress unchanged")
	# Simulate the first LAB save format, before later additive modules existed.
	var oldest: Dictionary = initial.duplicate(true)
	for key in ["artifact_state", "research_days", "prut_quest", "sonar_owned", "sonar_active", "fish_population", "level_location_pass", "game_settings"]:
		oldest.erase(key)
	for key in ["owned_tackle", "tackle_selection", "tackle_condition"]:
		oldest[key].erase("float")
	oldest["lab_money_cents"] = 456789
	oldest["active_location_id"] = 19
	assert(apply_native_state(oldest), "Oldest LAB schema upgrade")
	assert(lab_money_cents == 456789 and active_location_id == 19 and level_location_pass.has(19) and owned_tackle["float"].has(0), "Preserve old balance and location")
	assert(validate_native_state(native_snapshot()), "Upgraded state validates")
	assert(apply_native_state(initial) and native_snapshot() == initial, "Restore clean startup after test")
	print("EXTENDED_SAVE_COMPATIBILITY_PASS")

# JSON catalog IDs decode as floats while native state uses integer IDs.
# Array.has is type-sensitive; compare normalized numeric habitat IDs.
static func fish_matches_water(entry: Dictionary, water: int) -> bool:
	var habitats: Variant = entry.get("loc", [])
	if not habitats is Array:
		return false
	for id in habitats:
		if (id is int or id is float) and float(id) == float(water):
			return true
	return false

func build_fish_pool_index() -> void:
	water_pool_cache.clear()
	bait_pool_cache.clear()
	spin_pool_cache.clear()
	for location in catalog.data.locations:
		var water: int = int(location["water"])
		if water_pool_cache.has(water):
			continue
		var entries: Array[Dictionary] = []
		var baits: Dictionary = {}
		var lures: Dictionary = {}
		for bait in catalog.data.baits:
			baits[str(bait[0])] = []
		for i in range(catalog.data.spinLures.size()):
			lures[i] = []
		for entry in catalog.data.fish:
			if not fish_matches_water(entry, water):
				continue
			entries.append(entry)
			var allowed: Variant = entry.get("baits")
			if allowed is Array:
				for bait in baits:
					if allowed.has(bait):
						baits[bait].append(entry)
			for i in lures:
				if catalog.data.spinLures[i][4].has(entry["id"]):
					lures[i].append(entry)
		water_pool_cache[water] = entries
		bait_pool_cache[water] = baits
		spin_pool_cache[water] = lures

static func group_schools(schools: Array) -> Dictionary:
	var result: Dictionary = {}
	for q in schools:
		var id: int = int(q["id"])
		if not result.has(id):
			result[id] = []
		result[id].append(q)
	return result

func verify_pool_index() -> void:
	for location in range(catalog.data.locations.size()):
		var expected: Array[Dictionary] = []
		for entry in catalog.data.fish:
			if fish_matches_water(entry, int(catalog.data.locations[location]["water"])):
				expected.append(entry)
		assert(fish_pool(location) == expected, "Indexed fish pool preserves original ordering")
		for bait in catalog.data.baits:
			var filtered: Array[Dictionary] = []
			for entry in expected:
				if entry["baits"] is Array and entry["baits"].has(bait[0]):
					filtered.append(entry)
			assert(bait_pool(location, str(bait[0])) == filtered, "Indexed bait pool equivalence")
		for i in range(catalog.data.spinLures.size()):
			var filtered: Array[Dictionary] = []
			for entry in expected:
				if catalog.data.spinLures[i][4].has(entry["id"]):
					filtered.append(entry)
			assert(spin_pool(location, i) == filtered, "Indexed lure pool equivalence")
	var detached: Array[Dictionary] = fish_pool(0)
	detached.clear()
	assert(not fish_pool(0).is_empty(), "Caller cannot clear cached pool")
	var schools: Array = [{"id":0,"x":0.5,"y":0.5,"stock":0.8},{"id":1,"x":0.4,"y":0.5,"stock":0.9},{"id":0,"x":0.6,"y":0.6,"stock":0.7}]
	var grouped: Dictionary = group_schools(schools)
	for entry in catalog.data.fish:
		assert(is_equal_approx(school_factor(entry, schools, Vector2(0.5,0.5), 1.4), school_factor(entry, grouped.get(int(entry["id"]), []), Vector2(0.5,0.5), 1.4)), "Grouped schools preserve catch probabilities")
	print("POOL_INDEX_OPTIMIZATION_PASS")

# Temporary mobile HUD styling, shared independently of the scene renderer.
func mobile_style(color: Color, edge: Color, margin: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

func build_mobile_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 14
	result.set_constant("separation", "VBoxContainer", 5)
	result.set_constant("separation", "HBoxContainer", 5)
	var edge := Color(0.28, 0.47, 0.36, 0.8)
	result.set_stylebox("panel", "PanelContainer", mobile_style(Color(0.045, 0.11, 0.09, 0.88), edge, 8))
	for control_type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", control_type, mobile_style(Color(0.11, 0.24, 0.19, 0.94), edge))
		result.set_stylebox("hover", control_type, mobile_style(Color(0.17, 0.32, 0.24), edge))
		result.set_stylebox("pressed", control_type, mobile_style(Color(0.23, 0.43, 0.29), edge))
		result.set_stylebox("disabled", control_type, mobile_style(Color(0.08, 0.15, 0.12, 0.85), Color(0.22, 0.31, 0.26)))
		result.set_color("font_color", control_type, Color(0.94, 0.97, 0.93))
		result.set_color("font_disabled_color", control_type, Color(0.63, 0.71, 0.66))
	result.set_stylebox("panel", "PopupMenu", mobile_style(Color(0.055, 0.13, 0.10), edge))
	result.set_stylebox("hover", "PopupMenu", mobile_style(Color(0.20, 0.34, 0.25), edge))
	return result

func compact_mobile_controls(node: Node) -> void:
	if node is OptionButton:
		node.fit_to_longest_item = false
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif node is Button:
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	elif node is Label:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if node is Control and node.custom_minimum_size.x > 280:
		node.custom_minimum_size.x = 280
	for child in node.get_children():
		compact_mobile_controls(child)

func back_from_menu(dialog: MenuPage) -> void:
	if dialog == home_water_dialog and home_water_stage:
		show_home_water_groups()
		return
	if dialog == tackle_dialog and equipment_item_page.visible:
		show_equipment_items(false)
		return
	if dialog == encyclopedia_dialog and encyclopedia_entry_page.visible:
		show_encyclopedia_page(false)
		return
	dialog.hide()
	if dialog == stats_dialog or dialog == ranking_dialog:
		home_open = true
	elif dialog == medal_dialog or dialog == profile_avatar_dialog:
		stats_dialog.popup_centered()
	elif dialog in [achievement_dialog, artifact_journal, order_dialog, research_dialog]:
		home_journal_dialog.popup_centered()
	elif dialog in [sonar_dialog, artifact_shop]:
		refresh_shop()
		shop_dialog.popup_centered()
	elif dialog == resale_dialog:
		tackle_button.pressed.emit()
	elif dialog == home_save_dialog:
		settings_button.pressed.emit()

func prepare_mobile_dialog(dialog: AcceptDialog) -> void:
	dialog.theme = interior_ui_theme
	style_primary_action(dialog.get_ok_button())
	dialog.get_ok_button().autowrap_mode = TextServer.AUTOWRAP_OFF
	dialog.get_ok_button().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Nested confirmations (for example catch sales) need the same mobile styling.
	for nested in dialog.get_children():
		if nested is AcceptDialog and not nested is FileDialog:
			prepare_mobile_dialog(nested)
	if dialog is ConfirmationDialog:
		var cancel: Button = (dialog as ConfirmationDialog).get_cancel_button()
		# Native dialog buttons need intrinsic text widths, not wrapped text in a narrow column.
		for action: Button in [cancel, dialog.get_ok_button()]:
			action.autowrap_mode = TextServer.AUTOWRAP_OFF
			action.custom_minimum_size = Vector2(120, 44)
			action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dialog.dialog_autowrap = true
		dialog.about_to_popup.connect(func(): compact_confirmation.call_deferred(dialog))
		return
	for child in dialog.get_children():
		if child is VBoxContainer:
			var scroll := ScrollContainer.new()
			scroll.name = "OriginalMenuScroll"
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			scroll.custom_minimum_size = Vector2(300, minf(540.0, maxf(100.0, child.get_combined_minimum_size().y)))
			dialog.remove_child(child)
			dialog.add_child(scroll)
			scroll.add_child(child)
			child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dialog.about_to_popup.connect(func(): layout_original_dialog.call_deferred(dialog, scroll))
			break

# PASS lets a drag beginning on a card or button reach the native ScrollContainer.
# Godot cancels pending button presses when a scroll gesture begins.
func allow_menu_drag(node: Node) -> void:
	if node is Control and not (node is Slider or node is ScrollContainer):
		var control := node as Control
		if control.mouse_filter == Control.MOUSE_FILTER_STOP:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		allow_menu_drag(child)

func prepare_menu_page(page: MenuPage, overlay: CanvasLayer) -> void:
	var body: VBoxContainer
	for child in page.get_children():
		if child is VBoxContainer:
			body = child
			break
	if body != null:
		page.remove_child(body)
	else:
		body = VBoxContainer.new()
		page.message_label = Label.new()
		page.message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(page.message_label)
	page.reparent(overlay, false)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = interior_ui_theme
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#101914")
	background.content_margin_left = 0
	background.content_margin_right = 0
	background.content_margin_top = 0
	background.content_margin_bottom = 0
	page.add_theme_stylebox_override("panel", background)
	# PanelContainer lays out these three layers over the same full screen rect.
	var backdrop := FreshUI.picture(photo, 0, 0)
	backdrop.name = "MenuBackdrop"
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page.add_child(backdrop)
	menu_backdrops.append(backdrop)
	page.about_to_popup.connect(func(): backdrop.texture = photo)
	var shade := FreshUI.picture(home_header_fade(), 0, 0)
	shade.name = "MenuBackdropShade"
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	page.add_child(shade)
	# Retain the original content margins without insetting the backdrop.
	var inset := MarginContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 18 if side == "bottom" else 10)
	page.add_child(inset)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	inset.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	var back := FreshUI.button("‹", false, 42)
	back.custom_minimum_size.x = 42
	header.add_child(back)
	back.pressed.connect(back_from_menu.bind(page))
	var title := Label.new()
	title.text = page.title
	title.add_theme_font_override("font", home_bold_font())
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("#f4dfb1"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title)
	if page == shop_dialog:
		var wallet := HBoxContainer.new()
		wallet.alignment = BoxContainer.ALIGNMENT_END
		header.add_child(wallet)
		var coin := HomeGlyph.new()
		coin.kind = "coin"
		coin.custom_minimum_size = Vector2(18,18)
		wallet.add_child(coin)
		shop_balance.reparent(wallet, false)
		shop_balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Categories remain part of the swipeable body.
	elif page == stats_dialog:
		var wallet := HBoxContainer.new()
		header.add_child(wallet)
		var coin := HomeGlyph.new()
		coin.kind = "coin"
		coin.custom_minimum_size = Vector2(18,18)
		wallet.add_child(coin)
		profile_balance.reparent(wallet, false)
		profile_balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
	elif page == home_water_dialog:
		var wallet := HBoxContainer.new()
		wallet.alignment = BoxContainer.ALIGNMENT_END
		header.add_child(wallet)
		var coin := HomeGlyph.new()
		coin.kind = "coin"
		coin.custom_minimum_size = Vector2(18,18)
		wallet.add_child(coin)
		home_water_notice.reparent(wallet, false)
		home_water_notice.autowrap_mode = TextServer.AUTOWRAP_OFF
		home_water_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page.body_scroll = ScrollContainer.new()
	page.body_scroll.name = "PageScroll"
	page.body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page.body_scroll.scroll_deadzone = 12
	page.body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(page.body_scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.body_scroll.add_child(body)
	if page == home_water_dialog:
		page.body_scroll.resized.connect(fit_home_water_carousel)
		fit_home_water_carousel.call_deferred()
	allow_menu_drag(body)
	# Keep selection actions accessible while scrolling long journal lists.
	if page == achievement_dialog:
		achievement_claim_button.reparent(root, false)
	elif page == order_dialog:
		var action_row: Node = order_accept_button.get_parent()
		order_detail.reparent(root, false)
		action_row.reparent(root, false)
	var nav_frame := FreshUI.panel(Color("#404a3c"))
	nav_frame.add_theme_stylebox_override("panel", FreshUI.surface(Color("#142119"), Color.TRANSPARENT, 13, 3, 0.62))
	root.add_child(nav_frame)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 0)
	nav_frame.add_child(footer)
	for i in range(4):
		var nav := FreshUI.button("", false, 48)
		nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		style_menu_nav_item(nav, (i == 2 and page == ranking_dialog) or (i == 3 and page in [stats_dialog, profile_avatar_dialog, medal_dialog]))
		footer.add_child(nav)
		var nav_column := VBoxContainer.new()
		nav_column.alignment = BoxContainer.ALIGNMENT_CENTER
		nav_column.add_theme_constant_override("separation", 0)
		nav_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nav.add_child(nav_column)
		nav_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon := HomeGlyph.new()
		icon.kind = ["home","fish","trophy","profile"][i]
		icon.tint = Color("#91c955") if (i == 2 and page == ranking_dialog) or (i == 3 and page in [stats_dialog, profile_avatar_dialog, medal_dialog]) else Color("#d9bd77")
		icon.custom_minimum_size = Vector2(22,22)
		nav_column.add_child(icon)
		var caption := FreshUI.label(["Головна","Риболовля","Рейтинг","Профіль"][i], 11, icon.tint)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nav_column.add_child(caption)
		nav.pressed.connect(open_page_navigation.bind(page, i))

func style_menu_nav_item(item: Button, active: bool) -> void:
	if active:
		var selected := FreshUI.surface(Color("#253a20"), Color("#a8d36c"), 8, 1, 0.36)
		selected.set_border_width_all(0)
		selected.border_width_bottom = 2
		item.add_theme_stylebox_override("normal", selected)
	else:
		item.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	item.add_theme_stylebox_override("hover", FreshUI.surface(Color("#253523"), Color.TRANSPARENT, 8, 1, 0.4))
	item.add_theme_stylebox_override("pressed", FreshUI.surface(Color("#253523"), Color.TRANSPARENT, 8, 1, 0.65))

func open_page_navigation(page: MenuPage, index: int) -> void:
	page.hide()
	match index:
		0: home_open = true
		1: home_open = false
		2: ranking_dialog.popup_centered()
		3:
			stats_dialog.dialog_text = player_stats_text()
			stats_dialog.popup_centered()

# Container layout can finish after the process tick. Track the resulting
# rectangle, including changes caused by folding or wrapping a long title.
func position_fps_label() -> void:
	if not is_instance_valid(fps_label) or not fps_label.visible:
		return
	if controls_panel.visible:
		fps_label.position.y = controls_panel.get_global_rect().end.y+5.0
	elif dive_species.visible:
		fps_label.position.y = dive_species.get_global_rect().end.y+5.0
	else:
		fps_label.position.y = 8.0

func refresh_hud_height() -> void:
	if is_instance_valid(controls_panel):
		controls_panel.offset_bottom = controls_panel.offset_top + controls_panel.get_combined_minimum_size().y
	if is_instance_valid(fishing_bottom):
		fishing_bottom.offset_top = fishing_bottom.offset_bottom - fishing_bottom.get_combined_minimum_size().y

# Mobile-first navigation using native gameplay panels.
# Keep this navigation layer independent of the fishing scene renderer.
# The approved home layout is composed separately from all legacy menu widgets.
func setup_original_home(overlay: CanvasLayer) -> void:
	home_panel = Control.new()
	overlay.add_child(home_panel)
	home_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	home_panel.theme = interior_ui_theme
	var background := ColorRect.new()
	background.color = Color("#101914")
	home_panel.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The location is the background of the entire home screen, not a button.
	home_hero = FreshUI.picture(photo, 0, 0)
	home_panel.add_child(home_hero)
	home_hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shade := TextureRect.new()
	shade.texture = home_header_fade()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 5)
	home_panel.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 10
	root.offset_right = -10
	root.offset_top = 8
	root.offset_bottom = -16
	var hero := Control.new()
	hero.custom_minimum_size.y = 214
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hero)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(brand)
	brand.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	brand.offset_top = -60
	brand.offset_bottom = -12
	var title := FreshUI.label("Українська риболовля", 25, Color("#f4dfb1"))
	title.add_theme_font_override("font", home_bold_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 2)
	brand.add_child(title)
	var sub := FreshUI.label("— Симулятор —", 13, Color("#d9bd77"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_child(sub)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 62
	header.add_theme_constant_override("separation", 8)
	hero.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 9
	header.offset_right = -9
	header.offset_top = 8
	header.offset_bottom = 70
	var avatar := FreshUI.panel(Color("#b49a56"))
	avatar.add_theme_stylebox_override("panel", FreshUI.surface(Color("#302c20"), Color("#d6ba63"), 27, 5))
	header.add_child(avatar)
	avatar.custom_minimum_size = Vector2(54,54)
	avatar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home_avatar_picture = FreshUI.picture(round_avatar_texture(player_avatar), 42, 42)
	avatar.add_child(home_avatar_picture)
	var player := VBoxContainer.new()
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player.alignment = BoxContainer.ALIGNMENT_CENTER
	player.add_theme_constant_override("separation", 2)
	header.add_child(player)
	home_profile = FreshUI.label("", 15, Color("#f4dfb1"))
	home_profile.autowrap_mode = TextServer.AUTOWRAP_OFF
	home_profile.add_theme_font_override("font", home_bold_font())
	player.add_child(home_profile)
	home_xp_bar = ProgressBar.new()
	home_xp_bar.show_percentage = false
	home_xp_bar.custom_minimum_size.y = 6
	home_xp_bar.add_theme_stylebox_override("background", FreshUI.surface(Color("#262c26"), Color("#394437"), 3, 0))
	home_xp_bar.add_theme_stylebox_override("fill", FreshUI.surface(Color("#86ba4d"), Color("#a4cb68"), 3, 0))
	player.add_child(home_xp_bar)
	home_xp_text = FreshUI.label("", 10, Color("#d0d2ca"))
	home_xp_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	player.add_child(home_xp_text)
	var money := VBoxContainer.new()
	money.custom_minimum_size.x = 98
	money.size_flags_horizontal = Control.SIZE_SHRINK_END
	money.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	money.alignment = BoxContainer.ALIGNMENT_CENTER
	money.add_theme_constant_override("separation", 2)
	header.add_child(money)
	var balance_title := FreshUI.label("Баланс", 11, Color("#dec773"))
	balance_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	balance_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	money.add_child(balance_title)
	var wallet := HBoxContainer.new()
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet.add_theme_constant_override("separation", 4)
	money.add_child(wallet)
	var coin := HomeGlyph.new()
	coin.kind = "coin"
	coin.custom_minimum_size = Vector2(16,16)
	wallet.add_child(coin)
	home_balance = FreshUI.label("", 13, Color("#f4d76b"))
	home_balance.autowrap_mode = TextServer.AUTOWRAP_OFF
	home_balance.add_theme_font_override("font", home_bold_font())
	home_balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet.add_child(home_balance)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 5)
	scroll.add_child(stack)
	var tiles := GridContainer.new()
	tiles.columns = 1
	tiles.add_theme_constant_override("v_separation", 4)
	stack.add_child(tiles)
	add_home_tile(tiles, "Магазин", "Снасті, наживки та ліцензії", open_home_shop, null, "shop")
	add_home_tile(tiles, "Спорядження", "Комплекти та оснащення", func(): tackle_button.pressed.emit(), menu_icon("grod-0"), "gear")
	add_home_tile(tiles, "Щоденник", "Досягнення, замовлення, дослідження", func(): home_journal_dialog.popup_centered(), null, "journal")
	setup_home_journal()
	add_home_tile(tiles, "Енциклопедія", "Види риб та інформація", func(): encyclopedia_button.pressed.emit(), menu_icon("f0"), "book")
	add_home_tile(tiles, "Водойми", "Обирай локацію для риболовлі", open_home_waters, null, "water")
	setup_ranking_page()
	home_base_tile = add_home_tile(tiles, "Рибальська база", "Незабаром", func(): pass, null, "base")
	home_base_tile.disabled = true
	home_base_tile.modulate = Color(0.90, 0.90, 0.90)
	add_home_tile(tiles, "Налаштування", "Графіка, збереження, оновлення", func(): settings_button.pressed.emit(), null, "settings")
	home_exit_confirm = ConfirmationDialog.new()
	home_exit_confirm.title = "Вихід із гри"
	home_exit_confirm.ok_button_text = "Вийти"
	home_exit_confirm.cancel_button_text = "Скасувати"
	home_exit_confirm.dialog_autowrap = true
	add_child(home_exit_confirm)
	home_exit_confirm.get_cancel_button().custom_minimum_size.y = 44
	home_exit_confirm.confirmed.connect(confirm_home_exit)
	add_home_tile(tiles, "Вихід", "Зберегти прогрес і закрити гру", open_home_exit, null, "exit")
	lab_home_update = FreshUI.button("Доступне оновлення", true, 40)
	lab_home_update.hide()
	stack.add_child(lab_home_update)
	lab_home_update.pressed.connect(open_lab_update)
	var version := FreshUI.label("PENGUIN GAMES · " + lab_updater.current_name, 9, Color("#a0a59b"))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(version)
	var nav_frame := FreshUI.panel(Color("#404a3c"))
	nav_frame.add_theme_stylebox_override("panel", FreshUI.surface(Color("#142119"), Color.TRANSPARENT, 13, 3, 0.62))
	root.add_child(nav_frame)
	home_nav = HBoxContainer.new()
	home_nav.add_theme_constant_override("separation", 0)
	nav_frame.add_child(home_nav)
	for i in range(4):
		var item := FreshUI.button("", false, 48)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		style_menu_nav_item(item, i == 0)
		home_nav.add_child(item)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 0)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(column)
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon := HomeGlyph.new()
		icon.kind = ["home", "fish", "trophy", "profile"][i]
		icon.tint = Color("#91c955") if i == 0 else Color("#d9bd77")
		icon.custom_minimum_size = Vector2(22, 22)
		column.add_child(icon)
		var caption := FreshUI.label(["Головна", "Риболовля", "Рейтинг", "Профіль"][i], 11, icon.tint)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(caption)
		item.pressed.connect(open_home_navigation.bind(i))
	refresh_home_header()
	home_water_dialog = MenuPage.new()
	home_water_dialog.title = "Водойми"
	home_water_dialog.ok_button_text = "Закрити"
	add_child(home_water_dialog)
	var water_column := VBoxContainer.new()
	home_water_dialog.add_child(water_column)
	home_water_notice = FreshUI.label("", 14, Color("#e8cb74"))
	water_column.add_child(home_water_notice)
	home_water_carousel = SwipeWaterPicker.new()
	water_column.add_child(home_water_carousel)
	home_water_carousel.item_selected.connect(func(_index: int): refresh_home_water_card())
	home_water_carousel.card_activated.connect(confirm_home_water_card)

# Shared navigation for the main screen and the in-fishing menu.
func setup_ranking_page() -> void:
	ranking_dialog = MenuPage.new()
	ranking_dialog.title = "Рекорди та рейтинг"
	add_child(ranking_dialog)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	ranking_dialog.add_child(content)
	var online := FreshUI.button("Рейтинг гравців · Незабаром", false, 48)
	online.disabled = true
	content.add_child(online)
	content.add_child(menu_section_rule())
	var heading := FreshUI.label("Особисті рекорди", 18, Color("#f4dfb1"))
	heading.add_theme_font_override("font", home_bold_font())
	content.add_child(heading)
	ranking_records_list = MenuCards.new()
	ranking_records_list.wide_cards = true
	ranking_records_list.custom_card_height = 96
	ranking_records_list.fit_card_content = true
	content.add_child(ranking_records_list)
	ranking_dialog.about_to_popup.connect(func(): populate_personal_records(ranking_records_list))

func setup_home_journal() -> void:
	home_journal_dialog = MenuPage.new()
	home_journal_dialog.title = "Щоденник рибалки"
	add_child(home_journal_dialog)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	home_journal_dialog.add_child(content)
	var overview := FreshUI.panel(Color("#b49a56"))
	content.add_child(overview)
	var intro := VBoxContainer.new()
	overview.add_child(intro)
	var heading := FreshUI.label("Твої пригоди", 19, Color("#f4d76b"))
	heading.add_theme_font_override("font", home_bold_font())
	intro.add_child(heading)
	journal_overview = FreshUI.label("", 13, Color("#d0d4cd"))
	intro.add_child(journal_overview)
	var tiles := VBoxContainer.new()
	tiles.add_theme_constant_override("separation", 7)
	content.add_child(tiles)
	add_journal_link(tiles, "Досягнення", "Нагороди за успіхи в риболовлі", "trophy", null, func(): (journal_routes["Досягнення"] as Button).pressed.emit())
	add_journal_link(tiles, "Замовлення", "Приймай та виконуй торгові замовлення", "book", menu_icon("f1"), func():
		refresh_orders()
		order_dialog.popup_centered()
	)
	add_journal_link(tiles, "Артефакти", "Таємниці Карпат та колекції", "book", menu_icon("artifact-0"), func(): (journal_routes["Артефакти"] as Button).pressed.emit())
	add_journal_link(tiles, "Дослідження", "Щоденні завдання на водоймах", "water", null, func(): (journal_routes["Дослідницькі завдання"] as Button).pressed.emit())
	home_journal_dialog.about_to_popup.connect(refresh_journal_overview)

func refresh_journal_overview() -> void:
	unlock_ready_achievements()
	var ready: int = 0
	for id in achievement_unlocked:
		if not achievement_claimed.has(id):
			ready += 1
	journal_overview.text = "Активні замовлення: %d/3  ·  Нагороди: %d" % [order_active.size(), ready]
	(journal_counts["Досягнення"] as Label).text = "Отримано %d/%d" % [achievement_claimed.size(), catalog.data.achievements.size()]
	(journal_counts["Замовлення"] as Label).text = "Активні %d/3 · Виконано %d" % [order_active.size(), int(player_stats.get("orders_completed",0))]
	(journal_counts["Артефакти"] as Label).text = "Знайдено видів %d/%d" % [artifact_state["found"].size(), artifact_data["artifacts"].size()]
	(journal_counts["Дослідження"] as Label).text = "Ігрова доба %d" % (research_day()+1)

func add_journal_link(content: Container, caption: String, subtitle: String, glyph: String, art: Texture2D, action: Callable) -> void:
	var button := FreshUI.button("", false, 90)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = caption
	content.add_child(button)
	journal_cards[caption] = button
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.offset_top = 7
	row.offset_bottom = -7
	if art != null:
		row.add_child(FreshUI.picture(art, 54, 54))
	else:
		var marker := HomeGlyph.new()
		marker.kind = glyph
		marker.custom_minimum_size = Vector2(54,54)
		row.add_child(marker)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.add_theme_constant_override("separation", 3)
	row.add_child(labels)
	var title := FreshUI.label(caption, 16)
	title.add_theme_font_override("font", home_bold_font())
	labels.add_child(title)
	labels.add_child(FreshUI.label(subtitle, 11, Color("#c4c9c1")))
	var count := FreshUI.label("", 11, Color("#b6cf83"))
	labels.add_child(count)
	journal_counts[caption] = count
	var arrow := FreshUI.label("›", 24, Color("#e6c66f"))
	arrow.custom_minimum_size.x = 18
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(arrow)
	button.pressed.connect(func():
		if cast_state != CastState.IDLE:
			return
		home_journal_dialog.hide()
		action.call()
	)

func open_home_navigation(index: int) -> void:
	match index:
		0: home_open = true
		1: home_open = false
		2: ranking_dialog.popup_centered()
		3:
			stats_dialog.dialog_text = player_stats_text()
			stats_dialog.popup_centered()

func open_home_shop() -> void:
	select_shop_group(1 if spin_mode else 2 if feeder_mode else 0)
	shop_dialog.popup_centered()

func refresh_home_header() -> void:
	var level: int = lab_level(lab_xp)
	var base: int = lab_xp_threshold(level)
	var goal: int = lab_xp_threshold(mini(level + 1, LAB_MAX_LEVEL))
	home_profile.text = "%s · Рів. %d" % [player_name, level]
	home_profile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	home_avatar_picture.texture = round_avatar_texture(player_avatar)
	home_xp_text.text = "%d / %d XP" % [lab_xp, goal]
	home_xp_bar.max_value = maxi(1, goal - base)
	home_xp_bar.value = goal - base if level >= LAB_MAX_LEVEL else lab_xp - base
	home_balance.text = "%.2f грн" % (float(lab_money_cents) / 100.0)
	var background: Texture2D = lab_home_background if lab_home_background != null else photo
	if home_hero.texture != background:
		home_hero.texture = background

func open_home_exit() -> void:
	home_exit_confirm.dialog_text = "Зберегти прогрес і вийти з гри?"
	home_exit_confirm.popup_centered(Vector2i(300, 150))

func confirm_home_exit() -> void:
	if catch_pending_index == -2:
		finish_landed_choice()
	if not save_native_progress():
		home_exit_confirm.dialog_text = "Не вдалося зберегти прогрес. Вихід скасовано. Перевір збереження в налаштуваннях."
		home_exit_confirm.popup_centered.call_deferred(Vector2i(300, 150))
		return
	get_tree().quit()

const HOME_MENU_ATLAS = preload("res://assets/home-menu.webp")
const HOME_BASE_ART = preload("res://assets/fishing-base.webp")

func home_banner_texture(key: String) -> Texture2D:
	if key == "base":
		return HOME_BASE_ART
	var config: Dictionary = {"home_atlas":lab_home_atlas}
	var slice: AtlasTexture = LabContentRuntime.banner_texture(config,key,HOME_MENU_ATLAS)
	assert(slice != null, "Known home menu artwork")
	return slice

func add_home_tile(grid: GridContainer, heading: String, subtitle: String, action: Callable, _image: Texture2D = null, glyph: String = "book") -> Button:
	var tile := FreshUI.button("", false, 60)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size.x = 260
	tile.clip_contents = true
	for state in ["normal", "hover", "pressed", "disabled"]:
		tile.add_theme_stylebox_override(state, FreshUI.surface(Color("#142119"), Color("#b49a56"), 10, 0, 1.0))
	tile.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	grid.add_child(tile)
	var art := FreshUI.picture(home_banner_texture(glyph), 0, 0)
	art.stretch_mode = TextureRect.STRETCH_SCALE
	tile.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if glyph == "water":
		# The atlas has a baked-in typo. Cover its subtitle and render real Ukrainian text.
		var patch := FreshUI.picture(water_subtitle_fade(), 0, 0)
		patch.name = "WaterSubtitleCorrection"
		patch.stretch_mode = TextureRect.STRETCH_SCALE
		tile.add_child(patch)
		patch.anchor_left = 0.135
		patch.anchor_right = 0.80
		patch.anchor_top = 0.49
		patch.anchor_bottom = 0.93
		var corrected := FreshUI.label(subtitle, 10, Color("#e6e8df"))
		corrected.name = "CorrectedWaterSubtitle"
		corrected.autowrap_mode = TextServer.AUTOWRAP_OFF
		corrected.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		corrected.mouse_filter = Control.MOUSE_FILTER_IGNORE
		patch.add_child(corrected)
		corrected.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		corrected.anchor_left = 0.023
		corrected.anchor_top = 0.05
		corrected.anchor_bottom = 0.95
	if glyph == "base":
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var fade := FreshUI.picture(home_fade(true), 0, 0)
		fade.stretch_mode = TextureRect.STRETCH_SCALE
		tile.add_child(fade)
		fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 9)
		tile.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		row.offset_right = -8
		var lock := HomeGlyph.new()
		lock.kind = "lock"
		lock.custom_minimum_size = Vector2(36, 36)
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lock)
		var labels := VBoxContainer.new()
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		labels.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(labels)
		var title := FreshUI.label(heading.to_upper(), 15, Color("#f4dfb1"))
		title.add_theme_font_override("font", home_bold_font())
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		labels.add_child(title)
		labels.add_child(FreshUI.label(subtitle, 11, Color("#e5d8b6")))
	art.set_meta("home_banner_key",glyph)
	home_banners.append(art)
	var rim := Panel.new()
	var rim_style := FreshUI.surface(Color.TRANSPARENT, Color("#b49a56"), 10, 0)
	rim_style.draw_center = false
	rim.add_theme_stylebox_override("panel", rim_style)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(rim)
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.tooltip_text = heading
	tile.pressed.connect(action)
	home_buttons.append(tile)
	return tile

func water_subtitle_fade() -> ImageTexture:
	# Feather every edge; fully hide the original letters in the center.
	var mask := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var v: float = float(y) / 63.0
		var vertical: float = smoothstep(0.0, 0.17, v) * (1.0 - smoothstep(0.76, 1.0, v))
		for x in range(256):
			var u: float = float(x) / 255.0
			var horizontal: float = smoothstep(0.0, 0.018, u) * (1.0 - smoothstep(0.68, 1.0, u))
			mask.set_pixel(x, y, Color(0.063, 0.125, 0.114, horizontal * vertical))
	return ImageTexture.create_from_image(mask)

func home_bold_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Noto Sans", "Roboto", "sans-serif"])
	font.font_weight = 700
	return font

func home_header_fade() -> GradientTexture2D:
	if shared_menu_fade != null:
		return shared_menu_fade
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.09, 0.20, 0.30, 0.48, 1.0])
	ramp.colors = PackedColorArray([Color(0.025, 0.06, 0.04, 0.83), Color(0.025, 0.05, 0.04, 0.46), Color(0.01, 0.02, 0.02, 0.10), Color(0.01, 0.03, 0.02, 0.55), Color(0.025, 0.06, 0.04, 0.70), Color(0.025, 0.06, 0.04, 0.84)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.width = 64
	texture.height = 256
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(0, 1)
	shared_menu_fade = texture
	return texture

func home_fade(horizontal: bool) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	ramp.colors = PackedColorArray([Color(0.025,0.035,0.035,0.97), Color(0.025,0.035,0.035,0.83), Color(0.025,0.035,0.035,0.20)]) if horizontal else PackedColorArray([Color(0.01,0.02,0.02,0.04), Color(0.01,0.02,0.02,0.13), Color(0.01,0.02,0.02,0.90)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.width = 256
	texture.height = 64
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	return texture

func fit_home_water_carousel() -> void:
	if is_instance_valid(home_water_carousel) and is_instance_valid(home_water_dialog.body_scroll):
		home_water_carousel.custom_minimum_size.y = maxf(480.0, home_water_dialog.body_scroll.size.y - 2.0)
		home_water_carousel.queue_redraw()

func open_home_waters() -> void:
	refresh_location_unlocks()
	home_water_stage = false
	home_water_group = int(catalog.data.locations[active_location_id]["water"])
	show_home_water_groups()
	home_water_dialog.popup_centered()
	fit_home_water_carousel.call_deferred()

func show_home_water_groups() -> void:
	home_water_stage = false
	home_water_ids.clear()
	var titles := PackedStringArray()
	var paths := PackedStringArray()
	var selected_index: int = 0
	for water in range(catalog.data.waterNames.size()):
		var first: int = -1
		for location in catalog.data.locations:
			if int(location["water"]) == water:
				first = int(location["id"])
				break
		if first < 0:
			continue
		if water == home_water_group:
			selected_index = titles.size()
		home_water_ids.append(water)
		var water_title: String = str(catalog.data.waterNames[water])
		var display_titles: Dictionary = {"Рось":"Річка Рось", "Світязь":"Озеро Світязь", "Дніпро":"Річка Дніпро", "Прут":"Річка Прут", "Одеса":"Одеса"}
		titles.append(str(display_titles.get(water_title, water_title)))
		paths.append(str(catalog.scenes[first]["image"]))
	home_water_carousel.set_cards(titles, paths, selected_index)
	refresh_home_water_card()

func show_home_water_spots(water: int) -> void:
	home_water_stage = true
	home_water_group = water
	home_water_ids.clear()
	var titles := PackedStringArray()
	var paths := PackedStringArray()
	var selected_index: int = 0
	for location in catalog.data.locations:
		if int(location["water"]) != water:
			continue
		var id: int = int(location["id"])
		if id == active_location_id:
			selected_index = titles.size()
		home_water_ids.append(id)
		titles.append(str(location.get("spot", catalog.location_name(id))))
		paths.append(str(catalog.scenes[id]["image"]))
	home_water_carousel.set_cards(titles, paths, selected_index)
	refresh_home_water_card()

func refresh_home_water_card() -> void:
	home_water_notice.text = "%.2f грн" % (float(lab_money_cents) / 100.0)
	home_water_carousel.card_info.clear()
	if home_water_ids.is_empty():
		home_water_carousel.queue_redraw()
		return
	if not home_water_stage:
		home_water_group = home_water_ids[home_water_carousel.selected]
	for id in home_water_ids:
		if not home_water_stage:
			var total: int = 0
			var caught: int = 0
			var spots: int = 0
			for entry in catalog.data.fish:
				if entry.get("permit") != "trash" and fish_matches_water(entry, id):
					total += 1
					if catch_records.has(int(entry["id"])):
						caught += 1
			for location in catalog.data.locations:
				if int(location["water"]) == id:
					spots += 1
			home_water_carousel.card_info.append({"subtitle": "Морська риболовля" if str(catalog.data.waterNames[id]) == "Одеса" else "Прісноводна риболовля", "fish_count": "%d/%d" % [caught,total], "spot_count": str(spots), "progress": float(caught) / maxf(1.0, float(total)), "action": "Обрати водойму", "enabled": true})
			continue
		var allowed: bool = location_allowed(id, lab_xp, active_location_id, level_location_pass)
		var cost: int = 0 if id == active_location_id else travel_price(active_location_id, id)
		var status: String = "Ви зараз тут" if id == active_location_id else "Доступно" if allowed else "Заблоковано"
		var rows: Array = [status, "Необхідний рівень: %d" % LOCATION_LEVELS[id], "Поїздка: %s" % ("Безкоштовно" if cost == 0 else "%.2f грн" % (float(cost) / 100.0))]
		if is_release_water(id):
			rows.append("Рибу потрібно відпускати")
		var action: String = "Рибалити" if allowed else "Недоступно"
		if allowed and cost > lab_money_cents:
			action = "Недостатньо коштів"
		home_water_carousel.card_info.append({"subtitle": str(catalog.data.waterNames[home_water_group]), "rows": rows, "action": action, "enabled": allowed and cost >= 0 and cost <= lab_money_cents})
	home_water_carousel.queue_redraw()

func confirm_home_water_card() -> void:
	if home_water_ids.is_empty() or cast_state != CastState.IDLE:
		return
	var id: int = home_water_ids[home_water_carousel.selected]
	if not home_water_stage:
		show_home_water_spots(id)
		return
	if not location_allowed(id, lab_xp, active_location_id, level_location_pass):
		return
	var cost: int = 0 if id == active_location_id else travel_price(active_location_id, id)
	if cost < 0 or lab_money_cents < cost:
		refresh_home_water_card()
		return
	var path := str(catalog.scenes[id].image)
	var ready_photo: Texture2D = home_water_carousel.photo_cache.get(path)
	if id!=active_location_id and ready_photo==null:
		if not home_water_carousel.previews.failed(path):
			home_water_carousel.wait_for_photo = true
		return
	select_fishing_location(id,ready_photo)
	if active_location_id == id:
		home_water_dialog.hide()
		home_open = false

# Original SVG rig textures, extracted from r247. Native 2D fallback until the
# original procedural 3D tackle geometry and bending are ported.
func load_original_rig() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rig-assets.json"))
	if not parsed is Dictionary:
		return false
	rig_assets = parsed
	if rig_assets.get("rods", []).size() != 6 or rig_assets.get("reels", []).size() != 6 or rig_assets.get("feeder", {}).size() != 4:
		return false
	var paths: Array = rig_assets["rods"].duplicate()
	paths.append_array(rig_assets["feeder"].values())
	for entry in rig_assets["reels"]:
		paths.append(entry["body"])
		paths.append(entry["handle"])
	for path in paths:
		var texture: Texture2D = load(str(path)) as Texture2D
		if texture == null:
			return false
		rig_textures[path] = texture
	print("ORIGINAL_RIG_ASSETS_PASS ", rig_textures.size())
	return true

func draw_original_rig(size: Vector2) -> Vector2:
	var rod_id: int = int(tackle_selection["rod"])
	if feeder_mode:
		rod_id = int(catalog.data.feederRods[feeder_rod_index][5])
	elif spin_mode:
		rod_id = int(catalog.data.spinRods[spin_rod_index][5])
	rod_id = clampi(rod_id, 0, 5)
	var reel_id: int = int(tackle_selection["reel"])
	var base := size * Vector2(1.015, 1.005)
	var target := size * Vector2(0.66, 0.60)
	var length: float = base.distance_to(target)
	if cast_state != CastState.IDLE and cast_state != CastState.AIMING:
		target = size * Vector2(clampf(0.66 + (cast_uv.x - 0.5) * 0.20, 0.54, 0.78), 0.59 if cast_state == CastState.HOOKED else 0.57)
	var direction: Vector2 = (target - base).normalized()
	var angle: float = direction.angle() + PI / 2.0
	var tip: Vector2 = base + direction * length
	var width: float = length * 100.0 / 500.0 * 1.08
	var rod_path: String = str(rig_assets["rods"][rod_id])
	if feeder_mode:
		rod_path = str(rig_assets["feeder"].get(str(rod_id), rod_path))
	draw_set_transform(base, angle)
	draw_texture_rect(rig_textures[rod_path], Rect2(-width / 2.0, -length * 510.0 / 500.0, width, length * 520.0 / 500.0), false)
	var mount_y: Array = [386,380,367,370,370,365]
	var mount_edge: Array = [51,53,45,48,48,48]
	var foot_angle: Array = [96,96,98,98,98,98]
	var foot_top: Array = [7,7,7,7,8,7]
	var entry: Dictionary = rig_assets["reels"][reel_id]
	var trim: Dictionary = entry["trim"]
	var anchor := Vector2(float(entry["anchor"][0]), float(entry["anchor"][1]))
	var pivot := Vector2(float(entry["pivot"][0]), float(entry["pivot"][1]))
	var mount := Vector2((float(mount_edge[rod_id])-50.0)*width/100.0+1.1-2.1+float(trim["offset"]), -length*(510.0-float(mount_y[rod_id]))/500.0+float(trim["drop"]))
	var scale_factor: float = clampf(size.x/362.0*0.145,0.11,0.22)*(1.0+reel_id*0.025)*1.12
	var reel_rotation: float = angle + deg_to_rad(float(foot_angle[reel_id]))
	var reel_origin: Vector2 = base + mount.rotated(angle) + (Vector2(-anchor.x,-anchor.y+float(foot_top[reel_id]))*scale_factor).rotated(reel_rotation)
	draw_set_transform(reel_origin, reel_rotation, Vector2.ONE * scale_factor)
	draw_texture_rect(rig_textures[entry["body"]], Rect2(0,0,362,362), false)
	var handle_origin: Vector2 = reel_origin + (pivot*scale_factor).rotated(reel_rotation)
	draw_set_transform(handle_origin, reel_rotation + reel_visual_angle, Vector2.ONE * scale_factor)
	draw_texture_rect(rig_textures[entry["handle"]], Rect2(-pivot,Vector2(362,362)), false)
	draw_set_transform(Vector2.ZERO)
	return tip

# Original r247 screen arrangement: two translucent upper cards and a narrow
# bottom row. The 3D river adds a foldable action strip.
func build_fishing_hud_theme() -> Theme:
	var result: Theme = mobile_ui_theme.duplicate()
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Noto Serif","Georgia","serif"])
	result.default_font = serif
	result.default_font_size = 14
	var border := Color(0.76,0.82,0.78,0.27)
	var panel_style: StyleBoxFlat = mobile_style(Color(0.12,0.23,0.22,0.43),border,9)
	panel_style.set_corner_radius_all(13)
	result.set_stylebox("panel","PanelContainer",panel_style)
	for kind in ["Button","OptionButton"]:
		result.set_stylebox("normal",kind,panel_style.duplicate())
		result.set_stylebox("hover",kind,mobile_style(Color(0.15,0.30,0.23,0.65),border))
		result.set_stylebox("pressed",kind,mobile_style(Color(0.21,0.38,0.28,0.82),border))
	result.set_color("font_color","Label",Color(0.98,0.98,0.93))
	result.set_color("font_shadow_color","Label",Color(0.02,0.05,0.03,0.95))
	result.set_constant("shadow_offset_x","Label",1)
	result.set_constant("shadow_offset_y","Label",1)
	return result

func open_fishing_consumables(feed: bool) -> void:
	if cast_state != CastState.IDLE or spin_mode or (feed and not feeder_mode):
		return
	choosing_feed = feed
	fishing_setup_dialog.title = "Прикормка" if feed else "Наживка"
	fishing_choices.clear()
	var picker: OptionButton = feed_picker if feed else bait_picker
	for i in range(picker.item_count):
		fishing_choices.add_item(picker.get_item_text(i), menu_icon(("feed-" if feed else "b") + str(i)))
	fishing_choices.select(picker.selected)
	fishing_setup_dialog.popup_centered()

func select_fishing_consumable(index: int) -> void:
	if cast_state != CastState.IDLE:
		return
	var picker: OptionButton = feed_picker if choosing_feed else bait_picker
	if index < 0 or index >= picker.item_count:
		return
	picker.select(index)
	picker.item_selected.emit(index)
	fishing_setup_dialog.hide()
	refresh_original_fishing_hud()

func setup_original_bottom_controls(bottom: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	bottom.add_child(row)
	var depth_card := PanelContainer.new()
	depth_card.custom_minimum_size.x = 108
	row.add_child(depth_card)
	hud_depth_row = HBoxContainer.new()
	depth_card.add_child(hud_depth_row)
	hud_depth_row.add_theme_constant_override("separation",2)
	hud_depth_minus = Button.new()
	hud_depth_minus.text = "−"
	hud_depth_minus.custom_minimum_size = Vector2(44,44)
	hud_depth_row.add_child(hud_depth_minus)
	hud_depth_value = Label.new()
	hud_depth_value.custom_minimum_size.x = 64
	hud_depth_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_depth_value.add_theme_font_size_override("font_size",12)
	hud_depth_row.add_child(hud_depth_value)
	hud_depth_plus = Button.new()
	hud_depth_plus.text = "+"
	hud_depth_plus.custom_minimum_size = Vector2(44,44)
	hud_depth_row.add_child(hud_depth_plus)
	hud_depth_minus.pressed.connect(func(): nudge_depth(-0.1))
	hud_depth_plus.pressed.connect(func(): nudge_depth(0.1))
	hud_bait = OptionButton.new()
	hud_bait.custom_minimum_size.y = 42
	hud_bait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry in catalog.data.baits:
		hud_bait.add_item(str(entry[0]))
	row.add_child(hud_bait)
	hud_bait.hide()
	hud_bait_access = shop_tile("Наживка")
	row.add_child(hud_bait_access)
	hud_bait_access.pressed.connect(open_fishing_consumables.bind(false))
	hud_bait.item_selected.connect(func(index: int):
		if cast_state == CastState.IDLE and not spin_mode:
			bait_picker.select(index)
			bait_picker.item_selected.emit(index)
			refresh_original_fishing_hud()
	)
	hud_feed = Button.new()
	hud_feed.text = "Прикормка"
	hud_feed.custom_minimum_size = Vector2(74,42)
	row.add_child(hud_feed)
	hud_feed.pressed.connect(open_fishing_consumables.bind(true))

	hud_dig = Button.new()
	hud_dig.text = "Накопати хробаків"
	hud_dig.custom_minimum_size.y = 40
	bottom.add_child(hud_dig)
	hud_dig.pressed.connect(dig_at_water)

func nudge_depth(change: float) -> void:
	if cast_state == CastState.IDLE and not spin_mode and not feeder_mode:
		depth_picker.value = clampf(selected_depth+change,depth_picker.min_value,depth_picker.max_value)
		refresh_original_fishing_hud()

func set_hud_label(label: Label, value: String) -> void:
	if label.text != value:
		label.text = value

func river_mode_available() -> bool:
	return river_scene_ready and active_location_id == 0

func leave_dive() -> void:
	if ros_dive and ros_dive.active:
		ros_dive.leave()
		queue_redraw()

func track_dive(delta: float) -> void:
	var fight := cast_state==CastState.HOOKED
	var point := world_fishing_rig.marker.global_position if fight else ros_bait_point
	ros_dive.track(delta,world_fishing_rig,point,fight)

func toggle_dive() -> void:
	if ros_dive and ros_dive.active:
		leave_dive()
	elif river_mode_available() and river_3d_enabled and river_scene.active and not walk_mode and shared_rig_active:
		if cast_state!=CastState.IDLE and not ros_bait_point.is_finite() and cast_state!=CastState.HOOKED:
			return
		if ros_dive==null:
			ros_dive = RosDive.new()
			ros_dive.setup(river_scene,ros_shoals)
		ros_dive.enter()
		track_dive(0.0)
		queue_redraw()
	refresh_dive_controls(river_scene.active)

func _dive_tool(parent: Node, title: String, action: Callable) -> Button:
	var key := Button.new()
	key.text = title
	key.custom_minimum_size.y = 44
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.add_theme_font_size_override("font_size",14)
	key.add_theme_stylebox_override("normal",mobile_style(Color("#11372ed9"),Color("#a0c4ab88"),10))
	key.add_theme_stylebox_override("disabled",mobile_style(Color("#cbe4b9"),Color("#f2fbd5"),10))
	key.add_theme_color_override("font_disabled_color",Color("#12342e"))
	key.pressed.connect(action)
	parent.add_child(key)
	return key

func start_free_dive() -> void:
	if not ros_dive or not ros_dive.active or cast_state!=CastState.IDLE:
		return
	ros_dive.swim.enter(ros_dive.camera)
	track_dive(0.0)
	refresh_dive_controls(true)
	queue_redraw()

func move_dive_depth(amount: float) -> void:
	if ros_dive and ros_dive.swim.active:
		ros_dive.swim.depth_change(amount)

func choose_dive_species(index: int) -> void:
	if ros_dive and ros_dive.active:
		ros_dive.choose(index)
		queue_redraw()
		track_dive(0.0)
		refresh_dive_controls(true)

func refresh_dive_controls(rendering: bool) -> void:
	var idle := cast_state==CastState.IDLE
	var diving := ros_dive!=null and ros_dive.active
	var can_watch := rendering and not walk_mode and shared_rig_active
	var ready := (idle and hud_compact) or ros_bait_point.is_finite() or cast_state==CastState.HOOKED
	dive_species.visible = diving and idle and can_watch
	dive_button.visible = can_watch and ready and not dive_species.visible
	dive_nav.visible = dive_species.visible
	if dive_species.visible:
		var swimmer := ros_dive.swim
		dive_controls.visible = swimmer.active
		dive_hint.visible = swimmer.active and game_settings.get("controlHints",true)
		dive_free.visible = not swimmer.active
		if swimmer.active:
			set_hud_label(dive_readout,"Глибина %.1f м\nДо дна %.1f м" % [-ros_dive.camera.position.y,maxf(0.0,swimmer.sounder+ros_dive.camera.position.y)])
		for i in range(3):
			dive_species.get_child(i).disabled = not swimmer.active and i==ros_dive.species
	if dive_button.visible:
		dive_button.text = "На берег" if diving else "Під воду"
		var y := get_viewport_rect().size.y-123.0 if idle else maxf(70.0,controls_panel.get_global_rect().end.y+5.0)
		dive_button.position = Vector2(get_viewport_rect().size.x-110.0,y)
	if diving and idle:
		controls_panel.hide()
		fishing_bottom.hide()

func toggle_angler_view() -> void:
	leave_dive()
	if cast_state!=CastState.IDLE or not river_mode_available() or not river_3d_enabled or not native_rig_ready:
		return
	if river_scene.set_third_person(not river_scene.third_person):
		clear_walk_input()
		refresh_river_mode_controls()

func refresh_river_mode_controls() -> void:
	if is_instance_valid(hud_river_toggle):
		hud_river_toggle.visible = river_mode_available()
		hud_river_toggle.disabled = cast_state != CastState.IDLE
		hud_river_toggle.text = "Режим: 3D" if river_3d_enabled else "Режим: 2D"
	if is_instance_valid(hud_walk_toggle):
		var visible_now: bool = river_mode_available() and river_3d_enabled
		var changed: bool = hud_walk_toggle.visible!=visible_now
		hud_walk_toggle.visible = visible_now
		chart_button.visible = visible_now
		chart_button.disabled = cast_state!=CastState.IDLE
		hud_camera_toggle.visible = visible_now and native_rig_ready
		hud_camera_toggle.disabled = cast_state!=CastState.IDLE
		hud_camera_toggle.text = "Від очей" if visible_now and river_scene.third_person else "За спину"
		hud_walk_toggle.disabled = cast_state!=CastState.IDLE
		hud_walk_toggle.text = "Стати тут" if walk_mode else "Ходити"
		strip_walk.text = hud_walk_toggle.text
		strip_camera.text = hud_camera_toggle.text
		strip_camera.visible = native_rig_ready
		var compact: bool = visible_now and hud_compact and cast_state==CastState.IDLE
		hud_fold.visible = visible_now and not compact and cast_state==CastState.IDLE
		if hud_strip.visible!=compact:
			hud_strip.visible = compact
			# Avoid a stale bait row for one HUD refresh after a camera switch.
			if is_instance_valid(hud_dig):
				hud_dig.visible = not compact and (not visible_now or cast_state==CastState.IDLE)
			hud_actions.get_parent().visible = not compact
			changed = true
		if changed:
			refresh_hud_height.call_deferred()
	if is_instance_valid(settings_river_toggle):
		settings_river_toggle.set_pressed_no_signal(river_3d_enabled)
		settings_river_toggle.disabled = cast_state != CastState.IDLE or not river_scene_ready

func set_river_mode(enabled: bool) -> void:
	if cast_state == CastState.IDLE and river_scene_ready:
		river_3d_enabled = enabled
		if not enabled:
			leave_dive()
		if not enabled and walk_mode:
			set_walk_mode(false)
		var wanted: bool = android_render_allowed() and river_mode_available() and enabled and not home_open and not permit_clock_paused()
		river_scene.update_view(guard_lab_scene(wanted))
		queue_redraw()
	refresh_river_mode_controls()

func refresh_original_fishing_hud() -> void:
	if not is_instance_valid(hud_bait):
		return
	var location: Dictionary = catalog.data.locations[active_location_id]
	var title: String = "%s · %s" % [str(catalog.data.waterNames[int(location["water"])]),str(location.get("spot",location["n"]))]
	var method: String = "Спінінг" if spin_mode else "Фідер" if feeder_mode else "Вудочка"
	var casting_3d: bool = river_mode_available() and river_3d_enabled and cast_state!=CastState.IDLE
	if hud_actions.visible == casting_3d:
		hud_actions.visible = not casting_3d
		water_balance.visible = not casting_3d
		water_level.visible = not casting_3d
		water_mode.visible = not casting_3d
		water_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if casting_3d else HORIZONTAL_ALIGNMENT_LEFT
		refresh_hud_height.call_deferred()
	set_hud_label(water_title,title+"   ·   "+method if casting_3d else title)
	set_hud_label(water_mode,method)
	set_hud_label(water_balance, "%.0f грн" % (float(lab_money_cents)/100.0))
	set_hud_label(water_level, "Рівень %d" % lab_level(lab_xp))
	var idle: bool = cast_state == CastState.IDLE
	hud_menu_button.disabled = not idle
	refresh_river_mode_controls()
	hud_depth_row.get_parent().visible = not casting_3d and not spin_mode and not feeder_mode
	hud_depth_minus.disabled = not idle
	hud_depth_plus.disabled = not idle
	set_hud_label(hud_depth_value,"Глибина\n%.1f м" % selected_depth)
	hud_bait.hide()
	hud_bait_access.visible = not spin_mode and not casting_3d
	hud_bait_access.disabled = not idle
	hud_bait_access.text = "%s ×%d" % [selected_bait, int(bait_stock.get(selected_bait,0))]
	for i in range(hud_bait.item_count):
		var name: String = str(catalog.data.baits[i][0])
		var caption: String = "%s ×%d" % [name,int(bait_stock.get(name,0))]
		if hud_bait.get_item_text(i) != caption:
			hud_bait.set_item_text(i,caption)
		if selected_bait == name and hud_bait.selected != i:
			hud_bait.select(i)
	hud_dig.visible = not casting_3d and not hud_strip.visible
	hud_dig.disabled = not idle
	var dig_caption: String = "Накопати хробаків · %d/50" % int(bait_stock.get(WORM_BAIT, 0))
	if hud_dig.text != dig_caption:
		hud_dig.text = dig_caption
	hud_feed.visible = feeder_mode and not casting_3d
	hud_feed.disabled = not idle
	if feeder_mode:
		hud_feed.text = "Прикормка\n%d порц." % feed_stock[feed_index]
	cast_button.visible = not idle

# Color tokens and spacing from original r247 #panel:not([data-section="menu"]).
# Gradients and textured card art are not yet ported; retain the original palette.
func build_original_interior_theme() -> Theme:
	var result: Theme = mobile_ui_theme.duplicate()
	var sans := SystemFont.new()
	sans.font_names = PackedStringArray(["Noto Sans", "Roboto", "sans-serif"])
	result.default_font = sans
	result.default_font_size = 15
	var cream := Color("#f4dfb1")
	var soft := Color("#d5dece")
	var gold := Color("#b49a56")
	var edge := Color("#8877476b")
	var panel: StyleBoxFlat = mobile_style(Color("#142119ed"),gold,12)
	panel.set_corner_radius_all(24)
	panel.content_margin_top = 12
	panel.content_margin_bottom = 14
	result.set_stylebox("panel","AcceptDialog",panel)
	var frame: StyleBoxFlat = mobile_style(Color("#142119"),gold,12)
	frame.set_corner_radius_all(24)
	frame.expand_margin_top = 34
	result.set_stylebox("embedded_border","Window",frame)
	result.set_stylebox("embedded_unfocused_border","Window",frame.duplicate())
	result.set_color("title_color","Window",cream)
	result.set_font_size("title_font_size","Window",21)
	result.set_constant("title_height","Window",34)
	result.set_color("font_color","Label",cream)
	result.set_color("default_color","RichTextLabel",cream)
	result.set_color("font_color","RichTextLabel",cream)
	result.set_stylebox("panel","PanelContainer",FreshUI.surface(Color("#17251c"),edge,10,7))
	result.set_stylebox("background","ProgressBar",FreshUI.surface(Color("#263428"),Color("#526044"),4,0))
	result.set_stylebox("fill","ProgressBar",FreshUI.surface(Color("#86ba4d"),Color("#a4cb68"),4,0))
	result.set_stylebox("normal","LineEdit",FreshUI.surface(Color("#18271e"),edge,8,6))
	result.set_stylebox("focus","LineEdit",FreshUI.surface(Color.TRANSPARENT,gold,8,0))
	result.set_stylebox("read_only","LineEdit",FreshUI.surface(Color("#1a241c"),edge,8,6))
	result.set_color("font_color","LineEdit",cream)
	result.set_color("font_placeholder_color","LineEdit",soft)
	result.set_color("caret_color","LineEdit",gold)
	for slider_style: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := mobile_style(Color("#34483a") if slider_style == "slider" else Color("#86ba4d"), gold, 0)
		track.set_corner_radius_all(4)
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		result.set_stylebox(slider_style, "HSlider", track)
	result.set_constant("separation","VBoxContainer",8)
	result.set_constant("separation","HBoxContainer",6)
	for kind in ["Button","OptionButton","CheckButton"]:
		var normal: StyleBoxFlat = mobile_style(Color("#1c292099"),edge,9)
		normal.set_corner_radius_all(8)
		normal.content_margin_top = 6
		normal.content_margin_bottom = 6
		var hover: StyleBoxFlat = normal.duplicate()
		hover.bg_color = Color("#2d4030b3")
		var pressed: StyleBoxFlat = normal.duplicate()
		pressed.bg_color = Color("#305e35bf")
		pressed.border_color = gold
		var disabled: StyleBoxFlat = normal.duplicate()
		disabled.bg_color = Color("#1a241c8c")
		disabled.border_color = Color(0.45,0.47,0.34,0.4)
		var focus: StyleBoxFlat = normal.duplicate()
		focus.bg_color = Color.TRANSPARENT
		focus.border_color = gold
		focus.set_border_width_all(2)
		result.set_stylebox("normal",kind,normal)
		result.set_stylebox("hover",kind,hover)
		result.set_stylebox("pressed",kind,pressed)
		result.set_stylebox("disabled",kind,disabled)
		result.set_stylebox("focus",kind,focus)
		result.set_color("font_color",kind,cream)
		result.set_color("font_hover_color",kind,cream)
		result.set_color("font_pressed_color",kind,cream)
		result.set_color("font_disabled_color",kind,Color(soft.r,soft.g,soft.b,0.55))
	var inset: StyleBoxFlat = mobile_style(Color("#18271eb3"),edge,8)
	inset.set_corner_radius_all(13)
	result.set_stylebox("panel","ItemList",inset)
	result.set_stylebox("selected","ItemList",mobile_style(Color("#305e35bf"),gold,6))
	result.set_stylebox("selected_focus","ItemList",mobile_style(Color("#305e35bf"),gold,6))
	result.set_color("font_color","ItemList",cream)
	result.set_color("font_selected_color","ItemList",cream)
	result.set_constant("v_separation","ItemList",10)
	result.set_stylebox("panel","PopupMenu",inset.duplicate())
	result.set_stylebox("hover","PopupMenu",mobile_style(Color("#305e35bf"),gold,6))
	result.set_color("font_color","PopupMenu",cream)
	result.set_stylebox("scroll","VScrollBar",mobile_style(Color("#17231a"),Color.TRANSPARENT,3))
	result.set_stylebox("grabber","VScrollBar",mobile_style(Color("#a18e57"),Color.TRANSPARENT,3))
	result.set_stylebox("grabber_highlight","VScrollBar",mobile_style(Color("#386b3bd6"),Color.TRANSPARENT,3))
	result.set_stylebox("grabber_pressed","VScrollBar",mobile_style(Color("#28502dd6"),Color.TRANSPARENT,3))
	return result

func style_primary_action(button: Button) -> void:
	var dark := Color("#ffffff")
	var normal: StyleBoxFlat = mobile_style(Color("#386b3bd6"),Color("#b49a56"),10)
	normal.set_corner_radius_all(12)
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = Color("#28502dd6")
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("#487e45df")
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	for key in ["font_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(key,dark)
	button.custom_minimum_size.y = 44

func compact_confirmation(dialog: AcceptDialog) -> void:
	if not is_instance_valid(dialog) or not dialog.visible or not get_window().gui_embed_subwindows:
		return
	var available: Vector2 = get_viewport_rect().size
	dialog.size = Vector2i(roundi(minf(340.0, available.x - 24.0)), 0)
	dialog.position = Vector2i((Vector2i(available) - dialog.size) / 2)

func layout_original_dialog(dialog: AcceptDialog,scroll: ScrollContainer) -> void:
	if not is_instance_valid(dialog) or not dialog.visible:
		return
	if not get_window().gui_embed_subwindows:
		return
	var available: Vector2 = get_viewport_rect().size
	var content: Control = scroll.get_child(0) as Control
	if content == null:
		return
	scroll.custom_minimum_size = Vector2(maxf(220.0,available.x-62.0),clampf(content.get_combined_minimum_size().y,100.0,maxf(100.0,available.y*0.91-110.0)))
	dialog.size = Vector2i(roundi(available.x-24.0),0)
	dialog.reset_size()
	dialog.size = Vector2i(maxi(dialog.size.x,roundi(available.x-24.0)),dialog.size.y)
	if dialog == lab_update_dialog:
		dialog.position = Vector2i(roundi((available.x-float(dialog.size.x))/2.0),maxi(36,roundi((available.y-float(dialog.size.y))/2.0)))
	else:
		dialog.position = Vector2i(roundi((available.x-float(dialog.size.x))/2.0),maxi(36,roundi(available.y-float(dialog.size.y)-10.0)))

func verify_menu_cards() -> void:
	var sample := MenuCards.new()
	add_child(sample)
	var test_image := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	for i in range(9):
		sample.add_item("Тест %d" % i, test_image)
		sample.set_item_metadata(i, i + 100)
	sample.set_item_dimmed(0, true)
	sample.rebuild()
	var dimmed_picture := sample.tiles[0].get_child(0).get_child(0) as TextureRect
	var normal_picture := sample.tiles[1].get_child(0).get_child(0) as TextureRect
	assert(dimmed_picture != null and dimmed_picture.modulate.is_equal_approx(Color(0.78, 0.78, 0.78, 1.0)), "Undiscovered fish remain readable")
	assert(normal_picture != null and normal_picture.modulate.is_equal_approx(Color.WHITE), "Discovered fish retain full color")
	assert(sample.item_count == 9 and sample.tiles.size() == 9, "Continuous scroll contains every card")
	sample.select(5)
	assert(sample.get_selected_items()[0] == 5 and sample.get_item_metadata(5) == 105, "Card identity")
	sample.deselect_all()
	assert(sample.get_selected_items().is_empty(), "Selection clears")
	sample.set_item_disabled(8, true)
	sample.choose(8)
	assert(sample.get_selected_items().is_empty(), "Disabled cards cannot be selected")
	sample.remove_item(0)
	assert(sample.get_item_metadata(0) == 101 and sample.item_count == 8, "Card removal preserves identity")
	remove_child(sample)
	sample.queue_free()
	print("MENU_CARDS_PASS")

func verify_interior_theme() -> void:
	var style: StyleBoxFlat = interior_ui_theme.get_stylebox("panel","AcceptDialog") as StyleBoxFlat
	assert(style != null and style.bg_color.is_equal_approx(Color("#142119ed")) and style.border_color.is_equal_approx(Color("#b49a56")), "Unified forest green and gold interior palette")
	for page in [shop_dialog,tackle_dialog,keepnet_dialog,encyclopedia_dialog,settings_dialog,home_save_dialog,home_water_dialog,home_journal_dialog,stats_dialog,research_dialog,ranking_dialog]:
		assert(page is MenuPage and page.theme == interior_ui_theme and is_instance_valid(page.body_scroll), "Independent full screen menu pages")
		var page_style := page.get_theme_stylebox("panel") as StyleBoxFlat
		assert(page_style != null and page_style.bg_color.is_equal_approx(Color("#101914")), "Shared forest green fallback background")
		var backdrop := page.get_node_or_null("MenuBackdrop") as TextureRect
		var shade := page.get_node_or_null("MenuBackdropShade") as TextureRect
		assert(backdrop != null and backdrop.texture == photo and backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Shared passive location backdrop")
		assert(shade != null and shade.texture == home_header_fade() and shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Shared home gradient")
	assert(is_equal_approx(FreshUI.surface(Color("#17251c"), Color("#b49a56")).bg_color.a, 0.60), "Light translucent menu cards")
	assert((interior_ui_theme.get_stylebox("normal", "Button") as StyleBoxFlat).bg_color.a < 1.0, "Translucent inherited buttons")
	assert(catch_dialog is AcceptDialog, "Catch remains a modal decision")
	assert(catch_sale_confirm.theme == interior_ui_theme, "Nested catch confirmation uses shared theme")
	assert(catch_sale_confirm.get_ok_button().custom_minimum_size.y >= 44, "Nested confirmation has touch-sized primary action")
	assert(catch_sale_confirm.get_cancel_button().custom_minimum_size.y >= 44 and catch_sale_confirm.dialog_autowrap, "Confirmation cancellation and text fit mobile layout")
	for confirmation: ConfirmationDialog in [home_exit_confirm, catch_sale_confirm]:
		for action: Button in [confirmation.get_cancel_button(), confirmation.get_ok_button()]:
			assert(action.autowrap_mode == TextServer.AUTOWRAP_OFF and action.custom_minimum_size.x >= 120 and action.size_flags_vertical == Control.SIZE_SHRINK_CENTER, "Confirmation actions retain readable widths and compact height")
	assert(lab_update_dialog.get_ok_button().autowrap_mode == TextServer.AUTOWRAP_OFF and lab_update_dialog.get_ok_button().size_flags_vertical == Control.SIZE_SHRINK_CENTER, "Update dismissal stays compact")
	for volume: HSlider in settings_volume.values():
		assert(volume.custom_minimum_size.x >= 100 and volume.custom_minimum_size.y >= 44, "Volume sliders have usable touch area")
	assert(interior_ui_theme.get_stylebox("slider", "HSlider").get_minimum_size().y >= 8, "Volume track remains visible")
	for preference: CheckButton in settings_preferences.values():
		assert(preference.custom_minimum_size.y >= 44, "Settings toggles have touch area")
	assert(fresh_shop_tabs.size() == 4 and fresh_shop_rows.get_child_count() > 0, "New direct purchase cards")
	for group in range(4):
		select_shop_group(group)
		for product in fresh_shop_products:
			assert(shop_group_categories(group).has(SHOP_CATEGORY_KEYS.find(str(product["key"]))), "No cross-method shop products")
		for category in shop_group_categories(group):
			open_shop_category(category)
			for product in fresh_shop_products:
				assert(shop_category_matches(category, str(product["key"])), "Exact product subcategory")
			assert(fresh_shop_actions.size() == fresh_shop_products.size(), "No products hidden by pagination")
			for i in range(fresh_shop_actions.size()):
				var action: Button = fresh_shop_actions[i]
				assert(action.custom_minimum_size.y >= 44 and action.disabled == not can_buy_shop_row(fresh_shop_products[i]), "Shop touch targets preserve purchase eligibility")
				assert(action.text == shop_action_caption(fresh_shop_products[i]) and action.text != "—" and (action.text == "Купити") == not action.disabled, "Shop action explains availability")
	select_shop_group(0)
	for key: String in ["rod", "reel", "line", "hook", "float", "spinRod", "spinLure", "feederRod", "basket", "bait", "feed"]:
		equipment_active_key = key
		var picker := equipment_item_picker(key)
		var count: int = 0
		for i in range(picker.item_count):
			if equipment_has_item(key, i):
				count += 1
		render_equipment_items()
		assert(equipment_item_list.get_child_count() == maxi(1, count), "Equipment shows owned stock only")
	equipment_active_key = ""
	for height: float in [480.0, 600.0, 720.0, 900.0]:
		var picture_height: float = SwipeWaterPicker.photo_height_for_card(height)
		var last_info_baseline: float = 9.0 + picture_height + 156.0
		assert(picture_height >= 168.0 and height - 82.0 - last_info_baseline >= 16.0 and height - 82.0 - last_info_baseline <= 32.0, "Water photo fills spare space without overlapping action or information")
	var corrected_subtitle := home_buttons[4].get_node("WaterSubtitleCorrection/CorrectedWaterSubtitle") as Label
	assert(corrected_subtitle != null and corrected_subtitle.text == "Обирай локацію для риболовлі", "Water banner uses corrected live text")
	var inner_photo: Rect2 = SwipeWaterPicker.photo_inner_rect(0.0, 350.0, 600.0)
	assert(inner_photo.position.x >= 12.0 and inner_photo.position.y >= 15.0 and inner_photo.end.x <= 338.0, "Water photograph stays inside rounded card corners")
	var fade_image: Image = water_subtitle_fade().get_image()
	assert(fade_image.get_pixel(0, 32).a < 0.01 and fade_image.get_pixel(255, 32).a < 0.01 and fade_image.get_pixel(128, 0).a < 0.01 and fade_image.get_pixel(128, 32).a > 0.99, "Subtitle cover has transparent edges and opaque center")
	var rounded_points: PackedVector2Array = SwipeWaterPicker.rounded_photo_points(inner_photo, 12.0)
	assert(rounded_points.size() == 36 and rounded_points[0].is_equal_approx(inner_photo.position + Vector2(0, 12)) and rounded_points[8].is_equal_approx(inner_photo.position + Vector2(12, 0)), "Photo corners are rounded")
	for point in rounded_points:
		assert(point.x >= inner_photo.position.x - 0.01 and point.x <= inner_photo.end.x + 0.01 and point.y >= inner_photo.position.y - 0.01 and point.y <= inner_photo.end.y + 0.01, "Rounded photo stays inside its bounds")
	assert(home_banners.size() == 8, "Eight independent home banners")
	assert(HOME_MENU_ATLAS.get_size() == Vector2(720, 992), "Approved menu atlas dimensions")
	assert(HOME_BASE_ART.get_size() == Vector2(900, 210), "Dedicated fishing base artwork dimensions")
	for index in range(home_banners.size()):
		if index == 5:
			assert(home_banners[index].texture == HOME_BASE_ART, "Dedicated fishing base artwork is required")
			continue
		var slice := home_banners[index].texture as AtlasTexture
		assert(slice != null and slice.atlas == HOME_MENU_ATLAS, "Realistic menu atlas is required")
		assert(slice.region == Rect2(0, index * 124, 720, 124), "Correct artwork for each menu button")
	assert(home_base_tile.disabled, "Fishing base remains unavailable")
	assert(is_instance_valid(ranking_dialog) and is_instance_valid(ranking_dialog.body_scroll), "Separate ranking navigation page")
	assert(catalog.data.themedMedals.size() == 21, "Original medal series count")
	for medal in catalog.data.themedMedals:
		var test_claims: Dictionary = {}
		for id in medal[1]:
			test_claims[int(id)] = true
		assert(themed_medal_progress(medal,test_claims) == medal[1].size() and themed_medal_progress(medal,{}) == 0, "Medals derive from claimed rewards")
		test_claims.erase(int(medal[1][0]))
		assert(themed_medal_progress(medal,test_claims) == medal[1].size() - 1, "Incomplete medal series is not earned")
	print("ORIGINAL_INTERIOR_THEME_PASS")

# Only source artwork, downscaled in CI; no replacement or guessed images.
func load_menu_art() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/menu-art.json"))
	if not parsed is Dictionary or parsed.size() != 217:
		return false
	menu_art = parsed
	return true

func original_menu_icon_image(key: String) -> Image:
	if not menu_art.has(key):
		return null
	var texture: Texture2D = load(str(menu_art[key]["path"])) as Texture2D
	if texture == null:
		return null
	var image: Image = texture.get_image()
	if image != null and image.is_compressed():
		if image.decompress() != OK:
			return null
	return image

func menu_icon(key: String) -> Texture2D:
	if menu_art_cache.has(key):
		return menu_art_cache[key] as Texture2D
	if not menu_art.has(key):
		return null
	var image: Image = lab_menu_icons.get(key)
	if image == null:
		image = original_menu_icon_image(key)
	if image == null or image.is_empty():
		return null
	var proxy := ImageTexture.create_from_image(image)
	menu_art_cache[key] = proxy
	return proxy

func apply_confirmed_menu_icons(images: Dictionary) -> void:
	var previous: Dictionary = lab_menu_icons
	lab_menu_icons = {}
	for key in images:
		if menu_art.has(key):
			lab_menu_icons[key] = images[key]
	for key in menu_art_cache:
		if previous.has(key) or lab_menu_icons.has(key):
			var replacement: Image = lab_menu_icons.get(key)
			var original: Image = original_menu_icon_image(str(key)) if replacement == null else null
			LabContentRuntime.replace_icon_image(menu_art_cache[key] as ImageTexture,replacement,original)

func configure_menu_icon_list(list: MenuCards) -> void:
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func verify_menu_art() -> void:
	for i in range(103):
		assert(menu_art.has("f"+str(i)), "Original fish art")
	for key in TACKLE_KEYS:
		for i in range(catalog.data.gear[key].size()):
			assert(menu_art.has("g"+key+"-"+str(i)), "Original gear art")
	for i in range(9):
		assert(menu_art.has("b"+str(i)), "Original bait art")
	for i in range(5):
		assert(menu_art.has("k"+str(i)), "Original keepnet art")
	for spec in [["spinRod",6],["spinLure",8],["feederRod",4],["basket",5],["feed",6],["sonar",3],["search",7]]:
		for i in range(spec[1]):
			assert(menu_art.has(str(spec[0])+"-"+str(i)), "Original special gear art")
	for item in artifact_data["artifacts"]:
		assert(menu_art.has("artifact-"+str(int(item["id"]))), "Original artifact art")
	for key in menu_art:
		assert(ResourceLoader.exists(str(menu_art[key]["path"])), "Imported thumbnail "+str(key))
	var sample: Texture2D = menu_icon("f0")
	assert(sample != null and sample.get_width() <= 192 and sample.get_height() <= 192, "Bounded original thumbnail")
	assert(equipment_thumbnails.size() == TACKLE_KEYS.size(), "Equipped artwork")
	print("ORIGINAL_MENU_ART_PASS ",menu_art.size())

func content_update_busy() -> bool:
	return is_instance_valid(lab_content_downloader) and lab_content_downloader.phase != LabContentDownloader.Phase.IDLE

func initialize_lab_content_ui() -> void:
	if lab_content_runtime == null or lab_content_runtime.boot == null or not lab_content_runtime.boot.ready:
		return
	lab_content_downloader = LabContentDownloader.new()
	add_child(lab_content_downloader)
	lab_content_downloader.failed.connect(lab_content_runtime.boot.record)
	lab_content_downloader.status_changed.connect(func(message: String):
		lab_content_status.text = message
		refresh_lab_content_controls()
	)
	lab_content_downloader.staged.connect(func(revision: int):
		if cast_state != CastState.IDLE or not save_native_progress() or not NativeSave.checkpoint():
			lab_content_runtime.boot.record(revision,"scheduling deferred: save unavailable or busy")
			lab_content_status.text = "Прогрес не вдалося скопіювати. Повтори перевірку після риболовлі."
		elif lab_content_runtime.boot.offer(revision):
			lab_content_pending = true
			lab_content_runtime.boot.record(revision,"verified and scheduled")
			lab_content_status.text = "Ресурси r%d застосуються під час наступного запуску. Можна грати далі." % revision
		else:
			lab_content_status.text = "Пакет збережено, але активацію не заплановано."
		refresh_lab_content_controls()
	)
	if not lab_visual_failed:
		var version_label: String = "Ресурси r%d" % lab_content_runtime.revision if lab_content_runtime.revision > 0 else "Ресурси вбудовані в APK."
		lab_content_status.text = lab_content_runtime.boot.recovery_message + version_label
	lab_content_panel.show()
	refresh_lab_content_controls()

func on_lab_content_action() -> void:
	if lab_starting or lab_visual_failed or not is_instance_valid(lab_content_downloader) or cast_state != CastState.IDLE or lab_updater.busy or lab_updater.downloading:
		return
	if lab_content_pending:
		# No forced quit and no remount over live native resources.
		return
	if lab_content_downloader.phase == LabContentDownloader.Phase.OFFER:
		lab_content_downloader.accept_offer()
	elif lab_content_downloader.phase == LabContentDownloader.Phase.IDLE:
		var boot = lab_content_runtime.boot
		lab_content_downloader.start(boot.trusted_key,lab_updater.current_code,boot.highest_seen())
	refresh_lab_content_controls()

func refresh_lab_content_controls() -> void:
	if not is_instance_valid(lab_content_downloader):
		return
	var phase: int = lab_content_downloader.phase
	var offer: bool = phase == LabContentDownloader.Phase.OFFER
	var idle: bool = phase == LabContentDownloader.Phase.IDLE
	var downloading: bool = phase == LabContentDownloader.Phase.PACK
	lab_content_action.text = "Очікує запуску" if lab_content_pending else "Завантажити ресурси" if offer else "Перевірити ресурси"
	lab_content_action.disabled = lab_content_pending or lab_starting or lab_visual_failed or (not idle and not offer) or lab_updater.busy or lab_updater.downloading or cast_state != CastState.IDLE
	lab_content_cancel.visible = not idle
	lab_content_progress.visible = downloading
	if downloading:
		lab_content_progress.value = lab_content_downloader.download_percent()
	lab_update_check.disabled = content_update_busy() or lab_updater.busy or lab_updater.downloading
	lab_update_download.disabled = content_update_busy() or lab_updater.latest.is_empty() or lab_updater.busy or lab_updater.downloading

func refresh_lab_update_ui(message: String, available: bool) -> void:
	if is_instance_valid(lab_update_status):
		lab_update_status.text = "Поточна версія: %s\n%s" % [lab_updater.current_name,message]
		lab_update_check.disabled = lab_updater.busy
		lab_update_download.disabled = not available or lab_updater.busy or lab_updater.downloading
		lab_update_download.text = "Оновити до " + str(lab_updater.latest["version_name"]) if available else "Оновити гру"
	if is_instance_valid(lab_home_update):
		lab_home_update.visible = available
		if available:
			lab_home_update.text = "Оновлення · " + str(lab_updater.latest["version_name"])

func open_lab_update() -> void:
	if cast_state != CastState.IDLE or content_update_busy() or lab_updater.latest.is_empty():
		return
	lab_update_offered_code = int(lab_updater.latest["version_code"])
	refresh_lab_download_dialog()
	lab_update_dialog.popup_centered()

func setup_lab_update_dialog() -> void:
	lab_update_dialog = AcceptDialog.new()
	lab_update_dialog.title = "Оновлення гри"
	lab_update_dialog.ok_button_text = "Пізніше"
	add_child(lab_update_dialog)
	var content := VBoxContainer.new()
	lab_update_dialog.add_child(content)
	lab_update_message = Label.new()
	lab_update_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab_update_message.custom_minimum_size.x = 260
	content.add_child(lab_update_message)
	lab_update_progress = ProgressBar.new()
	lab_update_progress.max_value = 100.0
	lab_update_progress.custom_minimum_size.y = 24
	content.add_child(lab_update_progress)
	lab_update_action = Button.new()
	content.add_child(lab_update_action)
	style_primary_action(lab_update_action)
	lab_update_action.pressed.connect(func():
		if cast_state != CastState.IDLE or content_update_busy():
			return
		if lab_updater.has_verified_apk():
			if not save_native_progress() or not NativeSave.checkpoint():
				lab_update_message.text = "Не вдалося створити резервну копію. Встановлення відкладено."
				return
			lab_updater.install_verified()
		else:
			lab_updater.start_download()
	)
	lab_update_cancel = Button.new()
	lab_update_cancel.text = "Скасувати завантаження"
	content.add_child(lab_update_cancel)
	lab_update_cancel.pressed.connect(lab_updater.cancel_download)
	lab_updater.download_status.connect(func(message: String):
		refresh_lab_download_dialog()
		lab_update_message.text = message
	)
	refresh_lab_download_dialog()

func refresh_lab_download_dialog() -> void:
	if not is_instance_valid(lab_update_dialog):
		return
	var available: bool = not lab_updater.latest.is_empty()
	var ready: bool = lab_updater.has_verified_apk()
	var downloading: bool = lab_updater.downloading
	lab_update_action.text = "Встановити оновлення" if ready else "Оновити"
	lab_update_action.disabled = downloading or not available
	lab_update_cancel.visible = downloading
	lab_update_progress.visible = downloading or ready
	lab_update_progress.value = 100.0 if ready else lab_updater.download_percent()
	if ready:
		lab_update_message.text = "Оновлення перевірене. Підтвердь встановлення в Android."
	elif available:
		lab_update_message.text = "Доступна %s · %.1f МБ\nПрогрес зберігається." % [str(lab_updater.latest["version_name"]),float(lab_updater.latest["size_bytes"])/1000000.0]
	else:
		lab_update_message.text = "Встановлено актуальну версію Godot LAB."

