extends RefCounted
const Run=preload("res://editor/grade_run.gd")
const FIELDS=[
	["오르막 10° 배율","up10",.3,1.5,.05],["내리막 10° 배율","down10",.5,2,.05],
	["오르막 20° 이상","up20",.3,1.5,.05],["내리막 20° 이상","down20",.5,2,.05],
	["최소 경사각 (°)","angle",0,45,1],["최소 수평 길이 (px)","length",0,100000,50],
	["최소 낙차 (px)","drop",0,100000,25],["평지 가속 유지 (초)","hold",0,5,.1]]
var active=false
var draft={}
const SLIDE=Color("54edc9")
const RUN_ONLY=Color("79adff")

func count_enabled(hills):
	var n=0
	for h in hills:
		if h.dir==1 and h.eligible: n+=1
	return n

func summary(ui):
	if ui.descents.is_empty(): return "오른쪽으로 내려가는 지형이 없습니다"
	return "슬라이딩 가능 %d / 내리막 %d곳"%[count_enabled(ui.descents),ui.descents.size()]

func sidebar(ui):
	var g=ui.d.get("grade",Run.DEFAULT)
	ui.txt(1468,291,"경사 설정    /    "+("맵 지정값" if ui.d.has("grade") else "기본값"),23,ui.A)
	ui.txt(1468,330,"오르막  10° ×%s    20° ×%s"%[g.up10,g.up20],21,ui.W)
	ui.txt(1468,366,"내리막  10° ×%s    20° ×%s"%[g.down10,g.down20],21,ui.W)
	ui.txt(1468,406,"%s°   ·   길이 %s   ·   낙차 %s"%[g.angle,g.length,g.drop],20,ui.O)
	ui.txt(1468,441,"평지 가속 유지   %s초"%g.hold,21,ui.S)
	ui.txt(1468,487,"민트  슬라이딩 가능  %d곳"%count_enabled(ui.descents),22,SLIDE)
	ui.txt(1468,524,"파랑  달리기만  %d곳"%(ui.descents.size()-count_enabled(ui.descents)),22,RUN_ONLY)

func overlay(ui,rect,all,mini):
	var lo=0 if all else ui.section*ui.span
	var hi=ui.total if all else lo+ui.span
	var field=ui.model.track
	for h in ui.descents:
		if h.b<=lo: continue
		if h.a>=hi: break
		var a=maxf(lo,h.a)
		var b=minf(hi,h.b)
		var ink=SLIDE if h.eligible else RUN_ONLY
		var pts=[]
		for i in range(field.index(a),field.index(b)+1):
			var part=field.parts[i]
			var left=maxf(a,part.left)
			var right=minf(b,part.right)
			if left>=right: continue
			for j in 25:
				var x=lerpf(left,right,j/24.0)
				pts.append(Vector2(x,part.height(x)))
		ui.lines(pts,ink,rect,5 if mini else 7)

var sample=false
var all_flat=false
var remove_all=false
var removing=false
var available=[]
var generated=[]
var feedback=""

func legacy_pattern(scale):
	var rows=[]
	for hill in [[300,22],[1040,26]]:
		var half=hill[0]*scale*.5
		var a=hill[1]
		for grades in [[0,a],[a,0],[0,-a],[-a,0]]:
			rows.append([half,grades[0],grades[1],0,0])
		if hill[0]==300: rows.append([100*scale,0,0,0,0])
	return rows

func flat(row):
	return row[1]==0 and row[2]==0

# JSON reloads integer angles as floats. Compare values, not array types.
func matches_pattern(rows,i,hills):
	for j in hills.size():
		var row=rows[i+j]
		if row.size()!=5: return false
		for k in 5:
			if absf(float(row[k])-float(hills[j][k]))>.0000001: return false
	return true

var plans={}
var count=1

# The four equal pieces interpolate dy/dx through 0, b, a, b, 0.
# Their integral is width * (2*b + a) / 4.
var spacing=60

