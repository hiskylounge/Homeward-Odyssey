extends "res://campaign/route8/canvas.gd"
signal closed
const Model=preload("res://campaign/voyage18/model.gd")
const Story=preload("res://campaign/voyage18/story.gd")
const Store=preload("res://campaign/voyage18/storage.gd")
const Pilot=preload("res://campaign/voyage18/pilot.gd")
const LILAC=Color("b6b2ff")
var save_root="user://voyage18"
var store
var m
var pilot
var view={}
var layer="title"
var prior=""
var pick=0
var selected=0
var focus_before=0
var next_seed=0
var held=false
var regions=[]
var actions=[]
var quiet=false
var speakers=[]
var feedback={}
var wait=0.0
var record_time=0.0
var notice=""
var broken=false
var last_cue=false
var overflow=[]

func _ready():
	prepare_fonts()
	if DisplayServer.get_name()!="headless": build_sounds()
	store=Store.new(save_root)
	m=store.load_game()
	notice=store.notice
	refresh()

func log_time(code):
	if not m: return
	store.times.append([m.id,m.phase,m.s.event,code,snappedf(record_time,0.01)])
	record_time=0.0

func persist():
	broken=not store.save_game(m)
	if broken: notice="저장에 실패했다. 저장 공간을 확인한 뒤 다시 시도해 주세요."
	else: notice=""
	if not broken and m.phase=="ending" and not store.archive(): notice="진행은 저장했다. 별도 사본을 남기지 못했다."

func refresh():
	held=false
	wait=0.15
	timer=0.0
	regions.clear()
	pick=0
	match layer:
		"title":
			actions=["기준 항로로 출항한다","사건을 새로 뽑아 출항한다","종료한다"]
			if m: actions.push_front("마지막 항해를 돌아본다" if m.s.ending else "이어 한다     ·     %02d / 18 방문"%m.s.visits)
		"new": actions=["이전 기록을 보관하고 새로 시작한다","돌아간다"]
		"paused": actions=["계속한다","항해 일지를 읽는다","출항 화면으로 돌아간다"]
		"book": actions=["이전 기록","다음 기록","일지를 닫는다"]
		"recap": actions=["항해 일지를 읽는다","결말로 돌아간다"]
		"save": actions=["다시 저장한다","저장하지 않고 계속한다"]
		"game":
			if m.phase=="course": actions=["조작 시작"]
			else:
				view=Story.read(m)
				actions=view.actions
	queue_redraw()

func resume_game():
	layer="game"
	record_time=0.0
	pilot=Pilot.new(m) if m.phase=="course" else null
	refresh()

func begin():
	if m and not store.archive():
		notice="이전 항해를 복사하지 못했다. 저장 폴더를 확인해 주세요."
		layer="title"
		refresh()
		return
	m=Model.new(next_seed)
	store.times=[]
	persist()
	resume_game()

func book():
	if not m or not m.s.book: return
	prior=layer
	focus_before=pick
	layer="book"
	selected=m.s.book.size()-1
	refresh()

func close_page():
	layer=prior
	refresh()
	pick=focus_before

func pause_game():
	if layer=="game" and m:
		if pilot and pilot.c.ready:
			log_time("pause")
			persist()
		layer="paused"
		refresh()

func post(i):
	var old=m.phase
	log_time(i)
	if not m.push(i): return
	persist()
	resume_game()
	if broken:
		layer="save"
		refresh()
	if m.phase=="effect" and m.num in [10,58,73,87] and m.s.answers[m.num]=="A": play("cue")
	elif m.phase=="decision" and m.num==7: play("tug")
	elif m.phase=="retry": play("fail")
	elif m.phase=="effect" or m.phase=="ending" or old=="course": play("done")
	elif m.id in ["P-2","4-2"] and m.phase=="main":
		play("tug")
		get_tree().create_timer(0.24).timeout.connect(play.bind("tug"),CONNECT_ONE_SHOT)
	else: play("select")

