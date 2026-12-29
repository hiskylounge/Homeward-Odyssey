extends Node2D
const PlanetRun=preload("res://editor/planet_run.gd")
const Sim=preload("res://modes/run/simulation.gd")
const Course=preload("res://data/run_01.tres")
const Planner=preload("res://modes/flight/planner.gd")
const Motion=preload("res://modes/flight/motion.gd")
const Tuning=preload("res://modes/flight/tuning.gd")
const ENEMIES=["미사일","수평","타겟","포식자"]
const Modes=["RUN","FLAPPY","SHOOTING"]
const ROOT="user://Workshop/"
var d={}
var layout
var cfg=Tuning.new()
var section=0
var selected
var tool=0
var tools=[]
var note=""
const Catalog=preload("res://editor/catalog.gd")
var library=[]
var group=""
var proposed=""
func ensure_group():
	if group=="": group=Catalog.make(d.mode,proposed)
	return group!="" and DirAccess.dir_exists_absolute(group)

var undo=[]
var model
var speed
var span
var total
var check_path=[]
var trace=[]
var dirty=false
var edited=false
var runtime
var run_length=0.0
var shapes
var status=["작업 중","제작 완료","규칙 검증 완료","직접 완주","사용 승인"]

func read(path):
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func save_copy(dir="drafts"):
	if not ensure_group(): return false
	var path=Catalog.variant(group,d.fast_speed,dir=="approved")
	if FileAccess.file_exists(path) and Catalog.fetch(path).get("uid")!=d.uid: return false
	if not Catalog.store(path,d): return false
	if dir=="drafts":
		dirty=false
		edited=false
	return true

func save():
	var ok=save_copy()
	note="저장 완료   ·   "+Catalog.label(group) if ok else "저장 실패   ·   폴더와 여유 공간 확인"
	return ok

const RUN_TIMES=[15,30,45,60,75,90]

func run_width(seconds,fast):
	return Course.base_speed*(Course.fast_ratio if fast else 1.0)*seconds

func resize_run(seconds):
	if d.mode!=0 or seconds not in RUN_TIMES or seconds==d.duration: return
	remember()
	var previous=d.duration
	d.duration=seconds
	d.timed_edit=true
	fit_run()
	rebuild()
	note="맵 길이  %d초 → %d초    ·    %d구간    ·    Ctrl+Z 실행 취소"%[previous,seconds,seconds/5]

# Keep the timed editing surface separate from any legacy terrain beyond
# the finish. Splitting a quadratic at the finish preserves both tangents.
func fit_run():
	var width=run_width(d.duration,d.fast_speed)
	d.seconds=d.duration
	var rows=d.strips
	if d.get("timed_edit",false):
		if d.has("ledges") or d.has("tail_ledges"):
			var blocks=d.get("ledges",[])+d.get("tail_ledges",[])
			d.ledges=[]
			d.erase("tail_ledges")
			for b in blocks:
				b.width=b.get("full_width",b.width)
				b.erase("full_width")
				if b.x>=width:
					if not d.has("tail_ledges"): d.tail_ledges=[]
					d.tail_ledges.append(b)
					continue
				if b.x+b.width>width:
					b.full_width=b.width
					b.width=width-b.x
				d.ledges.append(b)
		var rocks=d.items+d.get("tail_items",[])
		d.items=rocks.filter(func(o):return o.x<width)
		d.tail_items=rocks.filter(func(o):return o.x>=width)
		d.items.sort_custom(func(a,b):return a.x<b.x)
		if d.tail_items.is_empty(): d.erase("tail_items")
	if d.has("tail_gap"):
		rows.back()[3]+=d.tail_gap
		d.erase("tail_gap")
	if d.has("run_tail"):
		# Rejoin only a boundary created by a previous cut. Keep new edits.
		if d.has("tail_split") and rows.back()==d.tail_split:
			var left=rows.back()
			var right=d.run_tail.pop_front()
			rows[-1]=[left[0]+right[0],left[1],right[2],right[3],right[4]]
		d.erase("tail_split")
		rows.append_array(d.run_tail)
		d.erase("run_tail")
	var track=Sim.Track.new(d)
	if track.length<width:
		if d.get("timed_edit",false) and rows and rows.back().slice(1)==[0,0,0,0]:
			rows.back()[0]+=width-track.length
		else:
			rows.append([width-track.length,0,0,0,0])
	elif track.length>width:
		var i=track.index(width)
		var s=track.parts[i]
		var tail=rows.slice(i+1)
		var row=rows[i]
		rows.resize(i+1)
		if width==s.left:
			tail.push_front(rows.pop_back())
		elif width<s.right:
			var angle=rad_to_deg(s.angle(width))
			tail.push_front([s.right-width,angle,row[2],s.gap,s.rise])
			rows[i]=[width-s.left,row[1],angle,0,0]
			d.tail_split=rows[i].duplicate()
		else:
			# The finish is inside a gap, so the remaining void belongs to the tail.
			d.tail_gap=s.right+s.gap-width
			row[3]=width-s.right
		if tail: d.run_tail=tail

