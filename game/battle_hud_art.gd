extends Control

const BRASS := Color("b99561")
const SHADE := Color("58432f")
const LIGHT := Color("efd1a0")
const CYAN := Color("9de9fb")
const ICONS := {
	"move": [[9,4,21,4,20,18,23,22,29,24,29,29,13,29,9,26,6,26,6,21,11,17,9,4], [10,9,20,9], [11,14,20,14], [10,23,16,26,28,26]],
	"attack": [[5,4,11,6,26,23], [4,5,6,11,23,26], [19,27,27,19], [24,24,30,30], [28,4,22,6,7,23], [29,5,27,11,10,26], [6,19,14,27], [9,24,3,30]],
	"bow": [[6,5,14,6,22,11,27,20,28,28,6,5], [6,26,26,6,18,7], [26,6,25,14], [11,20,6,20,6,26,12,26,12,21]],
	"skill": [[16,3,20,12,29,16,20,20,16,29,12,20,3,16,12,12,16,3], [16,10,16,22], [10,16,22,16]],
	"magic": [[16,3,20,12,29,16,20,20,16,29,12,20,3,16,12,12,16,3], [5,5,9,9], [23,23,27,27], [5,27,9,23], [23,9,27,5]],
	"shield": [[6,7,16,4,26,7,25,19,22,24,16,28,10,24,7,19,6,7], [16,8,16,23], [10,14,22,14]],
	"item": [[12,4,20,4,20,8,18,8,18,13,25,20,25,26,22,29,10,29,7,26,7,20,14,13,14,8,12,8,12,4], [8,21,24,21]],
	"wait": [[7,4,25,4], [7,28,25,28], [10,4,10,9,14,14,18,18,22,23,22,28], [22,4,22,9,18,14,14,18,10,23,10,28], [11,25,16,21,21,25]],
	"log": [[4,5,13,6,16,9,19,6,28,5,28,25,20,26,16,29,12,26,4,25,4,5], [16,9,16,28], [7,12,12,13], [7,17,12,18], [20,13,25,12], [20,18,25,17]],
	"help": [[4,8,12,4,20,8,28,4,28,24,20,28,12,24,4,28,4,8], [12,4,12,24], [20,8,20,28], [8,20,16,12,23,17]],
	"menu": [[13,4,19,4,20,8,23,9,27,8,30,14,27,17,26,20,27,24,22,28,18,26,14,26,10,28,5,24,6,20,5,17,2,14,5,8,9,9,12,8,13,4], [16,11,20,13,21,17,19,21,15,22,11,19,11,15,16,11]],
	"heart": [[16,28,5,17,3,11,5,6,10,4,16,8,22,4,27,6,29,11,27,17,16,28]],
	"mana": [[16,3,26,15,16,29,6,15,16,3], [6,15,26,15], [16,3,13,15,16,29,19,15,16,3]],
}

var kind: String
var tint: Color
static var surface_texture: ImageTexture

