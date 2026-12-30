extends RefCounted
# Debug-only, local and append-only. The game never restores state from a report.
const Lines=preload("res://campaign/story_lines.gd")
const ROOT="user://campaign/playtests"
var path=""
var number=0
var warning=""

static func identify(state):
	if not OS.is_debug_build(): return
	var id=state.get("play_id","")
	if id is String and id.length()==20 and id.is_valid_int(): return
	# Don't consume the RNG used for the next route.
	var stamp=Time.get_datetime_string_from_system(false).replace("-","").replace("T","").replace(":","")
	var suffix=int(Time.get_unix_time_from_system()*1000000)%1000000
	state.play_id=stamp+("%06d"%suffix)
	while FileAccess.file_exists(ROOT.path_join(filename(state))):
		suffix=(suffix+1)%1000000
		state.play_id=stamp+("%06d"%suffix)

static func filename(state):
	var id=state.play_id
	return "%s-%s-%s_%s.txt"%[id.left(8),id.substr(8,6),id.right(6),"preview" if state.preview else "story"]

static func files():
	if not DirAccess.dir_exists_absolute(ROOT): return []
	var times={}
	for name in DirAccess.get_files_at(ROOT):
		if name.ends_with("_story.txt") or name.ends_with("_preview.txt"):
			times[name]=FileAccess.get_modified_time(ROOT.path_join(name))
	var list=times.keys()
	list.sort_custom(func(a,b): return times[a]>times[b] if times[a]!=times[b] else a>b)
	return list

func begin(trip,resuming=false):
	if not OS.is_debug_build(): return
	path=ROOT.path_join(filename(trip.state))
	number=0
	warning=""
	if FileAccess.file_exists(path):
		var old=FileAccess.open(path,FileAccess.READ)
		if not old or not resuming:
			failed()
			path=""
			return
		number=old.get_as_text().count("\n[#")
		old.close()
	var label="회차 시작"
	if resuming: label="이어하기" if number else "이어하기 · 이 시점부터 상세 기록"
	write(trip,{},label)

func failed():
	warning="플레이 기록 저장 실패 · 게임 저장과 별도로 기록 폴더를 확인해 주세요."
	push_warning(warning)

