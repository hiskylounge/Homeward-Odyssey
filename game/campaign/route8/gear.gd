extends RefCounted
## Keep P03's item identities shared. Its campaign and the eight-visit scenario
## use different travel rules. Only the latter gets these encounter variants.
const PROLOGUE = "res://data/story/main/prologue.json"
const GEAR = {
	"translator":["번역기","낯선 말에 답하고 뒤 배와 방향을 맞춘다.","물결에 섞인 두 목소리를 들을 수 있다. 가까이 가면 무슨 일이 있었는지 묻거나, 인사를 녹음해도 좋을지 물을 수 있다.","견인할 때 구령을 부탁하면 안내음보다 늦게 방향을 듣는다."],
	"compass":["성간 나침반","다음 행성의 위치를 알려 준다.","다음 행성이 내 배에서 어느 방향에 있는지 보여 준다.",""],
	"stabilizer":["정신 안정 장치","겹친 소리를 가려내고 수신 기록과 맞춰 본다.","바람 속에 묻힌 작은 진동을 좇는다. 견인할 때는 뒤 배가 줄을 당기는 순간에 맞춰 방향을 틀 수 있다.","줄의 소리에 집중하는 동안 미리 울리는 안내음은 꺼진다."],
	"booster":["보조 추진기","충격에 대비하거나 먼저 분사해 고도를 바꾼다.","이동 비행마다 첫 충격을 한 번 막아 준다. 좁은 수로에서 미리 상승하거나 포대 아래로 진입할 수도 있다.","먼저 분사하면 그 비행의 완충을 잃는다. 현지 구조와 달리기는 직접 해낸다."]
}
const FIELD = {
	"stabilizer":{"key":"knock","name":"울타리","signal":"바람 소리를 걷어 내자 울타리 쪽에서 짧은 두드림이 들린다.","action":"두드리는 소리를 따라 울타리까지 간다","help":"진동이 잡히는 울타리 끝까지 둑을 달린다.","result":"바람이 멎자 울타리를 두드리던 고리도 멎었다."},
	"booster":{"key":"upper","name":"윗밭","signal":"턱 너머로 수로가 보인다. 추진기를 짧게 쓰면 윗밭에 내릴 수 있다.","action":"턱 위로 날아가 윗밭을 살핀다","help":"착륙한 뒤에는 직접 뛰어 두 물길을 확인한다.","result":"윗밭의 두 물길 중 한쪽에만 물이 흐른다."}
}
const TOW = {
	"stabilizer":{"key":"tension","signal":"예고음에 뒤 배의 신호가 겹친다. 줄을 쥐니 손끝에 짧은 떨림이 온다.","action":"예고음을 끄고 줄이 당기는 순간을 듣는다","help":"화면의 표지는 그대로다. 장력이 걸릴 때 위로 꺾는다.","result":"안내음을 끄고 줄이 당길 때 꺾기로 했다."},
	"booster":{"key":"burst","signal":"첫 표지를 지나자마자 물길이 위로 꺾인다. “그때 저희도 엔진을 올릴게요.”","action":"첫 표지 직후에 한 번 위로 분사한다","help":"이번 비행의 완충을 포기한다. 분사 뒤 고도는 직접 맞춘다.","result":"완충을 끄고 첫 표지 뒤에 상승 분사를 예약했다."}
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
	nodes["21"].actions[0].text = "“두 척이 함께 지날 방법을 찾아볼게요.”"
	nodes.rig.title = "두 번째 표지까지"
	nodes.rig.actions[1].help = "낮은 표지를 지나 높은 표지로 오른다."+(" 첫 충격을 한 번 막는다." if gear=="booster" else "")
	if gear=="compass":
		nodes.explore.body = "반대편 둔덕에 손잡이가 떨어져 있다. 기계가 들고 있는 바구니 한쪽에 빈 홈이 보인다."
		nodes.explore.actions.pop_front()
		nodes.rig.body = "“두 배에 같은 표지음이 들려요. 첫 표지를 지나면 함께 위로 꺾죠.”"
		nodes.rig.actions.pop_front()
		return nodes
	var field = FIELD[gear]
	nodes.explore.body = field.signal+" 반대편 둔덕에는 바구니 손잡이가 떨어져 있다. 한 곳만 다녀올 여유가 있다."
	nodes.explore.actions[0] = action(field.key,field.action,field.help,"bench",field.name+" 쪽으로 향했다.")
	nodes.bench.title = field.name+"까지"
	nodes.bench.body = field.help
	nodes.bench.actions[0] = action("ok","목표 도착","","done",field.result,[field.key])
	nodes.bench.actions[1].fact = field.name+"에 닿기 전에 발을 헛디뎠다."
	var tow = TOW[gear]
	nodes.rig.body = tow.signal
	nodes.rig.actions[0] = action(tow.key,tow.action,tow.help,"done",tow.result+" 정거장 길은 닫혔다.",["tow",tow.key])
	nodes.rig.actions[0].trait = 0
	if gear == "stabilizer":
		nodes.echo = {"id":"echo","title":"방금 두 번 울렸나?","body":"글자와 수신 간격을 적고 나자 끝음이 한 번 더 들린 듯하다. 정신 안정 장치에 방금 들은 소리가 남아 있다.","mode":"","actions":[
			action("compare","마지막 울림을 수신 기록과 맞춰 본다","내가 들은 박자와 저장된 파형을 겹쳐 본다.","done","끝음은 두 번 들린 듯했지만 기록에는 한 번만 남았다.",["compare"]),
			action("leave_echo","두 번 들린 느낌만 적고 떠난다","수신 기록을 다시 열지 않는다.","done","두 번 들린 느낌을 그대로 적었다.")]}
	else:
		var dive = action("dive","아래로 분사해 첫 사선 밑으로 들어간다","이번에는 완충이 없다. 첫 탄이 지나간 뒤 직접 반격한다.","shot","아래로 분사해 포대 밑으로 진입했다.",["dive"])
		nodes.approach = {"id":"approach","title":"포대가 이쪽을 겨눈다","body":"수백 년 전에 끝난 문장 뒤로 글자가 하나 더 깜빡인다. 첫 포격은 위로 온다. 추진기를 한 번 쓸 수 있다.","mode":"","actions":[
			dive,action("front","정면으로 돌파한다","직접 첫 탄을 피하고 세 발을 맞힌다. 첫 피격은 완충기가 막는다.","shot","정면으로 진입했다.")]}
	return nodes

static func cushion_id(phase):
	if phase in ["first","second","solo","ring"]: return "cushion5"
	if phase in ["shot","fire"]: return "cushion8"
	return ""

static func protected(s):
	var k = cushion_id(s.phase)
	return s.gear=="booster" and k!="" and not s.flags.has(k) and not s.flags.has("burst" if k=="cushion5" else "dive")
