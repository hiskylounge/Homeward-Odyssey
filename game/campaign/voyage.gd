extends RefCounted

var routes = {}
var policy = {}
var events = {}

func populate(source, book, preview):
	if source.error: return
	routes = source.load_section("navigation",["act2","act4"] if preview else ["act4"])
	events = source.load_section("sub",["act2","act3","act4"])
	policy = source.read("navigation/rules")
	if source.error: return
	if not policy.get("candidates_by_act") is Dictionary:
		source.error = "navigation/rules.json 막별 후보 설정 오류"
		return
	for key in ["repeat","show_remaining","count_failure"]:
		if not policy.get(key) is bool:
			source.error = "navigation/rules.json 항해 설정 오류 " + key
			return
	if preview and (not valid_fuel_rules() or not valid_exploration()):
		source.error = "navigation/rules.json 시험 연료 설정 오류"
		return
	for id in routes:
		var route = routes[id]
		if (not policy.candidates_by_act.has(route.get("act")) or book.has(id)
				or not book.has(route.get("exit")) or not route.get("events") is Array
				or not (route.get("count") is float or route.get("count") is int)
				or route.count<1 or int(route.count)!=route.count
				or (not policy.repeat and route.events.size()<route.count)):
			source.error = id + " 항로 설정 오류"
			return
		book[id] = {"title":route.get("title"),"body":route.get("body"),"options":[]}
		for port in route.events:
			if not events.has(port) or book.has(port) or not events[port].get("options") is Array or not events[port].get("title") is String or not events[port].get("body") is String:
				source.error = id + " 항로의 사건 ID 오류 " + str(port)
				return
			var event = events[port]
			book[port] = {"title":event.title,"body":event.body,"options":[],"route":id}
			for row in event.options:
				# Conditional negotiation remains data only until its rules are agreed.
				if not row is Dictionary or not row.has_all(["label","mode","phase","key","success","failure","companion"]):
					source.error = port + " 선택지 데이터 오류"
					return
				if row.get("pending",false): continue
				if row.mode == "협상" or (row.phase!="첫 선택" and not row.get("follow_up",false)):
					source.error = port + " 선택지 발동 조건을 연결해야 합니다."
					return
				var opt = row.duplicate()
				var node = port
				if row.get("follow_up",false):
					node += "-after"
					if not book.has(node):
						book[node] = {"title":event.title,"body":row.phase,"options":[],"route":id}
				opt.target = port+"-after" if row.get("opens_follow_up",false) else id
				opt.port = port
				opt.flags = {}
				if opt.mode == "선택": opt.mode = ""
				book[node].options.append(opt)

func available(scene, flags):
	var result = []
	for opt in scene.options:
		match opt.get("companion","공통"):
			"공통": result.append(opt)
			"동행 중":
				if flags.get("together")==true: result.append(opt)
			"미합류":
				if flags.get("joined")==false: result.append(opt)
	return result

func valid_fuel_rules():
	var rule = policy.get("fuel_trial")
	if not rule is Dictionary or not rule.get("costs") is Array or rule.costs.is_empty(): return false
	for n in [rule.get("start"),rule.get("capacity")] + rule.costs:
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or n < 1 or int(n)!=n: return false
	return rule.start<=rule.capacity

func valid_exploration():
	var cfg=policy.get("exploration")
	if not cfg is Dictionary or not cfg.get("resources") is Array or not cfg.get("thresholds") is Array: return false
	var last=0
	for threshold in cfg.thresholds:
		if typeof(threshold) not in [TYPE_FLOAT,TYPE_INT] or threshold<=last or threshold>100: return false
		last=threshold
	var total=0
	for row in cfg.resources:
		if not row is Dictionary or not row.get("name") is String or not row.get("rewards") is Array: return false
		if row.rewards.size()!=cfg.thresholds.size()+1: return false
		for n in row.rewards+[row.get("weight")]:
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or n<0 or int(n)!=n: return false
		total+=row.weight
	return last==100 and total==100

func resource_index(roll):
	var rows=policy.exploration.resources
	for i in rows.size():
		roll-=rows[i].weight
		if roll<0: return i
	return -1

func prepare(next, id):
	var route = routes[id]
	if next.get("route","")!=id:
		next.route = id
		next.ports = []
		next.visited = []
		if route.get("fuel",false):
			if not next.flags.get("compass") is bool: return "나침반 상태가 없습니다."
			next.fuel = policy.fuel_trial.start
			next.costs = {}
	if next.visited.size()>=route.count:
		next.node = route.exit
		next.ports = []
		return ""
	if route.get("requires_companion_state",false) and not next.flags.has("joined"):
		return "동행 상태를 먼저 확인해야 합니다."
	if not next.ports.is_empty(): return ""
	var limit = policy.candidates_by_act[route.act]
	if limit==null: limit = policy.get("default_candidates")
	if not (limit is float or limit is int) or limit<1 or int(limit)!=limit:
		return "항로 후보 규칙 결정 대기 중"
	var pool = route.events.duplicate()
	if not policy.repeat:
		for port in next.visited: pool.erase(port)
	if pool.is_empty() or (pool.size()<limit and policy.get("show_remaining")!=true):
		return "남은 후보 처리 방식 결정 대기 중"
	pool.shuffle()
	if route.get("fuel",false) and not next.flags.compass: limit = 1
	next.ports = pool.slice(0,int(limit))
	if route.get("fuel",false):
		for port in next.ports:
			next.costs[port] = policy.fuel_trial.costs.pick_random()
	return ""

func valid_checkpoint(saved, book):
	var id = saved.get("route","")
	if not routes.has(id):
		return id=="" and saved.ports.is_empty() and saved.visited.is_empty() and not routes.has(saved.node) and not book[saved.node].has("route")
	var route = routes[id]
	if route.get("fuel",false):
		if not saved.flags.get("compass") is bool or not saved.get("costs") is Dictionary: return false
		if saved.has("planet"):
			var index=saved.planet
			if typeof(index) not in [TYPE_INT,TYPE_FLOAT] or index!=int(index) or index<0 or index>=policy.exploration.resources.size(): return false
			if saved.node=="A2-DRIFT": return false
		var fuel = saved.get("fuel")
		if typeof(fuel) not in [TYPE_INT,TYPE_FLOAT] or fuel<0 or fuel>policy.fuel_trial.capacity or int(fuel)!=fuel: return false
		if saved.node==id:
			if not saved.flags.compass and saved.ports.size()!=1: return false
			for port in saved.ports:
				if saved.costs.get(port) not in policy.fuel_trial.costs: return false
		elif not saved.ports.is_empty(): return false
	if route.get("requires_companion_state",false) and not saved.flags.has("joined"): return false
	if routes.has(saved.node) and (saved.node!=id or saved.ports.is_empty() or saved.visited.size()>=route.count): return false
	if book[saved.node].get("route",id)!=id: return false
	var seen = {}
	for port in saved.ports + saved.visited:
		if port not in route.events or (not policy.repeat and seen.has(port)): return false
		seen[port] = true
	return true
