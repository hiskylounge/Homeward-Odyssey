extends RefCounted
const PlayRecord = preload("res://campaign/play_record.gd")
const Story = preload("res://campaign/story.gd")
const Voyage = preload("res://campaign/voyage.gd")
const Storage = preload("res://editor/catalog.gd")
var arc=preload("res://campaign/passage.gd").new()
var source = Story.new()
var voyage = Voyage.new()
var book
var state = {}
var preview
var path
var problem = ""

func _init(testing=false):
	preview = testing
	path = "user://campaign/preview.json" if preview else "user://campaign/story.json"
	book = source.build(preview)
	voyage.populate(source,book,preview)
	if not source.error: arc.setup(source,book,voyage)
	if not source.validate(book): problem = source.error

# The original development save only contained Act IV sub-events.
func migrate(saved):
	if saved.node.begins_with("S"): saved.node = "4막-" + saved.node
	for list in [saved.ports,saved.visited]:
		for i in list.size():
			if list[i] is String and list[i].begins_with("S"): list[i]="4막-"+list[i]
	saved.route = "NAV" if saved.node=="NAV" or saved.node.begins_with("4막-") or saved.visited or saved.ports else ""

func restore():
	if source.error: return false
	var saved = Storage.fetch(path)
	if saved.get("version")!=1 or saved.get("preview")!=preview or not saved.get("node") is String: return false
	if not saved.get("flags") is Dictionary or not saved.get("log") is Array or not saved.get("ports") is Array or not saved.get("visited") is Array: return false
	if not saved.get("message") is String: return false
	if not saved.has("route"): migrate(saved)
	if not book.has(saved.node): return false
	if not saved.has("run") and not preview and saved.node.begins_with("A2-"): arc.initialize(saved)
	if saved.has("run"):
		if not arc.upgrade_trip(saved) or not arc.valid(saved): return false
	elif not voyage.valid_checkpoint(saved,book): return false
	PlayRecord.identify(saved)
	state = saved
	return true

func start(node="P01",flags={}):
	if source.error or not book.has(node) or (not preview and (node!="P01" or not flags.is_empty())): return false
	return commit({"version":1,"preview":preview,"node":node,"flags":flags.duplicate(),"log":[],"visited":[],"ports":[],"route":book[node].get("route",""),"message":""})

func chapter_start(node,branch):
	if not preview or node not in ["A3-01","A4-01","A4-11"] or branch not in ["A","B","C"]: return false
	var future={"version":1,"preview":true,"node":node,"message":"","log":[],"route":"","visited":[],"ports":[],
		"fuel":arc.cfg.capacity,"flags":{"compass":true,"initial_system":"compass","machine_coords":true,
		"joined":branch!="C","together":branch!="C" and node!="A4-11","core_serial_recorded":branch=="C",
		"solar_coords":branch=="A" and node=="A4-11"}}
	arc.initialize(future)
	future.run.act=3 if node=="A3-01" else 4
	if node=="A4-11": future.run.path=branch
	return commit(future)

func commit(next):
	problem = ""
	if next.node=="A2-01": arc.initialize(next)
	if not next.has("run") and voyage.routes.has(next.node):
		problem = voyage.prepare(next,next.node)
		if problem: return false
	PlayRecord.identify(next)
	if not Storage.store(path,next):
		problem = "저장 실패   ·   진행 상태를 유지합니다."
		return false
	state = next
	return true

func options():
	if state.has("run"): return arc.options(state)
	# Only standalone previews without a prologue need a manual compass setting.
	if preview and state.node=="A2-04" and state.flags.has("initial_system"):
		return [{"label":"항해를 시작한다","target":"NAV_ACT2","key":"","mode":"","flags":{}}]
	if not voyage.routes.has(state.node):
		return voyage.available(book[state.node],state.flags).filter(func(o):return not o.get("full_only",false))
	var list=[]
	for id in state.ports:
		var opt={"label":book[id].title,"target":id,"key":"","mode":"","flags":{}}
		if voyage.routes[state.node].get("fuel",false):
			opt.cost=state.costs[id]
			if state.flags.compass:
				opt.label="항로 %d    /    필요 연료 %d" % [list.size()+1,opt.cost]
				opt.blocked=opt.cost>state.fuel
				if opt.blocked: opt.label+="    ·    연료 부족"
			else:
				opt.label="자동 항해    /    필요 연료 ?"
		list.append(opt)
	return list

