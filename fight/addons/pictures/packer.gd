@tool
extends EditorExportPlugin
# Godot does not import art/, so it would leave it out of an exported game. This puts it in. A phone has little room for
# pictures and cannot read them squeezed for a desktop's graphics card (Pictures), so it gets them half as wide and high.
# The desktop download cannot squeeze them itself: at seven tenths they take about what the squeezed ones do.

const WHOLE := ["country.jpg", "sky.jpg"]      # a map that is read point by point, and a picture as wide as the world

func _get_name() -> String:
	return "pictures"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var size := 0.5 if "mobile" in features else (0.7 if "alone" in features else 1.0)
	for kind in DirAccess.get_directories_at("res://art"):
		if kind == "make":
			continue
		var folder := "res://art/" + kind + "/"
		for f in DirAccess.get_files_at(folder):
			var bytes := FileAccess.get_file_as_bytes(folder + f)
			if size < 1.0 and f.ends_with(".jpg") and f not in WHOLE:
				var im := Image.new()
				im.load_jpg_from_buffer(bytes)
				im.resize(int(im.get_width() * size), int(im.get_height() * size), Image.INTERPOLATE_LANCZOS)
				bytes = im.save_jpg_to_buffer(0.9)
			add_file(folder + f, bytes, false)
