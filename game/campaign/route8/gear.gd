extends RefCounted
## Keep P03's item identities shared. Its campaign and the eight-visit scenario
## use different travel rules. Only the latter gets these encounter variants.
const PROLOGUE = "res://data/story/main/prologue.json"
const GEAR = {
	"translator":["번역기","낯선 말에 답하고 뒤 배와 방향을 맞춘다.","물결에 섞인 두 목소리를 들을 수 있다. 가까이 가면 무슨 일이 있었는지 묻거나, 인사를 녹음해도 좋을지 물을 수 있다.","견인할 때 구령을 부탁하면 안내음보다 늦게 방향을 듣는다."],
	"compass":["성간 나침반","진입로를 미리 살펴 통과할 길을 고른다.","신호를 고르기 전에 비행 경로와 위험을 읽는다. 좁은 수로 위쪽에서 두 척이 지날 길을 찾을 수 있다.","높은 길은 크게 오르내릴 필요가 없지만 입구가 좁다."],
	"stabilizer":["정신 안정 장치","겹친 소리를 가려내고 수신 기록과 맞춰 본다.","바람 속에 묻힌 작은 진동을 좇는다. 견인할 때는 뒤 배가 줄을 당기는 순간에 맞춰 방향을 틀 수 있다.","줄의 소리에 집중하는 동안 미리 울리는 안내음은 꺼진다."],
	"booster":["보조 추진기","충격에 대비하거나 먼저 분사해 고도를 바꾼다.","이동 비행마다 첫 충격을 한 번 막아 준다. 좁은 수로에서 미리 상승하거나 포대 아래로 진입할 수도 있다.","먼저 분사하면 그 비행의 완충을 잃는다. 현지 구조와 달리기는 직접 해낸다."]
}
const FIELD = {
	"compass":{"key":"furrow","name":"낮은 고랑","signal":"나침반 바늘이 낮은 고랑 쪽에서 떨린다.","action":"고랑의 금속 반응을 따라간다","help":"낮게 패인 물길을 건너 능선으로 오른다.","result":"바퀴 자국 두 줄이 능선에서 갈라졌다."},
	"stabilizer":{"key":"knock","name":"울타리","signal":"바람 소리를 걷어 내자 울타리 쪽에서 짧은 두드림이 들린다.","action":"두드리는 소리를 따라 울타리까지 간다","help":"진동이 잡히는 울타리 끝까지 둑을 달린다.","result":"바람이 멎자 울타리를 두드리던 고리도 멎었다."},
	"booster":{"key":"upper","name":"윗밭","signal":"턱 너머로 수로가 보인다. 추진기를 짧게 쓰면 윗밭에 내릴 수 있다.","action":"턱 위로 날아가 윗밭을 살핀다","help":"착륙한 뒤에는 직접 뛰어 두 물길을 확인한다.","result":"윗밭의 두 물길 중 한쪽에만 물이 흐른다."}
}
const TOW = {
	"compass":{"key":"high","signal":"나침반이 위쪽 물길을 짚는다. “입구만 넘으면 저희도 그 높이로 따라갈 수 있어요.”","action":"입구부터 위쪽 물길로 이끈다","help":"첫 표지는 좁다. 두 번째도 비슷한 높이에 있다.","result":"두 척이 위쪽 물길로 가기로 했다."},
	"stabilizer":{"key":"tension","signal":"예고음에 뒤 배의 신호가 겹친다. 줄을 쥐니 손끝에 짧은 떨림이 온다.","action":"예고음을 끄고 줄이 당기는 순간을 듣는다","help":"화면의 표지는 그대로다. 장력이 걸릴 때 위로 꺾는다.","result":"안내음을 끄고 줄이 당길 때 꺾기로 했다."},
	"booster":{"key":"burst","signal":"첫 표지를 지나자마자 물길이 위로 꺾인다. “그때 저희도 엔진을 올릴게요.”","action":"첫 표지 직후에 한 번 위로 분사한다","help":"이번 비행의 완충을 포기한다. 분사 뒤 고도는 직접 맞춘다.","result":"완충을 끄고 첫 표지 뒤에 상승 분사를 예약했다."}
}
const SCANS = {
	"26":"광장 자동 접근","30":"공방 자동 접근","05":"운반 시 바위 2곳","03":"추적 시 장애물 3곳",
	"17":"탐험 시 둑길","19":"자동 접근","21":"견인 시 다음 수로 회피","11":"교전 또는 회피",
	"31":"수로 회피","32":"자동 접근","09":"이탈 시 도보","20":"자동 접근",
	"07":"돌풍 회피 또는 도보","18":"자동 접근","16":"포대 교전","04":"도보 또는 회피","33":"자동 접근"
}

