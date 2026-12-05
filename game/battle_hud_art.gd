extends Control

## 全游戏通用 HD-2D 战棋视觉框体、羊皮底纹、纹章与矢量双色图标绘制引擎。

const BRASS := Color("b99561")
const SHADE := Color("58432f")
const LIGHT := Color("efd1a0")
const CYAN := Color("8be3fa")

const GOLD := Color("e4be7e")
const GOLD_BRIGHT := Color("fff0cf")
const OBSIDIAN := Color("120f0d")
const CRIMSON := Color("d9614a")
const EMERALD := Color("62b87e")
const ICE := Color("7cd4ee")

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
	"sword": [[25,4,27,6,13,20,11,18,25,4], [8,17,15,24], [5,26,10,21], [4,27,6,29]],
	"armor": [[8,5,13,5,16,9,19,5,24,5,27,11,23,14,23,27,9,27,9,14,5,11,8,5], [16,11,16,26]],
	"accessory": [[16,5,24,11,24,21,16,27,8,21,8,11,16,5], [16,10,20,16,16,22,12,16,16,10]],
	"coin": [[16,4,23,7,27,16,23,25,16,28,9,25,5,16,9,7,16,4], [16,10,16,22], [12,13,20,13], [12,19,20,19]],
	"book": [[6,5,24,5,26,7,26,27,6,27,6,5], [10,5,10,27], [14,11,22,11], [14,16,22,16], [14,21,20,21]],
	"flag": [[8,4,8,28], [8,6,25,9,20,14,25,19,8,20]],
	"rewind": [[24,10,19,6,11,7,6,13,6,20,11,26,19,27,25,22], [24,5,24,11,18,11], [16,11,16,17,20,20]],
	"camp": [[16,5,6,26,26,26,16,5], [16,13,11,26], [16,13,21,26], [13,4,19,4]],
	"crown": [[4,22,6,10,12,16,16,7,20,16,26,10,28,22,4,22], [5,26,27,26]],
	"star": [[16,3,19,12,28,12,21,18,24,27,16,22,8,27,11,18,4,12,13,12,16,3]],
	"persuade": [[5,7,27,7,27,21,15,21,9,27,10,21,5,21,5,7], [11,13,12,13], [16,13,17,13], [21,13,22,13]],
	"flame": [[16,3,22,11,26,18,22,26,16,29,10,26,6,18,11,11,16,3], [16,14,19,20,16,25,13,20,16,14]],
	"order": [[16,4,26,9,24,21,16,28,8,21,6,9,16,4], [10,14,22,14], [16,8,16,24]],
	"chaos": [[16,3,21,11,28,9,22,16,28,23,21,21,16,29,11,21,4,23,10,16,4,9,11,11,16,3]],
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
	if size.x < 2.0 or size.y < 2.0:
		return
	if ICONS.has(kind):
		_draw_icon()
		return
	match kind:
		"rule":
			_draw_rule()
		"shade":
			_draw_band()
		"banner":
			_draw_banner()
		"vignette_left":
			_draw_vignette_left()
		"crest":
			_draw_crest()
		"card":
			_draw_card()
		_:
			_draw_panel_or_tile()

func _draw_icon() -> void:
	var unit: float = minf(size.x, size.y) / 32.0
	var origin: Vector2 = (size - Vector2.ONE * unit * 32.0) * 0.5
	for stroke: Array in ICONS[kind]:
		var points := PackedVector2Array()
		var shadow := PackedVector2Array()
		for i: int in range(0, stroke.size(), 2):
			var p := origin + Vector2(stroke[i], stroke[i + 1]) * unit
			points.append(p)
			shadow.append(p + Vector2(0.0, 1.3 * unit))
		draw_polyline(shadow, Color(0.05, 0.03, 0.02, 0.72), 4.0 * unit, true)
		draw_polyline(points, Color("2e2017"), 3.6 * unit, true)
		draw_polyline(points, tint, 1.95 * unit, true)

