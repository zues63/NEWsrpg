extends Control

var chapter: int=0
var route: String=""
const POINTS: Array[Vector2]=[Vector2(0.20,0.78),Vector2(0.40,0.57),Vector2(0.62,0.68),Vector2(0.72,0.32),Vector2(0.48,0.15)]
const NAMES: Array[String]=["暮港","断碑峡","芦湾村","霜阶堡","王都 · 灰冠神殿"]
var font: Font
signal node_selected(index: int)

func _ready() -> void:
	font=load("res://assets/fonts/grey-crown.otf")
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if font==null: return
	var rect: Rect2=Rect2(Vector2.ZERO,size)
	draw_rect(rect,Color("182c38"))
	var land:=PackedVector2Array()
	for p: Vector2 in [Vector2(0.08,0.88),Vector2(0.12,0.45),Vector2(0.32,0.10),Vector2(0.55,0.04),Vector2(0.90,0.19),Vector2(0.95,0.72),Vector2(0.77,0.92),Vector2(0.49,0.83),Vector2(0.28,0.94)]:
		land.append(p*size)
	draw_colored_polygon(land,Color("283d40"))
	draw_polyline(land,Color("748878"),2.0,true)
	for i: int in 25:
		var x: float=0.13+float(i%8)*0.10
		var y: float=0.24+float(i/8)*0.17+sin(float(i)*2.7)*0.07
		var p: Vector2=Vector2(x,y)*size
		var h: float=13.0+float(i%4)*5.0
		draw_polyline(PackedVector2Array([p+Vector2(-14,8),p+Vector2(0,-h),p+Vector2(17,8)]),Color("425b58"),2.0,true)
	var river:=PackedVector2Array()
	for p: Vector2 in [Vector2(0.8,0.12),Vector2(0.66,0.34),Vector2(0.73,0.50),Vector2(0.60,0.68),Vector2(0.48,0.75),Vector2(0.42,0.88)]: river.append(p*size)
	draw_polyline(river,Color("467d86"),6.0,true)
	for i: int in POINTS.size()-1:
		var a: Vector2=POINTS[i]*size
		var b: Vector2=POINTS[i+1]*size
		for j: int in 15:
			var from: Vector2=a.lerp(b,float(j)/15.0)
			var to: Vector2=a.lerp(b,(float(j)+0.6)/15.0)
			draw_line(from,to,Color("c6a575") if i<chapter else Color("60716b"),2.0,true)
	for i: int in POINTS.size():
		var p: Vector2=POINTS[i]*size
		var color: Color=Color("e4c38f") if i<=chapter else Color("76847c")
		draw_circle(p,18.0,Color("13222d"))
		draw_arc(p,18,0,TAU,40,color,2.0,true)
		if i==chapter: draw_arc(p,24,0,TAU,40,color,1.0,true)
		var diamond:=PackedVector2Array([p+Vector2(0,-7),p+Vector2(7,0),p+Vector2(0,7),p+Vector2(-7,0)])
		draw_colored_polygon(diamond,color)
		draw_string(font,p+Vector2(-38,44),NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,19,color)
		if i<chapter: draw_string(font,p+Vector2(-19,-29),"已定",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("8ca9a3"))
	draw_string(font,Vector2(28,40),"岚 汀 王 国",HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("d4b079"))
	draw_string(font,Vector2(size.x-180,size.y-35),"海峡彼岸 · 维萨",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("819b9d"))
	draw_string(font,Vector2(20,size.y-28),"◆ 行军节点   ··· 粮道   〜 水系",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("8ca9a3"))
	var north: Vector2=Vector2(size.x-47,57)
	draw_line(north+Vector2(0,17),north-Vector2(0,17),Color("d4b079"),2)
	draw_line(north-Vector2(15,0),north+Vector2(15,0),Color("d4b079"),1)
	draw_string(font,north+Vector2(-8,-24),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("d4b079"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i: int in POINTS.size():
			if (POINTS[i]*size).distance_to(event.position)<30 and i==chapter:
				node_selected.emit(i)
				accept_event()
