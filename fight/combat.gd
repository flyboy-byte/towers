class_name Combat
extends Node3D
# Blows, blocks, wounds, arrows and deaths.

const BLOOD := Color(0.55, 0.02, 0.02)
const SPARK := Color(1.0, 0.85, 0.45)
# where a guard has to be to meet each blow (the attacker's right is your left)
const GUARD := {"slash_r": "left", "slash_l": "right", "sweep": "left", "overhead": "high", "chop": "high", "mslash": "high", "thrust": "front", "pike": "front", "bash": "front", "trample": "high"}

var men: Array[Unit]
var fx: Fx
var seen := {}              # where each man stood last tick, to lead a shot
var tally := {}             # "team kind" -> [damage dealt, kills], for --quick
var arrows: Array = []      # [node, from, to, t, duration, damage, victim, shooter]

func _pick(u: Unit, e: Unit) -> String:
	var r := randf()
	match u.kind:
		"shield": return "bash" if r < 0.35 else "thrust"
		"pike": return "pike"
		"halberd": return "chop" if r < 0.55 else ("sweep" if r < 0.8 else "pike")
		"horse":
			return "trample" if not e.mounted and (e.state == "down" or r < 0.18) else "mslash"
		"knight": return "overhead" if r < 0.4 else ("slash_r" if r < 0.75 else "slash_l")
	return "slash_r" if r < 0.35 else ("slash_l" if r < 0.55 else ("overhead" if r < 0.75 else "thrust"))

func attack(u: Unit) -> void:
	var e := u.target
	u.fx = fx
	e.fx = fx
	var last := u.state == "laststand"
	u.cooldown = u.k.pause * randf_range(0.8, 1.6) / (0.6 + 0.4 * u.stamina) + 0.6
	if last:
		u.cooldown *= 0.7
	if u.kind == "archer":
		_loose(u, e)
		return
	# a frightened or winded man starts a blow and thinks better of it
	var doubt := maxf(0.0, 0.55 - u.morale) * 1.4 + maxf(0.0, 0.3 - u.stamina) - u.nerve * 0.1
	if not last and not u.mounted and randf() < doubt:
		u.begin("feint", 0.45)
		u.state = "strike"
		u.timer = 0.65
		u.cooldown *= 0.6
		return
	var what := _pick(u, e)
	var seconds: float = Unit.MOVES[what].hit / (0.75 + 0.25 * u.stamina) * randf_range(0.92, 1.1)
	if last:
		seconds *= 0.85
	u.stamina = maxf(0.0, u.stamina - (0.06 if u.kind == "knight" else 0.03))   # plate is hot work
	u.begin(what, seconds)
	u.strike = seconds
	u.timer = seconds * Unit.MOVES[what].end
	if not last:
		u.state = "strike"
	# whoever sees it coming gets something in the way, and does not swing into it
	var charge := u.mounted and u.run_up > 1.0
	if not charge and _can_guard(e, u):
		var chance: float = e.k.block * (0.7 + 0.3 * e.stamina) * (0.6 if u.kind == "halberd" else 1.0)
		if _in_wall(e):
			chance = minf(0.9, chance + 0.35)
		chance *= maxf(0.35, 1.0 - 0.2 * maxi(0, e.attackers - 1))      # nobody guards three ways
		if randf() < chance:
			e.raise_guard(GUARD[what], seconds)
			e.cooldown = maxf(e.cooldown, seconds + 0.15)
			u.expect_block = true

# a shield bearer at your shoulder is worth more than your own arm; lose the line and it is gone
func _in_wall(v: Unit) -> bool:
	if v.kind not in ["shield", "pike"]:
		return false
	var beside := 0
	for o in men:
		if o != v and o.team == v.team and o.kind == "shield" and o.alive() and o.state not in ["flee", "down", "waver"] and o.position.distance_squared_to(v.position) < 2.9:
			beside += 1
	return beside >= 2 or (v.kind == "pike" and beside >= 1)

func _can_guard(v: Unit, from: Unit) -> bool:
	if v.state not in ["duel", "strike", "wait", "hold", "waver", "laststand", "march"] or v.strike >= 0.0:
		return false
	return v.basis.z.normalized().dot((from.position - v.position).normalized()) > 0.2

func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized()

