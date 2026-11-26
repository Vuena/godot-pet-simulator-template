class_name Effects
extends RefCounted
## Tiny visual effects and pixel icons. Everything is generated in code, so there
## are no extra image files to import.

# 7x6 pixel heart. X = fill, o = highlight.
const HEART := [
	".XX.XX.",
	"XoXXXXX",
	"XXXXXXX",
	".XXXXX.",
	"..XXX..",
	"...X...",
]
# 7x6 pixel food bowl with kibble. k = kibble, K = kibble shadow, B = bowl, b = bowl shade.
const FOOD := [
	".k.K.k.",
	"kKkkKkK",
	"BBBBBBB",
	"bBBBBBb",
	".bBBBb.",
	"..bbb..",
]
# 7x6 pixel "z" for a sleeping pet.
const SLEEP := [
	"XXXXX..",
	"...X...",
	"..X....",
	".X.....",
	"XXXXX..",
	".......",
]

const PALETTE := {
	"X": Color("ff5d8f"), "o": Color("ffd1e0"),
	"k": Color("c9853f"), "K": Color("8a5426"),
	"B": Color("4aa3df"), "b": Color("2f78ad"),
}

static var _textures := {}


## A pixel icon as a texture: "heart", "food" or "sleep". Cached.
static func icon(kind: String) -> Texture2D:
	if not _textures.has(kind):
		var rows: Array = {"heart": HEART, "food": FOOD, "sleep": SLEEP}[kind]
		var tint := Color("5b6ee1") if kind == "sleep" else Color.WHITE
		_textures[kind] = ImageTexture.create_from_image(_draw(rows, tint))
	return _textures[kind]


## A thought bubble (white, dark outline, little tail) with an icon in the middle.
## Used above a pet's head to show what it needs.
static func bubble(kind: String) -> Texture2D:
	var key := "bubble_" + kind
	if not _textures.has(key):
		var w := 13
		var h := 12
		var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		var outline := Color("2b2f45")
		var fill := Color("ffffff")
		# Rounded body: rows 0-9, corners cut.
		for y in 10:
			for x in w:
				var corner := (x == 0 or x == w - 1) and (y == 0 or y == 9)
				if corner:
					continue
				var edge := x == 0 or x == w - 1 or y == 0 or y == 9 \
						or ((x == 1 or x == w - 2) and (y == 0 or y == 9))
				image.set_pixel(x, y, outline if edge else fill)
		# Tail.
		image.set_pixel(5, 10, outline)
		image.set_pixel(6, 10, outline)
		image.set_pixel(7, 10, outline)
		image.set_pixel(6, 9, fill)
		image.set_pixel(6, 11, outline)
		# Icon.
		var rows: Array = {"heart": HEART, "food": FOOD, "sleep": SLEEP}[kind]
		var tint := Color("5b6ee1") if kind == "sleep" else Color.WHITE
		image.blend_rect(_draw(rows, tint), Rect2i(0, 0, 7, 6), Vector2i(3, 2))
		_textures[key] = ImageTexture.create_from_image(image)
	return _textures[key]


static func _draw(rows: Array, tint: Color) -> Image:
	var image := Image.create_empty(7, 6, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 7:
			var c: String = rows[y][x]
			if c == ".":
				continue
			image.set_pixel(x, y, PALETTE.get(c, Color.WHITE) * tint)
	return image


## Spawns a few hearts that float up and fade out above `position`.
static func spawn_hearts(parent: Node, position: Vector3, count: int = 5) -> void:
	_spawn_icons(parent, position, icon("heart"), count)


## Spawns a few kibble icons when the bowl is filled.
static func spawn_food(parent: Node, position: Vector3, count: int = 4) -> void:
	_spawn_icons(parent, position, icon("food"), count)


static func _spawn_icons(parent: Node, position: Vector3, texture: Texture2D, count: int) -> void:
	for i in count:
		var sprite := Sprite3D.new()
		sprite.texture = texture
		sprite.pixel_size = 0.07
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.shaded = false
		sprite.position = position + Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35))
		parent.add_child(sprite)
		var delay := i * 0.09
		var tween := sprite.create_tween().set_parallel(true)
		tween.tween_property(sprite, "position:y", position.y + 1.1 + randf() * 0.5, 1.1).set_delay(delay)
		tween.tween_property(sprite, "modulate:a", 0.0, 0.4).set_delay(delay + 0.7)
		tween.chain().tween_callback(sprite.queue_free)
