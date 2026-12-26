# One soldier: an adult-proportioned low-poly figure posed by code, and the mind
# that drives it.
class_name Unit
extends Figure

# hp, damage, reach, pause, speed, block chance
const KINDS := {
	"shield": {"label": "Shield bearer", "hp": 130.0, "dmg": [8, 15], "reach": 1.4, "pause": 1.4, "speed": 1.25, "block": 0.8},
	"sword": {"label": "Swordsman", "hp": 100.0, "dmg": [16, 28], "reach": 1.5, "pause": 1.0, "speed": 1.6, "block": 0.45},
	"pike": {"label": "Pikeman", "hp": 90.0, "dmg": [20, 32], "reach": 3.0, "pause": 1.5, "speed": 1.2, "block": 0.1},
	"archer": {"label": "Archer", "hp": 70.0, "dmg": [18, 30], "reach": 38.0, "pause": 3.0, "speed": 1.5, "block": 0.05},
	"halberd": {"label": "Halberdier", "hp": 150.0, "dmg": [32, 52], "reach": 2.4, "pause": 1.7, "speed": 1.3, "block": 0.25},
	"horse": {"label": "Horseman", "hp": 230.0, "dmg": [24, 40], "reach": 2.1, "pause": 1.3, "speed": 2.2, "block": 0.35},
	"knight": {"label": "Knight", "hp": 420.0, "dmg": [30, 48], "reach": 1.8, "pause": 1.1, "speed": 1.35, "block": 0.65},
}


var team := 0
var kind := "sword"
var group := "main"
var order := ""
var k: Dictionary
var hp := 100.0
var nerve := 0.5
var morale := 0.75
var stamina := 1.0
var state := "hold"
var timer := 0.0
var cooldown := 0.0
var strike := -1.0
var swing := 9.0        # seconds since the last swing began
var flinch := 9.0
var walk := 0.0
var moving := 0.0
var fall := 0.0
var fall_dir := 1.0
var target: Unit = null
var attackers := 0
var allies := 0
var foes := 0

var run_up := 0.0       # seconds of gallop behind a charge

func alive() -> bool:
	return state != "dead" and state != "gone"

func build(t: int, what: String) -> void:
	team = t
	kind = what
	k = KINDS[what]
	hp = k.hp
	nerve = clampf(randfn(0.55 + (0.25 if what == "knight" else 0.0), 0.18), 0.05, 1.0)
	dress(t, what)

func face(point: Vector3, delta: float, rate := 8.0) -> void:
	var d := point - position
	if d.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * rate))

# ---- posing: everything is eased toward a target pose, so changes never snap
func _ease(n: Node3D, to: Vector3, w: float) -> void:
	n.rotation = n.rotation.lerp(to, w)

