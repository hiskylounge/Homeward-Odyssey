extends "res://campaign/voyage6/space.gd"
signal closed
const Save=preload("res://campaign/voyage18/storage.gd")
const Course=preload("res://campaign/route8/course.gd")
var save_root="user://voyage6"
var store
var keys={}
var steering=false
var pointer=Vector2.ZERO
var last_layer=""
var flash=false
var slow=false
var unsafe=false
var clock=0.0

func _ready():
	equipment()
	store=Save.new(save_root,V,16)
	m=store.load_game()
	notice=store.notice
	home()

func clear_controls():
	keys.clear()
	steering=false
	pick=-1
	regions.clear()
	busy=.38
	timer=0

func home():
	layer="home"
	page=["","",["프롤로그부터 출항","종료"],""]
	if m: page[2].push_front("지난 항해 돌아보기" if m.phase=="finish" else "이어 하기     ·     %02d / 06"%m.s.visits)
	clear_controls()
	pick=0

func persist():
	unsafe=not store.save_game(m)
	notice="저장하지 못했다. 저장 공간을 확인한 뒤 메뉴에서 재시도해 주세요." if unsafe else ""
	if not unsafe and m.phase=="finish" and not store.archive(): notice="항해는 저장했지만 사본을 보관하지 못했다."

func stamp(code):
	var elapsed=snappedf(clock,.01)
	var log_item={"leg":m.s.leg,"state":m.phase,"input":code,"seconds":elapsed}
	if helm:
		log_item.merge({"x":roundi(helm.p.x),"y":roundi(helm.p.y),"pixels":roundi(helm.distance),"hits":helm.contacts})
		helm.distance=0
		helm.contacts=0
	if course: log_item["run_seconds"]=snappedf(course.time,.01)
	store.times.append(log_item)
	clock=0.0

func begin():
	if m and (unsafe or not store.archive()):
		notice="현재 항해를 보관하지 못했습니다. 이어 하기에서 저장을 확인해 주세요."
		home()
		return
	m=V.new()
	store.times=[]
	persist()
	enter()

func enter(old="",previous_leg=-1):
	layer="play"
	clear_controls()
	clock=0.0
	course=null
	flash=false
	tip=""
	tip_time=0
	if m.moving:
		# Honor the exact point reached across a successful landing or tow.
		var preserve=helm!=null and previous_leg==m.s.leg and old in V.MOVING
		if not preserve: helm=Helm.new(m)
		elif old!=m.phase:
			helm.velocity=Vector2.ZERO
			helm.time=0
			helm.elapsed=0
			helm.flashing=0
		if m.phase=="flight" and m.s.leg>1 and not (m.s.leg==5 and m.s.harbor) and not (m.s.leg==6 and m.s.safe):
			tip=m.s.news
			tip_time=4.6
		elif m.phase=="lab":
			tip=m.s.news
			tip_time=5.2
		if m.phase=="flight" and m.s.leg==6 and m.s.safe:
			tip="수송선  “화물까지 지켜 줘서 고맙습니다. 이제 잔해는 없어요.”" if m.s.tow=="A" else "수송선 지도와 현재 위치 일치. 안전선 통과."
			tip_time=2.0
		if m.phase in V.ORBIT: busy=.43
		return
	helm=null
	if m.running:
		slow=m.s.back=="slow"
		course=Course.new("wire","RUN")
		course.rocks=[]
		var arr={"wreck":[3.45,5.87],"canyon":[2.95,5.04,7.05],"sand":[2.85,4.95,6.88,9.15]}[m.phase]
		for t in arr: course.rocks.append([t,60 if slow else 83+(int(t*10)%4)*7,65 if slow else 84])
		course.duration=arr.back()+1.18
		course.start()
		busy=.19
		return
	page=m.story()
	# No implicit selection on a decision. Space is reserved for physical actions.
	busy=.56 if old in V.RUNNING or old in V.MOVING else .34
	if m.phase=="knock" and m.s.knocks: busy=.14
	if m.phase=="intro": pick=0

func submit(cmd):
	var old=m.phase
	var previous_leg=m.s.leg
	var t=m.tape.size()
	if not m.push(cmd): return
	# The record is attributed to the phase where the input was made.
	stamp(cmd)
	var entry=store.times.back()
	entry.leg=previous_leg
	entry.state=old
	entry["serial"]=t+1
	persist()
	enter(old,previous_leg)
	if m.phase=="retry": play("fail")
	elif m.phase=="rescue":
		play("tug")
		get_tree().create_timer(.21).timeout.connect(play.bind("tug"),CONNECT_ONE_SHOT)
	elif m.phase=="knock" or m.phase=="pull": play("tug")
	elif m.phase in V.ORBIT or cmd==V.SAFE: play("cue")
	elif m.s.leg>previous_leg or m.phase in ["lab","finish"]: play("done")
	else: play("select")

func pause_menu():
	if layer!="play": return
	stamp("pause")
	persist()
	layer="pause"
	page=["엔진 대기","계속하면 지금 위치에서 조종을 재개한다. 게임을 종료하면 지금 구간의 진입 지점에서 시작한다.",["계속한다","항해 일지를 연다","저장하고 출항 화면으로"],"orbit"]
	clear_controls()
	pick=0

func book():
	if not layer in ["play","pause"]: return
	last_layer=layer
	if layer=="play":
		stamp("journal")
		persist()
	layer="journal"
	index=m.s.book.size()-1
	clear_controls()
	busy=.15

func resume_play():
	layer="play"
	clear_controls()
	page=m.story() if not m.moving and not m.running else []
	if helm and m.phase=="flight" and not tip:
		tip="방향키나 마우스로 조종하세요."
		tip_time=1.2

