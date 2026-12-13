extends SceneTree
## Offline orthographic renders for the instrument rims and lift sill.
## Run with the compatibility renderer, then reimport before play.
const Fittings := preload("res://tools/station/fittings.gd")
const DEST := "res://assets/voxel/station/"
const CUTS := {
	"ledger": Vector2i(192, 128),
	"inscription": Vector2i(320, 80),
	"threshold": Vector2i(1280, 92),
}


func _initialize() -> void:
	render.call_deferred()


func render() -> void:
	root.position = Vector2i(-2010, 0)
	for id: String in CUTS:
		var vp := SubViewport.new()
		vp.size = CUTS[id]
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		root.add_child(vp)
		var lens := Camera3D.new()
		lens.projection = Camera3D.PROJECTION_ORTHOGONAL
		lens.size = vp.size.y * Fittings.U
		lens.position.z = 4
		var sky := Environment.new()
		sky.background_mode = Environment.BG_COLOR
		sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		sky.ambient_light_color = Color("#c0d4ff")
		sky.ambient_light_energy = 0.29
		lens.environment = sky
		vp.add_child(lens)
		var key := DirectionalLight3D.new()
		key.light_color = Color("#fff2d5")
		key.light_energy = 0.67 if id != "threshold" else 0.47
		key.rotation_degrees = Vector3(-38, 32, 0)
		key.shadow_enabled = true
		key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		key.directional_shadow_max_distance = 9.0
		key.shadow_bias = 0.038
		key.shadow_normal_bias = 0.75
		vp.add_child(key)
		vp.add_child(Fittings.new().build(id, vp.size))
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		var target := vp.get_texture().get_image()
		if target == null or target.save_png(DEST + id + ".png") != OK:
			push_error(id + " requires a graphical renderer.")
			quit(1)
			return
		vp.queue_free()
		await process_frame
	quit()

