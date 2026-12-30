class_name Wardrobe
extends RefCounted
# Who wears what. Each kind of soldier has eight looks, so a rank is not a row of clones and the graphics card still
# has few meshes to hold; colours, dirt and wear are each man's own. Looks only: it never touches the shared dice.

const LOOKS := 8

# dyes that will stand rain and sun. Nothing here comes near the armies' red and blue
const DYE := [Color(0.455, 0.105, 0.082), Color(0.125, 0.205, 0.365)]         # each army's cloth: madder and woad
const GLOW := [0.75, 0.98]                                                   # how much brighter it is from far off, where a wide view has to tell the sides apart
const DEVICE := [Color(0.64, 0.585, 0.46), Color(0.52, 0.40, 0.19)]            # and its second colour
const BADGE := [3, 4]                                                        # the charge its men wear: a cross, a bend
const WOOL := [Color(0.27, 0.185, 0.115), Color(0.34, 0.315, 0.275), Color(0.40, 0.31, 0.16), Color(0.235, 0.245, 0.15), Color(0.33, 0.19, 0.115), Color(0.18, 0.17, 0.16), Color(0.47, 0.42, 0.33)]
# the looks, out of six, that have no coat in the army's colour on top: what is under is dyed, so nobody's side is in doubt.
# The levy and the javelins came as they were, with a band or a sash
const UNDER := {"knight": [4, 5], "halberd": [0, 3], "pike": [1, 2, 4, 5], "shield": [2, 5], "sword": [1, 3, 5], "archer": [1, 3, 5], "crossbow": [3], "horse": [2], "spearman": [0, 2, 3, 5], "crew": [0, 1, 2, 3, 4, 5]}
const LINEN := [Color(0.50, 0.44, 0.34), Color(0.43, 0.38, 0.29), Color(0.36, 0.32, 0.25), Color(0.46, 0.38, 0.25)]
const CLAY := [Color(0.36, 0.175, 0.095), Color(0.30, 0.165, 0.105), Color(0.26, 0.20, 0.145)]
const HIDE := [Color(0.20, 0.12, 0.07), Color(0.26, 0.16, 0.09), Color(0.14, 0.09, 0.06), Color(0.30, 0.20, 0.12)]
const HAIR := [Color(0.12, 0.08, 0.05), Color(0.25, 0.155, 0.08), Color(0.42, 0.31, 0.16), Color(0.115, 0.095, 0.08), Color(0.29, 0.145, 0.075), Color(0.18, 0.12, 0.08)]
const GREY := Color(0.40, 0.385, 0.36)

const FACES := ["head_lean", "head_broad", "head_old", "head_young"]
const SKIN := [0, 1, 2, 1]

# what is on his head, by look
const HATS := {
	"knight": ["greathelm", "bascinet_visor", "greathelm", "bascinet", "sallet", "bascinet_visor", "greathelm", "bascinet"],
	"lancer": ["greathelm", "greathelm", "bascinet_visor", "greathelm", "greathelm", "bascinet_visor", "greathelm", "greathelm"],
	"halberd": ["sallet", "kettle", "bascinet", "sallet", "kettle", "nasal", "bascinet", "sallet"],
	"pike": ["kettle", "kettle", "sallet", "nasal", "kettle", "coif", "linencap", "kettle"],
	"shield": ["nasal", "nasal", "kettle", "bascinet", "nasal", "coif", "kettle", "sallet"],
	"sword": ["nasal", "coif", "kettle", "hood", "nasal", "bascinet", "linencap", "hair_messy"],
	"archer": ["hood", "feltcap", "hood", "linencap", "hood", "kettle", "hair_messy", "feltcap"],
	"horse": ["nasal", "bascinet", "nasal", "sallet", "coif", "bascinet", "nasal", "kettle"],
	"crossbow": ["kettle", "kettle", "kettle", "sallet", "kettle", "kettle", "kettle", "kettle"],
	"javelin": ["hair_messy", "headband", "hair_short", "feltcap", "headband", "hair_bob", "headband", "hood"],
	"axe": ["hair_long", "hair_messy", "hair_bob", "hair_long", "hair_messy", "hair_long", "hair_bob", "hair_long"],
	"levy": ["straw", "straw", "hair_messy", "straw", "linencap", "straw", "hair_bob", "hood"],
	"standard": ["bascinet", "sallet", "nasal", "bascinet", "sallet", "bascinet", "nasal", "sallet"],
	"heavy_spear": ["nasal", "nasal", "nasal", "kettle", "nasal", "nasal", "kettle", "nasal"],
	"sergeant": ["bascinet", "kettle", "bascinet", "kettle", "bascinet", "kettle", "bascinet", "kettle"],
	"spearman": ["kettle", "kettle", "nasal", "kettle", "kettle", "nasal", "kettle", "kettle"],
	"netman": ["feltcap", "hair_messy", "feltcap", "headband", "feltcap", "hair_bob", "feltcap", "headband"],
	"drummer": ["feltcap", "feltcap", "feltcap", "feltcap", "feltcap", "feltcap", "feltcap", "feltcap"],
	"berserker": ["bear", "bear", "bear", "bear", "bear", "bear", "bear", "bear"],
	"firepot": ["hood", "hood", "hood", "hood", "hood", "hood", "hood", "hood"],
	"surgeon": ["linencap", "linencap", "linencap", "linencap", "linencap", "linencap", "linencap", "linencap"],
	"carpenter": ["feltcap", "feltcap", "straw", "feltcap", "feltcap", "straw", "feltcap", "feltcap"],
	"crew": ["kettle", "linencap", "kettle", "hood", "kettle", "linencap", "kettle", "hood"],
}
const STEEL_HATS := ["greathelm", "bascinet_visor", "bascinet", "sallet", "kettle", "nasal"]
const CLOSED := ["greathelm", "bascinet_visor", "bascinet", "hood", "coif", "bear"]      # no hair shows under these