func shape(ui,g,n,gap=60):
	var width=float(g.length)
	var room=ui.span*2780.0/3000.0
	var limit=floori((room+gap)/(2*maxf(width,240)+gap))
	var cap=floori((room-gap*(n-1))/(2*n))
	if width<240: return {"error":"수평 길이를 240px 이상으로 설정하세요. 곡선 한 조각에 최소 60px이 필요합니다."}
	if n>limit: return {"error":"현재 최대 %d개   ·   %d개를 만들려면 수평 길이를 %dpx 이하로 줄이세요."%[limit,n,cap] if cap>=240 else "구간 공간 부족   ·   현재 길이로 최대 %d개까지 가능합니다."%limit}
	var a=tan(deg_to_rad(g.angle))
	var b=(4.0*g.drop/width-a)*.5
	if b<=0 or b>1.0000001:
		return {"error":"이 경사각과 길이에서 낙차를 %d ~ %dpx로 설정하세요.   ·   최대 경사 45°"%[floori(width*a/4)+1,floori(width*(2+a)/4)]}
	var offset=120*ui.span/3000.0+(room-2*width*n-gap*(n-1))*.5
	var rows=[]
	var side=rad_to_deg(atan(b))
	var angles=[0,side,g.angle,side,0,-side,-g.angle,-side,0]
	for j in n:
		if j and gap: rows.append([gap,0,0,0,0])
		for k in 8: rows.append([width*.25,angles[k],angles[k+1],0,0])
	return {"error":"","rows":rows,"offset":offset,"size":2*width*n+gap*(n-1),"count":n,"limit":limit,"peak":maxf(side,g.angle)}

var individual=false
var hills=[]
var focus=0
const COLUMNS=["start","angle","length","drop"]
const HEADERS=["시작 위치 (px)","중앙 경사각 (°)","수평 길이 (px)","낙차 (px)"]

const EPS=.00001

func hill_end(h):
	return h.start+2*h.length

func linked(items,i):
	return i>0 and absf(items[i].start-hill_end(items[i-1]))<EPS

func change_hill(i,key,value):
	# Preserve the rest of this chain without moving unrelated hills.
	var last=i
	while last+1<hills.size() and linked(hills,last+1): last+=1
	hills[i][key]=value
	if key!="start": hills[i].erase("legacy")
	for j in range(i+1,last+1): hills[j].start=hill_end(hills[j-1])

func layout_plan(ui,items):
	var rows=[]
	var first=items[0].start
	var cursor=first
	var scale=ui.span/3000.0
	for i in items.size():
		var h=items[i]
		var p=shape(ui,h,1)
		var prefix="%d번 언덕   ·   "%(i+1)
		if p.error: return {"error":prefix+p.error}
		var gap=h.start-cursor
		if i and not linked(items,i):
			if gap<60-EPS:
				return {"error":prefix+"앞 언덕에 연결하려면 %s px, 평지를 두려면 %s px 이상으로 설정하세요."%[snappedf(cursor,.001),snappedf(cursor+60,.001)]}
			rows.append([gap,0,0,0,0])
		cursor=h.start+2*h.length
		if h.start<120*scale-.00001 or cursor>ui.span-100*scale+.00001:
			return {"error":prefix+"시작 위치를 %s ~ %s px로 조정하세요."%[120*scale,snappedf(ui.span-100*scale-2*h.length,.001)]}
		if h.get("legacy",false):
			for pair in [[0,h.angle],[h.angle,0],[0,-h.angle],[-h.angle,0]]:
				rows.append([h.length*.5,pair[0],pair[1],0,0])
		else:
			rows.append_array(p.rows)
	return {"error":"","rows":rows,"offset":first,"size":cursor-first,"count":items.size(),"items":items}

func uniform_items(ui,g,n,gap=60):
	var p=shape(ui,g,n,gap)
	var result=[]
	for i in n:
		result.append({"start":p.offset+i*(2*g.length+gap),"angle":g.angle,"length":g.length,"drop":g.drop})
	return result

