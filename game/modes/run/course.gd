extends Resource

@export var stage_id := "RUN_01"
@export_range(60,90) var target_seconds := 60
@export_range(100,2000) var base_speed := 600.0
@export_range(1,3) var fast_ratio := 1.6
@export_range(1,500) var jump_height := 270.0
@export_range(0.1,1.5) var apex_seconds := 0.6
@export_range(1,3) var fall_ratio := 1.5
@export_range(1,3.5) var fast_view := 1.4
@export var capsule_size := Vector2(60,120)
@export var foot_gap := 8.0

func launch_speed() -> float:
	return 2.0 * jump_height / apex_seconds

func gravity() -> float:
	return launch_speed() / apex_seconds
