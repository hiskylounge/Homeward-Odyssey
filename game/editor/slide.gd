extends "res://modes/run/astronaut.gd"
var slide=false
func pose(sim,debug:bool):
	super.pose(sim,debug)
	slide=sim.sliding and not sim.air and absf(sim.vx)>1
	if slide: rotation=-sim.angle

func _draw():
	if not slide:
		super._draw()
		return
	var hip=Vector2(-8,-26)
	var shoulder=Vector2(-22,-53)
	limb(shoulder,Vector2(3,-38),Vector2(23,-53),SHADE,false)
	limb(hip,Vector2(11,-37),Vector2(25,-9),SHADE,true)
	bar(shoulder+Vector2(-17,3),hip+Vector2(-19,-3),13,INK)
	bar(shoulder+Vector2(-17,3),hip+Vector2(-19,-3),10,SHADE)
	bar(shoulder,hip,20,INK)
	bar(shoulder,hip,16,CERAMIC)
	bar(hip+Vector2(-15,1),hip+Vector2(14,-10),4,INK)
	limb(hip,Vector2(22,-22),Vector2(53,-9),CERAMIC,true)
	limb(shoulder,Vector2(-35,-28),Vector2(-47,-10),CERAMIC,false)
	var h=shoulder+Vector2(4,-31)
	bar(h-Vector2(6,0),h+Vector2(5,0),24,INK)
	bar(h-Vector2(6,0),h+Vector2(5,0),21,CERAMIC)
	bar(h+Vector2(4,0),h+Vector2(17,0),15,INK)
	bar(h+Vector2(6,-4),h+Vector2(18,-4),8,Color("167895"))
	bar(h+Vector2(5,-8),h+Vector2(16,-8),2.5,MINT)
	draw_circle(h-Vector2(19,0),8,INK)
	draw_circle(h-Vector2(19,0),5,MINT)