func edit_hills(ui):
	var old=plans.get(ui.section)
	if old and old.count==count:
		hills=old.items.duplicate(true)
	elif not shape(ui,draft,count,spacing).error:
		hills=uniform_items(ui,draft,count,spacing)
	else:
		# Give each row a valid starting shape even if the shared template cannot fit.
		var gap=0 if count*480+60*(count-1)>ui.span*2780/3000.0 else spacing
		var width=floorf((ui.span*2780/3000.0-gap*(count-1))/(2*count))
		hills=uniform_items(ui,{"length":width,"drop":width*.25,"angle":14},count,gap)
	individual=true
	focus=0
	sample=true
	all_flat=false
	remove_all=false
	removing=false

func draw_individual(ui):
	ui.txt(220,135,"RUN    /    %02d구간 언덕별 편집"%(ui.section+1),36,ui.A)
	ui.txt(220,182,"구간 왼쪽이 0px입니다. 시작 위치는 오르막 시작점이며 전체 폭은 수평 길이의 두 배입니다.",23,ui.W)
	var p=layout_plan(ui,hills)
	var left=230.0
	var width=1450.0/ui.span
	var base=325.0
	ui.draw_line(Vector2(left,base),Vector2(left+1450,base),ui.EDGE,2)
	var high=1.0
	for h in hills: high=maxf(high,h.drop)
	if not p.error:
		var track=Run.Track.new({"id":"preview","seconds":5,"strips":p.rows})
		for i in hills.size():
			var h=hills[i]
			var ink=ui.A if i==focus else RUN_ONLY
			var points=PackedVector2Array()
			for j in 81:
				var x=h.start+h.length*j/40.0
				var u=x-p.offset
				points.append(Vector2(left+x*width,base-track.parts[track.index(u)].height(u)*90/high))
			ui.draw_polyline(points,ink,4,true)
			ui.txt(left+(h.start+h.length)*width-8,base-h.drop*90/high-9,str(i+1),22,ink)
	else:
		ui.txt(225,274,p.error,23,ui.O)
	ui.txt(225,370,"번호",23,ui.S)
	for j in 4: ui.txt(343+j*239,370,HEADERS[j],22,ui.S)
	ui.txt(1320,370,"끝 위치",22,ui.S)
	for i in hills.size():
		var h=hills[i]
		var y=383+i*54
		ui.txt(238,y+35,"%02d"%(i+1),24,ui.A if focus==i else ui.W)
		for j in 4:
			ui.btn(318+j*239,y,216,str(snappedf(h[COLUMNS[j]],.001)),"cell%d"%[i*4+j],focus==i)
		ui.txt(1310,y+35,str(snappedf(h.start+2*h.length,.001)),22,ui.S)
		if i:
			var on=linked(hills,i)
			ui.btn(1460,y,220,"연결됨 · 분리" if on else "앞 언덕에 연결","join"+str(i),on)
	ui.txt(225,899,"연결하면 평지 없이 이어집니다. 분리하면 60px 간격이 생깁니다. 시작 위치로 간격을 조절하세요.",22,ui.S)
	if hills.size()>1: ui.btn(810,920,300,"모두 연결","join_all")
	ui.btn(225,920,260,"뒤로 / 변경 취소","cancel")
	ui.btn(1300,920,380,"입력값 확인" if p.error else "현재 구간에 적용","apply",not p.error)

func next_plan(ui):
	return layout_plan(ui,hills) if individual else shape(ui,draft,count,spacing)

func old_plan(ui,section):
	var saved=ui.d.get("hill_plans",{}).get(str(section))
	if saved:
		if saved.has("items"): return layout_plan(ui,saved.items)
		var p=shape(ui,saved,int(saved.count),saved.get("gap",60))
		if not p.error: p.items=uniform_items(ui,saved,int(saved.count),saved.get("gap",60))
		return p
	var scale=ui.span/3000.0
	var items=[]
	for v in [[120,300,22],[820,1040,26]]:
		items.append({"start":v[0]*scale,"length":v[1]*scale,"angle":v[2],"drop":v[1]*scale*tan(deg_to_rad(v[2]))*.5,"legacy":true})
	return layout_plan(ui,items)

