extends Node2D
# Temporary articulated art. Local origin is the foot anchor.
const INK := Color("112139")
const CERAMIC := Color("f4f1dc")
const MINT := Color("57ffe9")
const SHADE := Color("92b3bf")
var phase := 0.0
var airborne := 0
var vertical := 0.0
var crouch := 0.0
var active := false
var inspect := false
var body_size := Vector2.ZERO
var gap := 0.0

func pose(sim, debug:bool):
	position = Vector2(576,972-(sim.y-sim.camera.base)/sim.zoom_out)
	scale = Vector2.ONE/sim.zoom_out
	phase = sim.clock.elapsed/1e6 * (15.0 if sim.is_fast else 12.0)*TAU/8
	active = sim.clock.elapsed >= 0
	airborne = (3 if sim.auto else maxi(1,sim.jumps)) if sim.air else 0
	rotation = 0 if debug else (-.18 if sim.auto else (0.0 if sim.air else -clampf(sim.angle*.4,-PI/12,PI/12)))
	vertical = sim.vy
	crouch = clampf(1.0-(sim.clock.elapsed-sim.landed_us)/80000.0,0,1) if sim.landed_us >= 0 else 0.0
	inspect = debug
	body_size = sim.course.capsule_size
	gap = sim.course.foot_gap
	queue_redraw()

func bar(a:Vector2,b:Vector2,r:float,c:Color):
	draw_line(a,b,c,r*2,true)
	draw_circle(a,r,c,true,-1,true)
	draw_circle(b,r,c,true,-1,true)

func limb(a:Vector2,b:Vector2,c:Vector2,ink:Color,leg:bool):
	var r := 9 if leg else 7
	bar(a,b,r+3,INK)
	bar(b,c,r+3,INK)
	bar(a,a.lerp(b,.65),r,ink)
	bar(b.lerp(c,.22),c,r,ink)
	if leg:
		bar(c+Vector2(-3,2),c+Vector2(10,2),7,INK)
		bar(c,c+Vector2(8,0),4,ink)
	else:
		draw_circle(c,6,MINT if ink==CERAMIC else SHADE)

func _draw():
	var swing := sin(phase) if active else .18
	var lift := cos(phase) if active else 0.0
	if airborne:
		swing = .82 if airborne==1 else -.86
		lift = 0.0
	var bob := (absf(lift)*4 if active else 1.6*sin(phase*.27))+crouch*9
	var hip := Vector2(-3,-62+bob)
	var shoulder := hip+Vector2(8 if active else 2,-34)
	for side in [-1,1]:
		var ink := SHADE if side<0 else CERAMIC
		var s:float = swing*side
		var knee := hip+Vector2(9+16*s,25)
		var ankle := Vector2(32*s-5,-10-maxf(0,lift*side)*23)
		if airborne:
			knee.y -= (12 if s>0 else 4) if vertical>0 else 2
			ankle.y -= 17 if vertical>0 else 6
			ankle.x -= 8
		limb(hip,knee,ankle,ink,true)
	for side in [-1,1]:
		var s:float = swing*side
		if side==1:
			bar(shoulder+Vector2(-22,0),hip+Vector2(-17,-4),14,INK)
			bar(shoulder+Vector2(-24,1),hip+Vector2(-19,-5),9,SHADE)
			draw_circle(shoulder+Vector2(-24,2),5,MINT)
			bar(shoulder,hip,21,INK)
			bar(shoulder,hip+Vector2(0,-8),17,CERAMIC)
			bar(hip+Vector2(-14,0),hip+Vector2(13,0),5,INK)
		var elbow := shoulder+Vector2(-7-19*s,16-5*absf(s))
		var hand := elbow+Vector2(14-13*s,2+17*s)
		if airborne==3:
			hand=shoulder+Vector2(-39,15+side*6)
		elif airborne==2:
			hand.y -= 19
		limb(shoulder,elbow,hand,CERAMIC if side==1 else SHADE,false)
	var head := shoulder+Vector2(5,-31)
	var right := Vector2.RIGHT
	bar(head-6*right,head+5*right,24,INK)
	bar(head-6*right,head+5*right,21,CERAMIC)
	bar(head+3*right,head+17*right,15,INK)
	bar(head+Vector2(5,-4),head+Vector2(18,-4),8,Color("167895"))
	bar(head+Vector2(5,-8),head+Vector2(16,-8),2.5,MINT)
	draw_circle(head-19*right,8,INK)
	draw_circle(head-19*right,5,MINT)
	if inspect:
		var r := body_size.x*.5
		var a := Vector2(0,-gap-r)
		var b := Vector2(0,-gap-body_size.y+r)
		bar(a,b,r,Color("5cfff553"))
		for side in [-1,1]:
			draw_line(a+right*r*side,b+right*r*side,MINT,2)
		draw_arc(a,r,0,PI,32,MINT,2,true)
		draw_arc(b,r,PI,TAU,32,MINT,2,true)
		draw_circle(Vector2.ZERO,5,Color.YELLOW)
