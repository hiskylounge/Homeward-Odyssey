extends "res://campaign/route8/panels.gd"
const Gear = preload("res://campaign/route8/gear.gd")
var preferred = ""
const NUM = ["①","②","③","④","⑤","⑥","⑦","⑧"]
const TABS = ["당시의 기록","성향의 근거","교신과 증빙"]
const STAGES = {"RUN":"지표 이동","FLAPPY":"회피 비행","SHOOTING":"교전"}
const Scenes = preload("res://campaign/route8/encounters.gd")
var store
var model
var course
var layer = "home"
var focus = 0
var signal_index = 0
var practice = false
var old_focus = 0
var tab = 0
var visit = 0
var confirm_key = ""
var confirm_text = ""
var warning = ""
var regions = []
var items = []
var advance_text = ""
var fade = 0.0
var scan_t = 0.0
var consent = ""

func control(rect,key):
	regions.append([rect,key])

func chip(x,y,w,key,label,lit=false):
	box(x,y,w,57,Color("16454d") if lit else Color("102538f4"),MINT if lit else Color("355369"))
	text(x,y+10,label,23,MINT if lit else ICE,w,true,HORIZONTAL_ALIGNMENT_CENTER)
	control(Rect2(x,y,w,57),key)

func row(x,y,w,h,key,label,tip="",index="",px=31):
	var hot = focus == items.size()
	items.append(key)
	box(x,y,w,h,Color("123742ec") if hot else BOX,MINT if hot else Color("355267"))
	if hot: box(x,y,7,h,MINT)
	var left = x+32
	if index:
		text(left,y+(h-28)*0.5-4,index,23,MINT if hot else DIM,69,true)
		left += 68
	var top = y+(h-px-(33 if tip else 0))*0.5-5
	var max_w = x+w-left-66
	while px>23 and bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > max_w: px -= 1
	text(left,top,label,px,MINT if hot else ICE,max_w,true)
	if tip:
		var sz = 23
		while sz>19 and face.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x > max_w: sz -= 1
		text(left,top+px+12,tip,sz,DIM,max_w)
	text(x+w-52,y+h*0.5-27,"›",37,MINT if hot else DIM)
	control(Rect2(x,y,w,h),key)