func inspect_sections(ui):
	available.clear()
	generated.clear()
	plans.clear()
	var scale=ui.span/3000.0
	var track=Run.Track.new(ui.d)
	var rows=ui.d.strips
	for section in int(ui.d.duration/5):
		var base=section*ui.span
		var i=track.index(base+120*scale)
		var part=track.parts[i]
		if flat(rows[i]) and base+120*scale-part.left>=60 and part.right-(base+2900*scale)>=60:
			available.append(section)
			continue
		var p=old_plan(ui,section)
		if p.error!="": continue
		i=track.index(base+p.offset+.001)
		var end=i+p.rows.size()
		if absf(track.parts[i].left-base-p.offset)>.00001 or i==0 or end>=rows.size(): continue
		var before=rows[i-1]
		if track.parts[i-1].left>base+120*scale-60 or track.parts[end].right<base+2900*scale+60: continue
		if flat(before) and before[3]==0 and before[4]==0 and flat(rows[end]) and matches_pattern(rows,i,p.rows):
			generated.append(section)
			plans[section]=p

func target_sections(ui):
	if remove_all: return generated.duplicate()
	if all_flat: return available.duplicate()
	return [ui.section]

func sample_rows(ui):
	var rows=ui.d.strips.duplicate(true)
	var track=Run.Track.new(ui.d)
	var targets=target_sections(ui)
	targets.reverse()
	var next=next_plan(ui)
	for section in targets:
		var base=section*ui.span
		var i=track.index(base+120*ui.span/3000.0)
		if plans.has(section):
			var old=plans[section]
			i=track.index(base+old.offset+.001)-1
			if individual:
				# Retain the exact stored strips for untouched hills, including JSON precision.
				var dest=0
				for j in hills.size():
					var h=hills[j]
					if j and not linked(hills,j): dest+=1
					var pieces=4 if h.get("legacy",false) else 8
					if j<old.items.size() and h==old.items[j]:
						var source=track.index(base+h.start+.001)
						for k in pieces: next.rows[dest+k]=rows[source+k]
					dest+=pieces
			var after=i+1+old.rows.size()
			rows[after][0]+=old.size+rows[i][0]
			rows=rows.slice(0,i)+rows.slice(after)
		if not removing:
			var offset=base+next.offset-track.parts[i].left
			rows[i][0]-=next.size+offset
			rows=rows.slice(0,i)+[[offset,0,0,0,0]]+next.rows.duplicate(true)+rows.slice(i)
	return rows

func clear_old_rules(ui,options,section):
	var old=plans[section]
	var lo=section*ui.span+old.offset
	if individual:
		# A manual slide rule follows the same point on the same hill.
		for rule in options.rules:
			for i in mini(old.items.size(),hills.size()):
				var prior=old.items[i]
				var fraction=(rule.x-section*ui.span-prior.start)/(2*prior.length)
				if fraction>=0 and fraction<1:
					rule.x=section*ui.span+hills[i].start+fraction*2*hills[i].length
					break
		return
	options.rules=options.rules.filter(func(r):return r.x<lo or r.x>=lo+old.size)

func apply_terrain(ui):
	ui.d.strips=sample_rows(ui)
	var saved=ui.d.get("hill_plans",{})
	for section in target_sections(ui):
		if plans.has(section): clear_old_rules(ui,draft,section)
		if removing:
			saved.erase(str(section))
		elif individual:
			saved[str(section)]={"items":hills.duplicate(true)}
		else:
			saved[str(section)]={"count":count,"gap":spacing,"angle":draft.angle,"length":draft.length,"drop":draft.drop}
	if saved: ui.d.hill_plans=saved
	else: ui.d.erase("hill_plans")

func open(ui):
	individual=false
	inspect_sections(ui)
	count=plans[ui.section].count if plans.has(ui.section) else 1
	spacing=ui.d.get("hill_plans",{}).get(str(ui.section),{}).get("gap",60)
	if count>1 and linked(plans[ui.section].items,1): spacing=0
	all_flat=false
	remove_all=false
	removing=false
	feedback=""
	sample=ui.section in available and ui.d.strips.size()==1 and not ui.d.items and not ui.d.groups and not ui.d.has("planet") and not ui.d.has("weather") and ui.group=="" and not ui.edited
	draft=ui.d.get("grade",Run.DEFAULT).duplicate(true)
	active=true
	ui.drag=false
	ui.queue_redraw()

