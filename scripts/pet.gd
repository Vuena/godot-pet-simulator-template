class_name Pet
extends CharacterBody3D
## A pet with two needs (food and love) that follows the player.
##
## Behaviour in short:
##   * FOLLOW: it walks to its own spot behind the player. Far away it runs (the
##     owl flies), close by it walks; standing still it idles, sits, then sleeps.
##   * Food drops over time. Below `hungry_below` it goes to the bowl if there is
##     food in it (TO_BOWL), eats one serving (EATING) and comes back full.
##   * Love drops over time too. Petting it (pet_me) adds love, plays a happy clip
##     and makes it hop (HAPPY).
##   * A bubble over its head shows what it needs: food, love, or "zzz".

signal needs_changed

enum State { FOLLOW, TO_BOWL, EATING, HAPPY }

## Per species: model, scale, speeds, the clip used when running and when petted.
const SPECIES := {
	"cat": {
		"path": "res://assets/pets/animal_cat.glb",
		"scale": 1.8, "walk_speed": 2.4, "run_speed": 5.4,
		"run_clip": "run", "happy_clip": "jump", "hover": 0.0, "head": 1.15,
	},
	"fox": {
		"path": "res://assets/pets/animal_fox.glb",
		"scale": 1.8, "walk_speed": 2.6, "run_speed": 5.8,
		"run_clip": "run", "happy_clip": "jump", "hover": 0.0, "head": 1.2,
	},
	"owl": {
		"path": "res://assets/pets/animal_owl.glb",
		"scale": 1.8, "walk_speed": 2.2, "run_speed": 5.2,
		"run_clip": "fly", "happy_clip": "call", "hover": 0.9, "head": 1.3,
	},
}

const LOOPING_CLIPS := ["idle", "walk", "run", "fly", "eat", "sleep"]

@export_enum("cat", "fox", "owl") var species := "cat"
@export var display_name := "Mochi"
## Where the pet wants to stand, relative to the player (x = right, z = forward).
@export var slot_offset := Vector3(-1.3, 0.0, -1.8)
## Seconds standing still before the pet sits down, and before it falls asleep.
@export var sit_after := 5.0
@export var sleep_after := 16.0

@export_group("Needs")
## Both needs go from 0 to 100. These are the points lost per second.
@export var food_decay := 0.9
@export var love_decay := 0.6
## Below this the pet looks for food; below `needy_below` it shows a bubble.
@export var hungry_below := 55.0
@export var needy_below := 35.0
## What one meal and one pat add.
@export var meal_value := 55.0
@export var pat_value := 30.0
@export var eat_time := 3.2

var food := 100.0
var love := 100.0
var state := State.FOLLOW

## Set by main.gd: the node to follow (it must expose `facing_yaw`) and the bowl.
var leader: Player
var bowl: FoodBowl

var _config: Dictionary
var _model: Node3D
var _bubble: Sprite3D
var _bubble_kind := ""
var _animation_player: AnimationPlayer
var _current_clip := ""
var _yaw := 0.0
var _moving := false
var _idle_time := 0.0
var _next_idle_alt := 4.0
var _one_shot_time := 0.0   # a one-shot clip (idle_alt, sit) is playing
var _state_time := 0.0      # time left in EATING / HAPPY, time spent in TO_BOWL
var _detour_side := 1.0     # which way to go round an obstacle when it is dead ahead
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_config = SPECIES[species]
	_model = $Model
	_model.scale = Vector3.ONE * _config["scale"]
	var instance: Node3D = (load(_config["path"]) as PackedScene).instantiate()
	_model.add_child(instance)
	_animation_player = AnimUtil.find_animation_player(instance)
	AnimUtil.set_looping(_animation_player, LOOPING_CLIPS)
	AnimUtil.setup_lod(instance)
	_next_idle_alt = randf_range(3.0, 7.0)

	_bubble = Sprite3D.new()
	_bubble.pixel_size = 0.045
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bubble.shaded = false
	_bubble.no_depth_test = true
	_bubble.render_priority = 1
	_bubble.position.y = _config["head"]
	_bubble.visible = false
	add_child(_bubble)
	_play("idle")


