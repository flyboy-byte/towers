class_name Combat
extends Node3D
# Blows, blocks, wounds, arrows and deaths: the rules. It says what happened; combat_show.gd makes it seen and heard.

# where a guard has to be to meet each blow (the attacker's right is your left)
const GUARD := {"slash_r": "left", "slash_l": "right", "sweep": "left", "overhead": "high", "chop": "high", "mslash": "high", "thrust": "front", "pike": "front", "bash": "front", "trample": "high"}

signal shot(by: Unit, v: Unit, from: Vector3)      # an arrow or a javelin went home
signal banner_down(bearer: Unit)
# what a watcher should notice, said the moment it happens; nothing here waits for an answer
signal turned(at: Vector3, back: Vector3, hard: bool)      # a blow or a missile met iron
signal thud(at: Vector3)                                   # it met wood, earth or a man
signal rode_into(v: Unit)
signal wounded(at: Vector3, away: Vector3, damage: float)
signal scraped(at: Vector3, away: Vector3)                 # hurt by a thing and not by a man
signal bled(at: Vector3, size: float)                      # onto the ground
signal died(v: Unit, at: Vector3, away: Vector3, heavy: bool)
signal dropped(weapon: Node3D, speed: Vector3)
signal loosed(at: Vector3)                                 # an arrow leaves the string

var men: Array[Unit]
var fx: Fx                  # only handed on to the men, for what their bodies do
var grid: Grid
var care: Care
var tricks: Tricks
var quiet := 0.0            # seconds since anyone was hurt
var apart := 0.0            # seconds since anyone was hurt by hand: arrows do not count
var first_ride := [-1.0, -1.0]   # when each side's riders first struck, for "What if?"
var tally := {}             # "team kind" -> [damage dealt, kills], for --quick
var support := {}           # "team kind" -> {"blocked", "healed", "returned", "mended"}
var arrows: Array = []      # [node, from, to, t, duration, damage, victim, shooter]

