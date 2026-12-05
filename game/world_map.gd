extends Control

## 古典海图风行军世界地图：羊皮质感底纹、立体山脊、双色水系、脉冲行军节点与八角罗盘。

var chapter: int = 0
var route: String = ""
var hovered_idx: int = -1
var pulse_time: float = 0.0
var font: Font

const POINTS: Array[Vector2] = [
	Vector2(0.19, 0.78),
	Vector2(0.39, 0.56),
	Vector2(0.62, 0.68),
	Vector2(0.73, 0.32),
	Vector2(0.49, 0.16),
]
const NAMES: Array[String] = ["暮港", "断碑峡", "芦湾村", "霜阶堡", "王都 · 灰冠神殿"]

signal node_selected(index: int)

func _ready() -> void:
	font = load("res://assets/fonts/grey-crown.otf")
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	resized.connect(queue_redraw)
	queue_redraw()

func _process(delta: float) -> void:
	if is_visible_in_tree():
		pulse_time += delta
		queue_redraw()

func _draw() -> void:
	if font == null or size.x < 10.0 or size.y < 10.0:
		return
	var rect := Rect2(Vector2.ZERO, size)
	# 深海羊皮暗底
	draw_rect(rect, Color("101b24"))

	# 细腻海图经纬格线
	var grid_col := Color(0.55, 0.65, 0.68, 0.08)
	for gx: int in range(1, 8):
		var x: float = size.x * float(gx) / 8.0
		draw_line(Vector2(x, 8), Vector2(x, size.y - 8), grid_col, 1.0)
	for gy: int in range(1, 6):
		var y: float = size.y * float(gy) / 6.0
		draw_line(Vector2(8, y), Vector2(size.x - 8, y), grid_col, 1.0)

	# 海岸浅水晕边与岚汀大陆
	var land_pts: Array[Vector2] = [
		Vector2(0.08, 0.87), Vector2(0.11, 0.44), Vector2(0.31, 0.11),
		Vector2(0.55, 0.05), Vector2(0.89, 0.19), Vector2(0.94, 0.71),
		Vector2(0.76, 0.91), Vector2(0.49, 0.82), Vector2(0.28, 0.93)
	]
	var land := PackedVector2Array()
	var coast := PackedVector2Array()
	var center := Vector2(0.50, 0.50) * size
	for p: Vector2 in land_pts:
		var pt := p * size
		land.append(pt)
		coast.append(center + (pt - center) * 1.035)
	draw_colored_polygon(coast, Color(0.22, 0.36, 0.41, 0.25))
	draw_colored_polygon(land, Color("243435"))
	draw_polyline(land, Color("8a7c5e"), 2.0, true)

	# 立体双面山脊群
	for i: int in 24:
		var x: float = 0.14 + float(i % 8) * 0.10
		var y: float = 0.23 + float(i / 8) * 0.17 + sin(float(i) * 2.7) * 0.06
		var p: Vector2 = Vector2(x, y) * size
		var h: float = 12.0 + float(i % 4) * 4.5
		var peak := p + Vector2(0, -h)
		var l_foot := p + Vector2(-13, 8)
		var r_foot := p + Vector2(15, 8)
		draw_colored_polygon(PackedVector2Array([l_foot, peak, p + Vector2(0, 8)]), Color("374a47"))
		draw_colored_polygon(PackedVector2Array([peak, r_foot, p + Vector2(0, 8)]), Color("1d2b2b"))
		draw_polyline(PackedVector2Array([l_foot, peak, r_foot]), Color("586c66"), 1.4, true)

	# 蜿蜒水系（外深蓝描边 + 内浅青水波）
	var river := PackedVector2Array()
	for p: Vector2 in [Vector2(0.81, 0.11), Vector2(0.67, 0.33), Vector2(0.74, 0.50), Vector2(0.60, 0.68), Vector2(0.48, 0.76), Vector2(0.41, 0.89)]:
		river.append(p * size)
	draw_polyline(river, Color("1f4654"), 9.0, true)
	draw_polyline(river, Color("4b8995"), 4.2, true)

	# 粮道虚线（已通路段发光，未通路段沉暗）
	for i: int in POINTS.size() - 1:
		var a: Vector2 = POINTS[i] * size
		var b: Vector2 = POINTS[i + 1] * size
		var lit: bool = i < chapter
		for j: int in 16:
			var from: Vector2 = a.lerp(b, float(j) / 16.0)
			var to: Vector2 = a.lerp(b, (float(j) + 0.55) / 16.0)
			if lit:
				draw_line(from, to, Color(0.90, 0.74, 0.48, 0.25), 5.0, true)
			draw_line(from, to, Color("e2bc7b") if lit else Color("586862"), 2.2, true)

	# 行军节点
	for i: int in POINTS.size():
		var p: Vector2 = POINTS[i] * size
		var is_cur: bool = i == chapter
		var is_done: bool = i < chapter
		var is_hov: bool = i == hovered_idx
		var col: Color = Color("fff0cf") if (is_cur and is_hov) else (Color("e2bc7b") if i <= chapter else Color("6f7f78"))
		if is_cur:
			var wave: float = 0.5 + 0.5 * sin(pulse_time * 3.2)
			var pulse_r: float = 24.0 + wave * 8.0
			draw_arc(p, pulse_r, 0, TAU, 48, Color(col, 0.42 * (1.0 - wave * 0.55)), 1.6, true)
			draw_arc(p, 23.0, 0, TAU, 44, Color(col, 0.85), 1.4, true)
		var r: float = 19.0 if (is_cur or is_hov) else 16.0
		draw_circle(p, r, Color("111b23"))
		draw_arc(p, r, 0, TAU, 40, col, 2.2 if is_cur else 1.8, true)
		var d_sz: float = 7.5 if is_cur else 6.0
		var diamond := PackedVector2Array([p + Vector2(0, -d_sz), p + Vector2(d_sz, 0), p + Vector2(0, d_sz), p + Vector2(-d_sz, 0)])
		draw_colored_polygon(diamond, col)
		var name_w: float = 160.0
		draw_string(font, p + Vector2(-name_w * 0.5, 40), NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, name_w, 18, col)
		if is_done:
			draw_string(font, p + Vector2(-20, -26), "已定", HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color("84b89c"))
		elif is_cur:
			draw_string(font, p + Vector2(-36, -30), "▶ 出征", HORIZONTAL_ALIGNMENT_CENTER, 72, 14, Color("fff0cf"))

	# 海图左上角烫金匾额
	var title_box := Rect2(18, 16, 196, 44)
	draw_rect(title_box, Color(0.06, 0.09, 0.12, 0.86))
	draw_rect(title_box, Color("9a794b"), false, 1.4)
	draw_string(font, Vector2(30, 46), "岚 汀 王 国", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("e2bc7b"))

	# 右下与左下标注
	draw_string(font, Vector2(size.x - 168, size.y - 22), "海峡彼岸 · 维萨", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("7e989a"))
	draw_string(font, Vector2(20, size.y - 22), "◆ 行军节点   ··· 粮道   〜 水系", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("9eb4ae"))

	# 古典八角罗盘玫瑰
	var north := Vector2(size.x - 52, 56)
	draw_circle(north, 26, Color(0.06, 0.09, 0.12, 0.75))
	draw_arc(north, 26, 0, TAU, 36, Color("9a794b"), 1.2, true)
	draw_arc(north, 18, 0, TAU, 36, Color(0.88, 0.74, 0.48, 0.35), 1.0, true)
	var n_tip := PackedVector2Array([north + Vector2(0, -22), north + Vector2(5, 0), north + Vector2(-5, 0)])
	draw_colored_polygon(n_tip, Color("e2bc7b"))
	var s_tip := PackedVector2Array([north + Vector2(0, 22), north + Vector2(5, 0), north + Vector2(-5, 0)])
	draw_colored_polygon(s_tip, Color("6c573c"))
	draw_line(north - Vector2(16, 0), north + Vector2(16, 0), Color("b99561"), 1.2, true)
	draw_string(font, north + Vector2(-10, -29), "北", HORIZONTAL_ALIGNMENT_CENTER, 20, 16, Color("fff0cf"))

	# 外双层古铜海图框
	draw_rect(rect.grow(-2), Color("6a5238"), false, 2.0)
	draw_rect(rect.grow(-6), Color(0.88, 0.74, 0.48, 0.25), false, 1.0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var found: int = -1
		for i: int in POINTS.size():
			if (POINTS[i] * size).distance_to(event.position) < 30.0 and i == chapter:
				found = i
				break
		if found != hovered_idx:
			hovered_idx = found
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if found >= 0 else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i: int in POINTS.size():
			if (POINTS[i] * size).distance_to(event.position) < 30.0 and i == chapter:
				node_selected.emit(i)
				accept_event()
