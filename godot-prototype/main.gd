extends Node2D
var photo: Texture2D
var info: Dictionary
var fps_label: Label
var elapsed := 0.0
var frames := 0
func _ready():
	var f = FileAccess.open("res://assets/scene.json", FileAccess.READ)
	assert(f != null)
	info = JSON.parse_string(f.get_as_text())
	photo = load(info.image)
	assert(photo != null)
	Engine.max_fps = 0
	fps_label = Label.new()
	fps_label.position = Vector2(8, 8)
	fps_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	fps_label.add_theme_constant_override("shadow_offset_x", 2)
	fps_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(fps_label)
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()
func _process(delta):
	elapsed += delta
	frames += 1
	if elapsed >= 1.0:
		fps_label.text = "Godot LAB | %d FPS | %.1f ms" % [roundi(frames/elapsed), 1000.0*elapsed/frames]
		elapsed = 0
		frames = 0
func _draw():
	if photo == null:
		return
	var size = get_viewport_rect().size
	var scale_factor = maxf(size.x/photo.get_width(), size.y/photo.get_height())
	var dims = photo.get_size()*scale_factor
	draw_texture_rect(photo, Rect2((size-dims)*0.5,dims),false)
