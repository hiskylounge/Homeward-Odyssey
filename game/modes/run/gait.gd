extends RefCounted
# Coordinates in the four supplied 2048px canvases. Each rigid part turns
# around its own joint. No interpolating or blending whole body pictures.
const INK := Color("223244")
const SUIT := Color("efebdc")
const SHADE := Color("b4bbc0")
const BACK := Color("a5afb8")
const TORSO := [620,525, 860,525, 860,182, 1350,182, 1350,635, 1160,635, 1250,808, 1190,919, 1174,1104, 925,1104, 846,1032, 776,1040, 824,855, 780,781, 710,730, 620,730]
const SLEEVE := [785,582, 1085,609, 966,869, 868,946, 760,902, 752,775]
const GLOVE := [1022,852, 1127,818, 1240,835, 1322,789, 1500,779, 1500,985, 1220,1000, 1070,997, 1012,941]
const THIGH := [861,1110, 1110,1110, 1270,1337, 1315,1392, 1310,1488, 1258,1515, 1175,1480, 1100,1450, 863,1217]
const SHIN := [1045,1467, 1193,1449, 1217,1580, 1186,1717, 1012,1717, 1023,1565]
const BOOT := [1018,1696, 1188,1696, 1215,1739, 1320,1776, 1320,1900, 980,1900, 986,1740]
var feet: Array[Vector2] = [Vector2.ZERO,Vector2.ZERO]
var tilts := [0.0,0.0]
var hip := Vector2.ZERO
var arm := 0.0
var lean := 0.0
var unit := 1.0

func ground(m,dx:float) -> float:
	if not m.track: return 0
	var s = m.track.parts[m.track.index(m.x+dx)]
	if m.x+dx>s.right or absf(s.height(m.x+dx)-m.y)>absf(dx)*1.1+1:
		return -tan(m.angle)*dx
	return m.y-s.height(m.x+dx)

func solve(m,phase:float,crouch:float,cadence:float):
	unit=m.course.avatar_height/151.2
	lean=clampf(.065-m.angle*.21,-.11,.22)
	var cycle:=fposmod(phase/TAU+.5,1.0)
	arm=cos(TAU*(cycle+.075))
	hip=Vector2(-2,-68+3.1*cos(2*TAU*(cycle-.08))+crouch*6)*unit
	for i in 2:
		var t:=fposmod(cycle+.5*i,1.0)
		# Stance, toe-off, recovery and forward reach. The two legs alternate.
		var stance:=clampf(48.0*unit*cadence/maxf(1,m.speed*(1+m.extra)),.065,.16)
		var u:=clampf((t-stance)/(1-stance),0,1)
		var x:=lerpf(24,-24,minf(1,t/stance))
		var lift:=0.0
		var roll:=0.0
		if t>stance:
			x=-24-15*sin(PI*minf(1,u/.47))+48*smoothstep(.29,.80,u)+5*sin(PI*clampf((u-.75)*4,0,1))
			lift=sin(PI*u)*(20+10*cos(u*PI))
			roll=sin(PI*u)*(.47+.75*cos(PI*u))
		var dx:float=x*cos(m.angle)*unit
		var a:float=-m.angle+roll
		var y:=ground(m,dx)
		# Support the full sole, including the toe on concave transitions.
		for along in [-10,-5,0,5,10,15,17]:
			var p:=Vector2(along*unit,0).rotated(a)
			y=minf(y,ground(m,dx+p.x)-p.y)
		feet[i]=Vector2(dx,y-(lift+1.8)*unit)
		tilts[i]=a

func piece(c,index:int,outline:Array,pivot:Vector2,at:Vector2,angle:float,tint:Color):
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in range(0,outline.size(),2):
		var p:=Vector2(outline[i],outline[i+1])
		uv.append(p/2048.0)
		points.append(at+((p-pivot)*(.09*unit)).rotated(angle))
	c.draw_polygon(points,PackedColorArray([tint]),uv,c.STRIDES[index])

func leg(c,i:int):
	var foot:=feet[i]
	var ankle:=foot+Vector2(0,-11*unit).rotated(tilts[i])
	var start:=hip+Vector2(0,3)*unit
	var d:=ankle-start
	var bend:=sqrt(maxf(6*unit*unit,30*30*unit*unit-d.length_squared()*.25))
	var knee:=start.lerp(ankle,.5)+d.normalized().orthogonal()*bend
	var tint:=Color.WHITE if i==0 else Color("adb9c7")
	var color:=SUIT if i==0 else BACK
	c.bar(start,knee,12*unit,INK)
	c.bar(knee,ankle,9*unit,INK)
	c.bar(start,knee,10.3*unit,color)
	c.bar(knee,ankle,7.3*unit,color)
	c.bar(knee.lerp(ankle,.28),knee.lerp(ankle,.32),8.4*unit,INK)
	c.bar(knee.lerp(ankle,.36),ankle,7.5*unit,color)
	piece(c,3,SHIN,Vector2(1117,1460),knee,(ankle-knee).angle()-1.61,tint)
	piece(c,2,THIGH,Vector2(1250,1430),knee,(knee-start).angle()-.76,tint)
	piece(c,3,BOOT,Vector2(1103,1884),foot,tilts[i],tint)

func swing_arm(c,near_side:bool):
	var side:=1 if near_side else -1
	var shoulder:=hip+Vector2(-4*side,-34).rotated(lean)*unit
	var a:=arm*side*1.08+.24
	var elbow:=shoulder+Vector2.DOWN.rotated(a)*24*unit
	var tint:=Color.WHITE if near_side else Color("a1afbd")
	c.bar(shoulder,elbow,10*unit,INK)
	c.bar(shoulder,elbow,8.6*unit,SUIT if near_side else BACK)
	piece(c,1,SLEEVE,Vector2(945,711),shoulder,a-.49,tint)
	piece(c,0,GLOVE,Vector2(1097,920),elbow,a*.88+.12,tint)

func draw(c):
	swing_arm(c,false)
	leg(c,1)
	leg(c,0)
	c.bar(hip+Vector2(-6,0)*unit,hip+Vector2(7,0)*unit,9*unit,SUIT)
	piece(c,2,TORSO,Vector2(1020,1110),hip,lean,Color.WHITE)
	swing_arm(c,true)
