extends SceneTree

const SkinKit := preload("res://scripts/presentation/art10_ui_skin_kit.gd")

const DISPLAY_FONT_PATH := "res://assets/fonts/FZXS12.ttf"
const FALLBACK_FONT_PATH := "res://assets/fonts/NotoSansCJKsc-Regular.otf"
const DISPLAY_FONT_SHA256 := "186427116221c04bbdcf75fb09c0466ef561eef2e652a0869ed2997466f11031"

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var display_font := SkinKit.pixel_font()
	var readable_font := SkinKit.readable_font()
	_require(display_font is FontVariation, "display font is not a FontVariation")
	_require(readable_font is FontVariation, "readable font is not a FontVariation")
	if not (display_font is FontVariation) or not (readable_font is FontVariation):
		_finish(null)
		return

	var display_variation := display_font as FontVariation
	var readable_variation := readable_font as FontVariation
	var base_font := display_variation.base_font as FontFile
	var readable_base := readable_variation.base_font as FontFile
	_require(base_font != null, "FZXS12 base font is not a FontFile")
	_require(readable_base != null, "FZXS12 readable base font is not a FontFile")
	if base_font == null or readable_base == null:
		_finish(null)
		return

	_require(
		base_font.resource_path == DISPLAY_FONT_PATH,
		"base font path is not FZXS12: %s" % base_font.resource_path
	)
	_require(
		base_font.antialiasing == TextServer.FONT_ANTIALIASING_GRAY,
		"FZXS12 antialiasing must be GRAY, got %s" % base_font.antialiasing
	)
	_require(
		base_font.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED,
		"FZXS12 subpixel positioning must be DISABLED, got %s" % base_font.subpixel_positioning
	)
	_require(
		not base_font.allow_system_fallback,
		"FZXS12 must disable implicit system fallback"
	)
	_require(readable_base.resource_path == DISPLAY_FONT_PATH, "readable base path is not FZXS12")
	_require(readable_base.antialiasing == TextServer.FONT_ANTIALIASING_GRAY, "FZXS12 readable antialiasing is not grayscale")
	_require(readable_base.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED, "FZXS12 readable subpixel positioning is not disabled")
	_require(not readable_base.allow_system_fallback, "FZXS12 readable font must disable implicit system fallback")
	var glyph_fallback := _font_file_for_path(readable_variation.fallbacks, FALLBACK_FONT_PATH)
	_require(glyph_fallback != null, "Noto glyph fallback is missing from the readable stack")
	if glyph_fallback != null:
		_require(glyph_fallback.antialiasing == TextServer.FONT_ANTIALIASING_GRAY, "Noto fallback antialiasing is not grayscale")
		_require(glyph_fallback.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_AUTO, "Noto fallback subpixel positioning is not automatic")
	_check_explicit_fallback(display_variation, FALLBACK_FONT_PATH)
	_check_explicit_fallback(readable_variation, FALLBACK_FONT_PATH)
	_check_supplied_font()
	_check_theme_fonts(SkinKit.player_ui_theme(), display_variation, readable_variation)
	_finish(base_font)


func _check_explicit_fallback(variation: FontVariation, expected_path: String) -> void:
	var fallback_paths: Array[String] = []
	for fallback in variation.fallbacks:
		fallback_paths.append(fallback.resource_path)
	_require(
		fallback_paths.has(expected_path),
		"explicit glyph fallback is missing (%s): %s" % [expected_path, fallback_paths]
	)


func _font_file_for_path(fonts: Array[Font], expected_path: String) -> FontFile:
	for font in fonts:
		if font is FontFile and font.resource_path == expected_path:
			return font as FontFile
	return null


func _check_supplied_font() -> void:
	_require(FileAccess.get_sha256(DISPLAY_FONT_PATH) == DISPLAY_FONT_SHA256, "The supplied FZXS12 font bytes changed")


func _check_theme_fonts(
	theme: Theme,
	display_variation: FontVariation,
	readable_variation: FontVariation
) -> void:
	_require(theme != null, "player UI theme is missing")
	if theme == null:
		return
	for entry in [
		[&"font", &"Label", readable_variation],
		[&"font", &"Button", readable_variation],
		[&"normal_font", &"RichTextLabel", readable_variation],
		[&"bold_font", &"RichTextLabel", readable_variation],
		[&"font", &"TooltipLabel", readable_variation],
		[&"font", &"PopupMenu", readable_variation],
	]:
		var font_name := StringName(entry[0])
		var theme_type := StringName(entry[1])
		var expected_variation := entry[2] as FontVariation
		var resolved_font := theme.get_font(font_name, theme_type)
		var consumer := "%s/%s" % [theme_type, font_name]
		_require(
			resolved_font == expected_variation,
			"%s does not resolve its role-specific FontVariation" % consumer
		)


func _require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish(base_font: FontFile) -> void:
	var actual_policy := "unavailable"
	if base_font != null:
		actual_policy = "antialiasing=%s subpixel=%s system_fallback=%s" % [
			base_font.antialiasing,
			base_font.subpixel_positioning,
			str(base_font.allow_system_fallback).to_lower(),
		]
	if failures.is_empty():
		print(
			"I3R_FONT_RASTER_POLICY=PASS %s primary=FZXS12 fallback=Noto theme_types=6"
			% actual_policy
		)
		quit(0)
		return
	for failure in failures:
		push_error("I3R font raster policy: " + failure)
	print(
		"I3R_FONT_RASTER_POLICY=FAIL failures=%d %s primary=FZXS12 fallback=Noto theme_types=6"
		% [failures.size(), actual_policy]
	)
	quit(1)