const ARMS := {
	"knight": ["w_longsword", "w_mace", "w_longsword", "w_longsword", "w_mace", "w_longsword", "w_longsword", "w_longsword"],
	"shield": ["w_sword", "w_sword_brass", "w_sword", "w_axe", "w_sword", "w_mace", "w_sword_brass", "w_sword"],
	"sword": ["w_sword", "w_sword_brass", "w_axe", "w_sword", "w_sword", "w_mace", "w_sword_brass", "w_sword"],
	"horse": ["w_riding_sword", "w_riding_sword", "w_axe", "w_riding_sword", "w_mace", "w_riding_sword", "w_riding_sword", "w_riding_sword"],
	"standard": ["w_sword", "w_sword_brass", "w_sword", "w_sword_brass", "w_sword", "w_sword_brass", "w_sword", "w_sword_brass"],
	"levy": ["w_pitchfork", "w_flail", "w_cleaver", "w_hayfork", "w_pitchfork", "w_cleaver", "w_flail", "w_hayfork"],
	"pike": ["w_pike"], "halberd": ["w_halberd"], "javelin": ["w_javelin"], "axe": ["w_dane_axe"], "lancer": ["w_lance"],
	"heavy_spear": ["w_spear"], "sergeant": ["w_mace"], "spearman": ["w_spear"], "netman": ["w_eelspear"], "drummer": ["w_drumstick"],
	"berserker": ["w_great_axe"], "firepot": ["w_firepot"], "surgeon": ["w_knife"], "carpenter": ["w_hammer"],
}
const BOARDS := {"tower": "s_kite", "heater": "s_heater", "round": "s_round", "great_round": "s_great_round", "buckler": "s_buckler", "pavise": "s_pavise"}