func _draw_rule() -> void:
	var cy: float = size.y * 0.5
	var cx: float = size.x * 0.5
	var line_c: Color = tint.darkened(0.28)
	var fade := Color(line_c, 0.0)
	var mid := Color(line_c, 0.78)
	var half_span: float = maxf(16.0, size.x * 0.5 - 12.0)
	var left_pt := Vector2(cx - half_span, cy)
	var right_pt := Vector2(cx + half_span, cy)
	draw_polyline_colors(PackedVector2Array([left_pt, Vector2(cx - 16.0, cy)]), PackedColorArray([fade, mid]), 1.2)
	draw_polyline_colors(PackedVector2Array([Vector2(cx + 16.0, cy), right_pt]), PackedColorArray([mid, fade]), 1.2)
	_diamond(Vector2(cx, cy), 4.2, tint)
	_diamond(Vector2(cx - 12.0, cy), 2.1, tint.darkened(0.15))
	_diamond(Vector2(cx + 12.0, cy), 2.1, tint.darkened(0.15))

func _draw_band() -> void:
	var top := Color(0.045, 0.038, 0.034, 0.92)
	var bot := Color(0.045, 0.038, 0.034, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top, top, bot, bot])
	)
	var edge := Color(tint, 0.42)
	draw_polyline_colors(
		PackedVector2Array([Vector2(16, size.y - 1.0), Vector2(size.x * 0.5, size.y - 1.0), Vector2(size.x - 16, size.y - 1.0)]),
		PackedColorArray([Color(edge, 0.0), edge, Color(edge, 0.0)]),
		1.2
	)

func _draw_banner() -> void:
	var ink_l := Color(0.055, 0.045, 0.039, 0.94)
	var ink_m := Color(0.055, 0.045, 0.039, 0.76)
	var fade := Color(ink_l, 0.0)
	var split: float = size.x * 0.62
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(split, 0), Vector2(split, size.y), Vector2(0, size.y)]),
		PackedColorArray([ink_l, ink_m, ink_m, ink_l])
	)
	draw_polygon(
		PackedVector2Array([Vector2(split, 0), Vector2(size.x, 0), size, Vector2(split, size.y)]),
		PackedColorArray([ink_m, fade, fade, ink_m])
	)
	var edge := Color(tint, 0.68)
	var edge_fade := Color(tint, 0.0)
	draw_polyline_colors(
		PackedVector2Array([Vector2(0, 1), Vector2(split, 1), Vector2(size.x, 1)]),
		PackedColorArray([edge, edge, edge_fade]),
		1.4
	)
	draw_polyline_colors(
		PackedVector2Array([Vector2(0, size.y - 1), Vector2(split, size.y - 1), Vector2(size.x, size.y - 1)]),
		PackedColorArray([edge, Color(edge, 0.45), edge_fade]),
		1.2
	)
	draw_line(Vector2(2, 4), Vector2(2, size.y - 4), tint, 2.5, true)
	_diamond(Vector2(12, size.y * 0.5), 4.0, tint)

func _draw_vignette_left() -> void:
	var dark := Color(0.04, 0.032, 0.028, 0.92)
	var mid := Color(0.04, 0.032, 0.028, 0.72)
	var clear := Color(0.04, 0.032, 0.028, 0.0)
	var x_mid: float = size.x * 0.62
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(x_mid, 0), Vector2(x_mid, size.y), Vector2(0, size.y)]),
		PackedColorArray([dark, mid, mid, dark])
	)
	draw_polygon(
		PackedVector2Array([Vector2(x_mid, 0), Vector2(size.x, 0), size, Vector2(x_mid, size.y)]),
		PackedColorArray([mid, clear, clear, mid])
	)
	draw_line(Vector2(x_mid * 0.94, 28), Vector2(x_mid * 0.94, size.y - 28), Color(tint, 0.16), 1.0, true)

