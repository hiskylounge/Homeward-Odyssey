extends RefCounted

# Left edge, top altitude, width and downward thickness in world pixels.
const SOLID=Color("66bcff")
const ONE_WAY=Color("c899ff")
const LIMIT=100000
var start
var original
var handle=""

func reset():
	start=null
	original=null
	handle=""

func bounds(ui,b,rect,all):
	var a=ui.world(b.x,b.y,rect,all)
	return Rect2(a,ui.world(b.x+b.width,b.y-b.depth,rect,all)-a)

func grips(r):
	return {"left":Vector2(r.position.x,r.get_center().y),"right":Vector2(r.end.x,r.get_center().y),"bottom":Vector2(r.get_center().x,r.end.y)}

const Effects=preload("res://editor/ledge_panel.gd")

static func extent(b):
	var fx=b.get("effects",{})
	var up=fx.get("5",{}).get("v",0)
	var down=fx.get("6",{}).get("v",0)
	var reach=maxf(fx.get("7",{}).get("w",0),maxf(fx.get("0",{}).get("height",0),fx.get("1",{}).get("height",0)))
	return Vector2(b.y-b.depth-down,b.y+up+reach)

func effect_marks(ui,b,rect,all,mini,r):
	var fx=b.get("effects",{})
	var label=Effects.label(b)
	if not label: return
	var index=0
	for i in 8:
		if not fx.has(str(i)): continue
		var z=fx[str(i)]
		var ink=Color(Effects.Planet.COLORS[i])
		if not mini and i in [0,1,5,6,7]:
			var h=z.height if i<2 else z.w if i==7 else z.v if i==5 else -z.v
			var stop=ui.world(b.x+b.width,b.y+h,rect,all)
			var area=Rect2(r.position,stop-r.position).abs().intersection(rect)
			if area.has_area():
				ui.draw_rect(area,Color(ink,.1))
				if stop.y>=rect.position.y and stop.y<=rect.end.y:
					ui.draw_dashed_line(Vector2(area.position.x,stop.y),Vector2(area.end.x,stop.y),ink,2,8)
		var dot=Vector2(r.position.x+5+index*11,r.position.y)
		if rect.has_point(dot): ui.draw_circle(dot,3 if mini else 5,ink)
		index+=1
	if mini: return
	var at=r.position+Vector2(0,-7)
	if rect.has_point(at) and at.y>rect.position.y+18 and r.size.x>64:
		ui.txt(at.x,at.y,label,17,ui.W,minf(r.size.x,rect.end.x-at.x))

func paint(ui,rect,all,mini):
	for b in ui.d.get("ledges",[]):
		var r=bounds(ui,b,rect,all)
		var clip=r.intersection(rect)
		if not clip.has_area(): continue
		var color=ONE_WAY if b.one_way else SOLID
		var active=is_same(ui.selected,b) and not all
		if mini:
			effect_marks(ui,b,rect,all,true,r)
			clip.size=clip.size.max(Vector2(2,3))
			ui.draw_rect(clip.intersection(rect),color)
			continue
		ui.draw_rect(clip,Color(color,0.38 if active else 0.2))
		ui.draw_rect(clip,Color(color,0.6),false,1)
		if r.position.y>=rect.position.y:
			ui.draw_line(clip.position,Vector2(clip.end.x,clip.position.y),color,4)
		effect_marks(ui,b,rect,all,false,r)
		if active:
			ui.draw_rect(clip,Color.WHITE,false,2)
			for pos in grips(r).values():
				if rect.has_point(pos): ui.draw_rect(Rect2(pos-Vector2(6,6),Vector2(12,12)),Color.WHITE)

func properties(ui,b):
	return [["왼쪽 X",b,"x",10,0,ui.total-b.width],["상단 높이",b,"y",10,-LIMIT,LIMIT],["수평 길이",b,"width",10,1,ui.total-b.x],["두께",b,"depth",10,1,LIMIT]]

func example(ui,demo=false):
	var left=ui.section*ui.span
	var right=left+ui.span
	var s=ui.model.track.parts[ui.model.track.index(left)]
	if s.right<right or s.grade or s.change:
		ui.note="새 RUN 맵이나 한 줄로 이어진 평지 구간을 선택하세요."
		return
	for b in ui.d.get("ledges",[]):
		if b.x<right and b.x+b.width>left:
			ui.note="독립 지형이 없는 평지 구간을 선택하세요."
			return
	for rock in ui.d.items:
		if rock.x>=left and rock.x<right:
			ui.note="암석이 없는 평지 구간을 선택하세요."
			return
	ui.remember()
	if not ui.d.has("ledges"): ui.d.ledges=[]
	for i in 6:
		ui.d.ledges.append({"x":left+400+550*(i%2),"y":s.start+230*(i+1),"width":440,"depth":32,"one_way":i in [1,4]})
	if demo:
		var presets=[{"2":{"v":1.2}},{"3":{"v":1.38}},{"4":{"v":1.1}},{"5":{"v":145,"w":1.2,"style":1}},{"6":{"v":130,"w":1.1}},{"7":{"v":110,"w":130,"style":1}}]
		for i in 6:
			var b=ui.d.ledges[i-6]
			b.effects=presets[i]
			b.one_way=true
			b.effects.shield=i==5
		ui.d.ledges.append({"x":left+1640,"y":310,"width":790,"depth":48,"one_way":true,"effects":{"0":{"v":0.55,"height":520}}})
		ui.d.ledges.append({"x":left+1640,"y":960,"width":790,"depth":48,"one_way":true,"effects":{"1":{"v":215,"w":3,"calm":1,"style":1,"height":400},"shield":true}})
	ui.free_preview=true
	ui.frame_run()
	if demo:
		ui.note="기믹 예시 8개   ·   발판 선택 후 이 지형 위에서 시험   /   Ctrl+Z 배치 취소"
		return
	ui.note="예시 6개 추가  ·  구간 시험으로 시작  ·  좌우로 번갈아 점프  ·  Ctrl+Z로 배치 취소"