## everything the man wears and carries. shape: his shield, or nothing
static func pieces(kind: String, look: int, shape: String) -> Array:
	var way := look % 6
	var hat: String = HATS[kind][look]
	var face := _face(kind, look)
	var p := [FACES[face], "hands"]
	match kind:
		"knight", "lancer":
			p.erase("hands")
			p += ["gauntlets", "hose", "plate_legs", "arm_plates", "pauldrons"]
			if way < 4 or kind == "lancer":
				p += ["under_surcoat", "surcoat", "belt_surcoat", "scabbard"]
				if way == 2:
					p.append("cloak")
			else:
				p += ["under_mail", "mailshirt", "cuirass", "sash", "scabbard"]
			if look % 3 == 0 or kind == "lancer":
				p.append("plume")
		"halberd":
			p += [["hose", "greaves", "shoes"], ["hose", "boots"]][look % 2]
			match way:
				0: p += ["under_mail", "mailshirt", "cuirass", "arm_plates", "sash"]
				1, 5: p += ["under_tabard", "tabard", "belt_tabard", "pauldrons"]
				2: p += ["gambeson", "brigandine", "arm_plates", "pauldrons", "belt_gambeson"]
				3: p += ["gambeson", "cuirass", "sash", "arm_plates"]
				4: p += ["gambeson", "brigandine", "belt_gambeson"]
			p.erase("hands")
			p += ["gloves", "dagger"]
		"pike":
			p += _hose(look)
			match way:
				0, 3: p += ["under_tabard", "tabard", "belt_tabard"]
				1: p += ["under_mail", "mailshirt", "belt", "sash"]
				2: p += ["gambeson", "jack", "belt_gambeson", "armband", "sash"]
				4: p += ["gambeson", "cuirass", "sash"]
				5: p += ["gambeson", "belt_gambeson"]
			p += ["pouch", "dagger"]
		"shield", "heavy_spear":
			p += _hose(look)
			match way:
				0, 4: p += ["under_surcoat", "surcoat", "belt_surcoat"]
				1, 3: p += ["under_tabard", "tabard", "belt_tabard"]
				2: p += ["under_mail", "mailshirt", "belt", "sash"]
				5: p += ["gambeson", "belt_gambeson"] if kind == "shield" else ["under_surcoat", "surcoat", "belt_surcoat"]
			p.append("scabbard")
		"sword":
			p += _hose(look)
			match way:
				0: p += ["under_tabard", "tabard", "belt_tabard"]
				1: p += ["under_mail", "mailshirt", "belt", "sash"]
				2: p += ["under_tabard", "tabard", "belt_tabard", "cloak"]
				3: p += ["gambeson", "jack", "belt_gambeson", "sash"]
				4: p += ["gambeson", "brigandine", "belt_gambeson"]
				5: p += ["gambeson", "belt_gambeson"]
			p += ["scabbard", "pouch_r"]
		"archer":
			p += _hose(look)
			match way:
				0, 4: p += ["tunic", "belt_tunic", "sash"]
				1: p += ["gambeson", "belt_gambeson", "sash"]
				2: p += ["under_tabard", "tabard", "belt_tabard"]
				3: p += ["gambeson", "belt_gambeson"]
				5: p += ["gambeson", "jack", "belt_gambeson", "sash"]
			p += ["quiver", "bracer", "h_bow"]
		"crossbow":
			p += _hose(look)
			match way:
				0, 2, 5: p += ["under_tabard", "tabard", "belt_tabard"]
				1, 4: p += ["gambeson", "brigandine", "belt_gambeson"]
				3: p += ["gambeson", "belt_gambeson"]
			p += ["bolts", "h_crossbow"]
			if way < 4:
				p.append("back_pavise")
		"horse":
			p += [["mail_legs", "shoes"], ["hose", "boots"]][look % 2]
			match way:
				0, 1, 4: p += ["under_surcoat", "surcoat", "belt_surcoat"]
				2: p += ["under_mail", "mailshirt", "belt", "sash", "cloak"]
				3: p += ["under_tabard", "tabard", "belt_tabard"]
				5: p += ["gambeson", "brigandine", "belt_gambeson"]
			p.erase("hands")
			p += ["gloves", "scabbard"]
		"standard":
			p += ["hose", "greaves", "shoes", "under_surcoat", "surcoat", "belt_surcoat", "pauldrons", "scabbard", "banner"]
			p.erase("hands")
			p.append("gloves")
		"sergeant":
			p.erase("hands")
			p += ["hose", "plate_legs", "under_surcoat", "surcoat", "belt_surcoat", "pauldrons", "gauntlets", "cloak", "plume"]
		"javelin":
			p += ["shins", "shoes", "tunic", "belt_tunic", "sash", "javelins"]
		"levy":
			p += [["hose", "shoes"], ["hose", "wraps", "shoes"], ["shins", "shoes"]][look % 3]
			p += ["tunic", "rope_belt", "armband"]
			if look % 4 == 1:
				p.append("apron_linen")
				p[p.find("rope_belt")] = "belt_linen"
		"axe":
			p += ["hose", "wraps", "shoes", "tunic", "fur", "belt_tunic", "sash"]
			if look % 2 == 0:
				p.append("baldric")
		"spearman":
			p += _hose(look)
			p += [["gambeson", "belt_gambeson", "sash"], ["under_tabard", "tabard", "belt_tabard"], ["gambeson", "jack", "belt_gambeson", "sash"]][look % 3]
			p.append("dagger")
		"netman":
			p += ["shins", "shoes", "tunic", "belt_tunic", "sash", "rope_coil"]
		"drummer":
			p += ["hose", "boots", "tunic", "belt_tunic", "fur", "drum"]
		"berserker":
			p += ["hose", "wraps", "shoes", "torso", "kilt", "belt_kilt", "sash"]
		"firepot":
			p += ["hose", "boots", "tunic", "apron", "belt_apron", "pots", "armband"]
		"surgeon":
			p += ["hose", "shoes", "tunic", "apron_linen", "belt_linen", "satchel", "armband"]
		"carpenter":
			p += ["hose", "boots", "tunic", "apron", "belt_apron", "saw", "boards"]
		"crew":
			p += _hose(look)
			p += ["gambeson", "jack", "belt_gambeson", "sash"]
	# ---- the head
	if hat in ["nasal", "kettle", "sallet"]:
		# steel sits on mail or on wool, not on hair
		p.append("coif" if ("mailshirt" in p or "surcoat" in p or "pauldrons" in p or look % 2 == 0) and kind not in ["crossbow", "spearman", "crew"] else "hood")
	elif hat == "greathelm":
		p.append("coif")
	elif hat not in CLOSED and not hat.begins_with("hair"):
		p.append("hair_under")
	p.append(hat)
	if hat != "greathelm" and hat != "bascinet_visor":
		var chin := _beard(kind, look)
		# beard_short reads as a floating black chinstrap without a helmet framing the jaw
		if chin and not (chin == "beard_long" and ("coif" in p or "bascinet" in p)) and not (chin == "beard_short" and hat not in STEEL_HATS):
			p.append(chin)
	p.append("bandage")
	if ARMS.has(kind):
		p.append(ARMS[kind][look % (ARMS[kind] as Array).size()])
	if shape:
		p.append(BOARDS[shape])
	var known := []
	for one: String in p:
		if Men.has(one) and one not in known:
			known.append(one)
	return known