func draw(ui):
	ui.box(Rect2(155,72,1610,934),ui.B)
	if individual:
		draw_individual(ui)
		return
	ui.txt(225,157,"RUN    /    경사와 슬라이딩",40,ui.A)
	ui.txt(225,219,"언덕 생성 시 최소 경사각은 내리막 중앙 각도, 수평 길이는 한쪽 길이, 낙차는 언덕 높이입니다.",26,ui.W)
	for i in FIELDS.size():
		var f=FIELDS[i]
		var x=225+(i%2)*760
		var y=245+floori(i/2.0)*85
		ui.txt(x,y+36,f[0],26,ui.W if i<4 else ui.O)
		ui.btn(x+301,y,63,"−","dec"+str(i))
		ui.btn(x+375,y,190,str(snappedf(draft[f[1]],.001)),"num"+str(i))
		ui.btn(x+576,y,63,"+","inc"+str(i))
	ui.txt(225,619,"구간별 언덕 수",26,ui.A)
	ui.btn(526,583,63,"−","less")
	ui.btn(600,583,190,str(count),"count",true)
	ui.btn(801,583,63,"+","more")
	var p=shape(ui,draft,count,spacing)
	if ui.section in available or ui.section in generated:
		ui.btn(911,583,315,"언덕별 편집","each",true)
		ui.btn(1245,583,405,"일괄 생성 간격   /   "+("바로 연결" if spacing==0 else "60 px"),"spacing",spacing==0)
	var hint=p.error
	if hint=="": hint="언덕 1개   /   폭 %s px    높이 %s px    최대 경사 %.1f°     ·     구간당 최대 %d개"%[draft.length*2,draft.drop,p.peak,p.limit]
	ui.txt(225,680,hint,24,ui.O if p.error else ui.A)
	if ui.section in available or ui.section in generated:
		var label="%02d구간 %d개 "%[ui.section+1,count]+("일괄 재생성" if ui.section in generated else "추가")
		ui.btn(225,710,300,label,"sample",sample and not all_flat)
	else: ui.txt(225,746,"직접 편집한 지형 유지",23,ui.S)
	if available: ui.btn(537,710,355,"전체 평지 %d구간에 추가"%available.size(),"all_flat",all_flat)
	if ui.section in generated: ui.btn(904,710,305,"현재 구간 언덕 제거","remove",removing and not remove_all)
	if generated: ui.btn(1221,710,429,"생성한 언덕 전체 제거 (%d구간)"%generated.size(),"remove_all",remove_all)
	var field=ui.model.track
	if (sample and not p.error) or removing:
		field=Run.Track.new({"id":"sample","seconds":ui.d.duration,"strips":sample_rows(ui)})
	var options=draft.duplicate(true)
	if removing or (sample and not all_flat and ui.section in generated):
		for section in target_sections(ui): clear_old_rules(ui,options,section)
	var proposed=Run.scan(field,ui.total,options)
	ui.txt(225,814,"슬라이딩 개별 지정  %d곳   ·   "%draft.rules.size()+(feedback if feedback else "초기화하면 모든 허용·금지가 자동으로 돌아갑니다."),23,ui.O)
	var action="언덕 제거 + 적용" if removing else ("언덕 생성 + 적용" if sample else "맵에 적용")
	var pending="지형 유지   ·   생성 또는 재생성할 구간을 선택하세요"
	if removing: pending="언덕 %d구간 제거"%target_sections(ui).size()
	if sample: pending="입력값 확인 필요" if p.error else "%d구간 × 언덕 %d개 생성"%[target_sections(ui).size(),count]
	ui.txt(225,854,"적용 예정    /    "+pending,22,ui.A)
	ui.txt(1200,854,"슬라이딩 가능 %d → %d곳"%[count_enabled(ui.descents),count_enabled(proposed)],22,ui.A)
	ui.btn(225,873,244,"기본 수치","reset")
	ui.btn(490,873,365,"구간 지정 초기화","rules",feedback!="")
	ui.btn(1160,873,220,"취소","cancel")
	ui.btn(1400,873,250,"입력값 확인" if sample and p.error else action,"apply",not sample or not p.error)

