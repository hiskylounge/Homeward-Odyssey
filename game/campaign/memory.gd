extends RefCounted
# Only consult committed rows. Do not use today's companion or disposition to
# rewrite an earlier entry. Old version-1 saves may have only choice and result.
static func last(s,id):
	for i in range(s.log.size()-1,-1,-1):
		var entry=s.log[i]
		if entry.node==id and entry.get("key")!="PLANET-RUN": return entry
	return {}

static func chose(s,key):
	for row in s.log:
		if row.get("key")==key and row.get("success",false): return true
	return false

const VOICE={
	"이타성":["집에 돌아가면 먼저 묻고 싶다. 그동안 잘 지냈느냐고.","창 아래 작은 배 하나까지 무사히 건너는 걸 보고 싶다.","손을 내밀 수 있는 동안은 저들도 내 이웃이다."],
	"자기 보존":["기억 속 현관까지 딱 한 걸음만 더 버티자.","여기서 살아나가야 다시 문을 두드릴 수 있다.","돌아가고 싶어서 버텼다. 이제는 살아서 내일을 보고 싶다."],
	"탐구심":["모르는 것들을 적다 보니 집에 가서 들려줄 이야기가 늘었다.","알아낸 게 늘어날수록 내 이름 옆에 물음표가 늘었다.","이제 한 가지는 직접 확인하고 싶다. 나는 어떤 내일을 만들 수 있을까."],
	"자주성":["목적지를 찾는 건 기계가 할 수 있다. 거기까지 어떻게 갈지는 내가 정한다.","누가 나를 뭐라 부르든 조종간은 내 손에 있다.","기억은 내가 고르지 못했다. 오늘 내린 결정은 내 것이다."],
	"냉혹함":["몇 번을 망설여도 결국 저 문까지 가려면 대가를 치러야 한다.","내 앞을 막던 이들을 하나씩 세다가 그만뒀다.","얼마나 많은 것들을 두고 왔는지 이제 와서 따져 무슨 소용일까."]
}

static func voice(s,beat):
	for i in range(s.log.size()-1,-1,-1):
		var trait_list=s.log[i].get("traits",[])
		if trait_list and VOICE.has(trait_list[0]): return VOICE[trait_list[0]][beat]
	return ""

# Responses reflect both the attempted action and its actual outcome.
static func partner(s,id,o,won):
	if not s.flags.together: return ""
	var first=o.get("choice")=="기본 1"
	match id:
		"2막-S01":
			if not first: return "“저기 봐. 뒤에서 오던 배가 불빛을 찾았어.”"
			return "“우리가 뜰 수 있으면 내가 잠깐 길을 비춰 줄게.”" if won else "“놓쳤어도 괜찮아. 날개부터 살펴보자.”"
		"2막-S07":
			if first: return "“저쪽에서도 우릴 보고 손을 흔들어!”" if won else "“당기던 줄을 놓지 않았잖아. 나도 봤어.”"
			if o.choice=="X01-03": return "“다음에 저 배가 멈추면 어떡하지?”"
		"2막-S08":
			if first and not won: return "“대신 내가 주파수를 열어 둘게. 길을 잃은 배가 있을 거야.”"
		"2막-S10":
			if first: return "“드릴이 멎었는데도 떨고 있어. 진짜 살아 있나 봐.”" if won else "“떠나야 해. 저 소리는 내가 기억해 둘게.”"
		"2막-S21":
			if not first: return "“다음에 우리가 저쪽에서 호스를 잡게 되면 어쩌지?”"
			if not s.run.has("reply"): return "“연료가 넘어간다. 시동이 걸리면 좋겠어.”"
			return "“그날 네가 내게 문을 열어 줬을 때가 생각나.”" if s.run.reply==0 else "“이번엔 네가 먼저 건넸네.”"
		"2막-S25":
			return "“나도 언젠가 네 이름을 지우게 될까?”" if first else "“그럼 내일은 어디에 넣을까?”"
		"3막-S43":
			if not won: return "“혼자 나오는 동안 네 배가 보였어. 얼마나 안심했는지 몰라.”"
			return "“날 데리러 저 좁은 곳까지 온 거야?”" if first else "“난 무사해. 옆방에서도 대답이 왔으면 좋겠어.”"
		"3막-S51": return "“지금부터는 내가 앞을 볼게. 천천히 숨 쉬어.”"
		"4막-S66":
			if first: return "“간발의 차이였어. 네가 쏘는 걸 바로 옆에서 봤어.”" if won else "“나도 들어왔어. 협곡 안쪽에 있어.”"
		"4막-S71":
			if o.choice=="기본 2": return "“……그래. 네가 부탁한 거, 잊지 않을게.”"
			if o.choice=="기본 3": return "“조금만 더 이대로 있어 줘.”"
		"4막-S75":
			if first: return "“손에서 피가 나잖아. 내가 감아 줄게.”"
			if o.choice=="기본 3": return "“당분간은 건너편에 앉을게.”"
	return ""