static func _hose(look: int) -> Array:
	return [["hose", "shoes"], ["hose", "boots"], ["hose", "wraps", "shoes"], ["hose", "boots"]][look % 4]

static func _face(kind: String, look: int) -> int:
	if kind in ["levy", "drummer", "archer"] and look % 3 == 0:
		return 3
	return (look * 3 + hash(kind) % 4) % 4

static func _beard(kind: String, look: int) -> String:
	if _face(kind, look) == 3:
		return ""
	if kind in ["axe", "berserker"]:
		return ["beard_long", "beard_full"][look % 2]
	return ["beard_short", "beard_full", "", "moustache", "beard_short", "", "beard_full", "beard_short"][(look + hash(kind) / 5) % 8]

# cloth in the army's colour, as sun and rain have left it. What its alpha lacks is how much it glows up far off
static func _livery(team: int, worn: Callable, much: float) -> Color:
	var c: Color = worn.call(DYE[team], much)
	c.a = 1.0 - GLOW[team]
	return c

## his own colours and marks. r is his own dice
static func colors(kind: String, look: int, team: int, r: RandomNumberGenerator) -> Array:
	var way := look % 6
	var face := _face(kind, look)
	var worn := func(c: Color, much := 0.16) -> Color:
		return c.lerp(Color(0.30, 0.25, 0.20), r.randf_range(0.0, much)).darkened(r.randf_range(0.0, much)).lightened(r.randf_range(0.0, 0.05))
	var dyed := _livery(team, worn, 0.20)
	var wool: Color = worn.call(WOOL[r.randi() % WOOL.size()])
	var linen: Color = worn.call(LINEN[r.randi() % LINEN.size()])
	var hide: Color = worn.call(HIDE[r.randi() % HIDE.size()])
	var hair: Color = worn.call(HAIR[r.randi() % HAIR.size()], 0.1)
	if face == 2 and r.randf() < 0.75:
		hair = hair.lerp(GREY, r.randf_range(0.5, 1.0))
	var steel := Color(0.53, 0.52, 0.505).darkened(r.randf_range(0.0, 0.22))
	var c := {
		"skin": Color(0.95, 0.88, 0.83).darkened(r.randf_range(0.0, 0.22)), "hair": hair, "coat": wool, "team": dyed, "hose": worn.call(WOOL[r.randi() % WOOL.size()]).darkened(0.18), "leather": hide,
		"linen": linen, "trim": Color(0.47, 0.35, 0.165), "steel": steel, "hood": worn.call(WOOL[r.randi() % WOOL.size()]), "shoe": hide.darkened(0.3), "wood": worn.call(Color(0.33, 0.225, 0.13)),
		"arms": dyed, "blade": steel.lightened(0.12), "straw": worn.call(Color(0.55, 0.43, 0.22)), "charge": worn.call(DEVICE[team], 0.12)}
	var notes := {"skin": SKIN[face], "stubble": r.randf_range(0.1, 0.75), "chance": r.randf(), "arms": BADGE[team], "dirt": r.randf_range(0.25, 0.75), "wear": r.randf_range(0.2, 0.8), "size": 0.45}
	if way in UNDER.get(kind, []):
		c.linen = dyed
	match kind:
		"knight", "lancer", "sergeant":
			c.steel = Color(0.56, 0.555, 0.55).darkened(r.randf_range(0.0, 0.12))
			c.hose = Color(0.15, 0.13, 0.12)
			notes.dirt *= 0.7
			notes.wear *= 0.6
		"pike", "shield", "sword", "archer", "crossbow", "spearman", "crew":
			if r.randf() < 0.55:
				c.hood = _livery(team, worn, 0.25)
			if kind == "archer":
				c.coat = dyed
		"axe", "berserker":
			c.coat = dyed
			c.hood = Color(0.23, 0.155, 0.095).darkened(r.randf_range(0.0, 0.4))
		"drummer", "carpenter":
			c.coat = dyed
		"surgeon":
			c.coat = dyed
			c.linen = Color(0.58, 0.54, 0.46)
			notes.blood = 0.35
		"firepot":
			c.straw = worn.call(CLAY[r.randi() % CLAY.size()], 0.2)       # his pots
			c.leather = Color(0.13, 0.085, 0.055)
			c.hood = dyed
			c.coat = dyed
	return [c, notes]

