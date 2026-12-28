extends "res://core/map_player.gd"
var ledges=preload("res://editor/ledges.gd").new()
var markers=[]
var params=[]
var low=0.0
var high=1080.0
var drag=false
var anchor
var serial=0
var view_top=900.0
var view_bottom=-900.0
var view_section=-1

func frame_run():
	var left=section*span
	var right=left+span
	var bottom=INF
	var top=-INF
	for part in model.track.parts:
		if part.left>right or part.right<left: continue
		for j in 17:
			var h=part.height(lerpf(maxf(left,part.left),minf(right,part.right),j/16.0))
			top=maxf(top,h)
			bottom=minf(bottom,h)
	if bottom==INF:
		bottom=model.track.parts[model.track.index(left)].end
		top=bottom
	for b in d.get("ledges",[]):
		var dx=b.get("effects",{}).get("move",{}).get("dx",0)
		if b.x+minf(0,dx)>=right or b.x+b.width+maxf(0,dx)<=left: continue
		var limits=ledges.extent(b)
		top=maxf(top,limits.y)
		bottom=minf(bottom,limits.x)
	for zone in d.get("dangers",[]):
		if zone.has("top") and zone.a<right and zone.b>left:
			top=maxf(top,zone.top)
			bottom=minf(bottom,zone.bottom)
	if showing_jump():
		for p in preview.extent_points(left,right):
			top=maxf(top,p.y)
			bottom=minf(bottom,p.y)
	var mid=(top+bottom)/2.0
	var radius=maxf(900,(top-bottom)*0.65+150)
	view_bottom=mid-radius
	view_top=mid+radius
	view_section=section

# Equal and opposite grade offsets preserve total rise.
func set_grades(row,mean,bend):
	var limit=maxf(0,1-absf(mean))
	var offset=clampf(bend,-limit,limit)
	row[1]=rad_to_deg(atan(mean+offset))
	row[2]=rad_to_deg(atan(mean-offset))
	return offset

func bend_at(x,y):
	var s=model.track.parts[model.track.index(x)]
	var u=(x-s.left)/(s.right-s.left)
	if s.id>=d.strips.size() or u<=0 or u>=1: return
	var mean=(s.end-s.start)/(s.right-s.left)
	var bend=(y-lerpf(s.start,s.end,u))/((x-s.left)*(1-u))
	selected=d.strips[s.id]
	var applied=set_grades(selected,mean,bend)
	rebuild()
	note="곡선   ·   시작 %.1f°   /   끝 %.1f°   ·   양 끝 높이 고정"%[selected[1],selected[2]]
	if absf(bend-applied)>0.001: note+="   ·   최대 경사 45° 적용"

func round_corner(i):
	if i<=0: return
	var a=model.track.parts[i-1]
	var b=model.track.parts[i]
	var r=floorf(minf(360,minf(a.right-a.left,b.right-b.left)*0.4))
	if a.gap or a.rise or r<60:
		note="틈이나 단차 없이 양쪽 길이가 150px 이상인 점을 선택하세요."
		return
	var x=a.right-r
	var z=b.left+r
	var g=tan(a.angle(x))
	var h=tan(b.angle(z))
	# Match both outside tangents and solve the shared grade from total rise.
	var mid=(b.height(z)-a.height(x))/r-(g+h)*0.5
	if absf(mid)>1.000001:
		note="연결 경사가 45°를 넘습니다. 양쪽 경사를 줄여 주세요."
		return
	remember()
	var left=d.strips[i-1]
	var right=d.strips[i]
	left[0]-=r
	right[0]-=r
	left[2]=rad_to_deg(atan(g))
	right[1]=rad_to_deg(atan(h))
	var angle=rad_to_deg(atan(clampf(mid,-1,1)))
	d.strips.insert(i,[r,left[2],angle,0,0])
	selected=[r,angle,right[1],0,0]
	d.strips.insert(i+1,selected)
	rebuild()
	note="모서리를 둥글게 연결했습니다. 중앙 점의 높이가 바뀌었습니다."

func preview_jump(x):
	preview.select(self,x)

