class_name StoryCamera
extends Camera3D
# Follows the fighting by itself; drag or scroll to take over, C to hand back.

var yaw := 0.0
var pitch := 0.55
var dist := 30.0
var focus := Vector3.ZERO
var want := Vector3.ZERO
var manual := false

func _ready() -> void:
	fov = 40

func follow(delta: float, men: Array[Unit], clock: float, fighting: bool) -> void:
	if not manual:
		var sum := Vector3.ZERO
		var weight := 0.0
		var spread := 0.0
		for u in men:
			if u.alive() and u.state != "flee":
				var w := 1.0 + (3.0 if u.state in ["duel", "strike", "laststand", "down"] else 0.0)
				sum += u.position * w
				weight += w
		want = sum / maxf(weight, 1.0)
		for u in men:
			if u.alive() and u.state != "flee":
				spread = maxf(spread, u.position.distance_to(want))
		dist = lerpf(dist, clampf(spread * 0.85, 10.0, 23.0), delta * 0.5)
		# swing slowly from behind one army round toward the side as the lines meet
		yaw = lerpf(yaw, 1.05 if fighting and clock > 9.0 else 0.0, delta * 0.12)
		pitch = lerpf(pitch, 0.44 if fighting and clock > 9.0 else 0.62, delta * 0.2)
	focus = focus.lerp(want, minf(1.0, delta * 1.2))
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	position = focus + back * dist
	look_at(focus + Vector3(0, 0.7, 0))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		manual = true
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, 0.08, 1.45)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		manual = true
		want += (basis.x * -event.relative.x + basis.z * -event.relative.y) * Vector3(1, 0, 1) * dist * 0.0015
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			manual = true
			dist = maxf(4.0, dist * 0.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			manual = true
			dist = minf(60.0, dist * 1.1)
