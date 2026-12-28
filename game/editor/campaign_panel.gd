extends RefCounted
const Player=preload("res://core/map_player.gd")
const Catalog=preload("res://editor/catalog.gd")
var store=Player.Registry.new()
var active=false
var entries=[]
var visible=[]
var page=0
var filter=-1
var pending={}
var message=""
var box
var picker
var player
var bad=false

func setup(ui):
	box=ui.input_box()
	box.position=Vector2(90,183)
	box.size=Vector2(470,54)
	box.placeholder_text="맵 ID 또는 이름 검색"
	box.text_changed.connect(func(_v): find_rows(); ui.queue_redraw())
	box.text_submitted.connect(func(_v): play(ui,box.text))
	picker=FileDialog.new()
	picker.file_mode=FileDialog.FILE_MODE_OPEN_DIR
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.title="Homeward Odyssey  /  game 폴더 선택"
	picker.dir_selected.connect(func(path):
		if not store.choose(path): tell("project.godot이 있는 Homeward-Odyssey/game 폴더를 선택하세요.",true)
		else:
			refresh()
			tell("본편 폴더 연결 완료")
		ui.queue_redraw())
	ui.add_child(picker)

func tell(value,error=false):
	message=value
	bad=error

func open(ui):
	active=true
	store.studio_root()
	box.clear()
	box.show()
	ui.search.hide()
	filter=-1
	refresh()
	tell("승인본 저장 후 이곳에서 등록하세요. 등록된 맵은 작업본과 별도로 유지됩니다." if store.writable else "프로젝트 연결을 눌러 game 폴더를 선택하세요.",not store.writable)
	ui.queue_redraw()

func refresh():
	var table={}
	for id in store.ids():
		table[id]={"id":id,"old":store.lookup(id),"source":{},"folder":""}
	for mode in 3:
		for row in Catalog.entries(mode):
			for k in 2:
				if not row.approved[k]: continue
				var id=store.key(mode,row.number,bool(k))
				if not table.has(id): table[id]={"id":id,"old":{},"source":{},"folder":""}
				var entry=table[id]
				entry.folder=row.folder
				entry.source=store.source(row.folder,bool(k))
	entries=table.values()
	entries.sort_custom(func(a,b):return a.id.naturalnocasecmp_to(b.id)<0)
	find_rows()

func find_rows():
	page=0
	pending={}
	var q=box.text.strip_edges().to_upper()
	visible=[]
	for item in entries:
		if filter>=0 and not item.id.begins_with(Catalog.MODES[filter]+"_"): continue
		if q.is_empty() or (item.id+" "+item.old.get("name","")+" "+item.source.get("name","")).to_upper().contains(q): visible.append(item)

func play(ui,value):
	if not active or player or pending: return
	var id=value.strip_edges().to_upper()
	player=Player.new()
	ui.add_child(player)
	player.finished.connect(func(result):
		tell(result.map_id+"   /   "+("중단" if result.aborted else "완주" if result.success else "실패  "+result.reason)+"    ·    %.2f초"%result.seconds)
		player.queue_free()
		player=null
		box.show()
		ui.queue_redraw())
	var error=player.play_id(id,store)
	if error:
		player.queue_free()
		player=null
		tell(error,true)
	else:
		box.release_focus()
		box.hide()
		print("CAMPAIGN PLAY ",id)
	ui.queue_redraw()

