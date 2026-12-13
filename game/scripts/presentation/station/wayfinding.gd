extends SubViewport
## One camera, one supersampled sheet. Button areas and localised labels
## stay in the Control tree and keep their input and font scale behaviour.
const SET := "res://assets/voxel/station/signs.scn"
const SIZE := Vector2i(672, 272)
const UNIT := 0.01
const PANELS := {
	"title": Rect2(0, 0, 376, 171),
	"briefing": Rect2(376, 0, 296, 108),
	"long_term": Rect2(376, 112, 201, 85),
	"deploy": Rect2(0, 184, 320, 80),
}


func prepare() -> void:
	size = SIZE * 2
	transparent_bg = true
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var model := (load(SET) as PackedScene).instantiate()
	add_child(model)
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.position.z = 6
	lens.size = SIZE.y * UNIT
	lens.far = 9
	add_child(lens)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 24, 0)
	light.light_color = Color("#fff0cf")
	light.light_energy = 0.85
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 8.0
	light.shadow_normal_bias = 0.8
	light.shadow_bias = 0.04
	add_child(light)
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#d2dcf7")
	sky.ambient_light_energy = 0.36
	lens.environment = sky


func region(id: String) -> AtlasTexture:
	var piece := AtlasTexture.new()
	piece.atlas = get_texture()
	var bounds: Rect2 = PANELS[id]
	piece.region = Rect2(bounds.position * 2, bounds.size * 2)
	piece.filter_clip = true
	return piece

