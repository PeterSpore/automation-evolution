extends Node
## Fake additive lights (gl_compatibility safe).
## Autoload name: LightingSystem

var fake_lights: Array[Dictionary] = []
var light_gradient_tex: Texture2D = null
var _flicker_timer := 0.0

func create_gradient() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(32, 32)
	var radius := 32.0
	for x in 64:
		for y in 64:
			var dist := Vector2(x, y).distance_to(center) / radius
			var alpha := clampf(1.0 - dist * dist, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, alpha))
	light_gradient_tex = ImageTexture.create_from_image(img)

func add_light(parent: Node2D, offset_y: float, color: Color, scale_val: float, flicker_speed: float = 10.0) -> void:
	if light_gradient_tex == null:
		return
	var sprite := Sprite2D.new()
	sprite.texture = light_gradient_tex
	sprite.modulate = color
	sprite.scale = Vector2(scale_val, scale_val)
	sprite.position = Vector2(0, offset_y)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = mat
	parent.add_child(sprite)
	fake_lights.append({"sprite": sprite, "base_color": color, "flicker_speed": flicker_speed})

func tick(delta: float) -> void:
	_flicker_timer += delta
	for entry in fake_lights:
		var sprite: Sprite2D = entry["sprite"]
		var base_color: Color = entry["base_color"]
		var speed: float = entry["flicker_speed"]
		if speed > 0:
			var t := _flicker_timer * speed
			var flicker := sin(t) * 0.15 + sin(t * 2.3) * 0.1
			sprite.modulate = Color(base_color.r, base_color.g, base_color.b, clampf(base_color.a + flicker, 0.1, 1.0))