func _land(u: Unit) -> void:
	var v := u.target
	if u.kind == "archer" or v == null or not v.alive() or u.position.distance_to(v.position) > u.k.reach + 0.7:
		return
	v.fx = fx
	var away := _flat(v.position - u.position)
	var front := v.basis.z.normalized().dot(-away) > 0.2
	var charge := u.mounted and u.run_up > 1.0
	u.run_up = 0.0
	if charge:
		fx.sound("charge", v.position)
		if v.kind == "pike" and front:
			v.fx = fx
			v.begin("pike", 0.12)
			fx.sound("hit", u.position + Vector3(0, 1.2, 0))
			_wound(u, 270.0, -away, v, "pike")
			return
		_wound(v, randf_range(65, 105), away, u, "charge")
		if v.alive() and not v.mounted:
			v.knock_down(2.4)
		# the horse does not stop at one
		var ridden := 0
		for o in men:
			if ridden < 1 and o != v and o.team != u.team and o.alive() and not o.mounted and o.kind not in ["knight", "shield"] and o.position.distance_to(v.position) < 1.4:
				o.fx = fx
				o.jolt(_flat(o.position - u.position), 0.6, 1.0)
				o.knock_down(2.0)
				ridden += 1
		return
	var height := 1.6 if u.move in ["overhead", "chop", "mslash"] else 1.15
	if u.expect_block and v.strike < 0.0 and v.state != "down":
		var at := v.position + Vector3(0, height * v.scale.y, 0) - away * 0.45
		u.blocked = true
		u.cooldown += 0.35
		v.stamina = maxf(0.0, v.stamina - 0.05)
		var heavy := u.kind in ["halberd", "knight"] or u.move == "bash"
		v.knock += away * (1.8 if heavy else 0.6)
		u.knock -= away * 0.5
		fx.burst(at, -away, 6, SPARK, 3.0, 0.018)
		fx.sound("clang", at)
		# and straight back at him, if he has it in him
		if randf() < 0.35 + v.nerve * 0.5:
			v.cooldown = minf(v.cooldown, randf_range(0.3, 0.5))
		return
	var damage := randf_range(u.k.dmg[0], u.k.dmg[1]) * (1.0 if front else 1.5)
	if u.move == "bash":
		damage *= 0.6
	if u.kind == "halberd" and v.kind == "knight":
		damage *= 1.5      # what it was made for
	if v.state == "down":
		damage *= 1.4
	fx.sound("hit", v.position + Vector3(0, height, 0))
	_wound(v, damage, away, u, u.move)

func _wound(v: Unit, damage: float, away: Vector3, by: Unit, how: String) -> void:
	away = _flat(away)
	v.fx = fx
	var who := "%d %s" % [1 - v.team, by.kind + (" charge" if how == "charge" else "") if by else "archer"]
	var t: Array = tally.get_or_add(who, [0, 0])
	t[0] += int(minf(damage, v.hp))
	t[1] += 1 if v.hp <= damage else 0
	v.hp -= damage
	var armoured := v.kind == "knight" or v.mounted
	var heavy := how in ["chop", "sweep", "bash", "charge", "trample"] or (by and by.kind == "knight")
	var push := 0.08 if armoured else (0.45 if heavy else 0.18)
	var height := 1.55 if how in ["overhead", "chop", "mslash"] else 1.1
	var at := v.position + Vector3(0, height * v.scale.y, 0)
	fx.burst(at, away, 8 + int(damage * 0.15), BLOOD, 3.5, 0.03)
	if randf() < 0.3:
		fx.stain(v.position + away * randf_range(0.3, 0.9), randf_range(0.2, 0.45))
	if v.hp <= 0.0:
		_kill(v, away, at, how, -v.hp, heavy)
		return
	v.jolt(away, push, damage / 35.0)
	# a solid hit spoils whatever he was winding up
	if not armoured and v.strike >= 0.0 and damage > 18.0 and v.state != "laststand":
		v.strike = -1.0
		v.move = ""
		v.cooldown = maxf(v.cooldown, 0.7)
	if by and (heavy or by.kind == "halberd") and randf() < (0.18 if v.kind != "knight" else (0.14 if by.kind == "halberd" or v.attackers > 2 else 0.0)) and not v.mounted and v.state != "laststand":
		v.knock_down(2.0)

func _death_for(v: Unit, how: String, over: float, heavy: bool) -> String:
	var r := randf()
	if how in ["charge", "trample", "bash"]:
		return "back"
	if how == "chop" or how == "overhead":
		return "cleave" if r < 0.7 else "back"
	# a blow that only just does it leaves a man a little while
	if over < 14.0 and not heavy and not v.mounted and randf() < 0.55:
		return "crawl" if randf() < 0.55 else "stumble"
	if how == "sweep":
		return "spin" if r < 0.6 else "back"
	if how.begins_with("slash") or how == "mslash":
		return "spin" if r < 0.4 else ("knees" if r < 0.75 else "crumple")
	if how == "arrow":
		return "back" if r < 0.3 else ("knees" if r < 0.6 else "crumple")
	return "knees" if r < 0.45 else ("crumple" if r < 0.85 else "back")

func _kill(v: Unit, away: Vector3, at: Vector3, how: String, over: float, heavy: bool) -> void:
	var death := _death_for(v, how, over, heavy)
	var throw := 0.0
	if death == "back":
		throw = 1.3 if how in ["charge", "trample"] else (0.7 if heavy else 0.3)
	elif death != "stumble" and death != "crawl":
		throw = 0.15
	v.jolt(away, throw, 1.0)
	v.die(death, away)
	fx.sound("death", v.position + Vector3(0, 1.2, 0))
	fx.burst(at, away + Vector3(0, 0.3, 0), 14 if heavy else 8, BLOOD, 5.0 if heavy else 3.5, 0.035)
	if randf() < 0.75:
		disarm(v, away)
	for o in men:
		if o.alive() and o.position.distance_to(v.position) < 5.0:
			o.morale += (-0.1 if v.kind != "knight" else -0.22) * (1.2 - o.nerve) if o.team == v.team else 0.04

