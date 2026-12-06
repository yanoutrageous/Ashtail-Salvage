extends RefCounted

const EMBER := preload("res://assets/voxel/hostile_v10/attack_textures/ember.png")
const FROST := preload("res://assets/voxel/hostile_v10/attack_textures/frost.png")
const VIOLET := preload("res://assets/voxel/hostile_v10/attack_textures/violet.png")
const SHALE := preload("res://assets/voxel/hostile_v10/attack_textures/shale.png")


static func stretch(sprite: Sprite2D, start: Vector2, tip: Vector2, width: float) -> void:
	var span := tip - start
	var size := sprite.texture.get_size()
	sprite.position = start
	sprite.rotation = span.angle()
	sprite.scale = Vector2(span.length() / size.x, width / size.y)


static func make_sprite(parent: Node2D, texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset.y = -texture.get_height() * 0.5
	parent.add_child(sprite)
	return sprite


static func draw_strip(canvas: Node2D, texture: Texture2D, start: Vector2, tip: Vector2, width: float, tint: Color) -> void:
	var distance := start.distance_to(tip)
	if distance < 0.5 or width <= 0.0 or tint.a <= 0.001:
		return
	var side := start.direction_to(tip).orthogonal() * (width * 0.5)
	canvas.draw_polygon(PackedVector2Array([start - side, tip - side, tip + side, start + side]),
		PackedColorArray([tint]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), texture)
