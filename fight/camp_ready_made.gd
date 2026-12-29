class_name CampReadyMade extends RefCounted
# Whole armies at one press, scaled to the purse.

const SHOOTERS := ["archer", "crossbow", "javelin", "firepot", "ballista"]

var camp: Camp

func _init(of: Camp) -> void:
	camp = of

func _apply_preset(preset_id: String) -> void:
	if camp.offer.is_empty():
		return
	camp._snap()
	camp.units = []
	camp.works = []
	camp.rules = []
	var avail_works := camp._fixed() and camp._budget() > 0
	if camp._fixed():
		_preset_fixed(preset_id)
	else:
		_preset_credits(preset_id)
	if avail_works or (not camp._fixed() and camp.offer.has("works_limits") and preset_id == "arrows"):
		_add_preset_stakes()
	camp._sel_units.clear()
	camp._sel_work = -1
	camp._show()
	var label := preset_id.replace("_", " ").capitalize()
	for p: Array in Camp.PRESETS:
		if p[0] == preset_id:
			label = p[1]
	camp._say("Ready-made '%s' placed (%d men). Drag anything to tweak it, or Ctrl+Z to undo." % [label, camp._have()])

func _place_bulk(kind: String, total: int, x_center: float, z_row: float, gap: float, opening_idx: int, form_name := "") -> void:
	var rem := mini(total, camp._room(kind))
	if rem <= 0:
		return
	var chunk_max := 24 if kind not in Camp.RIDERS else 12
	var chunks: Array[int] = []
	while rem > 0 and camp.units.size() + chunks.size() < Camp.ENTRIES:
		var c := mini(chunk_max, rem)
		chunks.append(c)
		rem -= c
	var step := 0.0
	var widths: Array[float] = []
	for c in chunks:
		var w := maxf(2.0, (c - 1) * gap + 1.6)
		widths.append(w)
		step += w
	step += 1.6 * maxi(0, chunks.size() - 1)
	var cur_x := x_center - step / 2.0
	for i in chunks.size():
		var c := chunks[i]
		var w := widths[i]
		var ux := snappedf(clampf(cur_x + w / 2.0, -World.half + 1.5, World.half - 1.5), 0.5)
		var uz := snappedf(clampf(z_row, 4.0, 27.0), 0.5)
		var g := camp._new_group_name(kind)
		camp.units.append({"type": kind, "group": g, "count": c, "gap": gap, "x": ux, "z": uz})
		camp._set_opening(g, opening_idx)
		if form_name:
			camp._set_form(g, form_name)
		cur_x += w + 1.6

func _preset_credits(preset_id: String) -> void:
	var scale := maxf(1.0, float(camp._budget()) / 1000.0)
	match preset_id:
		"shield_wall":
			_place_bulk("standard", 1, 0.0, 9.5, 1.3, 1)
			_place_bulk("drummer", 1, -4.0, 10.5, 1.3, 1)
			_place_bulk("shield", roundi(14 * scale), 0.0, 7.0, 1.05, 0, "wall")
			_place_bulk("pike", roundi(10 * scale), 0.0, 9.0, 1.1, 0, "wall")
			_place_bulk("archer", roundi(14 * scale), 0.0, 15.0, 1.5, 4)
			_place_bulk("horse", roundi(6 * scale), 18.0, 11.0, 1.9, 6)
			_place_bulk("sword", roundi(6 * scale), -14.0, 8.5, 1.25, 0)
		"hammer":
			_place_bulk("standard", 1, 0.0, 10.0, 1.3, 1)
			_place_bulk("shield", roundi(12 * scale), 0.0, 7.0, 1.05, 1, "wall")
			_place_bulk("halberd", roundi(8 * scale), 0.0, 9.2, 1.2, 0)
			_place_bulk("archer", roundi(8 * scale), 0.0, 15.0, 1.5, 4)
			_place_bulk("horse", roundi(6 * scale), -18.0, 11.0, 1.9, 6)
			_place_bulk("horse", roundi(6 * scale), 18.0, 11.0, 1.9, 7)
			_place_bulk("knight", roundi(2 * scale), 0.0, 11.5, 2.0, 2)
		"arrows":
			_place_bulk("standard", 1, 0.0, 12.5, 1.3, 1)
			_place_bulk("crossbow", roundi(12 * scale), 0.0, 14.0, 1.45, 4)
			_place_bulk("archer", roundi(18 * scale), 0.0, 17.0, 1.55, 4)
			_place_bulk("pike", roundi(12 * scale), 0.0, 9.0, 1.05, 1, "wall")
			_place_bulk("shield", roundi(10 * scale), -14.0, 9.5, 1.1, 1, "wall")
			_place_bulk("shield", roundi(10 * scale), 14.0, 9.5, 1.1, 1, "wall")
		"charge":
			_place_bulk("standard", 1, 0.0, 12.0, 1.3, 2)
			_place_bulk("drummer", 1, 3.0, 12.5, 1.3, 2)
			_place_bulk("lancer", roundi(4 * scale), -13.0, 9.5, 2.0, 3, "wedge")
			_place_bulk("knight", roundi(4 * scale), 0.0, 8.0, 2.0, 3, "wedge")
			_place_bulk("lancer", roundi(4 * scale), 13.0, 9.5, 2.0, 3, "wedge")
			_place_bulk("axe", roundi(10 * scale), 0.0, 11.5, 1.25, 3)
			_place_bulk("sword", roundi(12 * scale), 0.0, 14.0, 1.25, 2)

func _preset_fixed(preset_id: String) -> void:
	var front_z := 7.0
	var mid_z := 10.0
	var back_z := 15.0
	var flank_sign := 1.0
	for kind: String in camp.offer.men:
		var n := int(camp.offer.men[kind])
		if n <= 0:
			continue
		if kind in SHOOTERS:
			_place_bulk(kind, n, 0.0, 11.5 if preset_id == "arrows" else back_z, 1.5, 4)
		elif kind in Camp.RIDERS:
			var side_x := (16.0 if preset_id != "charge" else 8.0) * flank_sign
			flank_sign *= -1.0
			_place_bulk(kind, n, side_x, 8.0 if preset_id == "charge" else mid_z, 1.9, 3 if preset_id == "charge" else (6 if side_x < 0 else 7), "wedge" if preset_id == "charge" else "")
		elif kind in Camp.OFFICERS:
			_place_bulk(kind, n, 0.0, front_z + 2.0, 1.3, 1)
		else:
			_place_bulk(kind, n, 0.0, front_z if preset_id != "arrows" else 9.0, 1.05 if preset_id == "shield_wall" else 1.25, 3 if preset_id == "charge" else (1 if preset_id == "arrows" else 0), "wall" if preset_id == "shield_wall" and kind in ["shield", "pike", "spearman", "heavy_spear"] else "")

func _add_preset_stakes() -> void:
	if not camp.offer.has("works_limits") or not camp.offer.works_price_per_metre.has("stakes"):
		return
	var lim: Dictionary = camp.offer.works_limits
	var long := clampf(8.0, float(lim.bounds.length[0]), float(lim.bounds.length[1]))
	for x in [-9.0, 9.0]:
		var w := {"type": "stakes", "x": x, "z": 5.0, "length": long, "turn": 0.0}
		if camp.works.size() < int(lim.pieces) and camp._cost(w) <= camp._build_left():
			camp.works.append(w)
