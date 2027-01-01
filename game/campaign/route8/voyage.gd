extends RefCounted
## One prologue device per voyage. Scene labels are never lookup keys.
const Gear = preload("res://campaign/route8/gear.gd")
var devices = Gear.catalogue()
var original_nodes = {}
const DATA = "res://data/campaign/route8.json"
const MODES = ["RUN", "FLAPPY", "SHOOTING"]
const FOOTHOLDS = {"wire":"miss","sea":"miss","bench":"slip","handle":"slip"}
const RETRY = ["first", "second", "solo", "ring", "shot", "fire"]
var data = {}
var error = ""
var s = {}

func _init():
	var source = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not (source is Dictionary and source.get("content") == "route8.1"):
		error = "항해 자료의 판본을 확인하세요."
		return
	data = source
	original_nodes = data.nodes
	if devices.size()!=4:
		error = "프롤로그 장치 목록을 확인하세요."
		return
	if data.pairs.size() != 8 or data.signals.size() != 17 or data.nodes.size() != 46:
		error = "항로 자료를 읽지 못했습니다."
		return
	for pair in data.pairs + [["33"]]:
		for key in pair:
			if not data.signals.has(key) or data.signals[key].id != event(key):
				error = "신호 자료 누락   " + key
				return
			if int(data.signals[key].get("planet_hour",0)) not in range(1,13):
				error = "행성 방향 누락   "+key
				return
			if key != "31" and not data.nodes.has(data.signals[key].entry):
				error = "진입 단계 누락   " + key
				return
	for node in data.nodes.values():
		var seen = []
		for action in node.actions:
			if action.key in seen or (not data.nodes.has(action.next) and action.next not in ["@record", "@exit", "route", "done"]):
				error = "사건 연결 오류   " + node.id
				return
			seen.append(action.key)
	reset("trial")

func reset(id,device="translator"):
	set_gear(device)
	s = {"run":id, "gear":device, "rev":0, "phase":"route", "i":1,
		"port":"", "offered":data.pairs[0].duplicate(), "chosen":[], "journal":[],
		"facts":[], "refs":[], "v":[0,0,0,0,0], "recent":[], "origins":[],
		"rep":0, "sites":[], "flags":{}, "chain":0, "longest":0, "modes":{},
		"return_to":"", "attempt":0, "ending":"", "post":[], "trail":[]}

func set_gear(device):
	data.nodes = Gear.variants(original_nodes,device)

# Each fixed signal leads towards a planet. Only the selected bearing is visible.
func planet_hour(port):
	if s.gear!="compass" or s.phase!="route" or port not in s.offered: return 0
	return int(data.signals[port].planet_hour)

func entry(port):
	if port=="16" and data.nodes.has("approach"): return "approach"
	return data.signals[port].entry

func event(k):
	return "2막-S" + k

func source():
	return data.nodes.get(s.phase, {})

func mode():
	return source().get("mode", "")

func moving():
	return mode() in MODES

func offers():
	if s.i == 5 and ("tow" in s.flags or "theft" in s.flags): return ["31"]
	if s.i == 8 and s.chain >= 2: return ["16","33"]
	return data.pairs[s.i - 1].duplicate()

func ranked(for_ending=false):
	var active = []
	var total = 0
	for i in s.v.size():
		total += s.v[i]
		if s.v[i] > 0: active.append(i)
	active.sort_custom(func(a,b):
		if s.v[a] == s.v[b]: return s.recent.rfind(a) > s.recent.rfind(b)
		return s.v[a] > s.v[b])
	if active.size() < 2: return active
	var count = 2 if (s.v[active[0]]-s.v[active[1]])*100 < total*15 else 1
	if for_ending:
		while count < active.size() and s.v[active[count]] == s.v[active[count-1]]:
			count += 1
	return active.slice(0,count)

func gain(index):
	if index == null: return
	var i = int(index)
	s.v[i] += 1
	s.recent.append(i)
	var origin = s.i if s.phase not in ["late","research","force"] else -1
	s.origins.append([i,origin,s.phase])

func thought(leaders):
	if leaders.is_empty(): return ""
	var lead = leaders[0]
	var f = s.flags
	match s.port:
		"26":
			if lead == 4: return "그날 모두를 살린 순서가 오늘은 왜 인사까지 정할까."
		"05":
			if lead == 4 and "story" in f: return "바람이 바뀌기 전엔 둘이 얼마나 가까웠을까."
		"17":
			if lead == 4 and "bench" in f: return "주인이 돌아올 때까지 저 그늘은 그대로일까."
		"21":
			if lead == 0 and "tow" in f: return "줄을 걸고 나서야 내 속도를 뒤쪽에 물었다."
		"31":
			if lead == 0 and "handed" in f: return "줄을 풀 때까지 뒤를 돌아봤다."
		"09":
			if lead == 3 and "line" in f: return "출구는 닫혔어도 그 손을 놓게 하고 싶진 않았다."
		"07":
			if lead == 0 and "video" in f: return "다음 배도 그 포대를 지나야 할 텐데."
		"16":
			if lead == 0 and "story" in f: return "바람이 다시 불어도 이번엔 둘이 함께일까."
			if lead == 0 and "listen" in f: return "그 둘의 인사를 다시 들으니 반가웠다."
	return ["아직 도울 수 있는 일이 있을까.","무사히 다음 길로 나갈 수 있을까.","내 몫은 내가 챙겨야 한다.","다음 방향도 내가 정하고 싶다.","놓친 단서가 더 있지 않을까."][lead]

