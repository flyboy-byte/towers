class_name Pictures
extends RefCounted
# Reads the photographs and baked pages under art/ and hands them to the graphics card squeezed. They are plain JPEGs
# that Godot does not import, so a checkout runs as it is. A squeezed copy is kept in user:// for the next start.

const KEEP := "user://pictures/"

## the pictures that hold a surface's shape: slope in red and green, shade or tone in blue. They go in as two stacks,
## NAME_n and NAME_t, or as the first alone
static func relief(to: ShaderMaterial, name: String, folder: String, files: Array, both := true) -> void:
	var once := []
	for f: String in files:
		if f not in once:
			once.append(f)
	var got := _all(folder, once, "relief")
	var slopes: Array[Image] = []
	var tones: Array[Image] = []
	for f: String in files:
		slopes.append(got[f][0])
		tones.append(got[f][1])
	to.set_shader_parameter(name + "_n", _stack(slopes))
	if both:
		to.set_shader_parameter(name + "_t", _stack(tones))

## photographs of colour, as one stack
static func colors(folder: String, files: Array) -> Texture2DArray:
	var got := _all(folder, files, "color")
	var a: Array[Image] = []
	for f: String in files:
		a.append(got[f][0])
	return _stack(a)

## and the same with how high each point stands as a fourth colour: the blue of its relief, NAME_r. As one stack too
static func raised(folder: String, files: Array) -> Texture2DArray:
	var got := _all(folder, files, "raised")
	var a: Array[Image] = []
	for f: String in files:
		a.append(got[f][0])
	return _stack(a)

static func plain(path: String) -> ImageTexture:
	var im := _open(path)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func _stack(a: Array[Image]) -> Texture2DArray:
	var t := Texture2DArray.new()
	t.create_from_images(a)
	return t

static func _open(path: String) -> Image:
	var im := Image.new()
	im.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path))
	return im

# All of them at once. Threads of our own: squeezing a picture waits for Godot's worker pool, and a pool whose every
# worker waits for the pool stands still for good.
static func _all(folder: String, files: Array, how: String) -> Dictionary:
	var got := {}
	var hands: Array[Thread] = []
	for f: String in files:
		got[f] = []
		var hand := Thread.new()
		hand.start(_one.bind(folder + f + ".jpg", how, got[f]))
		hands.append(hand)
	for hand in hands:
		hand.wait_to_finish()
	return got

static func _one(path: String, how: String, out: Array) -> void:
	var name := "%s-%s-" % [path.trim_prefix("res://art/").replace("/", "-").get_basename(), how]
	var kept := KEEP + name + FileAccess.get_md5(path)
	var shape := path.get_basename() + "_r.jpg"
	if how == "raised":
		kept += FileAccess.get_md5(shape)
	if _take(kept, out, 2 if how == "relief" else 1):
		return
	var im := _open(path)
	if how == "relief":
		var raw := im.get_data()
		var third := raw.slice(2)      # one step along, blue stands where red did
		third.append(0)
		third.append(0)
		var tone := Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8, third)
		tone.convert(Image.FORMAT_R8)
		im.convert(Image.FORMAT_RG8)
		out.append_array([im, tone])
	elif how == "raised":
		var high := _open(shape).get_data()
		im.convert(Image.FORMAT_RGBA8)
		var raw := im.get_data()
		for i in high.size() / 3:
			raw[i * 4 + 3] = high[i * 3 + 2]
		out.append(Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, raw))
	else:
		out.append(im)
	# a phone cannot read squeezed ones, and a built game cannot squeeze: only the editor's Godot has the code for it. They
	# come smaller there (addons/pictures) and stay as they are, and nothing is kept for a checkout to trip over.
	if not RenderingServer.has_os_feature("s3tc") or not OS.has_feature("editor"):
		for x: Image in out:
			x.generate_mipmaps()
		return
	DirAccess.make_dir_recursive_absolute(KEEP)
	var part := "%s.%d.part" % [kept, OS.get_process_id()]
	var f := FileAccess.open(part, FileAccess.WRITE)
	var whole := true
	for x: Image in out:
		x.generate_mipmaps()
		x.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC if how == "relief" else Image.COMPRESS_SOURCE_SRGB)
		if f and whole:
			var bytes := x.get_data()
			for k: int in [x.get_width(), x.get_height(), x.get_format(), bytes.size()]:
				f.store_32(k)
			whole = f.store_buffer(bytes)
	if f == null:
		return                       # nowhere to keep it
	f.close()
	for old in DirAccess.get_files_at(KEEP):       # what this picture looked like before, or a start that was broken off
		if old.begins_with(name) and (not old.ends_with(".part") or Time.get_unix_time_from_system() - FileAccess.get_modified_time(KEEP + old) > 600.0):
			DirAccess.remove_absolute(KEEP + old)
	if whole:
		DirAccess.rename_absolute(part, kept)
	else:
		DirAccess.remove_absolute(part)            # the disk is full

# what an earlier start has kept, unless the power went or the disk was full while it was written
static func _take(kept: String, out: Array, many: int) -> bool:
	var f := FileAccess.open(kept, FileAccess.READ)
	var got: Array[Image] = []
	while f and got.size() < many and f.get_length() - f.get_position() > 16:
		var w := f.get_32()
		var h := f.get_32()
		var format := f.get_32()
		var size := f.get_32()
		if size == 0 or size > f.get_length() - f.get_position():
			break
		got.append(Image.create_from_data(w, h, true, format as Image.Format, f.get_buffer(size)))
	if got.size() < many:
		return false
	out.append_array(got)
	return true
