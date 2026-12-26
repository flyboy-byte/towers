class_name Combat
extends Node3D
# Blows, blocks, wounds, arrows and deaths.

var men: Array[Unit]
var fx: Fx
var arrows: Array = []      # [node, from, to, t, duration, damage, victim]

func attack(u: Unit) -> void:
	var e := u.target
	u.swing = 0.0
	u.cooldown = u.k.pause * randf_range(0.8, 1.6) / (0.6 + 0.4 * u.stamina) + 0.6
	u.stamina = maxf(0.0, u.stamina - 0.03)
	if u.kind == "archer":
		u.timer = 0.8
		var a := MeshInstance3D.new()
		a.mesh = Unit.box(0.03, 0.03, 0.7)
		a.material_override = Unit.mat(Color(0.25, 0.18, 0.1))
		add_child(a)
		var from := u.position + Vector3(0, 1.6, 0)
		var spread := u.position.distance_to(e.position) * 0.04
		var to := e.position + Vector3(randf_range(-spread, spread), 1.6 if e.mounted else 1.0, randf_range(-spread, spread))
		arrows.append([a, from, to, -0.45, maxf(0.35, from.distance_to(to) / 26.0), randf_range(u.k.dmg[0], u.k.dmg[1]), e])
		return
	u.state = "strike" if u.state != "laststand" else "laststand"
	u.strike = 0.42
	u.timer = 0.8

func _land(u: Unit) -> void:
	var v := u.target
	if u.kind == "archer" or v == null or not v.alive() or u.position.distance_to(v.position) > u.k.reach + 0.7:
		return
	var front := v.basis.z.normalized().dot((u.position - v.position).normalized()) > 0.2
	var charge := u.mounted and u.run_up > 1.0
	u.run_up = 0.0
	if charge:
		if v.kind == "pike" and front:
			_wound(u, 170.0, (u.position - v.position).normalized(), v)
			return
		_wound(v, randf_range(60, 90), (v.position - u.position).normalized(), u)
		if v.alive() and not v.mounted:
			v.state = "down"
			v.fall_dir = 1.0
			v.timer = 2.4
		return
	var ready := v.state in ["duel", "strike", "wait", "hold", "waver", "laststand", "march"] and front
	if ready and randf() < v.k.block * (0.7 + 0.3 * v.stamina) * (0.6 if u.kind == "halberd" else 1.0):
		v.flinch = 0.2
		v.stamina = maxf(0.0, v.stamina - 0.05)
		fx.burst(v.position + Vector3(0, 1.2, 0) + v.basis.z * 0.45, Vector3.UP, 5, Color(1.0, 0.85, 0.45), 3.0, 0.018)
		return
	_wound(v, randf_range(u.k.dmg[0], u.k.dmg[1]) * (1.0 if front else 1.5), (v.position - u.position).normalized(), u)

func _wound(v: Unit, damage: float, away: Vector3, by: Unit) -> void:
	v.hp -= damage
	v.flinch = 0.0
	fx.burst(v.position + Vector3(0, 1.1, 0), away, 8, Color(0.55, 0.02, 0.02), 3.5, 0.03)
	var push := 0.1 if v.kind == "knight" or v.mounted else (0.45 if by and by.kind in ["halberd", "knight"] else 0.18)
	v.position += away * push
	if randf() < 0.3:
		fx.stain(v.position + away * randf_range(0.3, 0.9), randf_range(0.2, 0.45))
	if v.hp <= 0.0:
		v.state = "dead"
		v.strike = -1.0
		v.fall_dir = 1.0 if v.basis.z.dot(away) < 0 else -1.0
		v.rotation.y += randf_range(-0.5, 0.5)
		fx.stain(v.position - v.basis.z * 0.7 * v.fall_dir, randf_range(0.6, 1.1))
		if v.weapon and randf() < 0.7:
			var w: Node3D = v.weapon
			var at := v.position + Vector3(randf_range(-0.7, 0.7), 0.04, randf_range(-0.7, 0.7))
			w.reparent(self)
			at.y = World.ground(at.x, at.z) + 0.04
			create_tween().tween_property(w, "position", at, 0.45)
			create_tween().tween_property(w, "rotation", Vector3(0, randf() * TAU, 0), 0.45)
		for o in men:
			if o.alive() and o.position.distance_to(v.position) < 5.0:
				o.morale += (-0.1 if v.kind != "knight" else -0.22) * (1.2 - o.nerve) if o.team == v.team else 0.04
	elif by and by.kind in ["halberd", "knight"] and randf() < 0.18 and v.kind != "knight" and not v.mounted and v.state != "laststand":
		v.state = "down"
		v.fall_dir = 1.0
		v.strike = -1.0
		v.timer = 2.0

func fly(delta: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Array = arrows[i]
		a[3] += delta
		var node: MeshInstance3D = a[0]
		if a[3] < 0.0:
			node.visible = false
			continue
		node.visible = true
		var t: float = a[3] / a[4]
		var from: Vector3 = a[1]
		var to: Vector3 = a[2]
		var arc := Vector3(0, sin(minf(t, 1.0) * PI) * from.distance_to(to) * 0.09, 0)
		var next := from.lerp(to, minf(t, 1.0)) + arc
		if next.distance_to(node.position) > 0.01 and t < 1.0:
			node.look_at_from_position(next, next + (next - node.position).normalized(), Vector3.UP)
		node.position = next
		if t >= 1.0:
			var v: Unit = a[6]
			if v.alive() and Vector2(v.position.x - to.x, v.position.z - to.z).length() < (1.0 if v.mounted else 0.55):
				var front := v.basis.z.dot(from - v.position) > 0
				if v.shield_node and front and randf() < v.k.block:
					v.flinch = 0.2
				elif not (v.kind == "knight" and randf() < 0.6):
					_wound(v, a[5], (to - from).normalized() * Vector3(1, 0, 1), null)
				node.queue_free()
			else:
				node.rotation.x = -1.0  # stuck in the ground
				node.position.y = World.ground(node.position.x, node.position.z) + 0.2
				get_tree().create_timer(8.0).timeout.connect(node.queue_free)
			arrows.remove_at(i)
