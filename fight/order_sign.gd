class_name OrderSign extends RefCounted
# A small picture for every order and every shape: arrows for what they do, dots for how they stand.
# The enemy is always upwards.

const DOTS := {
	"line": [[-4, 0], [-2, 0], [0, 0], [2, 0], [4, 0], [-3, 2], [-1, 2], [1, 2], [3, 2]],
	"wall": [[-3, 0], [-1.8, 0], [-0.6, 0], [0.6, 0], [1.8, 0], [3, 0], [-2.4, 1.3], [-1.2, 1.3], [0, 1.3], [1.2, 1.3], [2.4, 1.3]],
	"loose": [[-4.4, -1], [-1.5, -1.6], [1.6, -1], [4.4, -1.6], [-3, 1.6], [0, 1.2], [3, 1.6]],
	"wedge": [[0, -3], [-1.3, -1.2], [1.3, -1.2], [-2.6, 0.6], [0, 0.6], [2.6, 0.6], [-3.9, 2.4], [-1.3, 2.4], [1.3, 2.4], [3.9, 2.4]],
	"ring": [[0, -3.4], [2.4, -2.4], [3.4, 0], [2.4, 2.4], [0, 3.4], [-2.4, 2.4], [-3.4, 0], [-2.4, -2.4]],
	"column": [[-1.4, -3.6], [0, -3.6], [1.4, -3.6], [-1.4, -1.8], [0, -1.8], [1.4, -1.8], [-1.4, 0], [0, 0], [1.4, 0], [-1.4, 1.8], [0, 1.8], [1.4, 1.8]],
	"roof": [[-2.2, 0], [-0.7, 0], [0.7, 0], [2.2, 0], [-2.2, 1.5], [-0.7, 1.5], [0.7, 1.5], [2.2, 1.5], [-2.2, 3], [-0.7, 3], [0.7, 3], [2.2, 3]],
	"hedge": [[-3, 0], [-1.5, 0], [0, 0], [1.5, 0], [3, 0], [-3, 1.5], [-1.5, 1.5], [0, 1.5], [1.5, 1.5], [3, 1.5], [-1.5, 3], [0, 3], [1.5, 3]],
	"checker": [[-4, -1.6], [-2.8, -1.6], [0, -1.6], [1.2, -1.6], [-2, 0.2], [-0.8, 0.2], [2, 0.2], [3.2, 0.2], [-4, 2], [-2.8, 2], [0, 2], [1.2, 2]],
}