func template(mode,n,high):
	var key="fast" if high else "normal"
	var data
	if mode==0:
		var id="RUN_%02d"%n
		var k=id+"_"+key.to_upper()
		var weather=read("res://data/meteors.json")
		if n==1: data={"id":id,"seconds":60,"strips":[[run_width(60,high),0,0]]}
		elif n<=3: data=read("res://data/routes.json")[k]
		elif n<=5: data=read("res://data/obstacles.json").stages[k]
		else:
			data=weather.stages[k]
			data.weather=weather.rules
			data.weather.period/=data.get("frequency_multiplier",1.0)
		if not data.has("items"): data.merge({"items":[],"groups":[]})
		for strip in data.strips:
			while strip.size()<5: strip.append(0)
		data.duration=data.seconds
	else:
		var pattern="res://data/"+Modes[mode].to_lower()+"%02d.json"
		data=read(pattern%n)
		if data.has("base"):
			var base=read(pattern%int(data.base))
			base.merge(data,true)
			data=base
		if not data.has("kind"):
			data.kind="gate"
			data[key]=[]
		data.erase("normal" if high else "fast")
		if mode==2 and data[key].has("waves"):
			for w in data[key].waves: w.kind=w.get("kind",0) if data.get("enemy")=="machine" else 3
	data.merge({"mode":mode,"index":n,"fast_speed":high,"review":0,"seed":1})
	return data

func open_data(data,folder=""):
	preview.reset()
	group=folder
	proposed=data.get("title",data.id)
	d=data
	if d.mode==0: fit_run()
	section=0
	tool=0
	selected=null
	undo.clear()
	check_path=[]
	trace=[]
	dirty=false
	edited=false
	if not d.has("uid"): new_id()
	layout=d if d.mode==0 else d["fast" if d.fast_speed else "normal"]
	tools=["선택"]
	if d.mode==0: tools+=["높이 찍기","지형 분할","암석","별똥별","곡선","도약 보기","독립 지형"]
	elif layout is Array: tools.append({"gate":"게이트","meteor":"운석 항로","canyon":"협곡 지점"}[d.kind])
	else:
		tools.append("운석")
		if d.mode==2:
			tools.append("균열")
			tools+=ENEMIES
			# Older predator maps used kind 0 without a missile path.
			for w in layout.get("waves",[]):
				if not w.has("paths") and w.get("kind",0)==0: w.kind=3
	rebuild()
	note="도구를 고른 뒤 지도 클릭   ·   드래그로 이동   ·   우클릭 삭제   ·   Ctrl+Z 실행 취소"

func new_id():
	group=""
	d.uid="%s%02d-%s-%x"%[Modes[d.mode],d.index,"F" if d.fast_speed else "N",int(Time.get_unix_time_from_system()*1000000)]
	d.review=0
	dirty=true