static func annotate(s,row,o,event,phase):
	if not event: return
	var reply=partner(s,row.node,o,row.success)
	if reply: row.reply=reply
	if phase=="" and event.has("thought"): row.thought=event.thought

static func outcome(row):
	# Resource figures belong on the instruments and the detailed report.
	return row.get("result","").get_slice("  ·  ",0).get_slice("  /  ",0).strip_edges()

static func echo(s,ids):
	for id in ids:
		var row=last(s,id)
		if row and outcome(row): return outcome(row)
	return ""

# Select a lived moment that led to this ending. Never infer an encounter
# from a mark which several different events can award.
static func milestone(s,kind):
	var keys={
		"true":["2막-S16 / 관찰","2막-S28 / 기본 3","2막-S29 / 관찰"],
		"dark":["2막-S10 / X03-01","2막-S11 / 기본 2","2막-S13 / 기본 2","2막-S21 / 기본 2"],
		"exp":["2막-S02 / EX05-1","2막-S27 / 기본 2"],
		"machine":["3막-S48 / 기본 3","3막-S54 / 기본 2"],
		"rock":["3막-S58 / 기본 1"]
	}
	for entry in s.log:
		if entry.get("key","") in keys.get(kind,[]) and entry.success:
			return outcome(entry)
	if kind in ["normal","bad"]:
		for entry in s.log:
			if entry.node.begins_with("2막-") and entry.get("key")!="PLANET-RUN" and entry.get("thought",""):
				return outcome(entry) if outcome(entry) else entry.thought
	return ""

static func epilogue(s,scene):
	var kind=s.run.ending
	var result=[]
	var recollection=""
	match kind:
		"true":
			recollection=echo(s,["E01"])
			result.append(["","위에서 한꺼번에 나를 부른다.\n적어 둔 순서대로 마지막 채널을 닫고 내 숨이 돌아올 때까지 기다린다."])
		"dark":
			recollection=echo(s,["4막-S76"])
			result.append(["","좌표를 실은 내 대답이 별과 별 사이에서 수천 번 되풀이된다. 아까까지 멀던 목소리들이 이제 바로 내 뒤에 있다."])
		"rock":
			recollection=echo(s,["4막-S84","3막-S58"])
			result.append(["","지구의 불빛이 뒤창에서 사라질 때, 선체에 익숙한 진동이 전해진다. 이번에는 내가 먼저 같은 박자로 답한다."])
		"machine":
			recollection=echo(s,["E02"])
			result.append(["","병동에서 눈을 뜬다. 한동안 손을 폈다 쥐었다 한다. 누가 가르쳐 주지도 않았는데 손이 저절로 인사를 한다."])
		"exp":
			recollection=echo(s,["CONTACT","E03"])
			result.append(["","접선 지점의 등불이 초록색으로 바뀐다. 내가 보낸 번호로 잠금장치가 열렸다가 등 뒤에서 다시 닫힌다."])
		"bad":
			var failure=s.run.loss
			var latest=s.log.back() if s.log else {}
			# Losing the next route can follow a successful encounter.
			if latest.get("node") in ["CROSS","A2-03"] or latest.get("node","").begins_with("A4-"):
				result.append(["","마지막으로 하려던 일은 하나였다.\n"+latest.choice])
			elif latest and latest.get("node","").contains("막-S"):
				recollection=outcome(latest)
			if failure: result.append(["마지막 수신",failure])
		"normal":
			recollection=echo(s,["A4-08J-R","A4-08N-F","M4-검문","A3-PHOTO"])
			result.append(["","창에 비친 내 손을 사진 위에 맞춰 본다. 그날의 손과는 다르다. 그래도 현관 앞에서 할 말만큼은 오래전에 정했다."])
	var earlier=milestone(s,kind)
	if earlier and earlier!=recollection:
		recollection=earlier+("\n"+recollection if recollection else "")
	if recollection: result.push_front(["항해 일지",recollection])
	result.append(["",scene.body])
	return result