# ---------------------------------------------------------------- horses
const COATS := [Color(0.335, 0.215, 0.140), Color(0.115, 0.095, 0.085), Color(0.410, 0.268, 0.170), Color(0.54, 0.53, 0.51), Color(0.250, 0.160, 0.105)]
const MANES := [Color(0.105, 0.085, 0.075), Color(0.10, 0.09, 0.085), Color(0.60, 0.465, 0.30), Color(0.55, 0.53, 0.50), Color(0.095, 0.075, 0.065)]
const BLACK := [1.0, 0.6, 0.12, 0.50, 1.0]        # how dark his legs and nose go
const BLAZED := [3, 0, 5, 0, 3]                   # how broad the white on his face is

## what a horse wears, his colours and his marks. trim: 0 and 1 a full cloth, 2 and 3 a wide one under the saddle, 4 a
## narrow one; heavy: barded
static func horse(coat: int, trim: int, socks: int, team: int, heavy: bool, r: RandomNumberGenerator) -> Array:
	var known := ["horse_under" if heavy or trim < 2 else "horse", "horse_tail", "horse_feather", "horse_saddle", "horse_bridle"]
	if heavy or trim < 2:
		known.append("horse_trapper")
	else:
		known += ["horse_mane", "horse_breast"]
		known += ["horse_wide"] if trim < 4 else ["horse_narrow", "horse_rear"]
	known += ["horse_chanfron"] if heavy or trim == 0 else ["horse_forelock"]
	if heavy:
		known.append("horse_barding")
	var worn := func(c: Color, much := 0.16) -> Color:
		return c.lerp(Color(0.30, 0.25, 0.20), r.randf_range(0.0, much)).darkened(r.randf_range(0.0, much))
	var dyed := _livery(team, worn, 0.20)
	var hide: Color = worn.call(HIDE[r.randi() % HIDE.size()])
	var steel := Color(0.54, 0.535, 0.52).darkened(r.randf_range(0.0, 0.18))
	var fur: Color = COATS[coat]
	fur = fur.darkened(r.randf_range(0.0, 0.25)) if r.randf() < 0.6 else fur.lightened(r.randf_range(0.0, 0.05))
	var c := {"coat": fur, "hair": worn.call(MANES[coat], 0.08), "team": dyed, "leather": hide, "linen": worn.call(LINEN[r.randi() % LINEN.size()]), "trim": Color(0.47, 0.35, 0.165), "steel": steel,
		"wood": worn.call(Color(0.33, 0.225, 0.13)), "arms": dyed, "blade": steel.lightened(0.12), "charge": worn.call(DEVICE[team], 0.12)}
	var marks: int = (BLAZED[coat] + r.randi_range(-1, 2) if BLAZED[coat] > 0 else 0) << 4
	if socks == 1:
		marks |= 1 | (r.randi() & 14)
	var notes := {"skin": marks * 8.0 / 255.0, "stubble": BLACK[coat], "chance": r.randf(), "arms": BADGE[team], "dirt": r.randf_range(0.2, 0.6), "wear": r.randf_range(0.05, 0.3), "size": 0.8}
	return [known, c, notes]