func handle(ui,e):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		if individual:
			individual=false
			sample=false
		else: active=false
		ui.queue_redraw()
	if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT: return
	for b in ui.buttons:
		if not b[0].has_point(e.position): continue
		var cmd=b[1]
		if cmd.begins_with("join"):
			if cmd=="join_all":
				for i in range(1,hills.size()): hills[i].start=hill_end(hills[i-1])
			else:
				focus=int(cmd.substr(4))
				change_hill(focus,"start",hill_end(hills[focus-1])+(60 if linked(hills,focus) else 0))
			ui.queue_redraw()
			return
		if cmd.begins_with("cell"):
			var index=int(cmd.substr(4))
			focus=floori(index/4.0)
			var j=index%4
			ui.numeric=["%d번 "%(focus+1)+HEADERS[j],hills[focus],COLUMNS[j],.001,[0,0,240,0][j],[ui.span,45,ui.span*.5,ui.span][j]]
			ui.invalid=false
			ui.prompt("numeric")
			return
		match cmd:
			"spacing": spacing=60 if spacing==0 else 0
			"each": edit_hills(ui)
			"less": count=maxi(1,count-1)
			"more": count=mini(floori(ui.span*2780.0/3000.0/480.0),count+1)
			"count":
				ui.numeric=["구간별 언덕 수",{"count":count},"count",1,1,floori(ui.span*2780.0/3000.0/480.0)]
				ui.invalid=false
				ui.prompt("numeric")
			"sample":
				sample=not sample or all_flat
				all_flat=false
				removing=false
				remove_all=false
			"all_flat":
				all_flat=not all_flat
				sample=all_flat
				removing=false
				remove_all=false
			"remove":
				removing=not removing or remove_all
				remove_all=false
				all_flat=false
				sample=false
			"remove_all":
				remove_all=not remove_all
				removing=remove_all
				sample=false
				all_flat=false
			"cancel":
				if individual:
					individual=false
					sample=false
				else: active=false
			"reset":
				for f in FIELDS: draft[f[1]]=Run.DEFAULT[f[1]]
			"rules":
				feedback="전체 자동으로 변경 예정   ·   적용을 눌러 확정하세요." if draft.rules else "이미 전체 자동입니다. 시험 언덕은 위에서 따로 제거합니다."
				draft.rules=[]
			"apply":
				if sample and next_plan(ui).error: return
				active=false
				ui.remember()
				if sample or removing:
					apply_terrain(ui)
					ui.selected=null
					ui.tool=0
					ui.preview.origin=-1
					ui.preview.paths.clear()
					ui.preview.hill=null
					ui.view_section=-1
				ui.d.grade=draft.duplicate(true)
				ui.rebuild()
				if sample or removing:
					ui.frame_run()
					var result="전체 평지 %d구간에 언덕 생성"%available.size() if all_flat else "%02d구간 언덕 "%(ui.section+1)+("제거" if removing else "생성")
					if remove_all: result="언덕 전체 제거"
					ui.note=result+"   ·   "+summary(ui)+"   /   Ctrl+Z 취소"
				elif feedback!="":
					ui.note="슬라이딩 개별 지정 0곳   ·   전체 자동 적용   /   "+summary(ui)
				elif not ui.showing_jump() or not ui.preview.problem:
					ui.note="경사 설정 적용   ·   "+summary(ui)+"   /   지형 유지   ·   저장 버튼으로 보관"
			_:
				var f=FIELDS[int(cmd.right(1))]
				if cmd.begins_with("num"):
					ui.numeric=[f[0],draft,f[1],f[4],f[2],f[3]]
					ui.invalid=false
					ui.prompt("numeric")
				else: draft[f[1]]=clampf(snappedf(draft[f[1]]+(1 if cmd.begins_with("inc") else -1)*f[4],.001),f[2],f[3])
		ui.queue_redraw()
		return
