extends Control
# Temporary cockpit monitor. Only strokes, no texture dependencies.
var symbol
const C=Color("7ad9d4")
const B=Color("495777")
const G=Color("ffce90")
func _init(icon):
	symbol=icon
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(380,320)
	position=Vector2(1420,218)

func stroke(points,color=C):
	draw_polyline(PackedVector2Array(points),color,2,true)

func ring(p,r,color=C):
	draw_arc(p,r,0,TAU,64,color,2,true)

func _draw():
	var p=Vector2(190,156)
	draw_line(Vector2(4,156),Vector2(376,156),B)
	draw_line(Vector2(190,4),Vector2(190,308),B)
	for i in 36:
		var v=Vector2.from_angle(i*TAU/36)
		draw_line(p+v*143,p+v*(131 if i%3==0 else 138),B,2)
	match symbol:
		"city","cell":
			for i in 7:
				var x=96+i*28
				var h=48+i*51%110
				draw_rect(Rect2(x,224-h,21,h),C,false,2)
			draw_line(Vector2(76,225),Vector2(311,225),G,2)
		"watch","photo":
			ring(p,93,G)
			ring(p,86,G)
			ring(p+Vector2(0,-108),14,G)
			for i in 3:
				var x=146+44*i
				var y=146 if i==1 else 122
				ring(Vector2(x,y),12)
				stroke([Vector2(x-20,y+36),Vector2(x,y+16),Vector2(x+20,y+36)])
				stroke([Vector2(x,y+16),Vector2(x,194)])
			if symbol=="photo": stroke([Vector2(289,249),Vector2(238,148),Vector2(279,185)],G)
		"planet","orbit":
			ring(p,72)
			draw_arc(p,85,3.6,5.5,30,G,2)
			draw_set_transform(p,-0.38,Vector2(1,0.23))
			ring(Vector2.ZERO,137)
		"fleet","swarm":
			for i in 14:
				var v=Vector2.from_angle(i*TAU/14)
				var a=p+v*(94+18*sin(i*1.7))
				stroke([a+v.orthogonal()*9,a-v*30,a-v.orthogonal()*9],C if i%4 else G)
			ring(p,9,G)
		"ship":
			stroke([Vector2(190,45),Vector2(219,145),Vector2(274,216),Vector2(213,193),Vector2(205,218),Vector2(175,218),Vector2(167,193),Vector2(106,216),Vector2(161,145),Vector2(190,45)])
			ring(p,17,G)
		_:
			for i in 31:
				var x=40+i*10
				var h=3+68*absf(sin(i*0.72)*sin(i*PI/30))
				draw_line(Vector2(x,156-h),Vector2(x,156+h),G if i%5==0 else C,3)
