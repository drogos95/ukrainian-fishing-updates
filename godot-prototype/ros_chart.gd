extends Control
# Plan view in the same X,Z frame as the rendered bed. The chart is generated
# on first opening and has no dependency on the sonar or population data.
const BOUNDS := Rect2(-52,-40,104,54)
const PALETTE := [Color("#9ad7c2"), Color("#4caea4"), Color("#28858e"), Color("#17637c"), Color("#184762"), Color("#102f49")]
var map: ImageTexture
var terrain
var angler: Vector2
var sight: Vector2
var probe := Vector2.INF

func locate(scene) -> void:
	terrain = scene.terrain
	angler = Vector2(scene.camera.position.x,scene.camera.position.z)
	var view: Vector3 = -scene.camera.global_basis.z
	sight = Vector2(view.x,view.z).normalized()
	probe = Vector2.INF
	if not map:
		var img := Image.create(416,216,false,Image.FORMAT_RGB8)
		for i in range(img.get_width()):
			var x: float = BOUNDS.position.x+0.25*(i+0.5)
			var close: float = terrain.near_z(x)
			var far: float = terrain.far_z(x)
			for j in range(img.get_height()):
				var p := Vector2(x,BOUNDS.position.y+0.25*(j+0.5))
				var d: float = terrain.depth(p)
				var color: Color
				if d>0.0:
					var band := mini(5,int(d))
					color = PALETTE[band].lerp(PALETTE[mini(5,band+1)],fmod(d,1.0))
					if d>0.85 and absf(d-roundf(d))<0.05:
						color = color.lightened(0.27)
				else:
					var distance := maxf(p.y-close,far-p.y)
					color = Color("#cbb886").lerp(Color("#465a3d"),smoothstep(0.0,1.75,distance))
					color = color.lerp(Color("#b6a668"),terrain.path_weight(p))
				img.set_pixel(i,j,color)
		map = ImageTexture.create_from_image(img)
	queue_redraw()

func chart_size() -> Vector2:
	return Vector2(size.x,minf(size.y-73.0,size.x*BOUNDS.size.y/BOUNDS.size.x))

func _gui_input(event: InputEvent) -> void:
	if not terrain:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		if Rect2(Vector2.ZERO,chart_size()).has_point(event.position):
			probe = BOUNDS.position+event.position/chart_size()*BOUNDS.size
			queue_redraw()

func _draw() -> void:
	if not map:
		return
	var span := chart_size()
	var font := ThemeDB.fallback_font
	draw_texture_rect(map,Rect2(Vector2.ZERO,span),false)
	# Flow arrows follow the same local current as the tackle.
	for station: float in [-44.0,-22.0,0.0,22.0,44.0]:
		var mid := Vector2(station,terrain.streamline(station,0.42))
		var center: Vector2 = (mid-BOUNDS.position)/BOUNDS.size*span
		var axis: Vector2 = (terrain.current(mid)/BOUNDS.size*span).normalized()
		var end := center+axis*8.0
		var color := Color("#d1f9f1cf")
		draw_line(center-axis*8.0,end,color,1.55,true)
		for sign_i in [-1,1]:
			draw_line(end,end-axis.rotated(sign_i*0.57)*6.5,color,1.55,true)
	var eye: Vector2 = (angler-BOUNDS.position)/BOUNDS.size*span
	var gold := Color("#ffdc81")
	draw_colored_polygon(PackedVector2Array([eye,eye+sight.rotated(-0.29)*32,eye+sight.rotated(0.29)*32]),Color("#fff7c980"))
	draw_circle(eye,7.0,Color("#152a28"),true,-1.0,true)
	draw_circle(eye,5.0,gold,true,-1.0,true)
	draw_line(eye,eye+sight*14,gold,2.5,true)
	var note := "Торкнися карти, щоб виміряти глибину"
	if probe.is_finite():
		var at := (probe-BOUNDS.position)/BOUNDS.size*span
		draw_dashed_line(eye,at,Color.WHITE,1.2,4.0)
		draw_circle(at,6,Color.WHITE,false,2.0,true)
		var d: float = terrain.depth(probe)
		note = ("%.1f м вглиб  ·  %.2f м/с" % [d,terrain.current(probe).length()] if d>0 else "Берег")+"  ·  до точки %.1f м" % probe.distance_to(angler)
	var w: float = span.x/6.0
	for i in range(6):
		draw_rect(Rect2(w*i,span.y+6,w+0.4,23),PALETTE[i])
		draw_string(font,Vector2(w*i,span.y+23),str(i)+" м",HORIZONTAL_ALIGNMENT_CENTER,w,13,Color("#102c2c") if i<2 else Color.WHITE)
	draw_string(font,Vector2(0,span.y+55),note,HORIZONTAL_ALIGNMENT_CENTER,size.x,14,gold)
