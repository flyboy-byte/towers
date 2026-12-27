extends SceneTree
# photographs every tree from all round, for the pictures that stand in for it far away (faraway.py packs them)
# out=DIR kinds=a,b,c  -> DIR/<kind>-c.png (colour, shade in it) and DIR/<kind>-n.png (which way it faces)

const CELL := 192 * 3
const AROUND := 8
const LIFTS := [0.12, 0.62]

const LEAF := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2DArray leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray shape_t : filter_linear_mipmap, repeat_disable;
uniform bool face = false;
varying float layer;
varying float ao;
varying vec3 n;
vec3 plain(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void vertex() { layer = floor(COLOR.a * 255.0 + 0.5); ao = COLOR.r; n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec3 at = vec3(UV, layer);
	if (texture(shape_t, at).r < 0.42) discard;
	vec3 c = texture(leaves, at).rgb * mix(0.34, 1.05, ao);
	ALBEDO = face ? plain(normalize(n) * 0.5 + 0.5) : c;
}"""
const BARK := """shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2DArray bark : source_color, filter_linear_mipmap, repeat_enable;
uniform bool face = false;
varying float layer;
varying float ao;
varying float pale;
varying vec3 n;
vec3 plain(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void vertex() { layer = floor(COLOR.b * 255.0 + 0.5); ao = COLOR.r; pale = COLOR.g; n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec3 c = texture(bark, vec3(UV, layer)).rgb;
	c = mix(c, c * vec3(1.35, 0.98, 0.72), pale * 0.75) * mix(0.34, 1.0, ao);
	ALBEDO = face ? plain(normalize(n) * 0.5 + 0.5) : c;
}"""

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var arg := {}
	for a in OS.get_cmdline_user_args():
		arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Trees.data = Men.read("res://art/wood/wood.bin")
	var leaf := ShaderMaterial.new()
	leaf.shader = Shader.new()
	leaf.shader.code = LEAF
	var names := Trees.PAGES + Trees.PAGES.map(func(p: String) -> String: return p + "_bough")
	leaf.set_shader_parameter("leaves", Pictures.colors(Trees.ART, names))
	Pictures.relief(leaf, "shape", Trees.ART, names.map(func(p: String) -> String: return p + "_r"))
	var bark := ShaderMaterial.new()
	bark.shader = Shader.new()
	bark.shader.code = BARK
	bark.set_shader_parameter("bark", Pictures.colors(Trees.ART, Trees.BARKS))
	Trees._leaf["near"] = leaf
	Trees._bark["near"] = bark
	var view := SubViewport.new()
	view.size = Vector2i(CELL * AROUND / 2, CELL * LIFTS.size() * 2)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	RenderingServer.viewport_set_disable_2d(root.get_viewport_rid(), true)
	for kind: String in arg.get("kinds", ",".join(Trees.data.keys())).split(","):
		var high: float = Trees.data[kind].high
		var span := maxf(high, Trees.data[kind].wide * 2.0) * 1.06
		var stand := Node3D.new()
		view.add_child(stand)
		# all the views side by side, one copy of the tree for each
		var cols := AROUND / 2
		cam.size = span * LIFTS.size() * 2
		cam.position = Vector3(0, 0, 500)
		cam.far = 1000.0
		var i := 0
		for lift: float in LIFTS:
			for k in AROUND:
				var t := MeshInstance3D.new()
				t.mesh = Trees.mesh(kind, "near")
				var col := i % cols
				var row := i / cols
				var turn := Basis(Vector3.RIGHT, lift) * Basis(Vector3.UP, -TAU * k / AROUND)
				t.transform = Transform3D(turn, Vector3((col - (cols - 1) * 0.5) * span, ((LIFTS.size() * 2 - 1) * 0.5 - row) * span, 0) - turn * Vector3(0, high * 0.5, 0))
				stand.add_child(t)
				i += 1
		for face: bool in [false, true]:
			for own: ShaderMaterial in Trees._near:          # each kind is painted with its own copy
				own.set_shader_parameter("face", face)
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png("%s/%s-%s.png" % [arg.out, kind, "n" if face else "c"])
		printerr("%s span %.3f" % [kind, span])
		stand.queue_free()
		await process_frame
	quit()