func _init(art_kind: String = "panel", art_tint: Color = BRASS) -> void:
	kind = art_kind
	tint = art_tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if ICONS.has(kind):
		var unit: float = minf(size.x, size.y) / 32.0
		var origin: Vector2 = (size - Vector2.ONE * unit * 32.0) * 0.5
		for stroke: Array in ICONS[kind]:
			var points := PackedVector2Array()
			for i: int in range(0, stroke.size(), 2):
				points.append(origin + Vector2(stroke[i], stroke[i+1]) * unit)
			draw_polyline(points, Color("35261b"), 3.7 * unit, true)
			draw_polyline(points, tint, 1.9 * unit, true)
		return
	if kind == "rule":
		var center := Vector2(size.x * 0.5, size.y * 0.5)
		draw_line(Vector2(0,center.y), Vector2(size.x,center.y), Color("594330"), 1)
		_diamond(center, 4, BRASS)
		return
	if kind == "shade":
		_draw_band()
		return
	var short: bool = kind in ["tile","round"]
	var cut: float = 10.0 if short else 15.0
	if kind == "round":
		cut = 13.0
	var outline := PackedVector2Array([
		Vector2(cut,1),Vector2(size.x-cut,1),Vector2(size.x-1,cut),Vector2(size.x-1,size.y-cut),
		Vector2(size.x-cut,size.y-1),Vector2(cut,size.y-1),Vector2(1,size.y-cut),Vector2(1,cut),Vector2(cut,1)])
	var fill := Color(0.068,0.055,0.047,0.95)
	if kind == "dock":
		fill = Color(0.045,0.041,0.041,0.97)
	if tint == CYAN:
		fill = Color(0.082,0.16,0.20,0.98)
		for width: int in [12,8,4]:
			draw_polyline(outline, Color(CYAN,0.09), width, true)
	_draw_surface(outline,fill)
	draw_polyline(outline, tint.darkened(0.34), 2.4 if short else 2.8, true)
	for i: int in 8:
		var y: float = 5.0 + i * 3.0
		draw_line(Vector2(cut,y), Vector2(size.x-cut,y), Color(tint,0.08-float(i)*0.009), 3)
	var cross := Vector2(size.x * 0.5, 1)
	if short:
		_diamond(Vector2(cross.x,size.y-1), 4, tint)
		if tint == CYAN:
			draw_polyline(outline, CYAN, 1.7, true)
		return
	for side: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var corner := Vector2(5 if side.x > 0 else size.x-5, 5 if side.y > 0 else size.y-5)
		for flourish: Array in [
			[0,32,0,13,5,11,9,6,13,0,32,0],
			[2,23,8,16,15,16,17,12,13,10,10,12],
			[23,2,16,8,16,15,12,17,10,13,12,10],
			[3,35,5,26,11,22,19,21,23,16,22,11,26,5,35,3]
		]:
			var filigree := PackedVector2Array()
			for i: int in range(0, flourish.size(), 2):
				filigree.append(corner + Vector2(flourish[i],flourish[i+1]) * side)
			draw_polyline(filigree, tint, 1.0, true)
	for y: float in [1.0,size.y-1.0]:
		cross.y = y
		var points := PackedVector2Array([cross+Vector2(-39,0),cross+Vector2(-12,-5),cross+Vector2(0,-9),cross+Vector2(12,-5),cross+Vector2(39,0),cross+Vector2(12,5),cross+Vector2(0,9),cross+Vector2(-12,5),cross+Vector2(-39,0)])
		draw_colored_polygon(points, fill)
		draw_polyline(points, tint.darkened(0.2), 1.2, true)
		_diamond(cross, 5, tint)
		if kind == "dock":
			for x: int in [-21,21]:
				_diamond(cross+Vector2(x,0), 2.5, tint)

func _diamond(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,p+Vector2.DOWN*radius,p+Vector2.LEFT*radius]),color)
	draw_line(p+Vector2.UP*radius,p+Vector2.LEFT*radius,color.lightened(0.4),1,true)

func _draw_band() -> void:
	var ink := Color(0.057,0.048,0.042,0.96)
	var fade := Color(ink,0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]),PackedColorArray([ink,ink,fade,fade]))
	draw_line(Vector2(0,1),Vector2(size.x,1),Color(BRASS,0.34),1,true)

func _draw_surface(outline: PackedVector2Array, fill: Color) -> void:
	if surface_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = 641
		noise.frequency = 0.042
		var pixels := Image.create_empty(256,256,false,Image.FORMAT_RGB8)
		for y: int in 256:
			for x: int in 256:
				var grain: float = float((x*37+y*61+x*y*17)%107)/107.0
				var value: float = clampf(0.73 + 0.24*noise.get_noise_2d(x,y) + 0.18*grain,0.0,1.0)
				pixels.set_pixel(x,y,Color(value,value,value))
		surface_texture = ImageTexture.create_from_image(pixels)
	var uvs := PackedVector2Array()
	var points := outline.slice(0,-1)
	for corner: Vector2 in points:
		uvs.append(corner/size)
	draw_polygon(points,PackedColorArray([fill.lightened(0.018)]),uvs,surface_texture)