func remember(n, label):
	s.refs.append({"visit":n,"label":label})

func done():
	var f = s.flags
	if s.i == 5:
		if "tow" in f: remember(4,"견인 약속과 인계" if "handed" in f else "줄을 걸었던 기록")
		if "theft" in f: remember(4,"유도기 분리 기록")
	if s.i == 8:
		if "video" in f and s.port == "16": remember(7,"선장의 첫 사격 영상")
		if "listen" in f: remember(2,"인사 녹음 허락")
		if "keep" in f:
			f.mail = true
			s.facts.append("04시 12분. 모래 유입으로 펌프가 가동됐다는 점검 기록이 도착했다.")
			remember(7,"04시 08분의 요구와 거절")
		if "retract" in f: remember(7,"요구와 철회")
	if not s.modes.has(str(s.i)): s.chain = 0
	var leaders = ranked()
	s.journal.append({"visit":s.i, "id":event(s.port), "title":data.signals[s.port].location,
		"facts":s.facts.duplicate(), "leaders":leaders, "thought":thought(leaders),
		"refs":s.refs.duplicate(true), "rep":s.rep, "protected":s.sites.size(), "score":s.v.duplicate()})
	s.phase = "result"

func advance():
	if s.i == 8:
		s.phase = "late"
		return
	s.i += 1
	s.phase = "route"
	s.port = ""
	s.offered = offers()
	s.facts = []
	s.refs = []
	s.attempt = 0

func enter(node):
	s.phase = node
	if moving() and not s.modes.has(str(s.i)):
		s.modes[str(s.i)] = mode()
		s.chain += 1
		s.longest = maxi(s.chain,s.longest)

func depart(key):
	s.port = key
	var closed = s.offered.duplicate()
	closed.erase(key)
	s.chosen.append({"event":event(key),"shown":s.offered.duplicate(),"closed":closed})
	if s.i == 8 and "video" in s.flags and key != "16": s.flags.videoExpired = true
	if key != "31":
		enter(entry(key))
	elif "theft" in s.flags:
		s.facts.append("지름길로 수로를 통과했다.")
		enter("31")
	else:
		enter("first" if "tow" in s.flags else "solo")

func option(key,label,help=""):
	return {"key":key,"text":label,"help":help}

func can_recover():
	return s.phase in FOOTHOLDS and s.attempt == 0

func choices():
	var p = s.phase
	if p=="settle":
		var replies = source().actions.duplicate(true)
		replies[0].key = "repair"
		replies[0].flags.append("repair")
		replies[0].fact = "펌프 대신 수리 자료를 받았다. 청구 기록은 남겼다."
		return replies
	if not source().is_empty(): return source().actions
	match p:
		"route":
			var list = []
			for k in s.offered:
				var info = data.signals[k]
				var tip = info.mode
				if s.offered.size() == 1: tip = "두 척의 수로  ·  회피 비행" if "tow" in s.flags else "유도기 지름길  ·  자동 통과"
				list.append(option(k,info.name,tip))
			return list
		"footing":
			var field = s.return_to in ["bench","handle"]
			var again = "전선을 짚고 다시 뛴다"
			if field: again = "기계의 손을 잡고 다시 오른다" if "gift" in s.trail else "단단한 흙을 밟고 다시 오른다"
			if s.return_to=="sea": again = "물방울을 감싸고 다시 건넌다"
			return [option("climb",again,"같은 구간을 한 번 더 시도한다."),option("withdraw","고맙다고 인사하고 배로 돌아간다" if field and "gift" in s.trail else "여기서 돌아간다")]
		"result":
			var label = "다음 신호 확인"
			if s.i == 8: label = "여덟 번째 기록 닫기"
			if s.i == 7 and "claim" in s.flags: label = "출발 전 교신"
			return [option("next",label)]
		"retry":
			if s.attempt >= 2: return [option("end","마지막 기록을 펼친다")]
			return [option("again","이 구간부터 다시 시작"),option("end","재도전을 포기한다")]
		"lost": return [option("blank","다음 장을 넘긴다")]
		"blank": return [option("black","닫기")]
		"late": return [option("s61","여덟 척의 파형을 포갠다"),option("s37","송신탑에서 간격을 잰다"),option("skip","분석을 건너뛴다")]
		"research": return [option("ready","차단 순서를 기록한다"),option("stop","자료를 덮는다")]
		"force": return [option("reject","힘을 거절하고 방향을 잡는다"),option("hold","대답을 미루고 방향만 잰다"),option("accept","위험을 알고 힘을 받는다")]
		"arrive": return [option("look","창밖을 본다")]
		"end": return [option("review","이번 항해를 다시 읽는다"),option("finish","기록을 닫는다")]
		"review": return [option("finish","기록을 닫는다")]
	return []