static func catalogue():
	var items = {}
	var story = JSON.parse_string(FileAccess.get_file_as_string(PROLOGUE))
	if not story is Dictionary: return items
	for item in story["P03-OPEN"].options:
		if item.system in GEAR and GEAR[item.system][0] == item.label:
			items[item.system] = item.label
	return items

static func action(key,label,hint,dest,fact,flags=[]):
	return {"key":key,"text":label,"help":hint,"next":dest,"fact":fact,"trait":null,"rep":0,"flags":flags}

static func variants(original,gear):
	if gear == "translator": return original
	var nodes = original.duplicate()
	for k in ["05","sea","explore","bench","rig","21"]:
		nodes[k] = original[k].duplicate(true)
	var sea = nodes["05"]
	sea.title = "파도가 닿지 않는 곳"
	sea.body = "물이 빠진 웅덩이에서 작은 방울 하나가 바다 쪽으로 튀어 오른다. 바위 너머에서 큰 파도가 같은 박자로 일렁인다. 곧 웅덩이가 마른다."
	sea.actions[0].help = "바위를 넘다 놓칠 수 있다. 무사히 닿으면 바로 앞에서 둘이 만난다."
	sea.actions[1].help = "물살을 타고 멀리서 두 물결이 만난다."
	nodes.sea.actions[0].next = "done"
	var field = FIELD[gear]
	nodes.explore.body = field.signal+" 반대편 둔덕에는 바구니 손잡이가 떨어져 있다. 한 곳만 다녀올 여유가 있다."
	nodes.explore.actions[0] = action(field.key,field.action,field.help,"bench",field.name+" 쪽으로 향했다.")
	nodes.bench.title = field.name+"까지"
	nodes.bench.body = field.help
	nodes.bench.actions[0] = action("ok","목표 도착","","done",field.result,[field.key])
	nodes.bench.actions[1].fact = field.name+"에 닿기 전에 발을 헛디뎠다."
	var tow = TOW[gear]
	nodes["21"].actions[0].text = "“두 척이 함께 지날 방법을 찾아볼게요.”"
	nodes.rig.title = "두 번째 표지까지"
	nodes.rig.body = tow.signal
	nodes.rig.actions[0] = action(tow.key,tow.action,tow.help,"done",tow.result+" 정거장 길은 닫혔다.",["tow",tow.key])
	nodes.rig.actions[0].trait = 0
	nodes.rig.actions[1].help = "낮은 표지를 지나 높은 표지로 오른다."+(" 첫 충격을 한 번 막는다." if gear=="booster" else "")
	if gear == "stabilizer":
		nodes.echo = {"id":"echo","title":"방금 두 번 울렸나?","body":"글자와 수신 간격을 적고 나자 끝음이 한 번 더 들린 듯하다. 정신 안정 장치에 방금 들은 소리가 남아 있다.","mode":"","actions":[
			action("compare","마지막 울림을 수신 기록과 맞춰 본다","내가 들은 박자와 저장된 파형을 겹쳐 본다.","done","끝음은 두 번 들린 듯했지만 기록에는 한 번만 남았다.",["compare"]),
			action("leave_echo","두 번 들린 느낌만 적고 떠난다","수신 기록을 다시 열지 않는다.","done","두 번 들린 느낌을 그대로 적었다.")]}
	else:
		var outer = gear=="compass"
		var detour = action("outer","외곽으로 돌아서 포대에 접근한다","비행이 길어진다. 포격 사이에 반격할 시간이 더 생긴다.","shot","포대 외곽으로 돌아갔다.",["outer"])
		var dive = action("dive","아래로 분사해 첫 사선 밑으로 들어간다","이번에는 완충이 없다. 첫 탄이 지나간 뒤 직접 반격한다.","shot","아래로 분사해 포대 밑으로 진입했다.",["dive"])
		nodes.approach = {"id":"approach","title":"포대가 이쪽을 겨눈다","body":"수백 년 전에 끝난 문장 뒤로 글자가 하나 더 깜빡인다. "+("나침반이 포대 바깥으로 긴 호를 그린다. 어느 쪽으로 가도 포대를 뚫어야 한다." if outer else "첫 포격은 위로 온다. 추진기를 한 번 쓸 수 있다."),"mode":"","actions":[
			detour if outer else dive,action("front","정면으로 돌파한다","직접 첫 탄을 피하고 세 발을 맞힌다."+("" if outer else " 첫 피격은 완충기가 막는다."),"shot","정면으로 진입했다.")]}
	return nodes

static func cushion_id(phase):
	if phase in ["first","second","solo","ring"]: return "cushion5"
	if phase in ["shot","fire"]: return "cushion8"
	return ""

static func protected(s):
	var k = cushion_id(s.phase)
	return s.gear=="booster" and k!="" and not s.flags.has(k) and not s.flags.has("burst" if k=="cushion5" else "dive")