func disarm(v: Unit, away := Vector3.ZERO) -> void:
	var w := v.drop_weapon()
	if w:
		var land := v.position + away * randf_range(-0.2, 0.7) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		land.y = World.ground(land.x, land.z) + 0.04
		w.reparent(self)
		var tween := create_tween().set_parallel()
		tween.tween_property(w, "position:x", land.x, 0.55)
		tween.tween_property(w, "position:z", land.z, 0.55)
		tween.tween_property(w, "position:y", land.y, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tween.tween_property(w, "rotation", Vector3(0, randf() * TAU, 0), 0.55)

# ---------------------------------------------------------------- arrows
func _loose(u: Unit, e: Unit) -> void:
	var draw: float = Unit.MOVES.shoot.hit * randf_range(0.9, 1.2)
	u.begin("shoot", draw)
	u.timer = draw * Unit.MOVES.shoot.end
	u.stamina = maxf(0.0, u.stamina - 0.03)
	var a := MeshInstance3D.new()
	a.mesh = Unit.box(0.03, 0.03, 0.7)
	a.material_override = Unit.mat(Color(0.25, 0.18, 0.1))
	a.visible = false
	add_child(a)
	var from := u.position + Vector3(0, 1.45, 0)
	var spread := u.position.distance_to(e.position) * 0.04
	var to := e.position + Vector3(randf_range(-spread, spread), 1.6 if e.mounted else 1.0, randf_range(-spread, spread))
	arrows.append([a, from, to, -draw, maxf(0.35, from.distance_to(to) / 26.0), randf_range(u.k.dmg[0], u.k.dmg[1]), e, u])

func fly(delta: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Array = arrows[i]
		var node: MeshInstance3D = a[0]
		var waiting: bool = a[3] < 0.0
		a[3] += delta
		if waiting:
			var shooter: Unit = a[7]
			if not shooter.alive() or shooter.move != "shoot":
				node.queue_free()      # he never got it off
				arrows.remove_at(i)
				continue
			if a[3] < 0.0:
				continue
			a[1] = shooter.position + Vector3(0, 1.45 * shooter.scale.y, 0)
			# he aims where the man will be, and misses more the further off and faster he is
			var mark: Unit = a[6]
			var gap := shooter.position.distance_to(mark.position)
			a[4] = maxf(0.35, gap / 26.0)
			var going: Vector3 = (mark.position - seen.get(mark, mark.position)) / maxf(delta, 0.001)
			var stray := gap * 0.022 + going.length() * 0.12
			a[2] = mark.position + going.limit_length(6.0) * a[4] + Vector3(randf_range(-stray, stray), 1.6 if mark.mounted else 1.0, randf_range(-stray, stray))
			node.position = a[1]
			node.visible = true
			fx.sound("arrow", a[1])
		var t: float = a[3] / a[4]
		var from: Vector3 = a[1]
		var to: Vector3 = a[2]
		var arc := Vector3(0, sin(minf(t, 1.0) * PI) * from.distance_to(to) * 0.09, 0)
		var next := from.lerp(to, minf(t, 1.0)) + arc
		if next.distance_to(node.position) > 0.01 and t < 1.0:
			node.look_at_from_position(next, next + (next - node.position).normalized(), Vector3.UP)
		node.position = next
		if t >= 1.0:
			_arrive(node, a[6], from, to, a[5])
			arrows.remove_at(i)
	for u in men:
		seen[u] = u.position

func _arrive(node: MeshInstance3D, v: Unit, from: Vector3, to: Vector3, damage: float) -> void:
	if not v.alive() or Vector2(v.position.x - to.x, v.position.z - to.z).length() >= (1.0 if v.mounted else 0.55):
		node.position.y = World.ground(node.position.x, node.position.z) + 0.2
		node.rotation.x = -1.0  # stuck in the ground
		get_tree().create_timer(8.0).timeout.connect(node.queue_free)
		return
	v.fx = fx
	var front := v.basis.z.dot(from - v.position) > 0
	if v.shield_node and front and randf() < v.k.block:
		v.jolt(_flat(to - from), 0.04, 0.3)
		fx.sound("hit", node.position)
		node.reparent(v.shield_node)
		return
	if v.kind == "knight" and randf() < 0.6:
		fx.burst(node.position, _flat(from - to), 4, SPARK, 2.5, 0.015)
		fx.sound("clang", node.position)
		node.queue_free()
		return
	# and it stays in him
	node.position -= node.basis.z * -0.1
	node.reparent(v.torso)
	fx.sound("hit", node.global_position)
	_wound(v, damage, to - from, null, "arrow")