func sidebar(ui):
	var b=ui.selected
	ui.btn(1468,460,182,"전체 충돌","ledge_solid",not b.one_way)
	ui.btn(1660,460,183,"상단 착지","ledge_top",b.one_way)
	ui.btn(1468,526,182,"복제  Ctrl+D","ledge_copy")
	ui.btn(1660,526,183,"기믹 설정","ledge_effects",b.has("effects"))
	ui.btn(1468,586,375,"이 지형 위에서 시험","ledge_test")

func action(ui,cmd):
	var b=ui.selected
	if not b is Dictionary or not b.has("one_way"): return
	if cmd=="ledge_copy":
		ui.remember()
		var copy=b.duplicate(true)
		copy.erase("full_width")
		copy.y=clampf(b.y+b.depth+40,-LIMIT,LIMIT)
		if copy.y==b.y: copy.y-=minf(b.depth+40,LIMIT)
		ui.d.ledges.append(copy)
		ui.selected=copy
		focus(ui,copy)
	elif b.one_way!=(cmd=="ledge_top"):
		ui.remember()
		b.one_way=cmd=="ledge_top"
	ui.list_objects()
	ui.queue_redraw()

func focus(ui,b):
	ui.section=clampi(floori(b.x/ui.span),0,ceili(ui.d.duration/5.0)-1)
	if ui.section!=ui.view_section or b.y>ui.view_top or b.y-b.depth<ui.view_bottom: ui.frame_run()

func press(ui,e):
	var rect=ui.main_rect()
	var pos=e.position
	var b=ui.selected
	reset()
	if b is Dictionary and b.has("one_way") and e.button_index==MOUSE_BUTTON_LEFT:
		var points=grips(bounds(ui,b,rect,false))
		for key in points:
			if points[key].distance_to(pos)<=10:
				handle=key
				break
	if handle=="":
		b=null
		var blocks=ui.d.get("ledges",[])
		for i in range(blocks.size()-1,-1,-1):
			if bounds(ui,blocks[i],rect,false).grow(3).has_point(pos):
				b=blocks[i]
				break
	if b==null and (ui.tools[ui.tool]!="독립 지형" or e.button_index!=MOUSE_BUTTON_LEFT): return false
	ui.selected=b
	if e.button_index==MOUSE_BUTTON_RIGHT:
		ui.remove_item()
	else:
		start=ui.point(pos).round()
		if b==null:
			ui.remember()
			if not ui.d.has("ledges"): ui.d.ledges=[]
			b={"x":clampf(start.x,0,ui.total-500),"y":clampf(start.y,-LIMIT,LIMIT),"width":500,"depth":120,"one_way":false}
			ui.d.ledges.append(b)
			ui.selected=b
			handle="create"
		else:
			original=b.duplicate()
			if handle=="": handle="move"
	ui.list_objects()
	ui.queue_redraw()
	return true

func motion(ui,pos):
	var rect=ui.main_rect()
	var p=ui.point(pos.clamp(rect.position,rect.end)).round()
	var delta=p-start
	var b=ui.selected
	if handle=="create" and absf(delta.x)<5 and absf(delta.y)<5: return
	if original!=null and not original.has("changed"):
		if delta==Vector2.ZERO: return
		ui.remember()
		original.changed=true
	if handle in ["left","right"] or (handle=="move" and delta.x!=0): b.erase("full_width")
	match handle:
		"create":
			b.x=clampf(minf(start.x,p.x),0,ui.total-1)
			b.y=clampf(maxf(start.y,p.y),-LIMIT,LIMIT)
			b.width=clampf(absf(delta.x) if absf(delta.x)>=5 else 500,1,ui.total-b.x)
			b.depth=clampf(absf(delta.y) if absf(delta.y)>=5 else 120,1,LIMIT)
		"move":
			b.x=clampf(original.x+delta.x,0,ui.total-b.width)
			b.y=clampf(original.y+delta.y,-LIMIT,LIMIT)
		"left":
			b.x=clampf(original.x+delta.x,0,original.x+original.width-1)
			b.width=original.x+original.width-b.x
		"right": b.width=clampf(original.width+delta.x,1,ui.total-b.x)
		"bottom": b.depth=clampf(original.depth-delta.y,1,LIMIT)
	ui.list_objects()
	ui.queue_redraw()
