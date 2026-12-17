extends Node2D
const LIGHT := Color("ebf4ff")
const MINT := Color("5ce9d8")
const ORANGE := Color("ffad76")
var sim
var section:int
var font:Font

static func sections(m) -> int:
	return ceili(extent(m)/(m.speed*5))

static func extent(m) -> float:
	return maxf(maxf(m.speed*m.track.seconds,m.track.parts.back().left),m.x+100)

static func paint(c:Node2D,m,idx:int,face:Font):
	var whole := idx<0
	var span:float = m.speed*5
	var left := 0.0 if whole else maxf(0,idx*span-300)
	var right:float = extent(m) if whole else (idx+1)*span+300
	var sx := 1710.0/(right-left)
	var top := -INF
	var low := INF
	for s in m.track.parts:
		if s.right<left or s.left>right: continue
		top=maxf(top,maxf(s.start,s.end))
		low=minf(low,minf(s.start,s.end))
	if m.obstacles:
		for o in m.obstacles.items:
			if o.right>=left and o.left<=right: top=maxf(top,o.top)
	var sy := 446.0/maxf(760,top-low)
	var baseline := 505+(top+low)*.5*sy
	c.draw_rect(Rect2(0,0,1920,1080),Color("0c162b"))
	c.draw_string(face,Vector2(100,95),m.clock.stage_id+"     /     "+("전체 지형" if whole else "SEC %02d" % (idx+1)),HORIZONTAL_ALIGNMENT_LEFT,-1,42,LIGHT)
	c.draw_string(face,Vector2(110,181),"x  %.0f — %.0f px      ·      높이  %+.0f ~ %+.0f px      ·      기본 속도 5초 거리 기준" % [left,right,low,top],HORIZONTAL_ALIGNMENT_LEFT,-1,25,MINT)
	c.draw_rect(Rect2(105,225,1710,602),Color("162644"))
	for j in sections(m):
		var x := 105+(j*span-left)*sx
		if x<105 or x>1780: continue
		c.draw_line(Vector2(x,225),Vector2(x,775),Color("3c506a"),1)
		c.draw_string(face,Vector2(x+5,811),"%02d" % (j+1),HORIZONTAL_ALIGNMENT_LEFT,-1,20,LIGHT)
	for s in m.track.parts:
		var a := maxf(left,s.left)
		var b := minf(right,s.right)
		if b<=a: continue
		var pts := PackedVector2Array()
		var n := maxi(1,ceili((b-a)/14))
		for j in n+1:
			var x := lerpf(a,b,float(j)/n)
			pts.append(Vector2(105+(x-left)*sx,baseline-s.height(x)*sy))
		c.draw_polyline(pts,MINT,4,true)
		if not whole and pts[-1].x-pts[0].x>60:
			c.draw_string(face,pts[0]+Vector2(4,40),"T%02d" % (s.id+1),HORIZONTAL_ALIGNMENT_LEFT,-1,20,LIGHT)
		if s.right<=right and (s.gap>0 or s.rise!=0):
			var edge := pts[-1]
			c.draw_line(edge,Vector2(edge.x,775),ORANGE,2)
			var info := "G%.0f" % s.gap if s.gap else "%+.0f" % s.rise
			c.draw_string(face,edge-Vector2(20,20+maxf(0,s.rise)*sy),info,HORIZONTAL_ALIGNMENT_LEFT,-1,19,ORANGE)
	if m.obstacles:
		var last_group:=""
		for o in m.obstacles.items:
			if o.x<left or o.x>right: continue
			var pts:=PackedVector2Array()
			for p in o.points: pts.append(Vector2(105+(o.x-left+p.x)*sx,baseline-(o.y+p.y)*sy))
			c.draw_colored_polygon(pts,ORANGE if not o.id in m.obstacles.contact.get("ids",[]) else Color("ff4160"))
			var px:float=105+(o.x-left)*sx
			var py:float=baseline-o.top*sy
			if not whole:
				c.draw_string(face,Vector2(px-16,py-10),o.id,HORIZONTAL_ALIGNMENT_LEFT,-1,16,LIGHT)
				if last_group!=o.group:
					c.draw_string(face,Vector2(px-24,py-41),o.group+"  "+o.type+"  "+str({"single":"단독","choice":"선택","pair":"개별","chain":"연속"}[o.kind]),HORIZONTAL_ALIGNMENT_LEFT,-1,18,ORANGE)
			elif last_group!=o.group:
				c.draw_string(face,Vector2(px-16,py-16),o.group,HORIZONTAL_ALIGNMENT_LEFT,-1,17,LIGHT)
			last_group=o.group
	if m.archive: m.archive.overlay(c,m,left,right,sx,sy,baseline,face)
	if m.x>=left and m.x<=right:
		var px:float = 105+(m.x-left)*sx
		c.draw_line(Vector2(px,225),Vector2(px,775),LIGHT,2)
		c.draw_circle(Vector2(px,baseline-m.y*sy),8,LIGHT)
	if not m.archive: c.draw_string(face,Vector2(105,895),"흰색  현재 위치      주황  높이 차 / G 절벽 폭 (px)      T 지형 번호      축별 축척 상이" if not m.obstacles else "G  배치 그룹      O  장애물 번호      주황  암석      빨강  충돌      F10  지도와 배치 JSON 저장",HORIZONTAL_ALIGNMENT_LEFT,-1,25,LIGHT)
	c.draw_string(face,Vector2(105,989),"← →   구간 이동       F10   PNG 저장       F8 / Esc   돌아가기",HORIZONTAL_ALIGNMENT_LEFT,-1,29,MINT)

func _draw():
	paint(self,sim,section,font)

static func save(lab,m,idx:int) -> bool:
	var vp := SubViewport.new()
	var ratio := 4 if idx<0 else 2
	vp.size=Vector2i(1920,1080)*ratio
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	var canvas = new()
	canvas.sim=m
	canvas.font=lab.board.font
	canvas.section=idx
	canvas.scale=Vector2.ONE*ratio
	vp.add_child(canvas)
	lab.add_child(vp)
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.queue_free()
	if not image or DirAccess.make_dir_recursive_absolute("user://RUN")!=OK: return false
	var title:String = m.clock.stage_id+("_overview" if idx<0 else "_sec_%02d" % (idx+1))
	if m.archive and m.archive.mode: title+="_heat"
	return image.save_png("user://RUN/"+title+".png")==OK