func activate(i):
	if i<0 or i>=actions.size(): return
	match layer:
		"title":
			if m and i==0:
				resume_game()
				return
			var a=i-1 if m else i
			if a==2:
				closed.emit()
				return
			next_seed=0 if a==0 else randi_range(1,99999999)
			if m or store.blocked:
				layer="new"
				refresh()
				pick=1
			else: begin()
		"new":
			if i==0: begin()
			else:
				layer="title"
				refresh()
		"save":
			if i==0:
				persist()
				if broken: return
			resume_game()
		"paused":
			if i==1: book()
			else:
				if i==2 and broken:
					layer="save"
					refresh()
					return
				layer="game" if i==0 else "title"
				refresh()
		"book":
			if i==2: close_page()
			else: selected=posmod(selected+(-1 if i==0 else 1),m.s.book.size())
		"recap":
			if i==0: book()
			else: resume_game()
		"game":
			if m.phase=="ending":
				if i==0:
					layer="recap"
					refresh()
				elif i==1: book()
				else:
					layer="title"
					refresh()
			elif pilot:
				if not pilot.c.ready:
					log_time("start")
					pilot.c.start()
					regions.clear()
					play("cue")
			else: post(i)

func back():
	match layer:
		"title": closed.emit()
		"new","recap": activate(1)
		"book": close_page()
		"paused": activate(0)
		"game":
			if m.phase=="confirm": post(1)
			else: pause_game()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and layer=="game" and pilot and pilot.c.ready: pause_game()

func _input(ev):
	if ev is InputEventKey and ev.echo: return
	var key=ev.keycode if ev is InputEventKey else 0
	var mouse=ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT
	var touch=ev is InputEventScreenTouch
	var motion=ev is InputEventMouseMotion
	if not (mouse or touch or key or motion): return
	if not motion and not ev.pressed:
		if mouse or touch or key in [KEY_SPACE,KEY_ENTER,KEY_UP]: held=false
		return
	if key==KEY_M:
		quiet=not quiet
		play("select")
		return
	if key==KEY_ESCAPE:
		back()
		return
	if key==KEY_J:
		if layer=="book": close_page()
		elif layer in ["game","paused","recap"]: book()
		return
	if layer=="game" and pilot and pilot.c.ready:
		if mouse or touch or key in [KEY_SPACE,KEY_ENTER,KEY_UP]:
			held=true
			pilot.c.press()
			play("jump" if m.s.mode==1 else "pulse")
		return
	if layer=="book" and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		activate(0 if key in [KEY_LEFT,KEY_UP] else 1)
		return
	if key in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		pick=posmod(pick+(-1 if key in [KEY_UP,KEY_LEFT] else 1),actions.size())
		play("select")
		return
	if wait>0.0: return
	if mouse or touch or motion:
		for idx in regions.size():
			if regions[idx].has_point(ev.position):
				pick=idx
				if not motion: activate(idx)
				return
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: activate(pick)
	elif key>=KEY_1 and key<=KEY_4: activate(key-KEY_1)

func _process(dt):
	age+=dt
	timer+=dt
	wait-=dt
	if layer=="game" and m:
		record_time+=dt
		if pilot and pilot.c.ready:
			pilot.step(dt,held)
			var c=pilot.c
			var cue=c.jump_in()>0 and c.jump_in()<0.61 if c.mode=="RUN" else (c.duration-c.time<0.65 if c.mode=="FLAPPY" else c.next_shot-c.time<0.67)
			if cue and not last_cue: play("cue")
			last_cue=cue
			if c.result: post(pilot.outcome())
	queue_redraw()

func fit(x,y,t,size,w,col=ICE,strong=false,align=HORIZONTAL_ALIGNMENT_LEFT):
	var f=bold if strong else face
	while size>20 and f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w: size-=1
	if f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w+1 and not t in overflow: overflow.append(t)
	text(x,y,t,size,col,w,strong,align)