func top_bar(allow_log=true):
	var s = model.s
	box(0,0,1920,110,Color("040e1fc9"))
	box(0,109,1920,1,Color("32516c"))
	ring(98,55,16,MINT,3)
	draw_line(Vector2(72,75),Vector2(126,35),MINT,4,true)
	glow(Vector2(118,40),4,MINT)
	text(145,34,"⑦  보답 테스트     /     v0.14" if practice else "H O M E W A R D    O D Y S S E Y     /     v0.14",24,ICE,-1,true)
	for j in 8:
		box(720+j*58,50,50,9,MINT if j<s.journal.size() else (GOLD if j==s.i-1 else Color("455872")))
	text(1210,35,"%02d   /   08" % s.i,24,MINT,-1,true)
	text(1314,34,"◆  "+model.devices[s.gear],24,MINT,218,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if allow_log and s.journal and s.phase not in ["lost","blank","black"]:
		chip(1560,26,165,"@log","J   항해 일지")
	chip(1743,26,122,"@menu","Esc  메뉴")

func bottom_bar(label):
	box(0,993,1920,87,Color("061122ea"))
	box(0,993,1920,1,Color("37536b"))
	text(94,1016,label,24,DIM)
	text(1400,1016,"자동 저장   ·   %d / 8 완료" % model.s.journal.size(),24,MINT,423,false,HORIZONTAL_ALIGNMENT_RIGHT)

func headline(tag,title,body,hint=""):
	box(100,165,64,4,MINT)
	text(187,147,tag,26,MINT,-1,true)
	var px = 59
	while bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 900 and px > 36: px -= 2
	text(97,207,title,px,ICE,916,true)
	var end = para(101,307,body,30,898,ICE)
	if hint != "":
		box(103,end+20,4,34,GOLD)
		end = para(126,end+15,hint,25,866,GOLD)
	return end

func options(list,start_y):
	var multi = list.size()>3
	var h = 90 if multi else 108
	var pitch = h+14
	var y = minf(maxf(start_y+50,535),964-pitch*list.size())
	for j in list.size():
		var entry = list[j]
		var index = "%02d" % (j+1)
		if entry.key in ["furrow","bench","upper","knock","voice","high","tension","burst","outer","dive","compare","story","ask"]:
			index = "◆"
		row(100,y,916,h,entry.key,entry.text,entry.help,index,29 if multi else 31)
		y += pitch

func home():
	field(true)
	text(110,98,"H O M E W A R D     /     O D Y S S E Y",28,MINT,-1,true)
	text(102,206,"수송선 구조 직후" if practice else "여덟 번의 항해",76,ICE,-1,true)
	text(110,339,"v0.14    /    "+("보답 테스트    ·    일반 항해와 별도 저장" if practice else "프롤로그 장치 4종      ·      지구 귀환 항로"),30,DIM)
	var s = model.s
	if store.note: para(110,420,store.note,26,944,GOLD)
	elif practice: para(110,420,"⑦ 구조에 성공한 뒤부터 다시 선택할 수 있습니다.\n일반 항해의 기록은 바뀌지 않습니다.",30,880)
	else: para(110,420,"고향의 좌표를 찾았다. 지구까지 남은 건 여덟 번의 도약.\n부러진 날개 밑에서 챙긴 장치 하나가 길을 함께한다.",30,880)
	var y = 574
	if store.blocked:
		row(110,y,849,95,"@folder","저장 폴더 열기")
		row(110,y+112,849,95,"@reload","다시 읽기")
	elif store.bank >= 0:
		var completed = s.phase in ["black","finish"]
		var label = "항해 기록 보기" if completed else "이어하기"
		row(110,y,849,106,"@resume",label,model.devices[s.gear]+"   ·   일지 %d장   ·   "%s.journal.size()+("항해 종료" if completed else resume_at(s)))
		if practice: row(110,y+122,849,92,"$rescue","구조 직후부터 다시 선택하기")
		else: row(110,y+122,849,92,"@reset","새 항해 시작")
	else:
		row(110,y,849,106,"$rescue" if practice else "$new","보답 선택" if practice else "항해 시작","방향키로 선택하고 Enter로 확인합니다.")
	row(110,y+(230 if store.bank>=0 or store.blocked else 122),849,87,"@close","돌아가기" if not OS.get_cmdline_user_args().has("--route8") else "종료")
	ship(1445,482+12*sin(age),498,-0.13)
	text(106,1000,"↑ ↓   선택        Enter   확인        Space   조작        Esc   메뉴",24,DIM)

func equipment():
	field(true)
	text(108,84,"프롤로그     /     황혼의 행성",26,MINT,-1,true)
	text(102,151,"모래 속에서",60,ICE,-1,true)
	para(108,253,"부러진 날개 밑에서 작은 상자를 꺼냈다. 표시등 넷이 켜진다.\n배에 연결할 수 있는 장치는 하나뿐이다.",30,871,ICE)
	var keys = model.devices.keys()
	for j in keys.size():
		var k = keys[j]
		row(108,413+j*128,904,110,"$equip/"+k,model.devices[k],Gear.GEAR[k][1],"0"+str(j+1))
	var device = keys[clampi(focus,0,keys.size()-1)]
	var details = Gear.GEAR[device]
	box(1083,116,729,799,Color("091d31ec"),STEEL)
	text(1140,159,"연결 시험      /      0%d    ·    04"%(focus+1),23,DIM,-1,true)
	var center = Vector2(1447,366)
	ring(1447,366,131,STEEL,2)
	for j in 48:
		var vec = Vector2.from_angle(TAU*j/48)
		draw_line(center+vec*137,center+vec*(149 if j%4==0 else 141),MINT if j%4==0 else STEEL,2,true)
	draw_arc(center,117,age*0.36,age*0.36+1.65,56,Color(MINT,0.85),3,true)
	glow(center,17,Color(MINT,0.38))
	match device:
		"translator":
			for x in range(-7,8):
				var a = 7+(7-abs(x))*9*abs(sin(age*2.5+x*0.6))
				line(1447+x*12,366-a,1447+x*12,366+a,MINT if x<0 else GOLD,6)
		"compass":
			var needle = Vector2.from_angle(-1+0.14*sin(age))
			for side in [-1,1]:
				draw_colored_polygon(PackedVector2Array([center+needle*96*side,center+needle.orthogonal()*22,center-needle.orthogonal()*22]),GOLD if side<0 else MINT)
			ring(1447,366,10,INK,6)
		"booster":
			for j in 3:
				var y = 313+51*j+5*sin(age*3-j)
				line(1387,y+31,1447,y-13,MINT if j!=2 else GOLD,8)
				line(1447,y-13,1507,y+31,MINT if j!=2 else GOLD,8)
		"stabilizer":
			for j in 3:
				var curve = PackedVector2Array()
				for x in range(-91,92,2):
					curve.append(center+Vector2(x,sin(x*0.068+age*1.85)*(16+(j-1)*(92-x)*0.24)))
				draw_polyline(curve,MINT if j==1 else Color(GOLD,0.62),3,true)
	text(1138,547,details[0],40,MINT,-1,true)
	para(1140,627,details[2],27,608,ICE)
	box(1141,791,4,75,GOLD)
	para(1164,790,details[3],24,588,GOLD)
	text(110,989,"↑ ↓   장치 살펴보기        Enter   연결 확인        Esc   돌아가기",24,DIM)
	text(1115,989,"한 번 연결하면 귀환할 때까지 함께합니다.",24,GOLD,695,false,HORIZONTAL_ALIGNMENT_RIGHT)

func resume_at(s):
	if s.phase=="route": return "%d번째 교신" % s.i
	if s.phase=="result": return s.journal.back().title+"의 기록"
	if s.phase in ["late","research","force","arrive","end","review"]: return "지구 귀환"
	return model.data.signals[s.port].location+"에서 계속" if s.port else "마지막으로 저장한 장면"

# Keep the camera on a single encounter. The two underlying ports remain
# available until the player acts, but are never choices in the dialogue.
func pending_port():
	return model.s.offered[signal_index]

func open_encounter(port, first):
	var s = model.s
	var f = s.flags
	var event = model.data.signals[port]
	var p = model.entry(port) if first else s.phase
	var title = ""
	var body = ""
	var note = ""
	var list = []
	var caption = event.location
	var scene_id = port
	if p == "+31":
		title = "수로 건너에서 불빛이 깜빡인다"
		if "tow" in f:
			title = "“뒤에서 따라가겠습니다.”"
			body = "견인줄이 팽팽해진다. 낮은 표지와 높은 표지를 차례로 지나야 뒤에 묶인 배까지 인계소로 데려갈 수 있다."
			note = Scenes.reminder(s)
			scene_id = "21"
			caption = "견인 중    /    인계소까지 표지 두 개"
			list = [model.option(port,"뒤 배를 끌고 첫 표지로 내려간다","두 척이 함께 수로를 지난다.")]
			if "high" in f:
				body = "위쪽 물길에 두 표지가 나란히 떠 있다. 좁은 첫 표지에 들어가기 전에 높이부터 맞춰야 한다."
				list = [model.option(port,"뒤 배를 끌고 위쪽 물길로 오른다","좁은 입구를 넘은 뒤 비슷한 높이를 유지한다.")]
		elif "theft" in f:
			body = "표류선에서 가져온 유도기가 벽 사이에 숨은 길을 비춘다. 그 너머에서 작은 드론이 주인을 부른다."
			list = [model.option(port,"유도기를 켜고 지름길로 건너간다")]
		else:
			body = "“제 주인을 보셨나요?” 드론의 말끝마다 표시등이 꺼진다. 드론 가까이 가려면 좁은 수로를 날아 건너야 한다."
			list = [model.option(port,"수로를 통과해 드론에 다가간다","기체를 조종해 벽 사이의 표지를 지난다.")]
	elif p=="shot":
		title = "누가 아직도 신호를 보낼까?"
		body = "수백 년 전에 끝난 문장 뒤로 글자가 하나 더 깜빡인다. 읽으려고 다가서자 수신기 앞의 포대가 내 배를 겨눈다."
		list = [model.option(port,"포격을 피해 수신기까지 돌파한다","첫 탄을 피한 뒤 포대에 세 발을 맞힌다.")]
	else:
		var node = model.data.nodes[p]
		title = node.title
		body = node.body
		list = model.choices() if p=="settle" else node.actions
		if p == "pay":
			title = "“대신 뭘 드릴 수 있을까요?”"
			body = "모래에서 빠져나온 수송선이 교신을 보낸다. “덕분에 살았습니다. 포대 영상은 드릴 수 있어요. 펌프는 이게 마지막인데……” 내 배에도 예비가 없다."
			note = "이미 검문 신용 기준에 도달했다." if s.rep>=4 else ("무상 구조를 택하면 검문 신용 기준에 도달한다." if s.rep==3 else "무상 구조로 신용이 오르지만 검문 기준에는 모자란다.")
		elif p=="handoff": body = Scenes.rescue_line(s)+" 두 번째 도착등이 켜진다."
		elif p == "31" and s.facts:
			note = "표류선 인계 완료   ·   수로 건너편에서 별개의 호출이 들린다." if "handed" in f else s.facts.back()
		elif p == "settle": note = "04시 08분   /   펌프 인도 거절"
		elif p == "voice": note = "번역기 연결    /    한 가지만 묻는다."
		elif p == "rig": note = "줄을 걸면 정거장으로 가는 길이 닫힌다."
		elif p == "explore": note = "쉬라고 하자 기계가 바구니를 내려놓았다." if s.trail.back()=="rest" else "결정 하나를 내게 돌려줬다."
		elif p=="07" and "handed" in f:
			note = "이번에는 뒤에서 방향을 불러 줄 배가 없다." if "voice" in f else "이번에는 돌풍을 지나 직접 고리에 줄을 걸어야 한다."
		elif p == "16" and "video" in f: note = "수송선 선장의 첫 사격 영상과 일치했다."
		elif p == "consent":
			list = [node.actions[0 if consent == "yes" else 1]]
			body += " “좋아!” “나도!”" if consent=="yes" else " 한쪽이 물결을 가로젓는다. “그냥 여기 두면 안 돼?”"
		caption = {"05":"번역기   /   가까운 신호 감지","voice":"번역기   /   두 목소리 수신","explore":"번역기   /   작업대 쪽의 목소리","rig":"표류선   /   조향 신호 불안정","pay":"조종석   /   수송선 구조 확인","09":"대열과 출구를 따로 조준","16":"문장 끝의 간격","video":"수송선   /   첫 포격 영상","26":"광장    /    대피 신호 대기 중","30":"공방    /    날개 확대"}.get(p,caption)
		if p=="video": scene_id="video"
		if p=="05" and s.gear!="translator": caption="은빛 바다   /   마르는 웅덩이"
	if first and s.i==8:
		note = Scenes.preview(s,port) if "waive" in f else Scenes.reminder(s)
		if "video" in f: note = "선장이 보내 준 영상이 이 포대의 위치와 일치한다." if port=="16" else "수송선이 보낸 포격 영상은 이 길에서 쓸 수 없다."
	if p in ["explore","approach","echo"]:
		caption = "◆  "+model.devices[s.gear]+"    /    "+{"approach":"수신기 앞","echo":"끝음 대조","explore":"둑 너머"}[p]
	var location = {"26":"도시 광장","30":"날개 공방","31":"수로 입구","09":"조립 공장","17":"냉각 결정 밭"}.get(port,event.location)
	if port=="31" and not first: location = "수로 출구"
	if first and s.gear=="compass":
		var scan = Gear.SCANS[port]
		if port=="31" and "theft" in f: scan = "지름길 · 자동 통과"
		location += "      /      "+scan
	var y = headline("%02d번째 항해    /    "%s.i+location,title,body,note)
	if p=="handoff": convoy()
	elif p=="rig": tow_plan(list[clampi(focus,0,list.size()-1)].key)
	else: display_visit(scene_id,caption,[] if first else Scenes.actions(s,s.i),false,f)
	options(list,y)
	if first and s.offered.size()==2:
		var other = s.offered[1-signal_index]
		var tag = "선장의 정찰" if s.i==8 and "waive" in f else "동시 교신"
		if s.gear=="compass": tag = Gear.SCANS[other]
		var here = Rect2(1056,865,767,117)
		box(1056,865,767,117,Color("0b2336fc"),STEEL)
		text(1080,873,tag+"   /   "+model.data.signals[other].location,23,MINT,-1,true)
		text(1530,873,"Tab   교신 전환   ›",23,GOLD,267,true,HORIZONTAL_ALIGNMENT_RIGHT)
		para(1080,907,Scenes.preview(s,other),22,714,ICE)
		control(here,"@other")

func normal():
	var s = model.s
	var p = s.phase
	var f = s.flags
	var list = model.choices() if p!="route" else []
	field()
	top_bar()
	var incoming = p=="route" and s.offered.size()>1
	bottom_bar("↑ ↓   행동 선택        Enter   실행        Esc   메뉴"+("           행동을 고르면 다른 교신은 종료됩니다." if incoming else ""))
	if p == "route":
		open_encounter(pending_port(),true)
	elif p == "result":
		var last = s.journal.back()
		var scene = Scenes.memory(s,last)
		var extra = ""
		if s.i == 8:
			if "repair" in f: extra = "04시 12분  ·  “또 모래가 들어왔어요. 아까 그 펌프로 빼냈습니다.” 수리 도면 옆에 가동 기록이 뜬다."
			elif "mail" in f: extra = "04시 12분  ·  모래 유입으로 비상 펌프가 가동됐다. 수송선이 보낸 기록이다."
			elif "retract" in f: extra = "수송선의 마지막 펌프 청구를 거둔 기록이 남았다."
			elif "video" in f: extra = "선장의 영상과 첫 사격이 일치했다." if s.port=="16" else "다른 길을 택해 선장의 포격 영상을 쓰지 않았다."
		if s.i==8 and "waive" in f: extra = "선장  “아까 그 배입니다. 대가 없이 끌어 주신 덕에 우리도 집에 갑니다.”"
		if "handed" in f and s.i==5: extra = "두 척의 도착이 확인됐다. 인계소가 견인 기록을 보내왔다."
		var y = headline("%02d     /     "%s.i+last.title,scene[0],scene[1],extra)
		display_visit(s.port,"항해 일지    /    "+last.title,Scenes.actions(s,s.i),true,f)
		if extra == "":
			text(105,516,"항해 일지",22,MINT,-1,true)
			para(105,561,scene[2],24,884,DIM)
		row(100,maxf(770,y+130),916,101,"next","귀환 항로에 진입한다" if s.i==8 else ("다음 항해로" if list[0].key=="next" and not (s.i==7 and "claim" in f) else list[0].text),"","01")
		for j in last.refs.size():
			var ref = last.refs[j]
			var x = 100 + 460*j
			var ref_text = NUM[ref.visit-1]+" "+s.journal[ref.visit-1].title+"   ↗"
			row(x,maxf(636,y+16),440,92,"@ref"+str(ref.visit),ref_text,ref.label,"",25)
	elif not model.source().is_empty():
		open_encounter(s.port,false)
	else:
		late_view(list)

func late_view(list):
	var s = model.s
	var f = s.flags
	var p = s.phase
	if p == "black" or p == "blank":
		box(0,0,1920,1080,Color.BLACK)
		if p == "blank":
			box(547,104,826,837,Color("e5dfcf"))
			row(1157,973,217,71,"black","닫기")
		elif timer > 1.45:
			row(712,829,496,88,"@home","출발 화면으로")
		return
	if p == "review":
		text(100,143,"항해 일지    /    "+s.ending+" 엔딩",24,MINT)
		text(98,187,"돌아오는 길에 남은 일",46,ICE,-1,true)
		for i in s.journal.size():
			var rec = s.journal[i]
			var x = 100+887*(i/4)
			var y = 285+137*(i%4)
			var protected_here = rec.protected > (s.journal[i-1].protected if i>0 else 0)
			var heading = NUM[i]+"   "+rec.title
			if rec.visit==5 and "handed" in f: heading = "⑤   표류선 인계   ·   보호"
			elif protected_here: heading += "   ·   보호"
			elif rec.id=="2막-S17" and "gift" in Scenes.actions(s,rec.visit): heading += "   ·   나눔"
			elif "harm" in f and "take" in Scenes.actions(s,i+1): heading += "   ·   차단"
			line(x,y-10,x+830,y-10,STEEL,1)
			text(x,y,heading,24,GOLD if protected_here else MINT,-1,true)
			para(x,y+40,Scenes.review_line(s,rec),24,818,ICE)
		var last = " ".join(s.post.slice(-2))
		if s.ending=="진": last = ("대답을 미루고 " if "hold" in s.trail else "힘을 거절하고 ")+"기록한 틈에 맞춰 신호를 끊었다. 이번엔 내가 고향을 지킨다."
		if s.ending=="다크": last = "내가 끊어 버린 신호를 쫓았다. 받아들인 힘이 지구까지 따라왔다."
		text(100,860,"귀환",26,GOLD,-1,true)
		para(185,860,last,25,1030,ICE)
		row(1280,840,536,97,"finish","기록을 닫는다")
		return
	if p=="footing":
		var scene = Scenes.stumble(s)
		var y0 = headline("한 번 더 갈 수 있다",scene[0],scene[1],"돌아가도 항해는 계속된다.")
		display_visit(s.port,model.data.signals[s.port].location,Scenes.actions(s,s.i),false,f)
		options(list,y0)
		return
	if p == "lost":
		var r = s.journal.back()
		headline("마지막 항해 일지   /   %02d" % r.visit,r.title," ".join(r.facts),Scenes.reflection(s,r))
		options(list,644)
		return
	var tag = "귀환    /    지구로 가는 길"
	var title = ""
	var body = ""
	match p:
		"retry":
			tag = "항로 중단"
			title = "기체를 잃었다"
			body = "재도전 기회가 남지 않았다." if s.attempt >= 2 else "같은 구간에서 다시 시도할 수 있다. 남은 재도전 %d회." % (2-s.attempt)
		"late":
			title = "여덟 신호가 멎는 순간"
			body = "귀환 주파수에서 여덟 파형이 겹친다. "
			body += "수신기에서 받아 적은 짧은 침묵과 닮았다. 어디서 신호를 끊을 수 있을까?" if "glyph" in f else "수신기 쪽은 지나쳤다. 가지고 있는 파형을 대조하거나 송신탑에 직접 맞춰 볼 수 있다."
			list = [model.option("s61","여덟 파형을 같은 시각에 맞춘다","항해 기록에서 동시에 멎는 곳을 찾는다."),model.option("s37","송신탑에 맞춰 직접 간격을 잰다","남겨진 신호의 출처를 추적한다." if "harm" in f else "파형이 겹칠 때 직접 측정한다."),model.option("skip","그대로 지구를 향한다","신호를 분석할 기회를 보낸다.")]
		"research":
			title = "침묵에도 순서가 있다"
			body = s.post.back()+" 수신기에서 적어 둔 간격과 맞는다. 그 틈에 맞춰 연결을 하나씩 끊으면 공명을 멈출 기회가 생긴다."
			list = [model.option("ready","차단 순서를 항법 장치에 입력한다"),model.option("stop","분석한 기록만 남긴다")]
		"force":
			title = "우리와 함께 가자"
			body = s.post.back()+"\n“혼자 힘들게 갈 필요 없어. 우리 힘을 받아.” 낯익은 울림이 지구의 좌표를 따라 커진다. 받아들이면 이 신호까지 고향에 닿을 수 있다."
			list = [model.option("reject","“여기서부터는 내가 갈게.”","힘을 거절하고 직접 키를 잡는다."),model.option("hold","대답을 미루고 울림이 오는 곳을 잰다"),model.option("accept","“좋아. 같이 가자.”","지구의 위험을 감수하고 힘을 받는다.")]
		"arrive":
			title = "마지막 도약"
			body = s.post.back()+"\n오래 품고 온 회중시계를 꺼낸다. 사진 위로 창밖의 푸른 빛이 번진다."
			list = [model.option("look","고개를 들어 창밖을 본다")]
		"end":
			var final_scene = Scenes.afterword(s)
			title = final_scene[0]
			body = final_scene[1]
			list = [model.option("review","돌아오는 길의 선택을 다시 본다"),model.option("finish","항해를 마친다")]
		"finish":
			title = "여덟 번의 항해"
			tag = "지구    /    "+s.ending+" 엔딩"
			body = "기록을 닫아도 여덟 곳에서 나눈 이야기는 일지에 남는다."
			list = [model.option("@log","항해 일지 열기"),model.option("@home","출발 화면으로")]
	var y = headline(tag,title,body)
	if p in ["end","arrive","finish"]:
		finale(s.ending)
		text(1070,833,"지구    /    "+(s.ending+" 엔딩" if p=="finish" else "귀환 방향"),29,MINT,760,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif p=="retry":
		display_visit(s.port,"통신 두절   /   "+model.data.signals[s.port].location,[],false,f)
	else: wave_view(p=="research" or "analyzed" in f and f.analyzed)
	options(list,y)

func log_view():
	var s = model.s
	field()
	box(49,62,1822,956,Color("08192df7"),Color("415b74"))
	text(100,111,"항해 일지     /     "+model.devices[s.gear],24,MINT,-1,true)
	text(95,168,"이번 항해의 기록",43,ICE,-1,true)
	for i in 3: chip(663+i*264,116,248,"@tab"+str(i),TABS[i],tab == i)
	chip(1634,116,163,"@back","닫기   ×")
	for j in s.journal.size():
		var rec = s.journal[-1-j]
		var hot = visit == rec.visit
		var y = 262+j*79
		box(95,y,485,69,Color("154749") if hot else BOX,MINT if hot else Color("2d4a61"))
		text(119,y+14,NUM[rec.visit-1]+"  "+rec.title,25,MINT if hot else ICE)
		text(444,y+15,"열람 중" if hot else "열기",22,DIM,106,false,HORIZONTAL_ALIGNMENT_RIGHT)
		control(Rect2(95,y,485,69),"@ref"+str(rec.visit))
	box(656,210,1146,686,Color("0e2238"))
	var r = s.journal[visit-1]
	if tab == 0:
		text(707,252,"LOG   /   %02d" % r.visit,24,MINT)
		text(707,318,r.title,43,ICE,-1,true)
		var end = para(707,401,Scenes.recall(s,r),30,1036,ICE)
		if r.visit==8 and "mail" in s.flags: end = para(707,end+9,"04시 12분, 수송선에서 비상 펌프를 가동했다.",25,1036,GOLD)
		if r.visit==7 and "repair" in s.flags: end = para(707,end+9,"선장의 도면    /    흡입구에 낀 모래를 털고 필터를 거꾸로 씻는다.",25,1036,GOLD)
		if r.visit==5 and "handed" in s.flags: end = para(707,end+9,"인계소가 두 척의 도착을 확인했다.",25,1036,MINT)
		var thought = Scenes.reflection(s,r)
		if thought: end = para(707,end+16,"“"+thought+"”",26,1035,GOLD)
		var names = []
		for k in r.leaders: names.append(model.data.traitIndex[k])
		text(707,end+24,"당시 주요 성향     "+(" · ".join(names) if names else "없음"),24,DIM)
		for i in r.refs.size():
			var ref = r.refs[i]
			chip(709+i*508,796,488,"@ref"+str(ref.visit),NUM[ref.visit-1]+" "+ref.label+"   ↗")
	elif tab == 1:
		text(709,254,"지금의 주요 성향",24,MINT)
		text(709,312,"어떤 행동이 쌓였을까?",39,ICE,-1,true)
		var y = 402
		for idx in model.ranked(s.ending!=""):
			text(709,y,model.data.traitIndex[idx],29,ICE,-1,true)
			var seen = []
			for origin in s.origins:
				if origin[0] != idx or origin[1] in seen: continue
				var n = origin[1]
				if n>0 and n>s.journal.size(): continue
				var label = NUM[n-1]+" "+s.journal[n-1].title if n>0 else "후반 교신"
				chip(704+252*(seen.size()%4),y+50+floori(seen.size()/4.0)*65,240,"@ref"+str(n) if n>0 else "@tab2",label+"  ↗")
				seen.append(n)
			y += 132 + 65*floori(maxi(0,seen.size()-1)/4.0)
		if model.ranked().is_empty(): text(709,420,"아직 쌓인 성향이 없다.",28,DIM)
		text(709,846,"기록을 열면 그때 했던 행동을 볼 수 있다.",23,DIM)
	else:
		text(707,250,"기록을 보낸 곳",37,ICE,-1,true)
		var lines = []
		for item in [["handed","인계소    ·    표류선 인계 확인"],["receipt","수송선    ·    구조 증빙"],["waive","선장    ·    대가 없이 견인"],["video","수송선    ·    첫 사격 영상"+("   /   다른 항로 선택" if "videoExpired" in s.flags else "")],["mail","수송선    ·    04시 12분 펌프 가동"],["record","선실    ·    허락받은 인사"],["glyph","수신기    ·    한 글자와 수신 간격"]]:
			if item[0] in s.flags: lines.append(item[1])
		if "repair" in s.flags: lines.append("수리 도면    ·    흡입구 청소와 필터 세척 순서")
		lines.append_array(s.post)
		if not lines: lines.append("아직 받은 기록이 없다.")
		var end = para(709,329,"\n".join(lines),25,1042,DIM)
		para(709,end+32,"조종석    ·    "+("신용 기준 충족. " if s.rep>=4 else "검사 범위를 줄일 신용이 부족하다. ")+"상대가 증빙을 조회할 수 있어야 한다.",24,1005,GOLD)
	text(103,940,"↑ ↓   기록 이동       ← →   항목 변경       Tab   출처 선택       Enter   열기       Esc   돌아가기",24,DIM)