func remember():
	edited=true
	undo.append(d.duplicate(true))
	if undo.size()>40: undo.pop_front()
	d.review=0
	dirty=true
	trace=[]
	check_path=[]
	note="변경됨   ·   검증과 직접 플레이를 다시 진행하세요"

func expand_waves():
	runtime=d
	if d.mode!=2 or not layout.has("waves"): return
	runtime=d.duplicate(true)
	var waves=runtime["fast" if d.fast_speed else "normal"].waves
	for w in layout.waves:
		for i in range(1,int(w.get("copies",1))):
			var copy=w.duplicate(true)
			copy.id=w.id+"-"+str(i)
			copy.at=w.at+i*w.period
			waves.append(copy)
	waves.sort_custom(func(a,b):return a.at<b.at)
	var ships=waves.any(func(w):return w.kind!=3)
	var hunters=waves.any(func(w):return w.kind==3)
	if d.has("extra"):
		if d.get("enemy")=="machine": ships=true
		else:
			hunters=true
			runtime.extra.kind=3
	var varied=waves.any(func(w):return w.kind!=waves[0].kind)
	if varied or (ships and hunters): runtime.enemy="mixed"
	elif ships: runtime.enemy="machine"
	else: runtime.erase("enemy")

func make_model():
	if d.mode!=0: return Motion.new(runtime,cfg.values,d.fast_speed)
	var track=Sim.Track.new(d)
	run_length=track.length
	var reach=run_width(d.duration,d.fast_speed)
	# Extra ground is only for the simulation when the runner gains speed.
	var extended=d.duplicate(true)
	if not d.get("timed_edit",false):
		if d.has("tail_gap"): extended.strips.back()[3]+=d.tail_gap
		extended.strips.append_array(d.get("run_tail",[]))
	else:
		# The reserve beyond the new finish must contain no archived hazards.
		extended.strips.back()[4]=0
	extended.strips.append([reach*1.5,0,0,0,0])
	track=Sim.Track.new(extended)
	track.shapes=shapes
	return Sim.new(Course,d.fast_speed,track,2.5,int(d.seed))

const GradeRun=preload("res://editor/grade_run.gd")
var preview=preload("res://editor/jump_preview.gd").new()
var jump_arc=[]
var descents=[]

func showing_jump():
	return d.mode==0 and tools[tool]=="도약 보기"

func grade_model():
	var m=GradeRun.new(Course.duplicate(),d.fast_speed,make_model().track,2.5,int(d.seed))
	m.setup({"planet":PlanetRun.visible_env(self),"grade":d.get("grade",GradeRun.DEFAULT)},total)
	return m

func rebuild():
	jump_arc.clear()
	expand_waves()
	model=make_model()
	speed=model.speed if d.mode==0 else model.vx
	total=speed*d.duration
	span=5*speed
	section=clampi(section,0,ceili(d.duration/5.0)-1)
	descents=GradeRun.scan(model.track,total,d.get("grade",GradeRun.DEFAULT)).filter(func(h):return h.dir==1) if d.mode==0 else []
	if showing_jump() and preview.origin>=0: preview.refresh(self)
	queue_redraw()

func run_path():
	var sim=grade_model()
	sim.steer(1)
	var inputs=[]
	var plan=[]
	var log_index=0
	var last=-INF
	while not sim.clock.result and not sim.clock.paused and sim.tick<(d.duration*4+4)*60:
		var jump=false
		if plan and plan[0]<=sim.tick:
			plan.pop_front()
			jump=true
		elif not plan and (not sim.skyfall or not sim.skyfall.active) and not sim.air:
			var x=INF
			for rock in sim.obstacles.items:
				if rock.x>sim.x: x=rock.x; break
			for i in sim.track.hazards:
				var s=sim.track.parts[i]
				if s.right>sim.x and (s.gap>0 or s.rise>0): x=minf(x,s.right)
			jump=x-sim.x<sim.speed*0.53 and x>last+1
			if jump: last=x
		if jump:
			inputs.append(sim.tick)
			sim.press()
		sim.step()
		if sim.skyfall:
			while log_index<sim.skyfall.logbook.size():
				var row=sim.skyfall.logbook[log_index]
				log_index+=1
				if row.event=="spawn":
					plan.clear()
					for offset in row.route: plan.append(sim.tick+offset)
		if sim.tick%4==0: trace.append(Vector2(sim.x,sim.y))
	check_path=inputs
	return sim.clock.result.get("success",false)