# Move the shared vertex, preserving the gap, step and far endpoints.
func set_vertex(i,x,y):
	if i==0:
		note="출발점 높이는 0으로 고정됩니다."
		return
	var prev=model.track.parts[i-1]
	var following=model.track.parts[i]
	var left=d.strips[i-1]
	var right=d.strips[i]
	var lo=prev.left+prev.gap+60
	var hi=following.right-60
	if lo>hi: return
	x=clampf(x,lo,hi)
	var base=prev.start+prev.rise
	var length=x-prev.gap-prev.left
	var floor_y=base-length
	var ceil_y=base+length
	floor_y=maxf(floor_y,following.end-(following.right-x))
	ceil_y=minf(ceil_y,following.end+(following.right-x))
	if floor_y>ceil_y: return
	var height=clampf(y,floor_y,ceil_y)
	left[0]=length
	set_grades(left,(height-base)/length,-prev.change*(prev.right-prev.left)*0.5)
	right[0]=following.right-x
	set_grades(right,(following.end-height)/right[0],-following.change*(following.right-following.left)*0.5)
	note="지형점   X %d    높이 %d    경사 %.1f°"%[x,height,left[1]]
	if absf(height-y)>1: note+="    ·    최대 경사 45° 적용"


func list_objects():
	markers=[]
	low=0
	high=1080
	if d.mode==0:
		if view_section!=section: frame_run()
		low=-240
		high=720
		for s in model.track.parts:
			if s.id>=d.strips.size(): break
			if s.left<total:
				for j in 17:
					var h=s.height(lerpf(s.left,minf(s.right,total),j/16.0))
					low=minf(low,h-220)
					high=maxf(high,h+420)
			markers.append([d.strips,s.id,s.left,s.start,"지형"])
		for i in d.get("ledges",[]).size():
			var b=d.ledges[i]
			var limits=ledges.extent(b)
			low=minf(low,limits.x-120)
			high=maxf(high,limits.y+120)
			markers.append([d.ledges,i,b.x,b.y,"독립 지형"])
		for zone in d.get("dangers",[]):
			if zone.has("top") and zone.a<total:
				low=minf(low,zone.bottom-120)
				high=maxf(high,zone.top+120)
		if showing_jump():
			for p in preview.extent_points(0,total):
				low=minf(low,p.y-80)
				high=maxf(high,p.y+80)
		for i in d.items.size():
			var x=d.items[i].x
			markers.append([d.items,i,x,model.track.parts[model.track.index(x)].height(x)+65,"암석"])
	elif layout is Array:
		for i in layout.size():
			var item=layout[i]
			markers.append([layout,i,item[0],(item[1]+item[2])/2 if d.kind=="canyon" else item[1],tools[1]])
	else:
		for i in layout.rocks.size():
			var item=layout.rocks[i]
			markers.append([layout.rocks,i,item[0],item[1],"균열" if item.size()>4 and item[4].begins_with("R") else "운석"])
		for i in layout.get("waves",[]).size():
			var w=layout.waves[i]
			for j in int(w.get("copies",1)):
				markers.append([layout.waves,i,(w.at+j*w.get("period",0))*speed,w.heights[0],"적"])
	if selected:
		for mark in markers:
			if is_same(mark[0][mark[1]],selected):
				selected=mark[0][mark[1]]
				return
		selected=null

func current() -> Variant:
	for m in markers:
		if is_same(m[0][m[1]],selected): return m
	return null

func merge_vertex(i):
	var a=model.track.parts[i-1]
	var b=model.track.parts[i]
	var length=b.right-a.left
	var row=[length,0,0,b.gap,b.rise]
	# A split on an existing quadratic is reversible. For a moved point
	# reconnect the surviving anchors, keeping the open tail flat.
	if a.gap==0 and a.rise==0 and is_equal_approx(a.angle(a.right),b.angle(b.left)) and absf(a.change-b.change)*length<0.000001:
		row[1]=d.strips[i-1][1]
		row[2]=d.strips[i][2]
	else:
		var rise=b.end-a.start
		var slope=clampf(rise/length,-1,1)
		set_grades(row,slope,0)
		if absf(rise)>length: row[4]+=rise-slope*length
	d.strips[i-1]=row
	d.strips.remove_at(i)

