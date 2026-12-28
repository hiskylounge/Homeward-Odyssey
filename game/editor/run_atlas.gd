extends RefCounted

const AREA=Rect2(108,155,1752,780)
var active=false
var zoom=1.0
var offset=Vector2.ZERO
var scale_uv=Vector2.ONE
var ratio=1.0
var anchor
var initial
var cursor=Vector2.ZERO

func open(ui):
	active=true
	anchor=null
	zoom=1
	scale_uv=Vector2.ONE
	ratio=(ui.total/AREA.size.x)/((ui.high-ui.low)/AREA.size.y)
	offset=Vector2.ZERO
	cursor=ui.get_local_mouse_position()
	ui.drag=false
	ui.queue_redraw()

func project(uv):
	return AREA.position+AREA.size*(uv-offset)*scale_uv

func coordinates(pos):
	return offset+(pos-AREA.position)/AREA.size/scale_uv

func set_zoom(pos,value):
	var uv=coordinates(pos)
	# Uncompress the longer axis first, then zoom at equal pixels per unit.
	zoom=clampf(value,1,128)
	scale_uv=Vector2(maxf(1,zoom*minf(1,ratio)),maxf(1,zoom/maxf(1,ratio)))
	offset=(uv-(pos-AREA.position)/AREA.size/scale_uv).clamp(Vector2.ZERO,Vector2.ONE-Vector2.ONE/scale_uv)

func navigate(ui,pos):
	var uv=coordinates(pos).clamp(Vector2.ZERO,Vector2.ONE)
	ui.section=clampi(floori(uv.x*ui.total/ui.span),0,ceili(ui.d.duration/5.0)-1)
	var middle=lerpf(ui.high,ui.low,uv.y)
	var radius=clampf((ui.view_top-ui.view_bottom)/2,150,900)
	ui.view_top=middle+radius
	ui.view_bottom=middle-radius
	ui.view_section=ui.section
	active=false

func draw(ui):
	ui.txt(48,70,"RUN    /    전체 지도",34,ui.A)
	ui.txt(460,68,"%d초    ·    %d px    ·    독립 지형 %d개    ·    ×%.1f"%[ui.d.duration,ui.total,ui.d.get("ledges",[]).size(),zoom],24,ui.W)
	ui.btn(1270,31,86,"−","out")
	ui.btn(1366,31,86,"+","in")
	ui.btn(1462,31,142,"맞춤","fit")
	ui.btn(1614,31,246,"편집 복귀   Esc","close")
	ui.paint(AREA,true)
	var a=ui.world(ui.section*ui.span,ui.view_top,AREA,true)
	var b=ui.world((ui.section+1)*ui.span,ui.view_bottom,AREA,true)
	var visible=Rect2(a,b-a).intersection(AREA)
	if visible.has_area(): ui.draw_rect(visible,ui.A,false,3)
	if AREA.has_point(cursor):
		var uv=coordinates(cursor)
		ui.draw_dashed_line(Vector2(cursor.x,AREA.position.y),Vector2(cursor.x,AREA.end.y),ui.S,1,8)
		ui.draw_dashed_line(Vector2(AREA.position.x,cursor.y),Vector2(AREA.end.x,cursor.y),ui.S,1,8)
		for block in ui.d.get("ledges",[]):
			if ui.ledges.bounds(ui,block,AREA,true).grow(5).has_point(cursor):
				var info=ui.fx_panel.label(block)
				if block.get("underpass",false):
					var side=ui.ledges.Field.side_exit(ui.model.track,block,ui.d.ledges)
					var up=not side or block.get("effects",{}).get("up_exit",false)
					info+="    /    "+("옆 + 위" if up else "옆길") if side else "    /    위 합류"
					if up: info+="  %d px"%roundi(block.x+block.width-ui.ledges.Field.exit_x(block))
				var fx=block.get("effects",{})
				if fx.has("move"): info+="   이동 (%+d, %+d)"%[fx.move.dx,fx.move.dy]
				if fx.has("blink"): info+="   표시 %s초 · 숨김 %s초"%[fx.blink.show,fx.blink.hide]
				ui.txt(786,988,info,21,ui.W,1070)
				break
		ui.txt(108,988,"구간 %02d    ·    X %d    ·    높이 %+d px"%[1+floori(uv.x*ui.total/ui.span),uv.x*ui.total,lerpf(ui.high,ui.low,uv.y)],23,ui.A)
	ui.txt(108,1040,"클릭  해당 높이로 이동     /     휠  확대·축소     /     드래그  지도 이동     /     민트 테두리  현재 편집 범위",23,ui.S)

func grid(ui):
	for i in ceili(ui.d.duration/5.0):
		var x=project(Vector2(i*ui.span/ui.total,0)).x
		if x<AREA.position.x and x+AREA.size.x*scale_uv.x*ui.span/ui.total>AREA.position.x:
			ui.txt(AREA.position.x+4,137,"%02d"%[i+1],22,ui.S)
		if x<AREA.position.x or x>=AREA.end.x: continue
		ui.draw_line(Vector2(x,AREA.position.y),Vector2(x,AREA.end.y),ui.EDGE,1)
		ui.txt(x+4,137,"%02d"%[i+1],22,ui.S)
	for i in 9:
		var y=AREA.position.y+i*AREA.size.y/8
		ui.draw_line(Vector2(AREA.position.x,y),Vector2(AREA.end.x,y),ui.EDGE,1)
		ui.txt(9,y+6,"%+d"%roundi(lerpf(ui.high,ui.low,offset.y+i/8.0/scale_uv.y)),18,ui.S)

func handle(ui,e):
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,KEY_M]:
		active=false
	elif e is InputEventMouseMotion:
		cursor=e.position
		if anchor!=null:
			offset=(initial-(cursor-anchor)/AREA.size/scale_uv).clamp(Vector2.ZERO,Vector2.ONE-Vector2.ONE/scale_uv)
	elif e is InputEventMouseButton:
		cursor=e.position
		if not e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT and anchor!=null:
				if cursor.distance_to(anchor)<5 and AREA.has_point(cursor): navigate(ui,cursor)
				anchor=null
		elif AREA.has_point(cursor):
			if e.button_index==MOUSE_BUTTON_LEFT:
				anchor=cursor
				initial=offset
			elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				set_zoom(cursor,zoom*(1.4 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.4))
		elif e.button_index==MOUSE_BUTTON_LEFT:
			for b in ui.buttons:
				if not b[0].has_point(cursor): continue
				match b[1]:
					"fit": set_zoom(cursor,1)
					"in": set_zoom(AREA.get_center(),zoom*1.5)
					"out": set_zoom(AREA.get_center(),zoom/1.5)
					"close": active=false
	ui.queue_redraw()
