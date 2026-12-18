extends Resource

# label, default, increment, minimum, maximum
const FIELDS = {
 "normal":["일반 이동 시간  (초)",4.0,0.1,1,10],
 "fast":["고속 이동 시간  (초)",3.0,0.1,1,10],
 "rise":["상승 높이  (% H)",12.0,1,1,45],
 "apex":["최고점 시간  (초)",0.5,0.05,0.1,2],
 "gravity":["하강 중력 배율",1.0,0.1,0.1,4],
 "terminal":["최대 하강 속도 배율",0.8,0.05,0.1,3],
 "height":["기체 높이  (% H)",9.0,0.5,3,20],
 "width_hit":["판정 가로  (%)",90.0,1,30,110],
 "height_hit":["판정 세로  (%)",90.0,1,30,110],
 "warning":["경고 거리  (% H)",20.0,1,1,50],
 "opacity":["경고 강도  (%)",35.0,5,0,100]
}
var fields = FIELDS.duplicate()
func enable_shooting():
	fields.merge({
		"shot_height":["미사일 높이  (% H)",0.9,0.05,0.3,3.0],
		"shot_ratio":["미사일 길이  (높이 배수)",4.0,0.25,1.0,8.0],
		"enemy_break":["적 미사일 균열 파괴  (0 꺼짐 / 1 켜짐)",1,1,0,1],
		"shot_speed":["미사일 속도  (W/초)",1.0,0.05,0.3,3.0]
	})

@export var values: Dictionary = {}

func _init():
	restore()

func restore(source := {}):
	# Keep the previous descent profile, including for recordings made before v0.9.1.
	values["fall_rise"] = source.get("fall_rise",source.get("rise",15.0))
	for key in fields:
		var f = fields[key]
		values[key] = clampf(float(source.get(key,f[1])), f[3], f[4])

func adjust(index:int, direction:int):
	var k = fields.keys()[index]
	var f = fields[k]
	values[k] = snappedf(clampf(values[k]+direction*f[2], f[3], f[4]),0.01)