func remove_item():
	var m=current()
	if not m: return
	if m[4]=="지형" and m[1]==0:
		note="출발점은 삭제할 수 없습니다."
		return
	if d.get("kind")=="canyon" and (m[1]==0 or layout.size()<3): return
	remember()
	if m[4]=="지형": merge_vertex(m[1])
	else: m[0].remove_at(m[1])
	selected=null
	rebuild()

func add_at(x,y):
	var action=tools[tool]
	if tool==0 or action=="별똥별": return
	if action=="도약 보기":
		preview.pick(self,x,y)
		return
	if action=="곡선":
		var s=model.track.parts[model.track.index(x)]
		if s.id>=d.strips.size() or x<=s.left+1 or x>=s.right-1 or s.right>total:
			note="높이 찍기로 양 끝점을 먼저 만들고 그 사이를 클릭하세요."
			return
		remember()
		bend_at(x,y)
		return
	if action in ["지형 분할","높이 찍기"]:
		x=round(x)
		var strip=model.track.parts[model.track.index(x)]
		if strip.id>=d.strips.size() or x-strip.left<60 or strip.right-x<60:
			note="기존 지형점에서 가로로 60px 이상 떨어진 지면에 찍어 주세요."
			return
	remember()
	serial+=1
	var uid="W%x%d"%[Time.get_ticks_usec(),serial]
	x=round(x)
	if d.mode!=0: y=clampi(roundi(y),108,972)
	match action:
		"지형 분할","높이 찍기":
			var i=model.track.index(x)
			var s=model.track.parts[i]
			selected=d.strips[i].duplicate()
			selected[0]=s.right-x
			selected[1]=rad_to_deg(s.angle(x))
			d.strips[i]=[x-s.left,d.strips[i][1],selected[1],0,0]
			d.strips.insert(i+1,selected)
			if action=="높이 찍기":
				rebuild()
				set_vertex(i+1,x,round(y))
		"암석":
			d.groups.append({"id":uid,"kind":"single"})
			selected={"x":x,"id":uid,"group":uid,"type":"S01"}
			d.items.append(selected)
		"게이트","운석 항로","협곡 지점":
			selected=[x,clampi(y,220,860),420,220,0,1,2]
			if d.kind=="canyon": selected=[x,clampi(y-265,30,520),clampi(y+265,560,1050),1]
			layout.append(selected)
		"운석","균열":
			selected=[x,y,140,1]
			if d.mode==2: selected.append(("R" if action=="균열" else "M")+uid)
			layout.rocks.append(selected)
		"미사일","수평","타겟","포식자":
			if not layout.has("waves"):
				layout.waves=[]
				layout.interval=1.0
			selected={"at":x/speed,"kind":ENEMIES.find(action),"id":uid,"heights":[y]}
			if selected.kind==0: aim(y)
			if x/speed<d.safety: note="시작 보호 구간입니다. %.1f초 이후로 옮겨 주세요."%d.safety
			layout.waves.append(selected)
	order()

func aim(y):
	var other=y+172 if y<540 else y-172
	selected.heights=[y]
	selected.paths=[[y,other,y,other,y]]

func order():
	if layout is Array: layout.sort_custom(func(a,b):return a[0]<b[0])
	elif d.mode==0: d.items.sort_custom(func(a,b):return a.x<b.x)
	else:
		layout.rocks.sort_custom(func(a,b):return a[0]<b[0])
		if layout.has("waves"): layout.waves.sort_custom(func(a,b):return a.at<b.at)
	rebuild()

func move_to(x,y):
	var m=current()
	if not m: return
	x=clampi(roundi(x),0,int(total)-1)
	if d.mode!=0: y=clampi(roundi(y),108,972)
	match m[4]:
		"지형": set_vertex(m[1],x,round(y))
		"암석": selected.x=x
		"적":
			selected.at=x/speed
			if selected.has("paths"): aim(y)
			else: selected.heights=[y]
		"협곡 지점":
			if m[1]>0: selected[0]=x
			var delta=clampf(y-m[3],1-selected[1],1079-selected[2])
			selected[1]+=delta
			selected[2]+=delta
		_:
			selected[0]=x
			selected[1]=clampf(y,selected[2]/2,1080-selected[2]/2) if layout is Array else y
	order()
	list_objects()

