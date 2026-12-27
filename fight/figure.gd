class_name Figure
extends Node3D
# How a man (and his horse) is put together: the joints he bends at, and what he wears. No behaviour here.
#
# The joints are plain nodes, moved by tricks.gd and unit.gd. What is seen of him is one mesh of all he has on (men.gd),
# bent after the joints by sinew.gd, and steed.gd does the same for his horse.

const TEAM := [Color(0.66, 0.13, 0.17), Color(0.13, 0.27, 0.66)]

var rig: Node3D          # carries the body; moved once a frame, not with every step of the battle
var body: Node3D
var torso: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arm_r: Node3D
var arm_l: Node3D
var elbow_r: Node3D
var elbow_l: Node3D
var hocks: Array[Node3D] = []      # horse's knees, one per hoof
var weapon: Node3D
var shield_node: Node3D
var mounted := false
var lot := 0.0             # evenly spread through the men of his kind: what matters in the fight goes by this, not by dice
var hooves: Array[Node3D] = []
var seat := 0.94
var gear: Gear                     # whatever he has that moves besides himself
var armed := true                  # something in his right hand
var tip := 0.0                     # how far it reaches beyond the hand
var look := 0                      # which of his kind's outfits
var wears := []                    # the pieces of it
var tack := []                     # and what his horse has on
var steed: Steed                   # the horse under him
var flesh: Sinew                   # what is seen of him, bent by the joints; nothing when there is no screen
var stand_in: Crowd.Stand          # and what is seen of him from far off (crowd.gd)

static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n

# ---------------------------------------------------------------- putting him together
func dress(team_id: int, what: String, calling := "") -> void:
	rig = joint(self, Vector3.ZERO)
	rig.top_level = true
	if calling in LooksMen.KINDS:
		LooksMen.dress(self, team_id, calling)
		return
	if calling == "ballista":
		LooksEngine.dress(self, team_id)
		return
	var role := calling if calling in ["crossbow", "javelin", "axe", "lancer", "levy", "standard"] else what
	mounted = what == "horse"
	seat = 1.62 if mounted else 0.94
	# The battle throws the same dice after this: every one here must still be thrown, in this order, used or not.
	for i in 3:
		randi()
	body = joint(rig, Vector3.ZERO)
	_joints(Vector3(0, seat, -0.05 if mounted else 0.0))
	if mounted:
		_mount(team_id, role == "lancer")
	for i in 2:
		randi()
	if role == "levy":
		randi()
	elif role not in ["javelin", "axe", "lancer", "standard"]:
		if what in ["sword", "shield", "horse"]:
			randi()
		elif what == "knight":
			randf()
	randi()
	armed = what != "archer"
	var shape := ""
	if what == "shield":
		shape = "tower"
	elif what in ["knight", "horse"] or role in ["lancer", "standard"]:
		shape = "heater"
	elif role == "javelin":
		shape = "buckler"
	elif role == "sword" and lot < 0.7:
		shape = "round" if randf() < 0.6 else "heater"
	if shape:
		randi()
		_carry_shield(shape)
	var tall := randf_range(0.96, 1.05) * (1.08 if what == "knight" or role == "lancer" else (1.04 if role == "axe" else (0.96 if role == "levy" else 1.0)))
	scale = Vector3(tall * 1.14, tall * 1.02, tall * 1.14)
	if mounted:
		scale = Vector3.ONE * tall * 1.1
	_clothe(role, shape, team_id)

# the battle still measures a man as broad as he used to be drawn; to the eye he is narrower
const SLIM := Vector3(1.03 / 1.14, 1.0, 1.03 / 1.14)

## put what is drawn of him where he stands
func stand() -> void:
	rig.transform = transform if mounted else transform.scaled_local(SLIM)
	rig.position.y += Terrain.overhang(position.x, position.z)

# the joints a man bends at, where the body his clothes were cut for has them. at: his seat
func _joints(at: Vector3) -> void:
	for i in 2:
		var side := i * 2 - 1
		var hip := joint(body, at + Vector3(Sinew.HIP.x * side, 0, 0))
		legs.append(hip)
		knees.append(joint(hip, Sinew.KNEE))
	torso = joint(body, at)
	head = joint(torso, Sinew.SKULL)
	arm_r = joint(torso, Sinew.SHOULDER * Vector3(-1, 1, 1))
	arm_l = joint(torso, Sinew.SHOULDER)
	elbow_r = joint(arm_r, Sinew.ELBOW)
	elbow_l = joint(arm_l, Sinew.ELBOW)
	weapon = joint(elbow_r, Vector3(0, -Sinew.GRIP, 0))

func _carry_shield(shape: String) -> void:
	shield_node = joint(elbow_l, Vector3(0.0, -0.15 if shape != "buckler" else -0.33, 0.085))
	shield_node.rotation = Vector3(0.65, 0.12 if shape == "tower" else 0.3, 0)

# one mesh for all he wears and carries, and colours of his own
func _clothe(role: String, shape: String, team_id: int) -> void:
	look = int(lot * Wardrobe.LOOKS)
	if not Men.on:
		return
	Men.ready()
	wears = Wardrobe.pieces(role, look, shape)
	for p: String in wears:
		if p.begins_with("w_"):
			tip = Men.reach(p)
	var r := RandomNumberGenerator.new()
	r.seed = hash([team_id, role, lot])
	var mine := Wardrobe.colors(role, look, team_id, r)
	flesh = Sinew.new(self, Men.mesh(wears, Quality.men()), Men.row(mine[0], mine[1]))

## in the same clothes, cut finer or plainer (quality.gd)
func refit() -> void:
	if flesh:
		flesh.node.mesh = Men.mesh(wears, Quality.men())
	if steed:
		steed.node.mesh = Men.mesh(tack, Quality.men())

## he is leaving, and his colours are free for somebody else
func strip() -> void:
	if flesh:
		flesh.strip()
	if steed:
		steed.strip()

# ---------------------------------------------------------------- the horse
func _mount(team: int, heavy := false) -> void:
	var coat := randi() % Wardrobe.COATS.size()
	var trim := 0 if heavy else randi() % 5
	var socks := randi() % 2
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var fore: bool = end > 0
			var bend := Vector3(0, -0.53, 0.01) if fore else Vector3(0, -0.52, -0.12)
			var hip := joint(body, Vector3(0.18 * side, 1.08, 0.5 * end))
			hocks.append(joint(hip, bend))
			hooves.append(hip)
	if not Men.on:
		return
	Men.ready()
	var r := RandomNumberGenerator.new()
	r.seed = hash([team, "horse", lot])
	var mine := Wardrobe.horse(coat, trim, socks, team, heavy, r)
	tack = mine[0]
	steed = Steed.new(self, Men.mesh(tack, Quality.men()), Men.row(mine[1], mine[2]))