func _draw_crest() -> void:
	var cx: float = size.x * 0.5
	var cy: float = size.y * 0.5
	var u: float = minf(size.x, size.y) * 0.42
	# 外菱光环
	var outer := PackedVector2Array([
		Vector2(cx, cy - u), Vector2(cx + u, cy),
		Vector2(cx, cy + u), Vector2(cx - u, cy), Vector2(cx, cy - u)
	])
	draw_polyline(outer, Color(tint, 0.45), 1.4, true)
	# 灰冠剪影（三尖王冠）
	var crown := PackedVector2Array([
		Vector2(cx - u * 0.58, cy + u * 0.24),
		Vector2(cx - u * 0.68, cy - u * 0.28),
		Vector2(cx - u * 0.26, cy - u * 0.04),
		Vector2(cx, cy - u * 0.58),
		Vector2(cx + u * 0.26, cy - u * 0.04),
		Vector2(cx + u * 0.68, cy - u * 0.28),
		Vector2(cx + u * 0.58, cy + u * 0.24),
		Vector2(cx - u * 0.58, cy + u * 0.24),
	])
	draw_colored_polygon(crown.slice(0, -1), Color(tint, 0.22))
	draw_polyline(crown, tint, 1.8, true)
	draw_line(Vector2(cx - u * 0.52, cy + u * 0.42), Vector2(cx + u * 0.52, cy + u * 0.42), tint.darkened(0.15), 1.6, true)
	_diamond(Vector2(cx, cy + u * 0.02), maxf(2.5, u * 0.14), GOLD_BRIGHT)

func _draw_card() -> void:
	var cut: float = 8.0
	var outline := _chamfer_poly(size, cut, 1.0)
	var fill := Color(0.105, 0.088, 0.075, 0.92)
	if tint == CYAN:
		fill = Color(0.08, 0.15, 0.19, 0.95)
	elif tint == CRIMSON:
		fill = Color(0.17, 0.08, 0.07, 0.94)
	_draw_surface(outline, fill)
	# 内层微弱高光边
	var inner := _chamfer_poly(size, maxf(4.0, cut - 2.0), 3.5)
	draw_polyline(inner, Color(tint, 0.18), 1.0, true)
	# 外主边
	draw_polyline(outline, tint.darkened(0.25), 1.6, true)
	# 顶部高光丝线
	draw_line(Vector2(cut + 2.0, 2.0), Vector2(size.x - cut - 2.0, 2.0), Color(GOLD_BRIGHT, 0.22), 1.0, true)