func pose(delta: float) -> void:
	swing += delta
	flinch += delta
	var w := minf(1.0, delta * 14.0)
	if state == "dead" or state == "down":
		fall = minf(1.0, fall + delta * (1.3 + fall * 4.0))
	else:
		fall = maxf(0.0, fall - delta * 1.6)
	walk += moving * delta * (3.2 if mounted else 4.6)
	var stride := clampf(moving, 0.0, 1.6) * 0.5
	for i in 2:
		var s := sin(walk + i * PI)
		_ease(legs[i], Vector3(-s * stride, 0, 0), w)
		_ease(knees[i], Vector3(maxf(0.0, sin(walk + i * PI - 1.3)) * stride * 1.5 + 0.05, 0, 0), w)
	if mounted:
		var gallop := clampf(moving, 0.0, 2.0) * 0.45
		for i in 4:
			_ease(hooves[i], Vector3(sin(walk * 2.0 + [0.0, 2.6, 0.5, 3.1][i]) * gallop, 0, 0), w)
		for i in 2:
			legs[i].rotation = Vector3(-1.15, 0, (i * 2 - 1) * 0.3)
			knees[i].rotation = Vector3(1.35, 0, 0)
	var lean := 0.06 + clampf(moving - 1.0, 0.0, 1.0) * 0.3 + (1.0 - stamina) * 0.22
	var twist := 0.0
	var right := Vector3(-0.25, 0, -0.1)
	var left := Vector3(-0.2, 0, 0.1)
	var wrist := 0.0       # pitch of the weapon relative to the hand
	if kind == "pike":
		right = Vector3(-0.35, 0, -0.05)
		wrist = -1.15 if state in ["hold", "march", "cheer"] else 0.35
	elif kind == "halberd":
		right = Vector3(-0.6, 0, -0.05)
		left = Vector3(-0.9, -0.3, 0)
		wrist = -0.3
	elif kind == "archer":
		wrist = 0.0
	if shield_node and state not in ["flee", "cheer"]:
		left = Vector3(-0.75, -0.15, 0.1)
	if state == "brace" or (state == "wait" and shield_node):
		left = Vector3(-1.0, -0.3, 0.1)
		lean += 0.1
	if swing < 0.75:
		var t := swing / 0.75
		match kind:
			"pike":
				var jab := sin(clampf((t - 0.25) / 0.5, 0, 1) * PI)
				right = Vector3(-0.45 - jab * 0.9, 0, -0.05)
				wrist = 0.4 + jab * 0.9
				twist = -jab * 0.35
				lean += jab * 0.25
			"archer":
				left = Vector3(-1.55, 0, 0.05)
				right = Vector3(-1.5, 0, -0.9 * minf(1.0, t * 1.6))
				twist = -0.5
			_:
				if t < 0.45:
					var a := t / 0.45
					right = Vector3(-0.3 - 2.3 * a, 0, -0.35 * a)
					twist = 0.55 * a
				else:
					var a := minf(1.0, (t - 0.45) / 0.22)
					right = Vector3(-2.6 + 2.1 * a, 0, -0.35 + 0.7 * a)
					twist = 0.55 - 1.1 * a
					lean += 0.3 * a
				wrist = -0.35 if kind != "halberd" else 0.2
	if flinch < 0.35:
		lean -= sin(flinch / 0.35 * PI) * 0.5
		twist += sin(flinch / 0.35 * PI) * 0.3
	match state:
		"waver":
			lean -= 0.12
			twist += sin(walk * 3.0 + nerve * 20.0) * 0.08
		"flee":
			right = Vector3(sin(walk) * 0.9, 0, -0.1)
			left = Vector3(-sin(walk) * 0.9, 0, 0.1)
			lean += 0.2
		"cheer":
			right = Vector3(-2.7 + sin(walk + nerve * 9.0) * 0.25, 0, -0.2)
	_ease(arm_r, right, w)
	_ease(arm_l, left, w)
	_ease(weapon, Vector3(-right.x * 0.9 + wrist if kind != "pike" else wrist - right.x * 0.4, 0, 0), w)
	_ease(torso, Vector3(lean, twist, 0), w)
	_ease(head, Vector3(-lean * 0.6, -twist * 0.6, 0), w)
	# breathing keeps a waiting line from looking like furniture
	walk += delta * (0.6 if moving < 0.05 else 0.0)
	torso.position.y = seat + sin(walk * 1.4 + nerve * 7.0) * 0.008 - absf(sin(walk)) * (-clampf(moving, 0.0, 2.0) * 0.06 if mounted else stride * 0.06)
	var e := fall * fall
	body.rotation.x = 0.0 if mounted else -e * 1.5 * fall_dir
	body.rotation.z = e * 1.45 * fall_dir if mounted else 0.0
	body.position.y = e * (0.3 if mounted else 0.16)
	if state == "dead" and fall >= 1.0:
		_ease(arm_r, Vector3(-0.2, 0, -1.2), w)
		_ease(arm_l, Vector3(0.1, 0, 1.1), w)