func resolve_node(a):
	var f = s.flags
	gain(a.trait)
	s.rep += int(a.rep)
	for tag in a.flags:
		if tag in ["protect","protect21"]:
			var id = event("21" if tag == "protect21" else s.port)
			if not s.sites.has(id): s.sites.append(id)
		else:
			f[tag] = true
	if s.phase=="shot" and a.key=="clear" and "cushion8" in f:
		enter("fire")
		return
	if s.phase == "settle":
		s.post.append(a.fact)
		advance()
		return
	if a.fact: s.facts.append(a.fact)
	var dest = a.next
	if dest == "@exit":
		var hits = int("post1" in f) + int("post2" in f)
		dest = ["loose","ring","handoff"][hits]
	if dest == "@record":
		dest = "listen" if "record" in f else ("echo" if s.gear=="stabilizer" else "done")
	if dest == "done": done()
	else: enter(dest)

func proceed(key, expected=-1):
	if expected >= 0 and expected != s.rev: return false
	var p = s.phase
	var f = s.flags
	var pick = {}
	for item in choices():
		if item.key == key: pick = item
	# Replay pre-0.13 saves that asked for the operating log only.
	if p=="settle" and key=="keep": pick = source().actions[0]
	if key=="absorb" and Gear.protected(s):
		s.rev += 1
		s.trail.append(key)
		f[Gear.cushion_id(p)] = true
		s.facts.append("보조 추진기가 첫 충격을 막았다.")
		return true
	if pick.is_empty() and not (key == "stumble" and can_recover() or key == "wreck" and p in RETRY or p == "late" and key == "fail"):
		return false
	s.rev += 1
	s.trail.append(key)
	if key == "stumble":
		s.return_to = p
		s.phase = "footing"
	elif p == "footing":
		var path = s.return_to
		s.return_to = ""
		s.attempt = 1
		enter(path)
		if key == "withdraw":
			for action in source().actions:
				if action.key == FOOTHOLDS[path]:
					resolve_node(action)
					break
	elif key == "wreck":
		s.return_to = p
		s.phase = "retry"
	elif p == "retry":
		if key == "end":
			s.ending = "귀환 실패"
			s.phase = "lost"
		else:
			s.attempt += 1
			s.phase = s.return_to
			s.return_to = ""
	elif p == "route": depart(key)
	elif p == "result":
		if s.i == 7 and "claim" in f: s.phase = "settle"
		else: advance()
	elif not source().is_empty(): resolve_node(pick)
	elif p == "late":
		if key in ["s37","fail"]: gain(4)
		f.track = key == "s37" and "harm" in f
		f.analyzed = key in ["s61","s37"]
		s.post.append({"s61":"여덟 줄의 파형이 같은 곳에서 멎었다.","s37":"가해 뒤 남은 신호를 따라갔다." if f.track else "신호 전후의 간격을 쟀다.","skip":"분석을 건너뛰었다.","fail":"측정 창을 놓쳤다."}[key])
		s.phase = "research" if f.analyzed and "glyph" in f else "force"
	elif p == "research":
		if key == "ready":
			f.ready = true
			gain(4)
		s.post.append("수신 간격 옆에 차단 순서를 적었다." if "ready" in f else "자료를 덮었다.")
		s.phase = "force"
	elif p == "force":
		f.pact = key == "accept"
		gain({"accept":2,"hold":4,"reject":3}[key])
		if f.pact: s.rep -= 1
		s.post.append({"accept":"지구가 위험해질 수 있음을 알고 힘을 받았다.","reject":"힘을 거절하고 직접 귀환 방향을 잡았다.","hold":"대답을 미루고 방향만 쟀다."}[key])
		s.phase = "arrive"
	elif p == "arrive":
		var eligible = ranked(true)
		s.ending = "노멀"
		if f.pact:
			if 2 in eligible and "harm" in f and f.track: s.ending = "다크"
		elif 0 in eligible and "ready" in f and s.sites.size() >= 2:
			s.ending = "진"
		s.phase = "end"
	else:
		s.phase = key
	return true

func summary():
	return {"phase":s.phase,"visit":s.i,"event":event(s.port) if s.port else null,
		"completed":s.journal.size(),"reputation":s.rep,"protection":s.sites,
		"traits":s.v,"actions":s.modes.size(),"longest":s.longest,"ending":s.ending}