func draw(ui):
	if player: return
	ui.draw_rect(Rect2(0,0,1920,1080),Color("091222"))
	ui.txt(90,87,"ODYSSEY    /    본편 맵 관리",36,ui.A)
	ui.btn(1192,42,200,"프로젝트 연결","choose")
	ui.btn(1408,42,196,"새로고침","refresh")
	ui.btn(1620,42,206,"편집 복귀","exit")
	ui.txt(92,140,store.root if store.writable else "게임 내장 맵  ·  읽기 전용",21,ui.S,1720)
	ui.btn(580,183,190,"ID로 플레이","launch",true)
	for i in 4: ui.btn(1004+208*i,183,198,["전체","RUN","FLAPPY","SHOOTING"][i],"mode"+str(i),filter==i-1)
	for f in [[105,"맵 ID"],[454,"이름"],[926,"조작"],[1090,"등록 상태"],[1370,"승인본"],[1610,"등록본"]]: ui.txt(f[0],301,f[1],22,ui.S)
	for i in mini(7,visible.size()-page*7):
		var row=visible[page*7+i]
		var source=row.source
		var old=row.old
		var info=source if source else old
		var data=info.get("data",{})
		var ref=":"+str(page*7+i)
		var y=322+i*80
		ui.box(Rect2(90,y,1736,71),ui.B)
		ui.txt(108,y+45,row.id,24,ui.A)
		ui.btn(336,y+9,83,"복사","copy"+ref)
		ui.txt(454,y+45,info.get("name","파일 오류"),24,ui.W,444)
		ui.txt(926,y+45,data.get("run_control","AUTO") if data.get("mode")==0 else "Space",21,ui.S)
		var state="등록 완료" if old and source==old else "교체 가능" if old and source else "등록본만" if old else "미등록" if source else "확인 필요"
		ui.txt(1090,y+45,state,22,ui.A if old else ui.O)
		if source and source!=old: ui.btn(1330,y+9,196,"교체" if old else "본편 등록","publish"+ref)
		if old: ui.btn(1550,y+9,245,"플레이","play"+ref,true)
	if not visible: ui.txt(480,570,"표시할 맵이 없습니다. 승인본 저장 후 새로고침하세요.",30,ui.S)
	ui.txt(92,928,message,22,ui.O if bad else ui.A,1725)
	ui.txt(92,999,"N  일반    /    F  고속      ·      맵 ID 입력 후 Enter로 실행      ·      Esc 복귀",22,ui.S)
	ui.btn(1350,964,155,"이전","prev")
	ui.txt(1545,1000,"%d / %d"%[page+1,maxi(1,ceili(visible.size()/7.0))],24,ui.W)
	ui.btn(1670,964,155,"다음","next")
	if pending:
		ui.buttons.clear()
		ui.draw_rect(Rect2(0,0,1920,1080),Color("030817db"))
		ui.box(Rect2(450,336,1020,408),ui.B)
		ui.txt(515,421,"본편 등록본 교체    /    "+pending.id,33,ui.O)
		ui.txt(515,495,"현재    "+pending.old.name,24,ui.S,900)
		ui.txt(515,548,"승인    "+pending.source.name,24,ui.W,900)
		ui.btn(921,629,220,"취소","cancel")
		ui.btn(1160,629,246,"교체 확인","confirm",true)

func publish(row):
	var error=store.publish(row.folder,row.id.ends_with("_F"),row.source,row.old)
	var before=page
	refresh()
	page=mini(before,maxi(0,ceili(visible.size()/7.0)-1))
	box.show()
	tell(error if error else row.id+"   /   본편 "+("교체" if row.old else "등록")+" 완료",error!="")

func action(ui,cmd):
	match cmd:
		"exit":
			active=false
			box.hide()
			ui.browser=false
		"choose": picker.popup_centered_ratio(.7)
		"refresh":
			refresh()
			tell("목록 새로고침 완료")
		"prev": page=maxi(0,page-1)
		"next": if (page+1)*7<visible.size(): page+=1
		"launch": play(ui,box.text)
		"cancel":
			pending={}
			box.show()
		"confirm": publish(pending)
		_:
			if cmd.begins_with("mode"):
				filter=int(cmd.right(1))-1
				find_rows()
			elif cmd.contains(":"):
				var i=int(cmd.get_slice(":",1))
				if i>=visible.size(): return
				var row=visible[i]
				match cmd.get_slice(":",0):
					"copy":
						DisplayServer.clipboard_set(row.id)
						tell("ID 복사 완료    "+row.id)
					"play": play(ui,row.id)
					"publish":
						if row.old:
							pending=row
							box.hide()
						else: publish(row)
	ui.queue_redraw()

func handle(ui,e):
	if player or picker.visible: return
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		action(ui,"cancel" if pending else "exit")
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		for b in ui.buttons:
			if b[0].has_point(e.position):
				action(ui,b[1])
				return
