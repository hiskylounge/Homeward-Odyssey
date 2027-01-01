extends RefCounted
## Two generations. A new checkpoint replaces only the inactive bank.
# A deterministic public fixture, constructed through the normal state machine.
const RESCUE = "26 hello next 03 run miss next 17 gift bench slip next 21 prepare beep next 31 hit hit ack look next 09 line next 07 save hook"
const Voyage = preload("res://campaign/route8/voyage.gd")
var model = Voyage.new()
var folder = "user://campaign/route8"
var bank = -1
var generation = 0
var note = ""
var blocked = false

func _init(path="user://campaign/route8"):
	folder = path

func slot(index):
	return folder.path_join("voyage%d.json" % index)

func decode(path):
	var file = FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 2097152: return {}
	var json = JSON.new()
	if json.parse(file.get_as_text()) != OK: return {}
	var record = json.data
	if not (record is Dictionary and record.get("schema") == 11 and record.get("content") == model.data.content):
		return {}
	if typeof(record.get("generation")) not in [TYPE_FLOAT, TYPE_INT] or record.generation < 1: return {}
	var state = record.get("state")
	if not (state is Dictionary and state.get("run") is String and state.get("trail") is Array): return {}
	if state.run.is_empty() or state.trail.size() > 4096: return {}
	# Reconstruct typed integers and recheck dependencies before accepting a save.
	var previous = model.s
	var device = state.get("gear","")
	if device not in model.devices: return {}
	if state.run.begins_with("equip-"):
		if not state.run.begins_with("equip-"+device+"-"): return {}
	elif device!="translator": return {}
	model.reset(state.run,device)
	var valid = true
	for key in state.trail:
		if not key is String or not model.proceed(key):
			valid = false
			break
	var actual = model.s
	model.s = previous
	if previous.gear!=device: model.set_gear(previous.gear)
	if not valid or JSON.parse_string(JSON.stringify(actual)) != state: return {}
	return {"state":actual, "generation":int(record.generation)}

func restore():
	bank = -1
	generation = 0
	note = model.error
	blocked = not note.is_empty()
	if blocked: return false
	var bad = false
	for j in 2:
		if not FileAccess.file_exists(slot(j)): continue
		var rec = decode(slot(j))
		if rec.is_empty():
			bad = true
		elif rec.generation > generation:
			model.s = rec.state
			generation = rec.generation
			bank = j
	if bad:
		blocked = bank == -1
		note = "기록을 읽을 수 없습니다. 두 원본을 보존했습니다. 저장 폴더에서 확인하세요." if blocked else "손상된 기록이 있어 마지막 정상 기록을 열었습니다."
	return bank != -1

func write():
	var root = ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(root) != OK: return false
	var next = 1 if bank == 0 else 0
	var target = ProjectSettings.globalize_path(slot(next))
	var temp = target + ".tmp"
	var file = FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify({"schema":11,"content":model.data.content,"generation":generation+1,"state":model.s}))
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	if not ok: return false
	var checked = decode(temp)
	if checked.is_empty() or checked.generation != generation + 1: return false
	if DirAccess.rename_absolute(temp,target) != OK: return false
	bank = next
	generation += 1
	note = ""
	return true

# A local action may open a visit. Save both transitions together. Reading
# the other call never mutates the voyage, even when the write fails.
func commit(key, revision, port=""):
	if blocked or revision != model.s.rev: return false
	var old = model.s
	if port and (old.phase!="route" or port not in old.offered or key=="$new"): return false
	if key == "$rescue":
		if not folder.contains("/route8_rewards/") or port: return false
		model.reset("rescue-%d" % Time.get_ticks_usec())
		for action in RESCUE.split(" "):
			if not model.proceed(action):
				model.s = old
				note = "구조 시점을 준비할 수 없습니다."
				return false
		if model.s.phase!="pay" or "receipt" not in model.s.flags:
			model.s = old
			return false
	elif key.begins_with("$equip/"):
		var device = key.trim_prefix("$equip/")
		if port or not device in model.devices: return false
		model.reset("equip-%s-%d-%d" % [device,int(Time.get_unix_time_from_system()),Time.get_ticks_usec()],device)
	elif key == "$new":
		model.reset("%d-%d" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	else:
		model.s = old.duplicate(true)
		if port and not model.proceed(port, revision):
			model.s = old
			return false
		if not model.proceed(key, model.s.rev):
			model.s = old
			return false
	if write(): return true
	model.s = old
	model.set_gear(old.gear)
	note = "저장하지 못했습니다. 직전 기록은 그대로입니다."
	return false
