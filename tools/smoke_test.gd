extends SceneTree
## Headless smoke test:
##   godot --headless --fixed-fps 60 --path . --script res://tools/smoke_test.gd
## Loads the main scene and plays the core loop through the real input path:
## walk and run, pets follow and sit, needs go down, click to pet (love goes up),
## fill the bowl with E, hungry pets walk over, eat and come back full, swap all
## 8 characters. Prints one line per check and exits with code 1 if any fails.

var _failures := 0


func _init() -> void:
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)

	var player: Player = main.get_node("Player")
	var pets: Array = main.get_node("Pets").get_children()
	var bowl: FoodBowl = main.bowl
	_check(pets.size() == 3, "3 pets spawned (got %d)" % pets.size())
	_check(bowl != null and bowl.servings == 0, "the food bowl exists and starts empty")

	# --- walking: hold "move_forward", the player must move and play walk ----------
	var start := player.global_position
	Input.action_press("move_forward")
	await _frames(60)
	_check(player.global_position.distance_to(start) > 1.0, "player moved while walking")
	_check(player._current_clip == "walk", "player plays 'walk' (got '%s')" % player._current_clip)
	Input.action_press("run")
	await _frames(40)
	_check(player._current_clip == "run", "player plays 'run' (got '%s')" % player._current_clip)
	Input.action_release("run")
	Input.action_release("move_forward")
	await _frames(60)
	_check(player._current_clip == "idle", "player goes back to 'idle' (got '%s')" % player._current_clip)

	# --- pets follow the player ----------------------------------------------------
	for pet: Pet in pets:
		var distance := pet.global_position.distance_to(player.global_position)
		_check(distance < 5.0, "%s follows the player (distance %.1f m)" % [pet.species, distance])

	# --- resting pets sit down; needs go down over time ------------------------------
	var food_before: float = pets[0].food
	await _frames(600)  # 10 s: sit_after (5 s) plus time for a running idle_alt clip to finish
	for pet: Pet in pets:
		_check(pet._current_clip == "sit", "%s sits after resting (got '%s')" % [pet.species, pet._current_clip])
	_check(pets[0].food < food_before - 5.0, "food goes down over time (%.0f -> %.0f)" % [food_before, pets[0].food])
	_check(pets[1]._bubble.visible and pets[1]._bubble_kind == "food",
			"the hungry fox shows a food bubble (food %.0f)" % pets[1].food)

	# --- clicking a pet (same raycast as the mouse) --------------------------------
	var camera := (main.get_node("CameraRig") as CameraRig).camera
	for pet: Pet in pets:
		var love_before := pet.love
		var screen_position := camera.unproject_position(pet.global_position + Vector3.UP * 0.5)
		var hit: Pet = main._pet_under_mouse(screen_position)
		_check(hit == pet, "click ray hits the %s" % pet.species)
		main.pet_pet(pet)
		_check(pet._current_clip == pet._config["happy_clip"],
				"%s plays its happy clip (got '%s')" % [pet.species, pet._current_clip])
		_check(pet.love > love_before + 20.0, "%s gains love (%.0f -> %.0f)" % [pet.species, love_before, pet.love])

	# --- a real mouse click event, fed through the input system ---------------------
	await _frames(120)  # let the happy clips finish
	var cat: Pet = pets[0]
	var pats_before: int = main._pat_count
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = camera.unproject_position(cat.global_position + Vector3.UP * 0.5)
	Input.parse_input_event(click)
	await _frames(2)
	_check(main._pat_count == pats_before + 1, "a left-click event pets the cat")

	# --- feeding: E far away does nothing, E next to the bowl fills it ---------------
	_press_interact()
	await _frames(2)
	_check(bowl.servings == 0, "E far from the bowl does nothing")
	player.global_position = bowl.global_position + Vector3(1.5, 0.0, 0.0)
	await _frames(10)
	_check(main._bowl_prompt() != "", "the HUD prompt appears next to the bowl")
	for pet: Pet in pets:
		pet.food = 100.0
	pets[0].food = 20.0  # only the cat is hungry
	_press_interact()
	await _frames(2)
	_check(bowl.servings == bowl.max_servings, "E next to the bowl fills it (%d servings)" % bowl.servings)
	var went := false
	var ate := false
	var fox_stayed := true
	for i in 60 * 12:
		await process_frame
		went = went or pets[0].state == Pet.State.TO_BOWL
		fox_stayed = fox_stayed and pets[1].state != Pet.State.TO_BOWL and pets[1].state != Pet.State.EATING
		if pets[0].state == Pet.State.EATING and pets[0]._current_clip == "eat":
			ate = true
		if ate and pets[0].state == Pet.State.FOLLOW:
			break
	_check(went, "the hungry cat walks to the bowl")
	_check(fox_stayed, "the fed fox does not go to the bowl")
	_check(ate, "the cat plays 'eat' at the bowl (cat at %s, state %d, bowl %s, player %s)"
			% [pets[0].global_position, pets[0].state, bowl.global_position, player.global_position])
	_check(pets[0].food > 60.0, "the cat is full after eating (food %.0f)" % pets[0].food)
	_check(bowl.servings == bowl.max_servings - 1, "one serving was eaten (%d left)" % bowl.servings)

	# --- swapping through every character ------------------------------------------
	for i in Player.CHARACTERS.size():
		player.set_character(i)
		await _frames(5)
		_check(player._animation_player != null and player._animation_player.has_animation("walk"),
				"character %s has a walk clip" % Player.CHARACTERS[i]["name"])

	# --- emotes ----------------------------------------------------------------------
	player.play_emote("wave")
	await _frames(3)
	_check(player._current_clip == "wave", "wave emote plays (got '%s')" % player._current_clip)

	print("SMOKE TEST: %s" % ("PASSED" if _failures == 0 else "FAILED (%d)" % _failures))
	main.queue_free()
	await _frames(2)
	quit(1 if _failures > 0 else 0)


func _press_interact() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok    ", message)
	else:
		print("  FAIL  ", message)
		_failures += 1
