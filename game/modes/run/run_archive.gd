extends RefCounted
const DIR:="user://RUN/"
var data:={}
var mode:=false
var stage:String
var key:String
var prefix:String

func _init(m):
	stage=m.clock.stage_id
	prefix=DIR+stage+("_dense" if stage.begins_with("RUN_06_") else "")
	key=prefix+"_stats.json"
	if FileAccess.file_exists(key):
		var old=JSON.parse_string(FileAccess.get_file_as_string(key))
		if old is Dictionary: data=old
	if not data:
		data={"runs":0,"success":0,"reasons":{},"bins":{},"total_seconds":0.0,"spawn":{}}

func save_file(path:String,content:Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(DIR)!=OK: return false
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(content,"  ",true,true))
	f.close()
	return true

func record(m) -> bool:
	data.runs+=1
	data.total_seconds+=m.now
	if m.clock.result.success: data.success+=1
	else:
		var reason:String=m.fail
		if reason=="METEOR": reason=m.skyfall.victim.kind
		data.reasons[reason]=data.reasons.get(reason,0)+1
		var bin:=str(floori(m.x/(m.speed*5)))
		data.bins[bin]=data.bins.get(bin,0)+1
	for e in (m.skyfall.logbook if m.skyfall else []):
		if e.event=="spawn":
			var kind:String=e.body.kind
			data.spawn[kind]=data.spawn.get(kind,0)+1
	var ticks:=[]
	for e in m.events:
		if e.event in ["jump","double"]: ticks.append(e.tick)
	var run={"version":ProjectSettings.get_setting("application/config/version"),"stage":stage,
		"seed":m.skyfall.seed_value if m.skyfall else 1,"hz":Engine.physics_ticks_per_second,"limit":m.camera.limit,
		"ticks":ticks,"end_tick":m.tick,"us":m.clock.elapsed,"reason":m.fail,
		"victim":m.skyfall.victim.get("id","") if m.skyfall else "","obstacles":m.obstacles.contact.get("ids",[]) if m.obstacles else []}
	if m.skyfall: run.weather=preload("res://modes/run/weather_settings.gd").snapshot(m.track)
	return save_file(key,data) and save_file(prefix+"_last.json",run)

func last() -> Dictionary:
	var path:=prefix+"_last.json"
	if not FileAccess.file_exists(path): return {}
	var run=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not run is Dictionary or run.get("stage")!=stage or run.get("hz")!=Engine.physics_ticks_per_second: return {}
	var current=ProjectSettings.get_setting("application/config/version")
	if run.get("version")!=current: return {}
	return run

func export_log(m) -> bool:
	if not m.skyfall: return save_file(key,data)
	return save_file(prefix+"_sky_"+str(m.skyfall.seed_value)+".json",{"stage":stage,
		"seed":m.skyfall.seed_value,"caps":m.track.layout.caps,"rules":m.skyfall.cfg,
		"events":m.skyfall.logbook,"max_check_us":m.skyfall.peak_us,"stats":data})

func overlay(c,m,left:float,right:float,sx:float,sy:float,baseline:float,face:Font):
	var teal:=Color("66ffe2")
	var span:float=m.speed*5
	if mode:
		var high:=1
		for n in data.bins.values(): high=maxi(high,int(n))
		for k in data.bins:
			var l:=maxf(left,int(k)*span)
			var r:=minf(right,(int(k)+1)*span)
			if l>=r: continue
			var weight:=float(data.bins[k])/high
			var x:=105+(l-left)*sx
			c.draw_rect(Rect2(x,275,(r-l)*sx,492),Color(1,.18,.29,.1+.38*weight))
			c.draw_string(face,Vector2(x,310),str(int(data.bins[k]))+"회",HORIZONTAL_ALIGNMENT_CENTER,(r-l)*sx,21,Color.WHITE)
		var reasons:=[]
		for k in data.reasons:
			reasons.append(str({"normal":"일반","path":"경로 방해","target":"타겟","OBSTACLE":"암석","PUSH_OUT":"밀림 이탈","STEP_SIDE_HIT":"단차(이전)","CLIFF_FALL":"추락"}.get(k,k))+" %d"%data.reasons[k])
		c.draw_string(face,Vector2(105,263),"종료 %d회    성공 %d회    평균 %.1f초     "%[data.runs,data.success,data.total_seconds/maxf(1,data.runs)]+"   ".join(reasons),HORIZONTAL_ALIGNMENT_LEFT,-1,24,teal)
	elif m.skyfall:
		for e in m.skyfall.logbook:
			if e.event!="spawn": continue
			var b:Dictionary=e.body
			var color:=Color("ff6191") if b.kind=="target" else Color("ffbe55")
			var dt:float=b.stop-b.at
			var end:float=b.x+b.vx*dt
			if b.x<left or end>right: continue
			var a:=Vector2(105+(b.x-left)*sx,baseline-b.y*sy)
			var z:=Vector2(105+(end-left)*sx,baseline-(b.y+b.vy*dt)*sy)
			if a.y<237: a=a.lerp(z,clampf((237-a.y)/maxf(.01,z.y-a.y),0,1))
			if z.y>764: z=a.lerp(z,clampf((764-a.y)/maxf(.01,z.y-a.y),0,1))
			if a.x>1815: a=a.lerp(z,clampf((a.x-1815)/maxf(.01,a.x-z.x),0,1))
			if z.x<105: z=a.lerp(z,clampf((a.x-105)/maxf(.01,a.x-z.x),0,1))
			if z.y<237 or a.y>764: continue
			c.draw_dashed_line(a,z,Color(color,.75),2,9)
			c.draw_circle(z,4,color)
			if right-left<span*2: c.draw_string(face,a+Vector2(-9,19),b.id,HORIZONTAL_ALIGNMENT_LEFT,-1,18,color)
	c.draw_string(face,Vector2(105,891),"F9   누적 실패 분포    ·    붉은 칸은 해당 구간 실패 횟수" if mode else ("F8   생성 궤적    ·    금색 일반 / 경로 방해     분홍 타겟     점선은 소멸 전 예상 경로" if m.skyfall else "G   배치 그룹     O   장애물     T   지형     F9   실패 분포"),HORIZONTAL_ALIGNMENT_LEFT,-1,24,teal)
