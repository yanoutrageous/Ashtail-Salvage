extends RefCounted
## UI renders of the game's voxel rig, indexed by the existing portrait clips.

const Arsenal := preload("res://scripts/gameplay/combat/field_weapons.gd")
const FRONT_ATLAS := preload("res://assets/ui/station/graytail_voxel_front.png")
const DEPLOY_ATLAS := preload("res://assets/ui/station/graytail_voxel_deploy.png")
const FRONT_IDLE_ATLAS := preload("res://assets/ui/station/graytail_voxel_idle_front.png")
const DEPLOY_IDLE_ATLAS := preload("res://assets/ui/station/graytail_voxel_idle_deploy.png")
const KEY_PREFIX := "main_menu.scene.character."
const CELL := Vector2i(384, 448)
const COLUMNS := 4
const CLIP_START := {&"idle": 0, &"focus": 7, &"walk_dungeon": 10}
const IDLE_FRAME_COUNT := 72
const IDLE_COLUMNS := 8
const IDLE_FPS := 18.0

static func equipped_weapon(snapshot: Dictionary) -> StringName:
	var id := StringName(snapshot.get("meta_progress_summary",{}).get("departure_weapon","axe"))
	if snapshot.get("run_active",false):
		id = StringName(snapshot.get("combat_runtime",{}).get("field_weapons",{}).get("selected",id))
	return Arsenal.visual_id(id) if Arsenal.valid_weapon(id) else Arsenal.AXE

static func weapon_atlas(base: Texture2D, weapon: StringName) -> Texture2D:
	if weapon == &"axe": return base
	return load(base.resource_path.get_basename()+"_"+String(weapon)+".png") as Texture2D

static func lobby_frames(is_front: bool, weapon: StringName = &"axe") -> Array[Texture2D]:
	var atlas := FRONT_IDLE_ATLAS if is_front else DEPLOY_IDLE_ATLAS
	atlas = weapon_atlas(atlas,weapon)
	var result: Array[Texture2D] = []
	for index in range(IDLE_FRAME_COUNT):
		result.append(_atlas_region(atlas, index, IDLE_COLUMNS))
	return result


static func lobby_frame_index(elapsed: float) -> int:
	return floori(fposmod(elapsed * IDLE_FPS, float(IDLE_FRAME_COUNT)))


static func front_frame(visual_key: StringName, weapon: StringName = &"axe") -> Texture2D:
	return _frame(weapon_atlas(FRONT_ATLAS,weapon), visual_key)


static func deploy_frame(visual_key: StringName, weapon: StringName = &"axe") -> Texture2D:
	return _frame(weapon_atlas(DEPLOY_ATLAS,weapon), visual_key)


static func _frame(atlas: Texture2D, visual_key: StringName) -> Texture2D:
	var key := String(visual_key)
	if not key.begins_with(KEY_PREFIX):
		return null
	var clip := key.substr(KEY_PREFIX.length()).split(".")
	if clip.size() != 2 or not clip[1].is_valid_int() or not CLIP_START.has(StringName(clip[0])):
		return null
	# Focus keys start at 01, immediately after the eight idle frames.
	var index := int(CLIP_START[StringName(clip[0])]) + clip[1].to_int()
	return _atlas_region(atlas, index)


static func _atlas_region(atlas: Texture2D, index: int, columns := COLUMNS) -> Texture2D:
	@warning_ignore("integer_division")
	var offset := Vector2i(index % columns, index / columns) * CELL
	if index < 0 or offset.y + CELL.y > atlas.get_height():
		return null
	var frame := AtlasTexture.new()
	frame.atlas = atlas
	frame.region = Rect2(Vector2(offset), Vector2(CELL))
	frame.filter_clip = true
	frame.resource_name = "%s_%02d" % [atlas.resource_path.get_file().get_basename(), index]
	return frame


static func floor_shadow() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#080d14"), Color("#080d1400")])
	var shadow := GradientTexture2D.new()
	shadow.gradient = gradient
	shadow.fill = GradientTexture2D.FILL_RADIAL
	shadow.fill_from = Vector2(0.5, 0.5)
	shadow.fill_to = Vector2(1.0, 0.5)
	return shadow