func pin_error(x):
	if x<speed*(model.clock.safety/1e6+Sim.Meteors.PIN_LEAD):
		return "시작 보호 시간과 낙하 시간을 위해 4.35초 이후에 찍어 주세요."
	if x>=total or x>model.track.parts[model.track.index(x)].right:
		return "절벽의 빈 공간에는 낙하 지점을 둘 수 없습니다."
	return ""

func audit():
	trace=[]
	check_path=[]
	var errors=[]
	if d.mode==0:
		if absf(run_length-total)>0.001: errors.append("목표 거리와 지형 길이가 다릅니다")
		for item in d.items:
			var s=model.track.parts[model.track.index(item.x)]
			if item.x>s.right or item.x<3*speed: errors.append("암석 위치 "+item.id)
		for x in d.get("weather",{}).get("pins",[]):
			if x<total and pin_error(x)!="": errors.append("별똥별 X %d   ·   "%x+pin_error(x))
		var danger_error=GradeRun.Danger.issue(d.get("dangers",[]))
		if danger_error: errors.append(danger_error)
		if d.has("planet") or d.get("dangers",[]) or d.get("run_control")=="FREE":
			var issue=PlanetRun.validate(self)
			if issue: errors.append(issue)
		elif not run_path(): errors.append("자동 점프 미완주")
	else:
		errors.append_array(model.field.issues)
		if layout is Dictionary and layout.rocks.any(func(r):return r[0]>total+1920): errors.append("목표 거리 밖의 운석")
		if d.mode==2 and layout.has("waves"):
			var last=-INF
			for w in model.hunt.waves:
				if w.at<d.safety or w.at>d.duration-1 or w.at-last<(d.extra.interval if d.has("extra") else layout.interval)-0.00001: errors.append("등장 간격 "+w.id)
				last=w.at
		for branch in ([0,1] if d.mode==2 else [0]):
			var ok=false
			for variant in ([branch] if d.mode==2 else range(3)):
				var inputs=Planner.plan(runtime,cfg.values,d.fast_speed,variant)
				var sim=make_model()
				if sim.combat: sim.combat.enabled=branch==1
				var idx=0
				trace=[]
				for tick in int(d.duration*60):
					if idx<inputs.size() and inputs[idx]==tick:
						sim.press()
						idx+=1
					sim.advance(1.0/60)
					if tick%4==0: trace.append(Vector2(sim.t*speed,sim.y))
					if sim.outcome!="": break
				check_path=inputs
				if sim.outcome=="success":
					if sim.combat and sim.combat.events.any(func(e):return e[1]=="skip"): errors.append("일부 적 등장 취소")
					ok=true
					break
			if not ok: errors.append("사격 미완주" if branch else "회피 미완주")
	if errors.is_empty():
		d.review=maxi(2,d.review)
		note="전 구간 통과   ·   "+("자동 점프" if d.mode==0 else "회피 + 사격" if d.mode==2 else "회피")+"   /   현재 시드만 검사 · 다른 입력과 난이도 미검증"
		if d.mode==0: note="검증 완료   ·   %s로 처음부터 직접 완주해 주세요"%d.get("run_control","AUTO")
	else:
		d.review=1
		note="전 구간 검사   ·   "+str(errors[0])+"   /   자동 경로 실패는 통과 불가 판정이 아닙니다"
	dirty=true
	edited=true
	queue_redraw()