var sky_tab=0
var zone_first=-1
var zone_last=-1
var zone_drag=false
var zone_values={}
var pin_idx=-1
var pin_drag=false
var pin_origin=0.0

func sky_edit():
	return d.mode==0 and tools[tool]=="별똥별"

func pick_zone(index):
	zone_first=index
	zone_last=index
	zone_values=d.weather.get("zones",{}).get(str(index),{
		"period":d.weather.period,"caps":{"normal":1,"path":0,"target":0},"total":0
	}).duplicate(true)

func apply_zone(clear=false):
	if not d.weather.has("zones"): d.weather.zones={}
	for idx in range(mini(zone_first,zone_last),maxi(zone_first,zone_last)+1):
		if clear: d.weather.zones.erase(str(idx))
		else: d.weather.zones[str(idx)]=zone_values.duplicate(true)
	if d.weather.zones.is_empty(): d.weather.erase("zones")
	note="구간 설정 해제   ·   전체 설정을 따릅니다." if clear else "선택한 구간에 별똥별 설정을 적용했습니다."

func delete_pin():
	if pin_idx<0: return
	remember()
	d.weather.pins.remove_at(pin_idx)
	pin_idx=-1
	pin_drag=false
	rebuild()

func weather_props():
	if sky_tab==2: return
	if sky_tab==1 and section!=zone_last: pick_zone(section)
	var rules=d.weather if sky_tab==0 else zone_values
	var caps=d.caps if sky_tab==0 else zone_values.caps
	params.append(["주기 (초)",rules,"period",0.5,1,15])
	for k in ["normal","path","target"]:
		params.append([{"normal":"일반","path":"경로","target":"타겟"}[k],caps,k,1,0,8])
	params.append(["전체 상한" if sky_tab==0 else "구간 상한",rules,"total",1,0,24])

func props():
	params=[]
	if showing_jump(): return
	if sky_edit():
		weather_props()
		return
	var m=current()
	if not m:
		params=[["목표 시간",d,"duration",5,15,180],["시드",d,"seed",1,1,999999]]
		if d.mode==0:
			params.pop_front()
		elif layout is Dictionary and layout.has("waves"):
			params.append(["최소 간격",layout,"interval",0.1,0,20])
			if d.has("extra"):
				params.append(["증원 간격",d.extra,"interval",0.1,0,20])
				params.append(["대기 비율",d.extra,"ratio",0.05,0,1])
		return
	match m[4]:
		"독립 지형": params=ledges.properties(self,selected)
		"지형":
			var i=m[1]
			var s=model.track.parts[i]
			if i>0:
				var prev=model.track.parts[i-1]
				var left=d.strips[i-1]
				var available=left[0]+selected[0]
				var lo=maxf(60,absf(prev.end-prev.start))
				var hi=available-maxf(60,absf(s.end-s.start))
				params.append(["왼쪽 길이",left,0,50,minf(left[0],lo),maxf(left[0],hi)])
				params.append(["왼쪽 절벽",left,3,40,0,maxf(prev.gap,minf(2000,left[0]+prev.gap-lo))])
				var diff=s.end-prev.end
				params.append(["단차",left,4,30,minf(prev.rise,maxf(-800,diff-selected[0])),maxf(prev.rise,minf(800,diff+selected[0]))])
			params.append(["시작 경사",selected,1,3,-45,45])
			params.append(["끝 경사",selected,2,3,-45,45])
		"암석": params=[["위치",selected,"x",10,0,total],["종류",selected,"type",shapes.keys()]]
		"적":
			params=[["등장 (초)",selected,"at",0.1,3,d.duration-1],["높이",selected.heights,0,10,108,972]]
			params.append(["유형",selected,"kind",[0,1,2,3]])
			params.append(["등장 수",selected,"copies",1,1,30,1])
			params.append(["주기 (초)",selected,"period",0.5,0.5,60,maxf(1,layout.interval)])
		_:
			params=[["위치",selected,0,10,0,total],["천장" if m[4]=="협곡 지점" else "높이",selected,1,10,1,1079]]
			if m[4]=="협곡 지점":
				params+=[["바닥",selected,2,10,1,1079],["곡선",selected,3,1,0,1]]
			elif layout is Array:
				params+=[["통로 폭",selected,2,10,270,540],["너비",selected,3,10,90,550]]
				if d.kind=="meteor": params.append(["엇갈림",selected,4,10,-240,240])
			else:
				params+=[["크기",selected,2,10,108,162 if m[4]=="균열" else 432],["모양",selected,3,1,1,4]]
				if d.mode==2: params.append(["파괴",selected,4,[]])