func button(n,x,y,w,h,subtitle=""):
	regions.append(Rect2(x,y,w,h))
	var on=n==pick
	var tone=MINT if on else DIM
	box(x,y,w,h,Color("10373fef") if on else Color("0d2036f0"),tone if on else Color("476277"))
	if on: box(x,y,6,h,MINT)
	var pad=66
	text(x+20,y+h*0.5-16,"%02d"%(n+1),21,tone,42,true)
	if subtitle: fit(x+pad,y+15,subtitle,26,w-pad-46,DIM)
	fit(x+pad,y+(51 if subtitle else h*0.5-20),actions[n],32,w-pad-55,ICE if not on else MINT,true)
	text(x+w-39,y+h*0.5-23,"›",34,tone)

func stack(x,w,start,h=83):
	for i in actions.size(): button(i,x,start+(h+12)*i,w,h)

func top():
	box(0,0,1920,103,Color("061324ef"))
	box(75,46,39,4,MINT)
	if layer in ["title","new"]:
		text(139,30,"아르고-4      /      본편 통합 프로토타입",26,MINT,-1,true)
		text(1600,30,"VOYAGE    0.15",26,DIM,234,true,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var s=m.s
	var loc="프롤로그" if m.chapter==0 else "%d막"%m.chapter
	var label="항해  "+m.id if not "-" in m.id else {"P-1":"불시착","P-2":"첫 신호","P-3":"출항","1-1":"성간 항로","1-2":"빈 도시","1-3":"잔해 지대","2-1":"아크-벨","2-2":"원형체 연구소","2-3":"무장","3-1":"중심 전선","3-2":"기계 행성","4-1":"정문","4-2":"구금실","4-3":"격납고","4-4":"셔터 앞","5-1":"변경 관문","5-2":"항해의 끝"}[m.id]
	text(138,28,loc+"     /     "+label,29,MINT,-1,true)
	for n in 18:
		box(728+n*31,47,23,7,MINT if n<s.visits else (GOLD if n==s.visits and not "-" in m.id and m.phase!="effect" else Color("324960")))
	text(1318,31,"%02d / 18"%s.visits,25,ICE)
	if s.gear>=0: text(1570,29,m.GEAR[s.gear]+("   ·   잔여 회로" if s.gear==2 and s.cursor>=25 else "   ·   연결"),26,GOLD,266,true,HORIZONTAL_ALIGNMENT_RIGHT)

func bottom():
	box(0,994,1920,86,Color("050f1ded"))
	var line="↑ ↓   선택      Enter   확인      J   일지      Esc   일시 정지"
	if layer=="title": line="마우스로 선택하거나  ↑ ↓  와  Enter  를 사용하세요."
	elif layer=="book": line="← →   기록 넘기기      J   닫기"
	elif layer=="game" and pilot: line="Space  또는  마우스 왼쪽      Esc   멈춤      J   일지"
	elif layer!="game": line="↑ ↓   선택      Enter   확인      Esc   뒤로"
	fit(78,1017,notice if notice else line,24,1290,RED if notice else DIM)
	text(1412,1018,("M   소리 꺼짐" if quiet else "M   소리 켜짐")+("      자동 저장" if m and not broken else ""),23,DIM,422,false,HORIZONTAL_ALIGNMENT_RIGHT)

func build_sounds():
	for i in 4:
		var speaker = AudioStreamPlayer.new()
		add_child(speaker)
		speakers.append(speaker)
	for pair in [["select",740,0.065],["jump",340,0.135],["tug",166,0.36],["pulse",210,0.085],["cue",965,0.28],["fail",132,0.25],["done",610,0.19]]:
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes = PackedByteArray()
		var n = int(pair[2]*wav.mix_rate)
		bytes.resize(n*2)
		for i in n:
			var t = float(i)/n
			var bend = 1.0 + (0.45*t if pair[0]=="jump" else -0.27*t)
			var sample = sin(TAU*pair[1]*i/wav.mix_rate*bend)*sin(t*PI)*pow(1-t,1.4)
			bytes.encode_s16(i*2,int(5900*sample))
		wav.data = bytes
		feedback[pair[0]] = wav

func play(id):
	if quiet or speakers.is_empty(): return
	var speaker = speakers.pop_front()
	speaker.stream = feedback[id]
	speaker.play()
	speakers.append(speaker)


func halo(x,y,r,col):
	for i in 4:
		ring(x,y,r-i*8,Color(col,0.08+i*0.018),3)
	for i in 40:
		var a=Vector2.from_angle(i*TAU/40+age*0.04)
		draw_line(Vector2(x,y)+a*(r+5),Vector2(x,y)+a*(r+11+(9 if i%5==0 else 0)),Color(col,0.46),2)

func watch(at):
	draw_set_transform(at,-0.21,Vector2.ONE)
	var bronze=Color("e4b472")
	ring(0,-237,44,bronze,10)
	box(-19,-242,38,56,bronze)
	for i in 6: box(-19,-243+i*5,40,2,Color("755231"))
	draw_circle(Vector2.ZERO,207,Color("523c2a"))
	ring(0,0,205,bronze,6)
	draw_circle(Vector2.ZERO,181,Color("132133"))
	ring(0,0,180,GOLD,4)
	ring(0,0,136,Color(bronze,0.45))
	for i in 60:
		var a=Vector2.from_angle(i*TAU/60)
		draw_line(a*(145 if i%5==0 else 161),a*169,bronze,5 if i%5==0 else 2)
	for hand in [[3.9,87,10],[5.66,131,7],[(-1.5 if m and m.id=="P-1" else floor(age)*TAU/60-1.5),150,3]]:
		draw_line(Vector2.ZERO,Vector2.from_angle(hand[0])*hand[1],RED if hand[2]==3 else GOLD,hand[2],true)
	glow(Vector2.ZERO,9,GOLD)
	draw_set_transform(Vector2.ZERO)

func art(key):
	var x=1432
	var y=523
	if key in plates:
		illustration(key,"")
		if m.phase=="look" or (m.phase=="site" and m.num==7):
			glow(Vector2(1390,534),8+4*sin(age*8),GOLD)
			ring(1416,627,20,MINT,5)
		if m.phase=="effect":
			var letter=m.s.answers[m.num]
			var k="ABC".find(letter)
			var light=[MINT,GOLD,LILAC][k]
			if m.num in [10,58,73,87] and not k: light=LILAC
			if m.num==7: light=[GOLD,MINT,RED][k]
			if m.num==9:
				light=[RED,GOLD,ICE][k]
				box(1087,229,706,550,[Color("02071996"),Color("ea753c3c"),Color("ffeaa82c")][k])
				glow(Vector2(1579,356),[6,36,51][k],light)
			if m.num==17:
				var pt=Vector2(1280,454)
				if k==1: glow(pt,13,MINT)
				if k!=0:
					for z in 3:
						var shift=fposmod(age*(1.6 if k==1 else 0.75)+z,3)
						draw_circle(Vector2(1426+44*z,576-48*sin(shift)),9,Color(MINT,0.72))
			draw_arc(Vector2(1430,513),312+21*sin(timer*2.4),0,TAU,90,Color(light,0.43*exp(-timer*0.88)),6,true)
			glow(Vector2(1090,840),6,light)
			text(1115,821,"항해 일지에 기록됨",25,light)
		return
	if key=="route":
		halo(x,y,285,MINT)
		grid(1130,237,606,550)
		for n in m.s.offers.size():
			var seed_id=abs(m.s.offers[n].hash())
			var a=Vector2(1200,535)
			var b=Vector2(1510+(seed_id%5)*26,354 if n==0 else 688)
			var col=MINT if n==pick else DIM
			if m.s.chain and m.s.offers[n] in ["S58","S73","S87"]:
				col=LILAC
				ring(b.x,b.y,82+sin(age*3)*5,LILAC,3)
				text(b.x-105,b.y+90,"수정의 화음",23,LILAC,210,true,HORIZONTAL_ALIGNMENT_CENTER)
			draw_dashed_line(a,b,Color(col,0.83 if n==pick else 0.4),3,15)
			var k=40+seed_id%24
			draw_circle(b,k,Color("1c455c") if n==pick else Color("27334b"))
			ring(b.x,b.y,k,col,3)
			draw_arc(b,k-9,3.35,5.4,40,Color(col,0.33),8,true)
			draw_circle(b+Vector2(8,6),k*0.78,Color("091428a0"))
			if n==pick:
				ring(b.x,b.y,k+20+sin(age*2)*4,Color(col,0.42))
				glow(a.lerp(b,fposmod(age*0.34,1)),6,GOLD)
			text(b.x+k+16,b.y-18,"0"+str(n+1),24,col,-1,true)
		ship(1200,535,225,(-0.24 if pick==0 else 0.24))
		if m.s.gear==1:
			var key2=m.s.offers[mini(pick,m.s.offers.size()-1)]
			var detail="  ·  공명 흔적" if key2 in ["S10","S58","S73","S87"] else ""
			text(1050,848,"나침반    "+("우상단 접근" if pick==0 else "우하단 접근")+detail,28,GOLD,772,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif key=="clock":
		halo(x,y,317,GOLD)
		watch(Vector2(x,y+22+sin(age)*5))
	elif key=="gear":
		var col=[MINT,GOLD,LILAC][pick]
		halo(x,y,252,col)
		ring(x,y,190,col,4)
		if pick==1:
			var a=Vector2.from_angle(-0.85+0.13*sin(age))
			draw_colored_polygon(PackedVector2Array([Vector2(x,y)+a*155,Vector2(x,y)+a.orthogonal()*34,Vector2(x,y)-a*119,Vector2(x,y)-a.orthogonal()*34]),col)
		else:
			for n in 24:
				var h=8+abs(sin(n*0.8-age*2.6))*(95 if not pick else 21)
				box(x-139+n*12,y-h,6,h*2,col)
		glow(Vector2(x,y),12,ICE)
		text(1110,822,Model.GEAR[pick],35,col,640,true,HORIZONTAL_ALIGNMENT_CENTER)
	elif key=="wave":
		halo(x,y,282,LILAC)
		for j in 2:
			var wave=PackedVector2Array()
			for i in 220:
				var h=sin(i*0.105-age*2+j*PI)*sin(i/219.0*PI)*100
				wave.append(Vector2(x-331+3*i,y+h+sin(age*0.9)*40*(1-2*j)))
			draw_polyline(wave,LILAC if j else MINT,5,true)
	elif key=="gate" or key=="war":
		var col=MINT if key=="gate" else RED
		halo(x,y,292,col)
		ring(x,y,217,Color(col,0.42),27)
		for j in 8: draw_arc(Vector2(x,y),229,age*0.04+j*PI/4,age*0.04+j*PI/4+0.68,30,col,5,true)
		if key=="war":
			for j in 62:
				var p=Vector2(x,y)+Vector2.from_angle(j*2.4+0.13)*sqrt(j+1)*32
				glow(p,1.8+sin(age+j)*1.2,RED)
		ship(x-100,y+98,328,-0.17)
	else:
		halo(x,y,296,MINT)
		draw_circle(Vector2(x+35,y-23),204,Color("153d63"))
		for n in 56:
			draw_arc(Vector2(x+35,y-23),201-n*0.56,2.8+n*0.017,5.84-n*0.009,80,Color("75dff6",0.035),2,true)
		ring(x+35,y-23,205,Color("74e9fc"),3)
		draw_arc(Vector2(x+35,y-23),203,3.24,5.56,80,ICE,5,true)
		if key!="earth": ship(x-112,y+81+sin(age)*8,464,-0.18)

func journal():
	var s=m.s
	var line=s.book[selected]
	var past=line.key.begins_with("MEM")
	var obscure=past and s.ending=="A"
	var changed=past and (s.cursor>=28 or (m.id=="4-3" and m.phase=="key"))
	text(92,170,"항해 일지",57,ICE,-1,true)
	text(95,274,"기록    %02d / %02d"%[selected+1,s.book.size()],28,MINT)
	box(92,377,1740,430,Color("091d33eb"),Color("25495d"))
	var caption="□  □  □" if obscure else line.title
	fit(148,418,caption,41,1520,DIM if changed else ICE,true)
	para(148,518,"□□□   □□□□□   □□□" if obscure else line.body,32,1610,DIM if changed else ICE)
	var extra=Model.data.records[line.key][2] if changed and not obscure else line.reply
	if extra: para(148,672,extra,27,1580,GOLD)
	if changed: text(1260,260,"과거 기억   /   "+("상쇄됨" if obscure else "누구의 기억인가"),27,DIM,563,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for j in 3: button(j,92+590*j,863,560,84)

func review():
	var s=m.s
	text(86,164,"항해를 돌아보며",54,ICE,-1,true)
	var top_id=Model.leader(s.v)
	for n in 5:
		var px=93+354*n
		text(px,288,Model.TRAITS[n]+"    "+str(s.v[n]),32,MINT if n==top_id else DIM,-1,true)
		box(px,353,302,9,Color("29405a"))
		box(px,353,302.0*s.v[n]/maxi(s.v.max(),1),9,MINT if n==top_id else DIM)
	var reason={"A":"상쇄 방법을 가져온 덕에 물려받은 기억을 놓을 수 있었다.","B":"시계만 돌려보냈다. "+("세 번의 신호 중 두 번 이상 답을 나눈 오르가 곁에 남았다." if s.bond>=2 else "오르와 신호를 나눈 시간이 짧았다. 나는 혼자 남았다."),"C":"집으로 향하는 결단이 앞섰다. "+("베라의 지원 없이 관문을 통과했다." if not s.T else "침묵 구역에서 상쇄 방법을 가져오지 않았다."),"D":"경계가 앞섰고 오르와 나눈 신호도 적었다. 결국 군체의 부름을 따랐다.","E":"산맥에서 성역까지 네 번 응답했고, 내 정체와 나로서의 삶을 모두 받아들였다."}
	para(93,425,reason[s.ending],34,1680,ICE)
	var proof=[]
	var prev=[0,0,0,0,0]
	for h in s.history:
		if h.v[top_id]>prev[top_id] and h.event:
			proof.append(Model.data.events[h.event].options["ABC".find(s.answers[int(h.event.substr(1))])].text)
		prev=h.v
	if proof:
		fit(94,541,"내가 한 일    ·    "+proof[0],29,1630,GOLD)
		if proof.size()>1: fit(94,598,"                     "+proof.back(),29,1630,GOLD)
	fit(94,703,"오르와 나눈 신호   %d / 3        상쇄 원리   %s        베라   %s        규소의 화음   %d / 4"%[s.bond,"기록" if s.W else "미기록","휴전" if s.T else "강행",s.chain],29,1740,MINT)
	for n in 2: button(n,93+860*n,850,830,87)

func action_scene():
	var c=pilot.c
	var ready=c.ready
	field(false,true)
	if m.s.mode==1:
		ground(c)
		var t=c.jump_in()
		if t>0.26 and t<0.61 and not c.jumps:
			box(286,817,260,12,MINT)
			text(298,515,"지금 점프",37,MINT,245,true,HORIZONTAL_ALIGNMENT_CENTER)
		if pilot.gentle: draw_dashed_line(Vector2(430,321),Vector2(430,810),MINT,3,15)
	elif m.s.mode==2:
		flight(c,m)
		if pilot.guidance:
			draw_dashed_line(Vector2(c.X,c.target),Vector2(1910,c.target),GOLD,4,19)
			text(1020,c.target-50,"안전선",25,GOLD)
		if c.shield: ring(c.X,c.y,114,Color(MINT,0.56),5)
	else:
		combat(c)
		box(66,177,268,61,INK)
		text(85,190,"이번 교전의 편향막",24,ICE)
		if pilot.warning and c.next_shot-c.time<1.0: text(802,222,"발사 임박",35,GOLD,-1,true)
		if pilot.gentle: draw_dashed_line(Vector2(c.X,c.gun_y()),Vector2(1344,c.gun_y()),MINT,3,17)
	if pilot.jam>c.time and ready:
		for n in 14: box(0,251+n*39+sin(age*20+n)*14,1920,4,Color(LILAC,0.16))
	box(0,0,1920,162,Color("051120f2"))
	fit(70,25,Model.MODES[m.s.mode]+"     /     "+pilot.name,33,1550,MINT,true)
	fit(70,85,pilot.tip,29,1680,ICE)
	box(0,158,1920*c.time/c.duration,5,MINT)
	if not ready:
		box(0,166,1920,819,Color("030b19b7"))
		box(270,290,1380,561,Color("091c30f9"),Color("538292"))
		text(360,350,["","장애물을 넘어라","고리에 높이를 맞춰라","포대를 파괴하라"][m.s.mode],49,ICE,-1,true)
		text(363,453,"Space  또는 마우스 왼쪽    ·    "+["","누를 때마다 점프","짧게 여러 번 눌러 상승","누르면 상승과 발사, 놓으면 하강"][m.s.mode],30,MINT)
		var msg="   ".join(pilot.radio)
		if not msg: msg="오르가 아직 움직이지 않은 조종간을 가리킨다. 준비되면 시작하자." if m.s.gear>=0 else "무너진 격벽 너머에서 다시 한 번 소리가 들린다."
		para(364,533,msg,27 if msg.length()<127 else 23,1185,DIM)
		button(0,361,715,1196,85)
	elif pilot.radio:
		box(0,905,1920,88,Color("081423ed"))
		fit(72,928,pilot.radio[mini(int(c.time/1.55),pilot.radio.size()-1)],28,1760,GOLD)
	bottom()

func _draw():
	regions.clear()
	if layer=="game" and pilot:
		action_scene()
		return
	field(layer!="title")
	top()
	bottom()
	match layer:
		"title":
			art("orbit")
			text(82,200,"HOMEWARD",94,ICE,-1,true)
			text(82,296,"ODYSSEY",94,MINT,-1,true)
			text(90,452,"시계 속의 집을 찾아, 열여덟 번의 항해.",34,DIM)
			stack(90,844,557)
		"book": journal()
		"recap": review()
		"new","paused","save":
			art("clock")
			text(91,261,{"new":"새 항해를 시작할까","paused":"잠시 멈춤","save":"저장할 수 없다"}[layer],55,ICE,-1,true)
			para(96,374,{"new":"이전 항해는 파일로 남는다. 이어 하기는 새 항해로 바뀐다.","paused":"이어 할 때는 현재 장면에서 시작한다. 조작 중에 게임을 닫으면 해당 구간 처음부터 다시 시작한다.","save":"저장 공간을 확인해 주세요. 계속하면 다음 저장 전까지 진행 내용이 남지 않을 수 있다."}[layer],31,835,DIM)
			stack(92,814,592)
		"game":
			art(view.art)
			fit(81,169,view.title,53,929,ICE,true)
			if m.phase=="route":
				text(87,274,view.aside,30,GOLD)
				for n in actions.size():
					var e=Model.data.events[m.s.offers[n]]
					button(n,85,404+159*n,924,132,e.signal)
				text(88,803,"출발 전에는 두 신호를 다시 볼 수 있다.",27,DIM)
			else:
				var end=para(87,278,view.body,32,918,ICE)
				if view.aside and not (m.phase=="effect" and view.aside.begins_with("항해 일지") and view.art in plates):
					end=para(87,end+21,view.aside,27,918,GOLD)
				var y=943-actions.size()*98
				if end>y+6 and not view.title in overflow: overflow.append(view.title)
				stack(84,939,y,86)
