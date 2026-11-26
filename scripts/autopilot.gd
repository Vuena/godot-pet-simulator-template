class_name Autopilot
extends Node
## Scripted demo used to record the README GIF (see tools/record.sh). It is only
## added when the game is started with the user argument `--autopilot`.
## Two pets start hungry and one wants a pat; the character walks to the bowl,
## fills it, the hungry pets run over and eat, then every pet gets a pat.

var main: Node3D
var player: Player
var rig: CameraRig

## [time in seconds, what to do]
const SCRIPT := [
	[2.6, "fill"],
	[3.6, "pet_owl"],
	[8.4, "pet_cat"],
	[9.4, "pet_fox"],
]

var _time := 0.0
var _step := 0
var _walk_target := Vector3.ZERO


func _ready() -> void:
	player.ai_active = true
	var pets := _pets()
	pets[0].food = 28.0   # Mochi the cat: hungry
	pets[1].food = 22.0   # Rusty the fox: hungry
	pets[2].love = 24.0   # Hoot the owl: wants a pat
	# Stand on the camera side of the bowl, a little to the right, so the camera
	# looks past the character at the bowl and the eating pets.
	var bowl: FoodBowl = main.bowl
	rig.yaw = 0.0
	rig.distance = 6.5
	rig._target_distance = 6.5
	var back := Basis(Vector3.UP, rig.yaw) * Vector3(0.0, 0.0, 1.0)
	var right := Basis(Vector3.UP, rig.yaw) * Vector3(1.0, 0.0, 0.0)
	_walk_target = bowl.global_position + back * 0.4 + right * 2.0
	# Start on a clear stretch of lawn to the right and walk over to the bowl.
	player.global_position = _walk_target + right * 2.5 + back * 0.8
	var to_target := _walk_target - player.global_position
	player.facing_yaw = atan2(to_target.x, to_target.z)
	for pet: Pet in pets:
		pet.global_position = player.global_position + Basis(Vector3.UP, player.facing_yaw) * pet.slot_offset
	rig.global_position = player.global_position + Vector3.UP * rig.height_offset


func _process(delta: float) -> void:
	_time += delta
	# Walk to the bowl, then stand and face it.
	var to_target := _walk_target - player.global_position
	to_target.y = 0.0
	player.ai_direction = to_target.normalized() if to_target.length() > 0.25 else Vector3.ZERO
	player.ai_run = false
	if player.ai_direction == Vector3.ZERO and _time < 6.0:
		var to_bowl: Vector3 = (main.bowl as FoodBowl).global_position - player.global_position
		player.facing_yaw = lerp_angle(player.facing_yaw, atan2(to_bowl.x, to_bowl.z), 6.0 * delta)
		player.get_node("Model").rotation.y = player.facing_yaw
	# Slow orbit so the GIF is not static.
	rig.yaw += delta * 0.03

	if _step < SCRIPT.size() and _time >= SCRIPT[_step][0]:
		match SCRIPT[_step][1]:
			"fill":
				main.fill_bowl()
			"pet_owl":
				main.pet_pet(_pets()[2])
			"pet_cat":
				main.pet_pet(_pets()[0])
			"pet_fox":
				main.pet_pet(_pets()[1])
		_step += 1


func _pets() -> Array:
	return main.get_node("Pets").get_children()
