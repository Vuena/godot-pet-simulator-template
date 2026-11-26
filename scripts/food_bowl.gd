class_name FoodBowl
extends Node3D
## A food bowl built in code. The player fills it (E), hungry pets walk over and
## eat one serving each. Pets ask for a spot round the bowl with `spot_for()`, so
## three pets can eat at the same time without standing inside each other.

signal changed

## How many servings a full bowl holds (one serving = one meal for one pet).
@export var max_servings := 3
## Distance from the bowl centre to where an eating pet stands.
@export var spot_radius := 0.78
## The player must be this close to fill the bowl.
@export var reach := 2.4

## Where the eating spots are round the bowl (degrees, 0 = +Z). Pets take them in order.
const SPOT_ANGLES := [-37.0, -156.0, 83.0]

var servings := 0

var _kibble: Array[MeshInstance3D] = []
var _claims := {}  # Pet -> spot index


func _ready() -> void:
	_build()
	_refresh()


func has_food() -> bool:
	return servings > 0


func is_full() -> bool:
	return servings >= max_servings


## Fills the bowl to the top. Returns false if it was already full.
func fill() -> bool:
	if is_full():
		return false
	servings = max_servings
	_refresh()
	Effects.spawn_food(get_parent(), global_position + Vector3.UP * 0.4)
	changed.emit()
	return true


## Eats one serving. Returns false if the bowl was empty.
func take_serving() -> bool:
	if servings <= 0:
		return false
	servings -= 1
	_refresh()
	changed.emit()
	return true


## The world position where `pet` should stand to eat. Each pet keeps its spot
## until it calls release().
func spot_for(pet: Node3D) -> Vector3:
	if not _claims.has(pet):
		var used := _claims.values()
		var index := 0
		while index in used:
			index += 1
		_claims[pet] = index
	var angle := deg_to_rad(SPOT_ANGLES[_claims[pet] % SPOT_ANGLES.size()])
	return global_position + Vector3(sin(angle), 0.0, cos(angle)) * spot_radius


func release(pet: Node3D) -> void:
	_claims.erase(pet)


# --- the model -------------------------------------------------------------
func _build() -> void:
	var bowl_material := StandardMaterial3D.new()
	bowl_material.albedo_color = Color("ef6f6c")
	bowl_material.roughness = 0.45
	var inner_material := StandardMaterial3D.new()
	inner_material.albedo_color = Color("b84a4c")
	inner_material.roughness = 0.8
	var kibble_material := StandardMaterial3D.new()
	kibble_material.albedo_color = Color("c9853f")
	kibble_material.roughness = 0.9

	# Outer bowl: a cone-shaped cylinder, wider at the top.
	var outer := CylinderMesh.new()
	outer.top_radius = 0.34
	outer.bottom_radius = 0.26
	outer.height = 0.16
	outer.radial_segments = 28
	_add_mesh(outer, Vector3(0.0, 0.08, 0.0), bowl_material)
	# A rim ring and a darker inside so it reads as a bowl from above.
	var rim := TorusMesh.new()
	rim.inner_radius = 0.30
	rim.outer_radius = 0.36
	rim.rings = 28
	rim.ring_segments = 8
	_add_mesh(rim, Vector3(0.0, 0.16, 0.0), bowl_material)
	var inside := CylinderMesh.new()
	inside.top_radius = 0.30
	inside.bottom_radius = 0.30
	inside.height = 0.01
	inside.radial_segments = 28
	_add_mesh(inside, Vector3(0.0, 0.157, 0.0), inner_material)

	# Kibble: three heaps of little nuggets, one per serving.
	var nugget := SphereMesh.new()
	nugget.radius = 0.035
	nugget.height = 0.05
	nugget.radial_segments = 8
	nugget.rings = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for heap in max_servings:
		var center_angle := heap * TAU / max_servings
		var center := Vector3(sin(center_angle), 0.0, cos(center_angle)) * 0.12
		for i in 9:
			var offset := Vector3(rng.randf_range(-0.09, 0.09), 0.0, rng.randf_range(-0.09, 0.09))
			var height := 0.175 + rng.randf_range(0.0, 0.035) + (0.03 if offset.length() < 0.05 else 0.0)
			var nugget_instance := _add_mesh(nugget, center + offset + Vector3.UP * height, kibble_material)
			nugget_instance.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)
			nugget_instance.set_meta("serving", heap)
			_kibble.append(nugget_instance)

	# The player bumps into the bowl, the pets do not (they stand round it).
	var body := StaticBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.36
	cylinder.height = 0.4
	shape.shape = cylinder
	shape.position.y = 0.2
	body.add_child(shape)
	add_child(body)


func _refresh() -> void:
	for nugget_instance in _kibble:
		nugget_instance.visible = int(nugget_instance.get_meta("serving")) < servings


func _add_mesh(mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	add_child(mesh_instance)
	return mesh_instance