func append(block):
	if DirAccess.make_dir_recursive_absolute(ROOT)!=OK:
		failed()
		return
	var exists=FileAccess.file_exists(path)
	var file=FileAccess.open(path,FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if not file:
		failed()
		return
	file.seek_end()
	file.store_string(block)
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	if ok: number+=1
	else: failed()

static func scene(trip):
	var s=trip.state
	if s.has("run") and s.node!="A2-01": return trip.arc.present(s)
	var data=trip.book[s.node].duplicate()
	if s.flags.get("stabilizer",false) and data.has("stable"): data.body=data.stable
	return data

# Capture what the player could choose before resolve() replaces the state.
func capture(trip,index):
	if not OS.is_debug_build() or path=="": return {}
	var s=trip.state
	var here=scene(trip)
	var opts=trip.options()
	var choices=[]
	for i in opts.size():
		var o=opts[i]
		var label=o.label
		if o.get("hint",""): label+=" ("+o.hint+")"
		if o.get("mode",""): label+=" / "+o.mode
		if o.get("risk",""): label+=" / "+o.risk
		if o.get("blocked",false): label+=" [선택 불가]"
		choices.append("%d. %s"%[i+1,label])
	if trip.can_explore(): choices.append("탐험. 일반 행성 탐험 / RUN")
	if index>=opts.size() or (index<0 and not trip.can_explore()): return {}
	var choice=choices[-1] if index<0 else choices[index]
	var key="PLANET-RUN" if index<0 else opts[index].get("key","")
	var detail=[]
	var verdict=""
	if s.has("run") and s.run.leg and (s.run.destination or s.node==s.run.leg):
		detail.append("여행  %s · 구간 %d / %d · 누적 완료 %d회"%[s.run.leg,s.run.step+1,trip.arc.steps(s.run),s.run.completed])
	if s.message: detail.append("직전 안내  "+s.message)
	if s.node.begins_with("P0") or s.node.begins_with("A1-") or (s.has("run") and s.node!="SUMMARY" and not trip.arc.cfg.legs.has(s.node)):
		for line in Lines.pages(s,here):
			detail.append((line[0] if line[0] else "장면")+"  "+line[1].replace("\n","  "))
		if s.node=="A2-03" and s.has("run") and index>=0:
			detail.append("응답 장면  "+Lines.RESPONSES[index][1].replace("\n","  "))
	elif here.body: detail.append("장면  "+here.body.replace("\n","  "))
	detail.append("선택지  "+"  |  ".join(choices))
	detail.append("선택  "+choice+("  ["+key+"]" if key else ""))
	if index>=0 and s.has("run") and trip.arc.cfg.legs.has(s.node):
		var offer=s.run.offers[index]
		var method="자동 도착 예정" if not offer.flight else offer.flight
		verdict="출발 판정  ·  선택 항로  %s · 거리 %d · 필요 연료 %d · %s"%[offer.event,offer.get("distance",offer.cost),offer.cost,method]
	elif s.node=="CROSS": detail.append("목적지  "+s.run.destination)
	if s.has("planet"):
		detail.append("탐험 가능  자원 "+trip.voyage.policy.exploration.resources[int(s.planet)].name)
	return {"node":s.node,"title":here.title,"verdict":verdict,"detail":detail,"fuel":s.get("fuel"),"log_size":s.log.size()}

static func status(trip):
	var s=trip.state
	var parts=[]
	var config=trip.arc.cfg
	for j in config.gear.size():
		if s.flags.get(config.gear[j],false): parts.append(config.gear_names[j])
	if s.has("fuel") and s.flags.has("joined"):
		parts.append("동행 중" if s.flags.get("together",false) else "단독")
	if s.has("run"):
		var r=s.run
		parts.append("출발 %d · 여행 완료 %d · 탐험 %d · 평판 %+d"%[r.jumps,r.completed,r.visits,r.rep])
		if r.path: parts.append("귀환 "+r.path)
		if r.plan: parts.append("약속 "+r.plan)
		var scores=[]
		for quality in r.traits:
			if r.traits[quality]: scores.append("%s %d"%[quality,r.traits[quality]])
		if scores: parts.append(" / ".join(scores))
		if r.marks: parts.append("단서 "+", ".join(r.marks.keys()))
	return " · ".join(parts)

func write(trip,before,label,extra=""):
	if not OS.is_debug_build() or not path: return
	var s=trip.state
	var now=Time.get_datetime_string_from_system(false,true)
	var current=scene(trip)
	var rows=[]
	if number==0:
		rows.append("Homeward Odyssey  /  "+("개발용 진행 테스트" if s.preview else "본편")+"  /  "+path.get_file())
		rows.append("시작 "+now+"  ·  게임 "+str(ProjectSettings.get_setting("application/config/version",""))+"  ·  Godot "+Engine.get_version_info().string)
	var origin=before.get("node",s.node)
	rows.append("\n[#%04d] %s  ·  %s  ·  %s  %s"%[number+1,now,label,origin,before.get("title",current.title)])
	if before: rows.append_array(before.detail)
	if extra: rows.append(extra)
	if before and s.log.size()>before.log_size:
		if before.get("verdict",""): rows.append(before.verdict)
		var entry=s.log[-1]
		var outcome="진행" if entry.success else "실패"
		if s.node=="END-bad": outcome="배드 엔딩"
		rows.append("결과  "+outcome+("  ·  "+entry.result if entry.result else ""))
		if entry.get("reply",""): rows.append("동료  "+entry.reply)
		if entry.get("thought",""): rows.append("회고  "+entry.thought)
		rows.append("이동  "+origin+" → "+s.node+"  "+current.title)
	if s.has("fuel"):
		var old=before.get("fuel")
		var prefix=""
		if before and old!=s.fuel: prefix=("미지급" if old==null else str(int(old)))+" → "
		rows.append("연료  "+prefix+str(int(s.fuel)))
	var info=status(trip)
	if info: rows.append("상태  "+info)
	if s.has("run") and s.run.ending:
		rows.append("결말  "+trip.book["END-"+s.run.ending].title)
		if s.run.loss: rows.append("종료 사유  "+s.run.loss)
	append("\n".join(rows)+"\n")