func _physics_process(delta: float) -> void:
	_update_needs(delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta

	match state:
		State.HAPPY:
			_state_time -= delta
			_stand_still(delta)
			_face(_direction_to(leader.global_position if leader else global_position), delta * 0.5)
			if _state_time <= 0.0:
				state = State.FOLLOW
		State.TO_BOWL:
			_walk_to_bowl(delta)
		State.EATING:
			_eat(delta)
		_:
			if _wants_food():
				state = State.TO_BOWL
				_state_time = 0.0
			elif leader != null:
				_follow(delta)

	move_and_slide()
	_update_hover(delta)
	_update_bubble(delta)


## Called when the player clicks the pet. Returns true if it reacted.
func pet_me() -> bool:
	if state == State.HAPPY:
		return false
	love = minf(love + pat_value, 100.0)
	needs_changed.emit()
	if state == State.EATING:
		return true  # it purrs but keeps eating
	if state == State.TO_BOWL and bowl != null:
		bowl.release(self)
	state = State.HAPPY
	var clip: String = _config["happy_clip"]
	_state_time = maxf(AnimUtil.clip_length(_animation_player, clip), 0.8)
	_one_shot_time = 0.0
	_idle_time = 0.0
	_play(clip, true)
	if is_on_floor():
		velocity.y = 3.2  # a little hop
	return true


## A short word for the HUD.
func mood() -> String:
	match state:
		State.EATING:
			return "Eating"
		State.TO_BOWL:
			return "Going to eat"
		State.HAPPY:
			return "Happy!"
	if food < needy_below:
		return "Hungry"
	if love < needy_below:
		return "Wants a pat"
	if _current_clip == "sleep":
		return "Sleeping"
	return "Content"


# --- needs -----------------------------------------------------------------
func _update_needs(delta: float) -> void:
	var old_food := int(food)
	var old_love := int(love)
	if state != State.EATING:
		food = maxf(food - food_decay * delta, 0.0)
	love = maxf(love - love_decay * delta, 0.0)
	if int(food) != old_food or int(love) != old_love:
		needs_changed.emit()


func _wants_food() -> bool:
	return bowl != null and bowl.has_food() and food < hungry_below


func _walk_to_bowl(delta: float) -> void:
	if bowl == null or not bowl.has_food():
		if bowl != null:
			bowl.release(self)
		state = State.FOLLOW
		return
	var to_spot := bowl.spot_for(self) - global_position
	to_spot.y = 0.0
	var distance := to_spot.length()
	_state_time += delta
	# Arrived (or close enough after a while, in case another body is in the way).
	if distance < 0.12 or (distance < 0.6 and _state_time > 6.0):
		state = State.EATING
		_state_time = eat_time
		_stand_still(delta)
		_play("eat")
		return
	var speed := clampf(distance * 2.0, 1.0, _config["run_speed"])
	var direction := _avoid(to_spot / distance)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	_face(direction, delta)
	_idle_time = 0.0
	_play(_config["run_clip"] if speed > _config["walk_speed"] * 1.15 else "walk")


func _eat(delta: float) -> void:
	_stand_still(delta)
	_face(_direction_to(bowl.global_position), delta)
	_play("eat")
	_state_time -= delta
	if _state_time > 0.0:
		return
	if bowl.take_serving():
		food = minf(food + meal_value, 100.0)
		needs_changed.emit()
	bowl.release(self)
	state = State.FOLLOW
	_idle_time = 0.0


# --- following -------------------------------------------------------------
func _follow(delta: float) -> void:
	var anchor := leader.global_position + Basis(Vector3.UP, leader.facing_yaw) * slot_offset
	var to_anchor := anchor - global_position
	to_anchor.y = 0.0
	var distance := to_anchor.length()

	# Hysteresis: start moving when far, stop when close, so it never jitters.
	if distance > 1.2:
		_moving = true
	elif distance < 0.4:
		_moving = false

	if _moving:
		var speed := clampf(distance * 1.6, 0.8, _config["run_speed"])
		var direction := _avoid(to_anchor / maxf(distance, 0.001))
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		_face(direction, delta)
		_idle_time = 0.0
		_one_shot_time = 0.0
		var running: bool = speed > _config["walk_speed"] * 1.15
		_play(_config["run_clip"] if running else "walk")
	else:
		_stand_still(delta)
		_idle_time += delta
		_update_idle(delta)


## Very small obstacle avoidance: when the pet walks head-on into something (a
## lantern, a tree), it turns along the obstacle instead of pushing against it.
## For a real level with walls, use a NavigationAgent3D instead.
func _avoid(direction: Vector3) -> Vector3:
	if not is_on_wall():
		return direction
	var normal := get_wall_normal()
	normal.y = 0.0
	if normal.length() < 0.01:
		return direction
	normal = normal.normalized()
	if direction.dot(normal) > -0.2:
		return direction  # sliding along it already works
	var tangent := normal.cross(Vector3.UP)
	var side := signf(tangent.dot(direction))
	if side == 0.0:
		side = _detour_side
	_detour_side = side
	return (tangent * side + normal * 0.35).normalized()


func _stand_still(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)


func _update_idle(delta: float) -> void:
	if _idle_time > sleep_after:
		_play("sleep")
		return
	if _one_shot_time > 0.0:
		_one_shot_time -= delta
		return
	if _idle_time > sit_after:
		if _current_clip != "sit":
			_play("sit", true)  # one-shot; the pose is held until the pet moves again
		return
	_play("idle")
	_next_idle_alt -= delta
	if _next_idle_alt <= 0.0:
		_next_idle_alt = randf_range(4.0, 8.0)
		_one_shot_time = AnimUtil.clip_length(_animation_player, "idle_alt")
		_play("idle_alt", true)


# --- visuals ---------------------------------------------------------------
## Birds hover while "flying" and settle back down when they stop.
func _update_hover(delta: float) -> void:
	var target_height := 0.0
	if _current_clip == "fly":
		target_height = _config["hover"]
	_model.position.y = lerpf(_model.position.y, target_height, 6.0 * delta)


func _update_bubble(delta: float) -> void:
	var kind := ""
	if state == State.FOLLOW or state == State.TO_BOWL:
		if food < needy_below:
			kind = "food"
		elif love < needy_below:
			kind = "heart"
		elif _current_clip == "sleep":
			kind = "sleep"
	if kind != _bubble_kind:
		_bubble_kind = kind
		_bubble.visible = kind != ""
		if kind != "":
			_bubble.texture = Effects.bubble(kind)
	if _bubble.visible:
		var t := Time.get_ticks_msec() * 0.004
		_bubble.position.y = _config["head"] + _model.position.y + sin(t) * 0.05


func _face(direction: Vector3, weight: float) -> void:
	if direction.length() < 0.01:
		return
	_yaw = lerp_angle(_yaw, atan2(direction.x, direction.z), clampf(weight * 10.0, 0.0, 1.0))
	_model.rotation.y = _yaw


func _direction_to(point: Vector3) -> Vector3:
	var d := point - global_position
	d.y = 0.0
	return d.normalized()


func _play(clip: String, restart := false) -> void:
	if _animation_player == null or not _animation_player.has_animation(clip):
		return
	if clip == _current_clip and not restart:
		return
	_current_clip = clip
	_animation_player.play(clip, 0.2)