func close_book():
	if last_layer=="pause":
		layer="pause"
		clear_controls()
		pick=0
	else: resume_play()

func activate(i):
	match layer:
		"home":
			if m and i==0:
				enter()
				return
			if i==page[2].size()-1:
				closed.emit()
				return
			if m or store.blocked:
				layer="new"
				page=["새 항해를 시작할까","이전 항해는 파일로 남긴다. 이어 하기는 새 항해로 바뀐다.",["처음부터 시작한다","돌아간다"],"clock"]
				clear_controls()
				pick=1
			else: begin()
		"new":
			if i==0: begin()
			else: home()
		"pause":
			if i==0: resume_play()
			elif i==1: book()
			else:
				persist()
				if not unsafe: home()
		"journal":
			if i==2: close_book()
			else: index=posmod(index+(1 if i==1 else -1),m.s.book.size())
		"play":
			if m.phase=="finish":
				if i==0: book()
				else: home()
			elif not course: submit(i)

func _notification(what):
	if not is_node_ready() or layer!="play": return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: pause_menu()
	elif what==NOTIFICATION_WM_CLOSE_REQUEST:
		stamp("close")
		persist()

func _input(ev):
	if ev is InputEventKey and ev.echo: return
	var key=ev.keycode if ev is InputEventKey else 0
	var motion=ev is InputEventMouseMotion or ev is InputEventScreenDrag
	var mouse=(ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT) or ev is InputEventScreenTouch
	if not motion and not mouse and not key: return
	if mouse or motion: pointer=ev.position
	if not motion and not ev.pressed:
		if key: keys.erase(key)
		if mouse: steering=false
		return
	if key==KEY_ESCAPE:
		match layer:
			"home": closed.emit()
			"journal": close_book()
			"pause": resume_play()
			"new": home()
			"play": pause_menu()
		return
	if key==KEY_J:
		if layer=="journal": close_book()
		else: book()
		return
	if key==KEY_M:
		quiet=not quiet
		play("select")
		return
	if mouse or motion:
		for k in regions:
			if regions[k].has_point(pointer):
				if not steering: pick=k
				if mouse and busy<=0: activate(k)
				return
		if motion: return
	if layer=="play" and helm:
		if key in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_SHIFT]:
			keys[key]=true
			return
		if mouse:
			steering=true
			return
		if busy<=0:
			if key==KEY_X and (V.BYPASS in regions or m.phase in V.ORBIT): submit(V.BYPASS)
			elif m.phase in V.ORBIT:
				if key==KEY_E: submit(V.ECHO if m.s.leg==4 else 0)
				elif key==KEY_Q and m.encounter()[2]: submit(1)
		return
	if layer=="play" and course:
		if busy<=0 and (mouse or key in [KEY_SPACE,KEY_UP]):
			course.press()
			play("jump")
		return
	if busy>0: return
	if layer=="journal" and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		activate(0 if key in [KEY_UP,KEY_LEFT] else 1)
		return
	if layer=="play" and m.phase=="knock" and key in [KEY_SPACE,KEY_ENTER]:
		submit(0)
		return
	var count=3 if layer=="journal" else page[2].size()
	if key>=KEY_1 and key<KEY_1+count: activate(key-KEY_1)
	elif key in [KEY_ENTER,KEY_KP_ENTER]:
		if pick>=0 and pick<count: activate(pick)
		elif count==1: activate(0)
		else: pick=0
	elif key in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		var d=-1 if key in [KEY_UP,KEY_LEFT] else 1
		pick=posmod(pick+d,count) if pick>=0 else (0 if d>0 else count-1)
		play("select")

func axis():
	if steering:
		var diff=pointer-(helm.p+helm.offset())
		return (diff/110.0).limit_length() if diff.length()>17 else Vector2.ZERO
	return Vector2(float(KEY_D in keys or KEY_RIGHT in keys)-float(KEY_A in keys or KEY_LEFT in keys),float(KEY_S in keys or KEY_DOWN in keys)-float(KEY_W in keys or KEY_UP in keys))

func _process(dt):
	age+=dt
	busy=maxf(0,busy-dt)
	timer+=dt
	if layer=="play":
		clock+=dt
		tip_time-=dt
		if helm:
			var bumps=helm.contacts
			var result=helm.step(dt,axis(),KEY_SHIFT in keys)
			if helm.contacts>bumps: play("tug")
			if result>=0:
				if result in [V.HARBOR,V.SAFE] or (result==V.ARRIVE and m.s.leg==4) or (result==V.REACH and m.phase=="hook"):
					var keys_before=keys.duplicate()
					var moving_mouse=steering
					submit(result)
					keys=keys_before
					steering=moving_mouse
				else: submit(result)
		elif course:
			var left=minf(dt,.1)*(.68 if slow else 1.)
			while left>0 and not course.result:
				course.tick(minf(left,1./120),false)
				left-=1./120
			var cue=course.jump_in()>0.26 and course.jump_in()<.6
			if cue and not flash: play("cue")
			flash=cue
			if course.result: submit(V.REACH if course.result=="reach" else V.MISS)
	sky_frame()
	queue_redraw()

func _draw():
	regions.clear()
	if layer=="play" and helm:
		detail()
		pilot_view()
		direction()
		if m.phase=="quiet" and 0 in regions:
			regions[V.ECHO]=regions[0]
			regions.erase(0)
	elif layer=="play" and course: runway()
	else:
		field(layer!="home")
		panel()
	rail()
	foot()