# Edit a boundary without shifting any later anchor. Preserve the outside
# elevations and as much of each quadratic bend as the slope limit permits.
func adjust_terrain(i,p,value):
	var s=model.track.parts[i]
	var k=p[2]
	if k==0:
		var a=model.track.parts[i-1]
		set_vertex(i,a.left+value+a.gap,s.start)
	elif k==3:
		var a=model.track.parts[i-1]
		var left=d.strips[i-1]
		left[0]=s.left-a.left-value
		left[3]=value
		set_grades(left,(a.end-a.start)/left[0],-a.change*(a.right-a.left)*0.5)
	elif k==4:
		var a=model.track.parts[i-1]
		d.strips[i-1][4]=value
		set_grades(selected,(s.end-a.end-value)/selected[0],-s.change*selected[0]*0.5)
	else:
		# Angle changes move only the next point vertically.
		var grade=tan(deg_to_rad(value))
		var other=tan(deg_to_rad(selected[3-k]))
		if i+1<d.strips.size():
			var b=model.track.parts[i+1]
			var distance=b.right-b.left
			var base=s.start+s.rise
			var target=base+selected[0]*(grade+other)*0.5
			var y=clampf(target,b.end-distance,b.end+distance)
			grade=2*(y-base)/selected[0]-other
			set_grades(d.strips[i+1],(b.end-y)/distance,-b.change*distance*0.5)
			if absf(y-target)>0.001: note="다음 지형의 최대 경사 45°에 맞춰 조정했습니다."
		selected[k]=rad_to_deg(atan(clampf(grade,-1,1)))
	rebuild()

func adjust(p,delta,direct=null):
	if d.mode==0 and selected is Array:
		var value=direct if direct!=null else p[1][p[2]]+delta*p[3]
		value=clampf(value,p[4],p[5])
		if absf(value-p[1][p[2]])<0.000001: return
		remember()
		adjust_terrain(current()[1],p,value)
		return
	remember()
	var item=p[1]
	var k=p[2]
	if p.size()==7 and not item.has(k): item[k]=p[6]
	if p[0]=="등장 수" and not item.has("period"): item.period=maxf(1,layout.interval)
	if p[0]=="파괴":
		item[k]=("M" if item[k].begins_with("R") else "R")+item[k].substr(1)
		if item[k].begins_with("R"): item[2]=minf(item[2],162)
	elif p[3] is Array:
		item[k]=p[3][posmod(p[3].find(item[k])+delta,p[3].size())]
	elif direct!=null: item[k]=direct
	else: item[k]=snappedf(clampf((item.get(k,0) if item is Dictionary else item[k])+delta*p[3],p[4],p[5]),0.001)
	if item is Dictionary and item.has("one_way"):
		if k in ["x","width"]: item.erase("full_width")
		if k=="width" and item.has("exit_width"): item.exit_width=minf(item.width,item.exit_width)
		ledges.focus(self,item)
		list_objects()
		queue_redraw()
		return
	if sky_edit():
		if sky_tab==1: apply_zone()
		elif sky_tab==0: d.weather.global_enabled=true
	if p[0]=="유형" and item.kind==0 and not item.has("paths"): aim(item.heights[0])
	if p[0]=="높이" and selected is Dictionary and selected.has("paths"): aim(item[k])
	if p[0]=="통로 폭" or (p[0]=="높이" and layout is Array and d.kind!="canyon"): item[1]=clampf(item[1],item[2]/2,1080-item[2]/2)
	order()