static func draw(on: CanvasItem, what: String, c: Vector2, ink: Color, big := 1.0) -> void:
	var line := func(pts: Array, w := 2.0) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in pts:
			out.append(c + p * big)
		on.draw_polyline(out, ink, w * maxf(1.0, big * 0.85), true)
	var head := func(at: Vector2, way: Vector2) -> void:
		var d := way.normalized()
		on.draw_colored_polygon(PackedVector2Array([c + (at + d * 5.0) * big, c + (at + d.orthogonal() * 4.0) * big, c + (at - d.orthogonal() * 4.0) * big]), ink)
	var men := func(at: Vector2, n: int) -> void:
		for i in n:
			on.draw_circle(c + (at + Vector2((i - (n - 1) / 2.0) * 4.2, 0)) * big, 1.7 * big, ink, true, -1.0, true)
	if DOTS.has(what):
		for d: Array in DOTS[what]:
			on.draw_circle(c + Vector2(d[0], d[1]) * 2.3 * big, 1.75 * big, ink, true, -1.0, true)
		match what:
			"wall": line.call([Vector2(-9, -4), Vector2(9, -4)], 2.5)
			"roof": line.call([Vector2(-8, -1), Vector2(0, -6), Vector2(8, -1)], 2.0)
			"hedge":
				for x: float in [-7.0, -3.5, 0.0, 3.5, 7.0]:
					line.call([Vector2(x, -2), Vector2(x, -9)], 1.2)
		return
	match what:
		"go":
			line.call([Vector2(0, 8), Vector2(0, -2)]); head.call(Vector2(0, -3), Vector2.UP)
			on.draw_arc(c + Vector2(0, -3) * big, 9.0 * big, PI * 0.15, PI * 0.85, 12, Color(ink, 0.5), 1.5, true)
		"go_charge":
			line.call([Vector2(-7, 8), Vector2(-7, 0), Vector2(1, 0)]); line.call([Vector2(1, 0), Vector2(5, -5)], 3.0); head.call(Vector2(5, -5), Vector2(1, -1.2))
		"attack":
			line.call([Vector2(-8, 8), Vector2(7, -8)], 2.5); line.call([Vector2(8, 8), Vector2(-7, -8)], 2.5)
			line.call([Vector2(-8, 2), Vector2(-3, 7)]); line.call([Vector2(8, 2), Vector2(3, 7)])
		"advance":
			men.call(Vector2(0, 7), 4); line.call([Vector2(0, 3), Vector2(0, -4)]); head.call(Vector2(0, -5), Vector2.UP)
		"hold":
			men.call(Vector2(0, -1), 4); line.call([Vector2(-9, 5), Vector2(9, 5)], 3.0)
		"fall_back":
			men.call(Vector2(0, -7), 4); line.call([Vector2(0, -3), Vector2(0, 4)]); head.call(Vector2(0, 4), Vector2.DOWN)
		"left", "right":
			var s := -1.0 if what == "left" else 1.0
			line.call([Vector2(0, 9), Vector2(6 * s, 6), Vector2(8 * s, 0), Vector2(5 * s, -5)]); head.call(Vector2(4 * s, -6), Vector2(-s, -0.4)); men.call(Vector2(-4 * s, -6), 2)
		"skirmish":
			on.draw_arc(c + Vector2(-2, -2) * big, 7.0 * big, PI + 0.3, TAU - 0.3, 12, ink, 2.0, true)
			line.call([Vector2(-2, 1), Vector2(-2, -9)], 1.5); line.call([Vector2(6, -2), Vector2(6, 5)]); head.call(Vector2(6, 4), Vector2.DOWN)
		"feign":
			line.call([Vector2(-5, -7), Vector2(-5, 5), Vector2(5, 5), Vector2(5, -3)]); head.call(Vector2(5, -4), Vector2.UP)
		"rally":
			line.call([Vector2(-5, 10), Vector2(-5, -9)]); on.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -9) * big, c + Vector2(8, -5) * big, c + Vector2(-5, 0) * big]), ink)
		"withdraw":
			line.call([Vector2(-8, 7), Vector2(0, -7), Vector2(8, 7), Vector2(-8, 7)]); line.call([Vector2(0, -7), Vector2(0, 7)], 1.2)
		"join":
			men.call(Vector2(-5, -5), 2); men.call(Vector2(5, -5), 2); line.call([Vector2(-6, -1), Vector2(0, 4), Vector2(6, -1)], 1.8); men.call(Vector2(0, 8), 4)
		"guard":
			line.call([Vector2(-8, -7), Vector2(8, -7), Vector2(7, 2), Vector2(0, 9), Vector2(-7, 2), Vector2(-8, -7)]); men.call(Vector2(0, -1), 2)
		"relieve":
			line.call([Vector2(-4, 7), Vector2(-4, -4)]); head.call(Vector2(-4, -4), Vector2.UP); line.call([Vector2(4, -7), Vector2(4, 4)]); head.call(Vector2(4, 4), Vector2.DOWN)
		"shapes":
			men.call(Vector2(0, -6), 1); men.call(Vector2(0, -1), 2); men.call(Vector2(0, 4), 3)
		"pick":
			on.draw_arc(c, 8.0 * big, 0, TAU, 24, ink, 2.0, true); men.call(Vector2.ZERO, 2)
