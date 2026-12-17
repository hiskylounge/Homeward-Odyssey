extends RefCounted
const Sim=preload("res://modes/run/simulation.gd")
const DIR="user://RUN/"
const KEYS=["period","normal","path","target","total"]
var id:String
var defaults:Dictionary
var values:Dictionary

static func snapshot(field) -> Dictionary:
	var out:Dictionary=field.layout.caps.duplicate()
	out.period=field.layout.weather.period
	out.total=field.layout.weather.get("total",0)
	return out

func _init(stage:int,fast:bool):
	id="RUN_0%d"%(stage+1)
	defaults=snapshot(Sim.route(id,fast))
	id+="_FAST" if fast else "_NORMAL"
	values=defaults.duplicate()
	if FileAccess.file_exists(path()):
		var data=JSON.parse_string(FileAccess.get_file_as_string(path()))
		if data is Dictionary:
			for k in KEYS:
				if typeof(data.get(k)) in [TYPE_FLOAT,TYPE_INT]:
					values[k]=clampf(data[k],1,15) if k=="period" else clampi(int(data[k]),0,24 if k=="total" else 8)

func path() -> String:
	return DIR+id+"_weather.json"

func change(index:int,delta:int):
	var k:String=KEYS[index]
	if index==0: values[k]=clampf(snappedf(values[k]+delta*.1,.1),1,15)
	else: values[k]=clampi(int(values[k])+delta,0,24 if k=="total" else 8)

func save() -> bool:
	if DirAccess.make_dir_recursive_absolute(DIR)!=OK: return false
	if values==defaults:
		return not FileAccess.file_exists(path()) or DirAccess.remove_absolute(path())==OK
	var file:=FileAccess.open(path(),FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(values,"  ",true,true))
	file.flush()
	return file.get_error()==OK

static func apply(field,data:Dictionary):
	field.layout.weather.period=data.period
	field.layout.weather.total=int(data.total)
	for kind in ["normal","path","target"]: field.layout.caps[kind]=int(data[kind])
