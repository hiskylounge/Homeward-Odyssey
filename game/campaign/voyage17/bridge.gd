extends "res://campaign/voyage17/cabin.gd"
signal closed
const Save=preload("res://campaign/voyage18/storage.gd")
var save_root="user://voyage17"
var model_type=V
var schema=17
var store
var unsafe=false
var elapsed=0.
var last_layer="play"
var fixed_seed=-1

func _ready():
	equipment()
	store=Save.new(save_root,model_type,schema)
	m=store.load_game()
	notice=store.notice
	home()

func reset_controls():
	pick=-1
	regions.clear()
	busy=.34
	timer=0.

func home():
	layer="home"
	course=null
	page=["","",["프롤로그부터 출항","종료"]]
	if m: page[2].push_front("지난 항해 돌아보기" if m.phase=="finish" else "이어 하기     ·     %02d / 06"%m.s.visits)
	reset_controls()
	pick=0
	window_frame()

func persist():
	unsafe=not store.save_game(m)
	notice="저장 공간을 확인한 뒤 정지 메뉴에서 저장을 다시 시도해 주세요." if unsafe else ""
	if not unsafe and m.phase=="finish" and not store.archive(): notice="항해는 저장했지만 사본을 남기지 못했다."

func stamp(input):
	var item={"leg":m.s.leg,"state":m.phase,"input":input,"event":m.code if m.event else "","seconds":snappedf(elapsed,.01)}
	if m.phase=="route":
		item.offers=m.offers.duplicate()
		item.event=""
		if typeof(input)==TYPE_INT: item.event="S%02d"%m.offers[input]
	elif course:
		item.mode=course.mode
		item.action_seconds=snappedf(course.time,.01)
		item.assist=m.s.slow
	if m.at_window: item.automatic=typeof(input)==TYPE_INT
	elapsed=0.
	store.times.append(item)

func begin():
	if m and (unsafe or not store.archive()):
		notice="현재 항해를 보관할 수 없습니다. 이어 하기로 저장을 확인해 주세요."
		home()
		return
	m=model_type.new(fixed_seed if fixed_seed>=0 else randi())
	store.times=[]
	persist()
	enter()

func set_course():
	if m.mode=="RUN":
		course=Course.new("wire","RUN")
		course.rocks=[]
		var times={0:[2.87,5.07],4:[2.7,4.65,6.73],7:[2.94,5.02,7.1],9:[2.7,4.69,6.8,8.91],5:[2.97,5.41,7.3]}
		for t in times[m.event]: course.rocks.append([t,61 if m.s.slow else 92,67 if m.s.slow else 84])
		course.duration=course.rocks.back()[0]+1.1
	else:
		course=Course.new("hook" if m.event==7 else "solo","FLAPPY")
		course.target={7:588.,4:452.,1:602.,2:636.,14:414.,9:512.}[m.event]
		course.radius=183 if m.s.slow else 135
		course.vy=-86
	# The captain's map can help on the next local approach, never during warp.
	if m.s.assisted and m.s.leg==5:
		if course.mode=="RUN": course.rocks.pop_front()
		else: course.radius+=30
	course.start()
	warmup=1.35
	cue=false

func enter(old=""):
	layer="play"
	reset_controls()
	transition=0.
	elapsed=0.
	course=null
	page=m.page()
	if m.phase=="action": set_course()
	if m.phase=="intro": pick=0
	if old in ["action","arrival"] or m.phase in ["route","chair","lab","port","finish"]: busy=.55
	if m.phase=="knock" and m.s.knocks: busy=.15
	window_frame()

func submit(cmd):
	var old=m.phase
	var before=elapsed
	stamp(cmd)
	if not m.push(cmd):
		store.times.pop_back()
		elapsed=before
		return
	persist()
	enter(old)
	if m.phase=="retry": play("fail")
	elif m.phase in ["warp","knock","rescue"]: play("tug")
	elif m.phase in ["arrival","decision","finish","route"]: play("done")
	elif m.phase=="signal": play("cue")
	else: play("select")

func pause_menu():
	if layer!="play": return
	stamp("pause")
	persist()
	layer="pause"
	page=["일시 정지","계속하면 지금 장면으로 돌아간다. 종료하면 진행 중인 모드는 시작 지점부터 다시 플레이한다.",["계속한다","항해 일지를 연다","저장하고 출항 화면으로"]]
	reset_controls()
	pick=0

func book():
	if layer not in ["play","pause"]: return
	last_layer=layer
	if layer=="play":
		stamp("journal")
		persist()
	layer="journal"
	index=m.s.book.size()-1
	reset_controls()
	busy=.18

func resume_play():
	layer="play"
	reset_controls()
	page=m.page()
	if course: warmup=maxf(warmup,.75)

func close_book():
	if last_layer=="pause":
		layer="pause"
		reset_controls()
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
				page=["새 항해를 시작할까?","이전 기록은 사본으로 남긴다. 이어 하기는 새 항해로 바뀐다.",["처음부터 출항한다","돌아간다"]]
				reset_controls()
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
			elif not m.at_window and not course: submit(i)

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
	if not motion and (not (mouse or key) or not ev.pressed): return
	if key==KEY_ESCAPE:
		match layer:
			"home": closed.emit()
			"journal": close_book()
			"pause": resume_play()
			"play": pause_menu()
			"new": home()
		return
	if key==KEY_J:
		if layer=="journal": close_book()
		else: book()
		return
	if key==KEY_M:
		quiet=not quiet
		play("select")
		return
	if layer=="play":
		if m.at_window: return
		if course:
			if warmup<=0. and (mouse or key in [KEY_SPACE,KEY_UP]):
				course.press()
				play("jump" if course.mode=="RUN" else "pulse")
			return
	if busy>0: return
	if mouse or motion:
		for i in regions:
			if regions[i].has_point(ev.position):
				pick=i
				if mouse: activate(i)
				return
		return
	if layer=="journal" and key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		activate(0 if key in [KEY_LEFT,KEY_UP] else 1)
		return
	if layer=="play" and m.phase=="knock" and key==KEY_SPACE:
		submit(0)
		return
	var count=3 if layer=="journal" else page[2].size()
	if key>=KEY_1 and key<KEY_1+count: activate(key-KEY_1)
	elif key in [KEY_ENTER,KEY_KP_ENTER]:
		if pick>=0 and pick<count: activate(pick)
		elif count==1: activate(0)
		else: pick=0
	elif key in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		var dir=-1 if key in [KEY_UP,KEY_LEFT] else 1
		pick=posmod(pick+dir,count) if pick>=0 else (0 if dir>0 else count-1)
		play("select")

func warp_seconds():
	return V.WARP_SECONDS

func _process(dt):
	age+=dt
	busy=maxf(0,busy-dt)
	if layer=="play":
		timer+=dt
		elapsed+=dt
		if m.at_window:
			transition+=minf(dt,.1)
			if m.phase=="warp" and transition>=warp_seconds(): submit(V.ARRIVE)
			elif m.phase=="arrival" and transition>=V.ARRIVAL_SECONDS: submit(V.RECEIVE)
		elif course:
			if warmup>0:
				warmup=maxf(0,warmup-dt)
			else:
				var left=minf(dt,.1)*(.68 if m.s.slow else 1.)
				while left>.000001 and not course.result:
					course.tick(minf(left,1./120),false)
					left-=1./120
				var lit=course.mode=="RUN" and course.jump_in()>.26 and course.jump_in()<.6
				if lit and not cue: play("cue")
				cue=lit
				if course.result:
					submit(V.CLEAR if course.result in ["reach","hook","safe"] else V.MISS)
	window_frame()
	queue_redraw()
