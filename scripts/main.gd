extends Node3D
## Wires the template together: input, pets, the food bowl, camera, picking and the HUD.
##
## Scene tree (scenes/main.tscn):
##   Main  (this script)
##   |- Garden       builds sky, lawn, fence and props       (garden.gd)
##   |- Player       the controllable Blocky character       (player.tscn)
##   |- Pets         the animals are spawned in here         (pet.gd)
##   |- CameraRig    third-person orbit camera               (camera_rig.gd)
##   `- HUD          pet cards, prompt, controls, messages   (hud.gd)
## The food bowl (food_bowl.gd) is added in _ready().

const PET_SCENE := preload("res://scenes/pet.tscn")
## Which animals to spawn, their names, where each one stands relative to the
## player, and how full their needs are at the start (0-100).
const PET_SLOTS := [
	{"species": "cat", "name": "Mochi", "offset": Vector3(-1.3, 0.0, -1.8), "food": 62.0, "love": 70.0},
	{"species": "fox", "name": "Rusty", "offset": Vector3(1.4, 0.0, -2.2), "food": 40.0, "love": 85.0},
	{"species": "owl", "name": "Hoot", "offset": Vector3(0.0, 0.0, -3.4), "food": 90.0, "love": 45.0},
]
const BOWL_POSITION := Vector3(-4.0, 0.0, 3.0)
## Collision layer the pets live on (see pet.tscn). The click ray only hits this layer.
const PET_LAYER := 4

@onready var _player: Player = $Player
@onready var _rig: CameraRig = $CameraRig
@onready var _pets: Node3D = $Pets
@onready var _hud: Hud = $HUD

var bowl: FoodBowl
var _pat_count := 0
var _hovered_pet: Pet


func _ready() -> void:
	InputSetup.register()
	_rig.target = _player
	_rig.yaw = 0.6  # a three-quarter view, so no pet starts hidden behind the player

	bowl = FoodBowl.new()
	bowl.name = "FoodBowl"
	bowl.position = BOWL_POSITION
	add_child(bowl)

	for slot: Dictionary in PET_SLOTS:
		var pet: Pet = PET_SCENE.instantiate()
		pet.species = slot["species"]
		pet.display_name = slot["name"]
		pet.slot_offset = slot["offset"]
		pet.food = slot["food"]
		pet.love = slot["love"]
		pet.leader = _player
		pet.bowl = bowl
		# Start next to the player so the pets do not have to run in from the corner.
		pet.position = _player.position + Basis(Vector3.UP, _player.facing_yaw) * slot["offset"]
		_pets.add_child(pet)
		_hud.add_pet(pet)

	# `--autopilot` (used by tools/record.sh) drives the demo by script. See autopilot.gd.
	if "--autopilot" in OS.get_cmdline_user_args():
		var autopilot := Autopilot.new()
		autopilot.main = self
		autopilot.player = _player
		autopilot.rig = _rig
		add_child(autopilot)


func _process(_delta: float) -> void:
	_player.camera_yaw = _rig.yaw
	_hud.show_prompt(_bowl_prompt())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		fill_bowl()
	elif event is InputEventMouseMotion:
		# Show a hand cursor while the mouse is over a pet.
		_hovered_pet = _pet_under_mouse(event.position)
		Input.set_default_cursor_shape(
				Input.CURSOR_POINTING_HAND if _hovered_pet != null else Input.CURSOR_ARROW)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pet := _pet_under_mouse(event.position)
		if pet != null:
			pet_pet(pet)


## Pets a pet: it gains love, plays its happy clip and hops, hearts pop up, and
## the player cheers if they are standing close. Public so the autopilot can call it.
func pet_pet(pet: Pet) -> void:
	if not pet.pet_me():
		return
	_pat_count += 1
	Effects.spawn_hearts(self, pet.global_position + Vector3.UP * 0.9)
	if pet.global_position.distance_to(_player.global_position) < 5.0:
		_player.play_emote("cheer")


## Fills the bowl if the player is close enough. Returns true if it was filled.
func fill_bowl() -> bool:
	if not _near_bowl():
		return false
	if bowl.fill():
		_hud.toast("Bowl filled: hungry pets will come and eat")
		return true
	return false


func _near_bowl() -> bool:
	var d := _player.global_position - bowl.global_position
	d.y = 0.0
	return d.length() < bowl.reach


func _bowl_prompt() -> String:
	if not _near_bowl() or bowl.is_full():
		return ""
	return "Fill the food bowl"


## Casts a ray from the camera through the mouse position and returns the Pet it hits.
func _pet_under_mouse(mouse_position: Vector2) -> Pet:
	var camera := _rig.camera
	var from := camera.project_ray_origin(mouse_position)
	var to := from + camera.project_ray_normal(mouse_position) * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, PET_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") as Pet