func _draw_panel_or_tile() -> void:
	var short: bool = kind in ["tile", "round"]
	var cut: float = 9.0 if kind == "tile" else (12.0 if kind == "round" else (12.0 if kind == "dock" else 14.0))
	var outline := _chamfer_poly(size, cut, 1.0)
	var fill := Color(0.068, 0.056, 0.048, 0.955)
	if kind == "dock":
		fill = Color(0.052, 0.045, 0.040, 0.965)
	if tint == CYAN:
		fill = Color(0.082, 0.158, 0.198, 0.98)
		for width: int in [11, 7, 3]:
			draw_polyline(outline, Color(CYAN, 0.10), width, true)
	elif tint == GOLD_BRIGHT:
		fill = Color(0.16, 0.12, 0.07, 0.96)
		for width: int in [10, 5]:
			draw_polyline(outline, Color(GOLD, 0.11), width, true)
	elif tint == CRIMSON:
		fill = Color(0.15, 0.07, 0.06, 0.96)
		draw_polyline(outline, Color(CRIMSON, 0.14), 6, true)
	else:
		# 柔和外投影层
		var shadow_poly := _chamfer_poly(size, cut, 0.0)
		draw_polyline(shadow_poly, Color(0.0, 0.0, 0.0, 0.42), 5.0, true)

	_draw_surface(outline, fill)

	# 顶部柔和暖光渐变带
	var grad_h: float = minf(26.0, size.y * 0.35)
	var top_glow := Color(tint, 0.10 if short else 0.08)
	var top_clear := Color(tint, 0.0)
	draw_polygon(
		PackedVector2Array([Vector2(cut, 2), Vector2(size.x - cut, 2), Vector2(size.x - 4, grad_h), Vector2(4, grad_h)]),
		PackedColorArray([top_glow, top_glow, top_clear, top_clear])
	)

	# 双层边框：外暗铜 + 内细金
	draw_polyline(outline, tint.darkened(0.28), 2.2 if short else 2.6, true)
	var inner := _chamfer_poly(size, maxf(5.0, cut - 2.0), 4.5)
	draw_polyline(inner, Color(tint, 0.32 if not short else 0.26), 1.0, true)
	draw_line(Vector2(cut + 4.0, 2.0), Vector2(size.x - cut - 4.0, 2.0), Color(GOLD_BRIGHT, 0.28), 1.0, true)

	if short:
		_diamond(Vector2(size.x * 0.5, size.y - 1.0), 3.6, tint)
		if tint == CYAN or tint == GOLD_BRIGHT:
			draw_polyline(outline, tint, 1.8, true)
		return

	# 简洁典雅的古典四角双钩+菱钻纹饰
	if size.x >= 96.0 and size.y >= 72.0:
		for side: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var c := Vector2(6.0 if side.x > 0 else size.x - 6.0, 6.0 if side.y > 0 else size.y - 6.0)
			var hook := PackedVector2Array([
				c + Vector2(0, 22) * side,
				c + Vector2(0, 10) * side,
				c + Vector2(10, 0) * side,
				c + Vector2(22, 0) * side
			])
			draw_polyline(hook, Color(tint, 0.85), 1.3, true)
			_diamond(c + Vector2(8, 8) * side, 2.2, tint)

	# 上下中点对称烫金压纹菱饰
	if size.x >= 140.0:
		var cx: float = size.x * 0.5
		for y: float in [1.0, size.y - 1.0]:
			var cross := Vector2(cx, y)
			var badge := PackedVector2Array([
				cross + Vector2(-34, 0), cross + Vector2(-10, -4.5), cross + Vector2(0, -8),
				cross + Vector2(10, -4.5), cross + Vector2(34, 0), cross + Vector2(10, 4.5),
				cross + Vector2(0, 8), cross + Vector2(-10, 4.5), cross + Vector2(-34, 0)
			])
			draw_colored_polygon(badge.slice(0, -1), fill)
			draw_polyline(badge, tint.darkened(0.15), 1.2, true)
			_diamond(cross, 4.6, tint)
			for dx: int in [-18, 18]:
				_diamond(cross + Vector2(dx, 0), 2.1, tint.darkened(0.1))

func _chamfer_poly(sz: Vector2, cut: float, inset: float) -> PackedVector2Array:
	var c: float = minf(cut, minf(sz.x, sz.y) * 0.35)
	var l: float = inset
	var t: float = inset
	var r: float = sz.x - inset
	var b: float = sz.y - inset
	return PackedVector2Array([
		Vector2(l + c, t), Vector2(r - c, t), Vector2(r, t + c), Vector2(r, b - c),
		Vector2(r - c, b), Vector2(l + c, b), Vector2(l, b - c), Vector2(l, t + c), Vector2(l + c, t)
	])

func _diamond(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2.UP * radius, p + Vector2.RIGHT * radius,
		p + Vector2.DOWN * radius, p + Vector2.LEFT * radius
	]), color)
	draw_line(p + Vector2.UP * radius, p + Vector2.LEFT * radius, color.lightened(0.35), 1.0, true)

func _draw_surface(outline: PackedVector2Array, fill: Color) -> void:
	if surface_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = 641
		noise.frequency = 0.036
		noise.fractal_octaves = 3
		var pixels := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
		for y: int in 256:
			for x: int in 256:
				var grain: float = float((x * 37 + y * 61 + x * y * 13) % 97) / 97.0
				var value: float = clampf(0.84 + 0.11 * noise.get_noise_2d(x, y) + 0.06 * grain, 0.0, 1.0)
				pixels.set_pixel(x, y, Color(value, value * 0.99, value * 0.97))
		surface_texture = ImageTexture.create_from_image(pixels)
	var uvs := PackedVector2Array()
	var points := outline.slice(0, -1)
	for corner: Vector2 in points:
		uvs.append(corner / size)
	draw_polygon(points, PackedColorArray([fill.lightened(0.025)]), uvs, surface_texture)