func note(team: int, kind: String, what: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var who := "%d %s" % [team, kind]
	var s: Dictionary = support.get_or_add(who, {})
	s[what] = float(s.get(what, 0.0)) + amount

func support_summary() -> Dictionary:
	var out := {}
	for who: String in support:
		var s: Dictionary = support[who]
		var row := {}
		for what: String in s:
			var v := roundi(float(s[what]))
			if v > 0:
				row[what] = v
		if not row.is_empty():
			out[who] = row
	return out

func _scale(u: Unit, v: Unit, base: float, front: bool) -> float:
	var damage := base * (1.0 if front else 1.5)
	if Works.caught(v):
		damage *= 1.4      # caught climbing through
	if u.move == "bash":
		damage *= 0.6
	damage *= 1.0 + 0.4 * tricks.rage(u)
	if u.kind == "spearman" and v.mounted:
		damage *= 1.4
	if v.form == "roof" and u.like in ["halberd", "knight"]:
		damage *= Form.does("roof", "heavy_blow", 1.0)
	if u.kind == "halberd" and v.kind == "knight":
		damage *= 1.5      # what it was made for
	if v.state == "down":
		damage *= 1.4
	return damage * clampf(1.0 + (u.position.y - v.position.y) * 0.2, 0.8, 1.25)      # uphill is hard work

func _pick(u: Unit, e: Unit) -> String:
	var r := u.vary(0.0, 1.0)
	match u.kind:
		"spearman", "netman": return "thrust"
		"berserker": return "chop" if r < 0.5 else "sweep"
	match u.like:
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
	u.cooldown = u.k.pause * u.vary(0.8, 1.6) / (0.6 + 0.4 * u.stamina) + 0.6
	if last:
		u.cooldown *= 0.7
	u.cooldown *= 1.0 - 0.45 * tricks.rage(u)
	if tricks.game.nerve.shaken(u):
		u.cooldown *= 1.35      # men who have lost heart hang back
	u.cooldown *= Form.does(u.form, "between_blows", 1.0)
	u.cooldown *= _crush(u, e)
	if u.shoots():
		if not tricks.clear_shot(u, e):
			u.cooldown = 0.6
			return
		_loose(u, e)
		return
	# a frightened or winded man starts a blow and thinks better of it
	var doubt := maxf(0.0, 0.55 - u.morale) * 1.4 + maxf(0.0, 0.3 - u.stamina) - u.nerve * 0.1
	if not last and not u.mounted and u.kind != "berserker" and u.due("doubt", doubt):
		u.begin("feint", 0.45)
		u.state = "strike"
		u.timer = 0.65
		u.cooldown *= 0.6
		return
	var what := _pick(u, e)
	var seconds: float = Unit.MOVES[what].hit / (0.75 + 0.25 * u.stamina) * u.vary(0.92, 1.1)
	if last:
		seconds *= 0.85
	u.stamina = maxf(0.0, u.stamina - (0.06 if u.kind == "knight" else 0.03))   # plate is hot work
	u.begin(what, seconds)
	u.strike = seconds
	u.timer = seconds * Unit.MOVES[what].end
	if not last:
		u.state = "strike"
	# whoever sees it coming gets something in the way, and does not swing into it
	if _can_guard(e, u):
		var chance: float = (_cover(e, u, seconds) if covers or e.yielding else e.k.block) * (0.7 + 0.3 * e.stamina) * (0.6 if u.like == "halberd" else 1.0) * tricks.shield(e)
		if _in_wall(e):
			chance = minf(0.9, chance + 0.35)
		if tricks.hedge(e):
			chance = minf(0.9, chance + 0.35)      # the points keep him off
		if e.form == "roof" and u.like in ["halberd", "knight"]:
			chance *= Form.does("roof", "heavy_guard", 1.0)
		chance *= maxf(0.35, 1.0 - 0.2 * maxi(0, (at_him(e) if FightSoldier.keeps or covers or e.yielding else e.attackers) - 1))      # nobody guards three ways
		if tricks.game.nerve.shaken(e):
			chance *= 0.6
		if e.due("guard", chance):
			e.raise_guard(GUARD[what], seconds)
			e.cooldown = maxf(e.cooldown, seconds + 0.15)
			u.expect_block = true

# Experiment (--cover, and --give-ground for whoever is being pushed back): what a man carries covers him while he stands set behind it, square to the one who strikes. Just after a
# swing of his own his arm is out and his weight gone forward: that is the opening. A man with a pike or a great axe has little
# to stand behind either way.
static var covers := "--cover" in OS.get_cmdline_user_args()

# how many can strike him where he stands. Unit.attackers counts whoever has picked him out, though he may be two ranks off
# behind friends of his own, and nobody has to guard against a man who cannot reach him.
func at_him(v: Unit) -> int:
	var n := 0
	for i in grid.near(v.position, 3.4, 1 - v.team):
		var o := men[i]
		if o.target == v and o.alive() and o.state in ["duel", "strike", "laststand"] and o.position.distance_to(v.position) <= o.reach() + 0.4:
			n += 1
	return n

func _cover(v: Unit, by: Unit, lands: float) -> float:
	if v.state == "strike" and v.timer > lands * 0.8:      # his own blow is spent, and he will not be back behind his guard when this one lands
		return v.k.block * 0.6
	var square: bool = v.basis.z.normalized().dot(_flat(by.position - v.position)) > 0.7
	return minf(0.85, v.k.block * 1.7) if square and v.state in ["duel", "strike", "hold", "wait"] else float(v.k.block)

# Long arms need room. A swung weapon packed in among friends catches on them, and a pike
# is no use against a man already past its point.
func _crush(u: Unit, e: Unit) -> float:
	if u.like == "pike":
		return 1.45 if u.position.distance_squared_to(e.position) < 2.25 else 1.0
	if u.like != "halberd" or u.mounted:
		return 1.0
	var packed := 0
	for i in grid.near(u.position, 1.15, u.team):
		var o := men[i]
		if o != u and o.alive() and o.position.distance_squared_to(u.position) < 1.32:
			packed += 1
	return 1.0 + 0.17 * clampi(packed - 1, 0, 4)

# a shield bearer at your shoulder is worth more than your own arm; lose the line and it is gone
func _in_wall(v: Unit) -> bool:
	if v.kind not in Tricks.BIG and v.kind != "pike" or v.kind == "spearman" and v.form not in Form.TIGHT:
		return false
	var beside := 0
	for i in grid.near(v.position, 1.71, v.team):
		var o := men[i]
		if o != v and (o.kind in Tricks.BIG or v.form in Form.TIGHT and o.form == v.form and o.kind == "pike") and o.alive() and o.state not in ["flee", "down", "waver"] and o.position.distance_squared_to(v.position) < 2.9:
			beside += 1
	return beside >= 2 or (v.kind == "pike" and beside >= 1)

# under a roof of shields that still holds together
func _roofed(v: Unit) -> bool:
	return v.form == "roof" and v.kind in Tricks.BIG and v.state not in ["flee", "down"] and _in_wall(v)

func _can_guard(v: Unit, from: Unit) -> bool:
	if Works.caught(v):
		return false      # both hands busy climbing through
	if v.state not in ["duel", "strike", "wait", "hold", "waver", "laststand", "march", "form"] or v.strike >= 0.0 or tricks.netted.has(v):
		return false
	return v.basis.z.normalized().dot((from.position - v.position).normalized()) > 0.2

func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized()

func _land(u: Unit) -> void:
	var v := u.target
	if u.shoots() or v == null or not v.alive() or v.safe or u.position.distance_to(v.position) > u.reach() + 0.7:
		return
	v.fx = fx
	var away := _flat(v.position - u.position)
	var front := v.basis.z.normalized().dot(-away) > 0.2
	var height := 1.6 if u.move in ["overhead", "chop", "mslash"] else 1.15
	if tricks.game.soldier.flanked(v, u):
		tricks.game.of[v].flank += 1.0
	if u.expect_block and v.strike < 0.0 and v.state != "down":
		var at := v.position + Vector3(0, height * v.scale.y, 0) - away * 0.45
		u.blocked = true
		u.cooldown += 0.35
		v.stamina = maxf(0.0, v.stamina - 0.05)
		note(v.team, v.kind, "blocked", _scale(u, v, (u.k.dmg[0] + u.k.dmg[1]) * 0.5, front))
		var heavy := u.like in ["halberd", "knight"] or u.move == "bash"
		v.knock += away * (1.8 if heavy else 0.6)
		u.knock -= away * 0.5
		turned.emit(at, -away, true)
		# and straight back at him, if he has it in him
		if v.due("riposte", 0.35 + v.nerve * 0.5):
			v.cooldown = minf(v.cooldown, 0.4)
		return
	var damage := _scale(u, v, u.vary(u.k.dmg[0], u.k.dmg[1]), front)
	if not front:
		v.morale -= 0.08 * (1.3 - v.nerve)      # nothing frightens like a blow from behind
	thud.emit(v.position + Vector3(0, height, 0))
	_wound(v, damage, away, u, u.move)

# A horse at the gallop meets a man. True if it can keep going.
func ride_down(u: Unit, v: Unit) -> bool:
	u.fx = fx
	v.fx = fx
	var away := _flat(v.position - u.position)
	var front := v.basis.z.normalized().dot(-away) > 0.2
	rode_into.emit(v)
	# into the side or back of a company nobody has a point lowered or a shield up
	var side: bool = tricks.game.soldier.flanked(v, u)
	var steady: bool = not side and front and not v.mounted and v.state not in ["down", "flee", "waver"] and not tricks.netted.has(v) and not tricks.game.nerve.shaken(v)
	var spears := v.kind == "spearman" and v.vel.length() < 0.8      # he has his feet set
	if steady and (v.like == "pike" or spears):
		v.begin("thrust" if spears else "pike", 0.12)
		thud.emit(u.position + Vector3(0, 1.2, 0))
		_wound(u, 200.0 if spears else 270.0, -away, v, "pike")
		return false
	u.begin("mslash", 0.14)
	var walled := steady and _in_wall(v)
	var weight := pow(0.75, u.ridden.size()) * (0.45 if walled else 1.0) * (1.6 if side else 1.0)
	if side:
		if u.ridden.size() == 1 and tricks.game.of.has(v):
			var c: Dictionary = tricks.game.of[v]
			c.flank += c.men.size() * 0.3
			tricks.game.nerve.shake(c, "charged in the flank")
		for i in grid.near(v.position, 5.0, v.team):
			var o := men[i]
			if o != v and o.alive():
				o.morale -= 0.12 * (1.2 - o.nerve)
	_wound(v, u.vary(u.k.charge[0], u.k.charge[1]) * weight, away, u, "charge")
	if v.alive() and not v.mounted and not walled:
		v.knock_down(2.2)
	# men who stand and meet him make him pay for it
	if steady:
		_wound(u, 90.0 if walled else (60.0 if v.like in ["shield", "halberd", "knight"] else 20.0), -away, v, "thrust")
		if not u.alive():
			return false
	# a closed wall, another horse or plate stops him; loose men do not
	return not (walled or v.mounted or v.like == "knight") and u.ridden.size() < Form.does(u.form, "rides_through", 3)

func _wound(v: Unit, damage: float, away: Vector3, by: Unit, how: String) -> void:
	away = _flat(away)
	v.fx = fx
	var who := "%d %s" % [by.team, by.kind + (" charge" if how == "charge" else "")]
	quiet = 0.0
	if how not in ["arrow", "fire"]:
		apart = 0.0
	if by.mounted and by.team != v.team and first_ride[by.team] < 0.0:
		first_ride[by.team] = tricks.game.battle_time()
	var t: Array = tally.get_or_add(who, [0, 0])
	t[0] += int(minf(damage, v.hp))
	t[1] += 1 if v.hp <= damage else 0
	v.hp -= damage
	v.hit_how = how
	v.hit_y = 1.55 if how in ["overhead", "chop", "mslash"] else 1.1
	var armoured := v.kind == "knight" or v.mounted
	var heavy := how in ["chop", "sweep", "bash", "charge", "trample"] or (by.kind == "knight" and how != "arrow")
	var push := 0.0 if how == "fire" else 0.08 if armoured else (0.45 if heavy else 0.18)
	var height := 1.55 if how in ["overhead", "chop", "mslash"] else 1.1
	var at := v.position + Vector3(0, height * v.scale.y, 0)
	if how != "fire":
		wounded.emit(at, away, damage)
	if how != "fire" and randf() < 0.3:
		bled.emit(v.position + away * randf_range(0.3, 0.9), randf_range(0.2, 0.45))
	if v.hp <= 0.0:
		by.kills += 1 if by.team != v.team else 0
		_kill(v, away, at, how, -v.hp, heavy)
		return
	v.jolt(away, push, damage / 35.0)
	# a solid hit spoils whatever he was winding up
	if not armoured and v.strike >= 0.0 and damage > 18.0 and v.state != "laststand":
		v.strike = -1.0
		v.move = ""
		v.cooldown = maxf(v.cooldown, 0.7)
	if how not in ["arrow", "fire"] and (heavy or by.like == "halberd") and not v.mounted and v.state != "laststand" and by.due("floor", (0.18 if v.kind != "knight" else (0.14 if by.like == "halberd" or v.attackers > 2 else 0.0))):
		v.knock_down(2.0)

# hurt by a thing and not by a man
func hurt(v: Unit, damage: float, away: Vector3, by: String) -> void:
	if v.safe:
		return
	v.fx = fx
	quiet = 0.0
	var t: Array = tally.get_or_add(by, [0, 0])
	t[0] += int(minf(damage, v.hp))
	t[1] += 1 if v.hp <= damage else 0
	v.hp -= damage
	v.morale -= damage / maxf(600.0, v.k.hp * 3.0)      # a wound frightens by how much of him it takes
	var at := v.position + Vector3(0, 0.6, 0)
	scraped.emit(at, -_flat(away))
	if v.hp <= 0.0:
		_kill(v, _flat(away), at, "charge" if v.mounted else "stab", -v.hp, false)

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
	died.emit(v, at, away, heavy)
	if randf() < 0.75:
		disarm(v, away)
	if v.kind == "standard":
		banner_down.emit(v)
	for i in grid.near(v.position, 14.0 if v.kind == "standard" else 5.0):
		var o := men[i]
		if o.alive() and o.position.distance_to(v.position) < (14.0 if v.kind == "standard" else 5.0):
			o.morale += (-0.1 if v.kind not in ["knight", "standard", "sergeant"] else -0.22) * (1.2 - o.nerve) if o.team == v.team else 0.04

func disarm(v: Unit, away := Vector3.ZERO) -> void:
	var w := v.drop_weapon()
	if w:
		var vel := away * randf_range(0.3, 2.2) + Vector3(randf_range(-1.5, 1.5), randf_range(1.2, 3.0), randf_range(-1.5, 1.5))
		dropped.emit(w, vel)

# ---------------------------------------------------------------- arrows
func _loose(u: Unit, e: Unit) -> void:
	var how := "throw" if u.k.has("shots") else "shoot"
	var draw: float = Unit.MOVES[how].hit * u.vary(0.9, 1.2)
	u.begin(how, draw)
	u.timer = draw * Unit.MOVES[how].end
	u.shots -= 1 if u.k.has("shots") else 0
	if how == "throw":
		u.cooldown = u.vary(2.2, 3.4)
	u.stamina = maxf(0.0, u.stamina - 0.03)
	var a := Missiles.of(u)
	a.visible = false
	add_child(a)
	var from := u.position + Vector3(0, 1.45, 0)
	var spread := u.position.distance_to(e.position) * 0.04
	var to := e.position + Vector3(u.vary(-spread, spread), 1.6 if e.mounted else 1.0, u.vary(-spread, spread))
	arrows.append([a, from, to, -draw, maxf(0.35, from.distance_to(to) / 26.0), u.vary(u.k.get("throw", u.k.dmg)[0], u.k.get("throw", u.k.dmg)[1]), e, u])

func fly(delta: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Array = arrows[i]
		var node: MeshInstance3D = a[0]
		var waiting: bool = a[3] < 0.0
		a[3] += delta
		if waiting:
			var shooter: Unit = a[7]
			if not shooter.alive() or shooter.move not in ["shoot", "throw"] or not (a[6] as Unit).alive():
				node.queue_free()      # he never got it off, or his man is already dead
				arrows.remove_at(i)
				continue
			if a[3] < 0.0:
				continue
			a[1] = shooter.position + Vector3(0, 1.45 * shooter.scale.y, 0)
			# he aims where the man will be, and misses more the further off and faster he is
			var mark: Unit = a[6]
			var gap := shooter.position.distance_to(mark.position)
			a[4] = maxf(0.35, gap / (45.0 if shooter.kind == "ballista" else 26.0))
			var going: Vector3 = (mark.position - mark.was_at) / maxf(delta, 0.001)
			var stray := gap * 0.022 + going.length() * 0.12
			a[2] = mark.position + going.limit_length(6.0) * a[4] + Vector3(shooter.vary(-stray, stray), 1.6 if mark.mounted else 1.0, shooter.vary(-stray, stray))
			node.position = a[1]
			node.visible = true
			loosed.emit(a[1])
		if a[3] >= a[4]:
			_place(a, 1.0)
			_arrive(node, _under(a[6], a[2], a[7]), a[1], a[2], a[5], a[7])
			arrows.remove_at(i)
	for u in men:
		u.was_at = u.position

# draw them where they are between two ticks
func draw(late: float) -> void:
	for a in arrows:
		if a[3] >= 0.0:
			_place(a, minf((a[3] + late) / a[4], 1.0))

func _place(a: Array, t: float) -> void:
	var node: MeshInstance3D = a[0]
	var from: Vector3 = a[1]
	var to: Vector3 = a[2]
	var next := from.lerp(to, t) + Vector3(0, sin(t * PI) * from.distance_to(to) * 0.09, 0)
	if next.distance_to(node.position) > 0.01 and t < 1.0:
		node.look_at_from_position(next, next + (next - node.position).normalized(), Vector3.UP)
	node.position = next

# whoever is standing where it comes down: a crowd is easier to hit than one man,
# and now and then it is your own
func _under(mark: Unit, at: Vector3, from: Unit) -> Unit:
	var best: Unit = null
	var least := 1e9
	var there := grid.near(at, 1.05)
	there.sort()      # the roll decides between two equally near, and who tries to miss a friend
	for i in there:
		var o := men[i]
		if o == from or not o.alive() or o.safe:
			continue
		var d := Vector2(o.position.x - at.x, o.position.z - at.z).length() - (0.45 if o.mounted else 0.0) - (0.1 if o == mark else 0.0)
		if d < 0.5 and d < least and (o.team != from.team or from.due("friend", 0.3)):
			least = d
			best = o
	return best

# straight down the file: one man after another until it is spent
func _bolt(node: MeshInstance3D, from: Vector3, to: Vector3, damage: float, by: Unit) -> void:
	var dir := _flat(to - from)
	var far := Vector2(to.x - from.x, to.z - from.z).length()
	var hit: Array = []
	for o in men:
		if o == by or not o.alive() or o.safe:
			continue
		var x := o.position.x - from.x
		var z := o.position.z - from.z
		var along := x * dir.x + z * dir.z
		# it flies over heads until it is nearly there
		if along > far - 4.0 and along < far + 9.0 and absf(x * dir.z - z * dir.x) < 0.55:
			hit.append([along, o])
	hit.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var left := damage
	for i in mini(hit.size(), 7):
		var v: Unit = hit[i][1]
		v.fx = fx
		care.shot_at[v] = care.game.clock
		var front := v.basis.z.dot(from - v.position) > 0
		var cover: float = v.k.block * 0.6 * tricks.shield(v)
		var roof := _roofed(v)
		if roof:
			cover = 0.65
		if v.shield_node and (front or roof) and v.due("shield", cover):
			note(v.team, v.kind, "blocked", left)
			v.jolt(dir, 0.25, 0.6)
			v.morale -= 0.08 * (1.2 - v.nerve)
			thud.emit(v.position + Vector3(0, 1.2, 0))
			left *= 0.45
			if left < 35.0:
				break
			continue
		if v.kind == "knight" and v.due("plate", 0.15):
			note(v.team, v.kind, "blocked", left)
			turned.emit(v.position + Vector3(0, 1.2, 0), -dir, false)
			left *= 0.5
			if left < 35.0:
				break
			continue
		_wound(v, left, dir, by, "arrow")
		if v.alive():
			v.morale -= 0.1 * (1.2 - v.nerve)
		left *= 0.8
	node.queue_free()
	thud.emit(to)

func _arrive(node: MeshInstance3D, v: Unit, from: Vector3, to: Vector3, damage: float, by: Unit) -> void:
	match by.kind:
		"firepot":
			node.queue_free()
			if v and v.alive():
				v.fx = fx
				_wound(v, damage, to - from, by, "fire")
			tricks.burn(to, by)
			return
		"netman":
			node.queue_free()
			if v:
				v.fx = fx
				tricks.tangle(v)
			return
	if v:
		care.shot_at[v] = care.game.clock
		care.shot_from[v] = Vector3(from.x, 0, from.z)
	var is_bolt := by.kind == "ballista"
	var wall = Works.cover(from, v.position if v else to)
	var blocked_by_ground := false
	if wall != null and by.due("works", Works.KINDS[wall.type].cover):
		# a roofed engine sheds arrows, and a bolt only splinters it
		var bite := (1.2 if is_bolt else 0.1) if wall.type not in ["ram", "belfry"] else (0.25 if is_bolt else 0.0)
		if Works.strike(wall, damage * bite):
			tricks.game._down(wall)
		v = null      # into the works
		blocked_by_ground = true
	if not blocked_by_ground and (v or is_bolt) and Land.woods and by.due("tree", World.wood(to.x, to.z) * 0.6):
		v = null      # into a tree
		blocked_by_ground = true
	if is_bolt:
		if blocked_by_ground:
			node.position.y = World.ground(node.position.x, node.position.z) + 0.2
			node.rotation.x = -1.0  # stuck in the ground
			get_tree().create_timer(8.0).timeout.connect(node.queue_free)
		else:
			_bolt(node, from, to, damage, by)
		return
	if v == null:
		node.position.y = World.ground(node.position.x, node.position.z) + 0.2
		node.rotation.x = -1.0  # stuck in the ground
		get_tree().create_timer(8.0).timeout.connect(node.queue_free)
		return
	v.fx = fx
	var front := v.basis.z.dot(from - v.position) > 0
	if front and v.ducks() and v.shield_node == null:
		# down behind a friend, whose shield is in the way
		var friend: Unit = care.screen(v)
		if friend and friend.ducks():
			v = friend
			v.fx = fx
			front = v.basis.z.dot(from - v.position) > 0
	var cover: float = v.k.block * (0.6 if by.k.has("pierce") else 1.0) * tricks.shield(v)
	if v.ducks():
		# he is behind it, not beside it: up to half of what got past does not, while his arm lasts
		cover += (1.0 - cover) * (0.25 if by.k.has("pierce") else 0.5) * v.stamina * tricks.shield(v)
	var roof := _roofed(v)
	if roof:
		cover = 0.65 if by.k.has("pierce") else 0.95      # from any side
	if v.shield_node and (front or roof) and v.due("shield", cover):
		note(v.team, v.kind, "blocked", damage)
		v.jolt(_flat(to - from), 0.04, 0.3)
		if v.ducks():
			v.stamina = maxf(0.0, v.stamina - 0.05)
		thud.emit(node.position)
		Missiles.lodge(node, v.shield_node)
		if by.kind == "heavy_spear":
			tricks.stick(v, node)
		return
	if v.kind == "knight" and v.due("plate", 0.15 if by.k.has("pierce") else 0.6):
		note(v.team, v.kind, "blocked", damage)
		turned.emit(node.position, _flat(from - to), false)
		node.queue_free()
		return
	# and it stays in him
	node.position -= node.basis.z * -0.1
	if v.torso.get_child_count() < 7:
		node.reparent(v.torso)
	else:
		node.queue_free()
	thud.emit(v.position + Vector3(0, 1.2, 0))
	shot.emit(by, v, from)
	_wound(v, damage, to - from, by, "arrow")