func resolve(origin,index,success=true):
	if origin!=state.node or index<0 or index>=options().size(): return false
	var opt=options()[index]
	if opt.get("blocked",false):
		problem="연료가 부족합니다."
		return false
	if state.has("run"):
		var step=state.duplicate(true)
		arc.resolve(step,index,success)
		return commit(step)
	if not success and (not opt.has("port") or voyage.policy.get("count_failure")!=true):
		problem="플레이 실패   ·   결과 미확정"
		return false
	var next=state.duplicate(true)
	next.node=opt.target if success else state.route
	next.message=opt.get("success","") if success else opt.failure
	if opt.has("cost"):
		next.ports=[]
		next.costs={}
		next.erase("planet")
		if next.fuel<opt.cost:
			next.node="A2-DRIFT"
		else:
			next.planet=voyage.resource_index(randi_range(0,99))
		next.fuel=maxi(0,next.fuel-opt.cost)
	if opt.has("system"):
		if state.flags.has("initial_system"):
			problem="이미 장치를 획득했습니다."
			return false
		next.flags.initial_system=opt.system
		for device in book[origin].options:
			next.flags[device.system]=device.system==opt.system
	if success: next.flags.merge(opt.flags,true)
	if opt.has("port") and next.node==state.route:
		if success and next.has("fuel"):
			var rule=voyage.policy.fuel_trial
			var delta=rule.get("success_delta",{}).get(opt.key,0)
			next.fuel=clampi(next.fuel+delta,0,rule.capacity)
		next.visited.append(opt.port)
		next.ports=[]
	var log_text = opt.get("log_success" if success else "log_failure",next.message if next.message else book[origin].get("memory",""))
	next.log.append({"node":origin,"choice":opt.label,"key":opt.key,"success":success,"result":log_text})
	return commit(next)

# One optional run per arrival, independent of the story node and its choices.
func can_explore():
	return state.has("planet") and state.has("fuel") and (not state.has("run") or state.run.ending=="")

func explore(success,seconds,duration):
	if not can_explore(): return false
	if not is_finite(seconds) or not is_finite(duration) or seconds<0 or duration<=0:
		problem="탐험 시간을 확인할 수 없습니다."
		return false
	var cfg=voyage.policy.exploration
	var resource=cfg.resources[int(state.planet)]
	var progress=100 if success else mini(99,floori(seconds*100.0/duration))
	var band=0
	for threshold in cfg.thresholds:
		if progress>=threshold: band+=1
	var reward=int(resource.rewards[band])
	var next=state.duplicate(true)
	next.erase("planet")
	if next.has("run"): next.run.visits+=1
	next.fuel=mini(state.fuel+reward,voyage.policy.fuel_trial.capacity)
	var gain=next.fuel-state.fuel
	var summary="자원 %s   ·   %d%%   ·   연료 +%d" % [resource.name,progress,gain]
	if gain<reward: summary+="   (저장 한도 초과 %d)" % [reward-gain]
	if next.has("run"): summary+="   ·   잔량 %d → %d   ·   기회 소진"%[state.fuel,next.fuel]
	next.message="탐험 결과   ·   "+summary
	next.log.append({"node":state.node,"key":"PLANET-RUN","choice":"일반 행성 탐험","success":success,"result":summary,"thought":("끝까지 달렸지만 탱크에 빈자리가 없었다." if success and not gain else "지표 끝에서 돌아보니 내 발자국이 배까지 이어져 있었다." if success else "끝까지 닿지 못했다. 돌아올 때는 남은 연료부터 살폈다."),"progress":progress,"gain":gain})
	if next.has("run") and arc.cfg.legs.has(next.node) and arc.options(next).all(func(o):return o.blocked):
		arc.lose(next,summary+"  ·  출발 가능한 항로가 없다.")
	return commit(next)
