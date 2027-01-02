# One soldier: what he is, the blows he strikes and takes, and how he falls. How he holds himself is in unit_poses.gd.
class_name Unit
extends UnitPoses

# hp, damage, reach, pause, speed, block chance. "like" is whose body and moves he
# has. "range" and "shots" are for men who shoot or throw; "places" is how much of an
# army's room he takes; "most" is the limit a side may bring.
const KINDS := {
	"shield": {"label": "Shield bearer", "hp": 208.0, "dmg": [13, 22], "reach": 1.5, "pause": 1.2, "speed": 1.25, "block": 0.8},
	"sword": {"label": "Swordsman", "hp": 160.0, "dmg": [16, 28], "reach": 1.5, "pause": 1.0, "speed": 1.6, "block": 0.45},
	"pike": {"label": "Pikeman", "hp": 144.0, "dmg": [20, 32], "reach": 3.0, "pause": 1.15, "speed": 1.2, "block": 0.1},
	"archer": {"label": "Archer", "hp": 112.0, "dmg": [22, 36], "reach": 38.0, "range": 38.0, "pause": 2.5, "speed": 1.5, "block": 0.05},
	"halberd": {"label": "Halberdier", "hp": 240.0, "dmg": [32, 52], "reach": 2.4, "pause": 1.7, "speed": 1.3, "block": 0.25},
	"horse": {"label": "Horseman", "hp": 368.0, "dmg": [16, 27], "charge": [50, 80], "reach": 2.1, "pause": 1.3, "speed": 2.2, "block": 0.35, "places": 1.5},
	"knight": {"label": "Knight", "hp": 672.0, "dmg": [30, 48], "reach": 1.8, "pause": 1.1, "speed": 1.35, "block": 0.65, "nerve": 0.25, "places": 2.0},
	"crossbow": {"label": "Crossbowman", "like": "archer", "hp": 128.0, "dmg": [44, 64], "reach": 32.0, "range": 32.0, "pause": 7.0, "speed": 1.35, "block": 0.05, "pierce": true},
	"javelin": {"label": "Javelin man", "like": "sword", "hp": 136.0, "dmg": [14, 24], "reach": 1.5, "range": 15.0, "shots": 6, "throw": [30, 46], "pause": 1.1, "speed": 1.9, "block": 0.4},
	"axe": {"label": "Axeman", "like": "halberd", "hp": 184.0, "dmg": [36, 54], "reach": 1.9, "pause": 1.25, "speed": 1.75, "block": 0.12, "nerve": 0.2},
	"lancer": {"label": "Lancer", "like": "horse", "hp": 420.0, "dmg": [12, 20], "charge": [95, 145], "reach": 2.3, "pause": 1.5, "speed": 2.35, "block": 0.3, "nerve": 0.1, "places": 2.0},
	"levy": {"label": "Levy", "like": "sword", "hp": 104.0, "dmg": [12, 20], "reach": 1.5, "pause": 1.25, "speed": 1.5, "block": 0.2, "nerve": -0.15, "places": 0.5},
	"standard": {"label": "Standard bearer", "like": "sword", "hp": 224.0, "dmg": [14, 24], "reach": 1.5, "pause": 1.2, "speed": 1.4, "block": 0.55, "nerve": 0.35},
	"heavy_spear": {"label": "Heavy spearman", "like": "shield", "hp": 205.0, "dmg": [19, 31], "reach": 1.5, "shots": 2, "throw": [36, 52], "pause": 1.1, "speed": 1.35, "block": 0.68, "nerve": 0.1},
	"sergeant": {"label": "Sergeant", "like": "sword", "hp": 300.0, "dmg": [24, 38], "reach": 1.5, "pause": 1.0, "speed": 1.45, "block": 0.6, "nerve": 0.3},
	"spearman": {"label": "Spearman", "like": "shield", "hp": 180.0, "dmg": [17, 28], "reach": 2.3, "pause": 1.25, "speed": 1.3, "block": 0.6},
	"netman": {"label": "Net fighter", "like": "sword", "hp": 150.0, "dmg": [22, 34], "reach": 2.2, "shots": 1, "throw": [0, 0], "pause": 1.1, "speed": 1.8, "block": 0.25},
	"drummer": {"label": "Drummer", "like": "sword", "hp": 130.0, "dmg": [8, 14], "reach": 1.2, "pause": 1.6, "speed": 1.4, "block": 0.1, "nerve": 0.1},
	"berserker": {"label": "Berserker", "like": "halberd", "hp": 210.0, "dmg": [34, 50], "reach": 1.7, "pause": 0.95, "speed": 2.0, "block": 0.05, "nerve": 0.45},
	"firepot": {"label": "Fire-pot thrower", "like": "sword", "hp": 110.0, "dmg": [10, 18], "reach": 1.3, "range": 14.0, "shots": 3, "throw": [20, 30], "pause": 1.5, "speed": 1.6, "block": 0.05},
	"surgeon": {"label": "Surgeon", "like": "sword", "hp": 120.0, "dmg": [6, 12], "reach": 1.2, "pause": 1.6, "speed": 1.6, "block": 0.1, "nerve": 0.1},
	"carpenter": {"label": "Carpenter", "like": "sword", "hp": 150.0, "dmg": [12, 22], "reach": 1.4, "pause": 1.4, "speed": 1.5, "block": 0.15},
	"ballista": {"label": "Ballista", "like": "archer", "hp": 260.0, "dmg": [110, 150], "reach": 55.0, "range": 55.0, "pause": 9.0, "speed": 0.5, "block": 0.0, "pierce": true},
}

const UPPER := 0.254      # shoulder to elbow
const FORE := Sinew.GRIP   # elbow to the middle of the fist

# A blow: "hit" is the seconds from the start to contact, key times are fractions
# of that (1.0 is contact), "end" is when he has recovered.
const MOVES := {
	"slash_r": {"hit": 0.5, "end": 1.9, "keys": [
		[0.62, {RX: -2.5, RZ: -0.7, WP: -2.3, WY: -0.7, TWIST: -0.6, LEAN: -0.08, HIP1: -0.35, KNEE1: 0.35}],
		[1.0, {RX: -1.4, RY: 0.25, WP: 0.05, WY: 0.1, TWIST: 0.1, LEAN: 0.3, HIP1: -0.55, KNEE1: 0.55, HIP0: 0.35}],
		[1.35, {RX: -0.6, RY: 0.9, WP: 0.7, WY: 1.2, TWIST: 0.65, LEAN: 0.35, HIP1: -0.5, KNEE1: 0.5, HIP0: 0.3}]]},
	"slash_l": {"hit": 0.48, "end": 1.9, "keys": [
		[0.62, {RX: -1.9, RY: 1.1, WP: -1.0, WY: 2.0, TWIST: 0.65, HIP0: -0.3, KNEE0: 0.3}],
		[1.0, {RX: -1.45, RY: 0.15, WP: 0.1, WY: 0.0, TWIST: -0.05, LEAN: 0.28, HIP1: -0.45, KNEE1: 0.45}],
		[1.35, {RX: -1.1, RY: -0.9, RZ: -0.3, WP: 0.4, WY: -1.4, TWIST: -0.6, LEAN: 0.2}]]},
	"overhead": {"hit": 0.6, "end": 1.8, "keys": [
		[0.65, {RX: -3.3, WP: -2.7, LEAN: -0.25, HEADX: 0.1, HIP1: -0.3}],
		[1.0, {RX: -1.5, RY: 0.2, WP: 0.05, LEAN: 0.45, HIP1: -0.6, KNEE1: 0.65, HIP0: 0.4, DROP: -0.08}],
		[1.3, {RX: -0.7, RY: 0.25, WP: 0.9, LEAN: 0.6, HIP1: -0.6, KNEE1: 0.75, HIP0: 0.4, DROP: -0.12}]]},
	"thrust": {"hit": 0.45, "end": 1.7, "keys": [
		[0.65, {RX: 0.55, RZ: -0.25, WP: 0.02, TWIST: -0.55, LEAN: -0.08, HIP1: -0.25}],
		[1.0, {RX: -1.45, RY: 0.22, WP: 0.02, TWIST: 0.3, LEAN: 0.38, HIP1: -0.7, KNEE1: 0.7, HIP0: 0.45, DROP: -0.08}],
		[1.25, {RX: -1.4, RY: 0.22, WP: 0.02, TWIST: 0.3, LEAN: 0.38, HIP1: -0.7, KNEE1: 0.7, HIP0: 0.45, DROP: -0.08}]]},
	"bash": {"hit": 0.45, "end": 1.9, "keys": [
		[0.65, {LX: -0.55, LY: 0.2, TWIST: 0.55, LEAN: -0.05, HIP1: 0.15, KNEE1: 0.4, KNEE0: 0.4, DROP: -0.08}],
		[1.0, {LX: -1.6, LY: -0.45, TWIST: -0.45, LEAN: 0.45, HIP1: -0.7, KNEE1: 0.6, HIP0: 0.5}],
		[1.35, {LX: -1.4, LY: -0.35, TWIST: -0.3, LEAN: 0.3, HIP1: -0.6, KNEE1: 0.5, HIP0: 0.4}]]},
	"pike": {"hit": 0.55, "end": 1.9, "keys": [
		[0.65, {RX: 0.25, RZ: -0.2, LX: -1.2, LY: -0.4, WP: 0.02, TWIST: -0.45, LEAN: -0.05, EXT: -0.35}],
		[1.0, {RX: -1.2, RY: 0.2, LX: -1.4, LY: -0.35, WP: 0.06, TWIST: 0.25, LEAN: 0.35, HIP1: -0.6, KNEE1: 0.65, HIP0: 0.45, DROP: -0.08}],
		[1.2, {RX: -1.15, RY: 0.2, LX: -1.4, LY: -0.35, WP: 0.06, TWIST: 0.25, LEAN: 0.33, HIP1: -0.6, KNEE1: 0.6, HIP0: 0.4, DROP: -0.08}]]},
	"chop": {"hit": 0.8, "end": 1.75, "keys": [
		[0.7, {RX: -3.2, LX: -2.9, LY: -0.4, WP: -2.5, LEAN: -0.3, HIP1: -0.3, HIP0: 0.2}],
		[1.0, {RX: -1.3, RY: 0.25, LX: -1.35, LY: -0.45, WP: 0.15, LEAN: 0.5, HIP1: -0.7, KNEE1: 0.75, HIP0: 0.45, DROP: -0.12}],
		[1.3, {RX: -0.7, RY: 0.25, LX: -0.85, LY: -0.45, WP: 0.6, LEAN: 0.65, HIP1: -0.7, KNEE1: 0.9, HIP0: 0.45, DROP: -0.18}]]},
	"sweep": {"hit": 0.7, "end": 1.85, "keys": [
		[0.65, {RX: -1.5, RY: -0.9, RZ: -0.3, LX: -1.3, LY: -1.0, WP: -0.35, WY: -2.0, TWIST: -0.75}],
		[1.0, {RX: -1.35, RY: 0.2, LX: -1.35, LY: -0.4, WP: 0.1, WY: 0.0, TWIST: 0.1, LEAN: 0.28, HIP1: -0.5, KNEE1: 0.5}],
		[1.35, {RX: -1.2, RY: 0.9, LX: -1.3, LY: 0.2, WP: 0.25, WY: 1.5, TWIST: 0.75, LEAN: 0.25, HIP1: -0.4, KNEE1: 0.4}]]},
	"mslash": {"hit": 0.5, "end": 1.9, "keys": [
		[0.62, {RX: -3.0, RZ: -0.6, WP: -2.4, TWIST: -0.6, LEAN: -0.15}],
		[1.0, {RX: -1.1, RY: 0.15, RZ: -0.35, WP: 0.55, TWIST: 0.1, LEAN: 0.45}],
		[1.35, {RX: -0.1, RZ: -0.3, WP: 1.3, TWIST: 0.55, LEAN: 0.4}]]},
	"trample": {"hit": 0.75, "end": 1.6, "keys": [
		[0.65, {BPITCH: -0.55, LEAN: 0.45, RX: -2.6, WP: -2.0}],
		[1.0, {BPITCH: 0.06, LEAN: 0.2, RX: -1.0, WP: 0.6}]]},
	"shoot": {"hit": 0.9, "end": 1.35, "keys": [
		[0.4, {LX: -1.55, LZ: 0.05, RX: -1.45, RY: 0.55, TWIST: -0.5}],
		[0.95, {LX: -1.58, LZ: 0.05, RX: -1.55, RY: -0.25, RZ: -0.55, TWIST: -0.65, LEAN: -0.08, HEADY: 0.5}],
		[1.1, {LX: -1.45, LZ: 0.05, RX: -0.9, RY: -0.5, RZ: -1.0, TWIST: -0.55}]]},
	"throw": {"hit": 0.6, "end": 1.6, "keys": [
		[0.62, {RX: -2.7, RZ: -0.35, WP: -0.15, TWIST: -0.65, LEAN: -0.22, LX: -1.3, HIP0: 0.35, HIP1: -0.35, KNEE1: 0.3}],
		[1.0, {RX: -1.7, RY: 0.2, WP: 0.0, TWIST: 0.35, LEAN: 0.35, LX: -0.4, HIP1: -0.6, KNEE1: 0.6, HIP0: 0.4}],
		[1.3, {RX: -0.6, RY: 0.4, WP: 0.6, TWIST: 0.5, LEAN: 0.45, HIP1: -0.6, KNEE1: 0.6, HIP0: 0.35}]]},
	# he means to, and does not: half a windup and back behind his guard
	"feint": {"hit": 0.45, "end": 1.4, "keys": [
		[0.6, {RX: -1.5, WP: -1.4, LEAN: -0.15, TWIST: -0.2}],
		[1.0, {RX: -0.7, WP: -0.9, LEAN: -0.2}]]},
}

# Ways to die. Times are seconds.
const DEATHS := {
	# knees give way, he sags and rolls onto his side
	"crumple": [
		[0.14, {LEAN: 0.45, HEADX: 0.4, RX: -0.7, RY: 0.7, LX: -0.8, LY: -0.7}],
		[0.55, {DROP: -0.5, HIP0: -1.2, KNEE0: 2.1, HIP1: -0.3, KNEE1: 1.7, LEAN: 0.8, HEADX: 0.6, RX: -0.5, LX: -0.6}],
		[1.15, {BROLL: 1.45, DROP: 0.12, HIP0: -1.0, KNEE0: 1.6, HIP1: -0.4, KNEE1: 0.9, LEAN: 0.45, HEADX: 0.3, RX: -0.9, RZ: -0.2, LX: -0.3}]],
	# drops to his knees, stays there a moment, then goes on his face
	"knees": [
		[0.15, {LEAN: -0.15, HEADX: -0.3, RX: -0.3, RZ: -0.6, LZ: 0.6}],
		[0.55, {DROP: -0.45, KNEE0: 1.55, KNEE1: 1.55, LEAN: 0.15, HEADX: 0.35, RX: -0.15, RZ: -0.25, LX: -0.1, LZ: 0.25}],
		[1.45, {DROP: -0.45, KNEE0: 1.55, KNEE1: 1.55, LEAN: 0.35, HEADX: 0.6, RX: -0.05, RZ: -0.1, LX: -0.05, LZ: 0.1}],
		[1.8, {BPITCH: 0.8, DROP: -0.2, KNEE0: 1.1, KNEE1: 1.1, LEAN: 0.2, RX: -0.6, LX: -0.7}],
		[2.05, {BPITCH: 1.54, DROP: 0.14, KNEE0: 0.25, KNEE1: 0.5, LEAN: 0.0, HEADY: 0.9, RX: -2.6, RZ: -0.5, LX: -0.6, LZ: 0.5}]],
	# taken off his feet
	"back": [
		[0.16, {BPITCH: -0.4, LEAN: -0.45, HEADX: -0.5, RX: -2.2, RZ: -0.8, LX: -2.0, LZ: 0.8, HIP0: -0.5, HIP1: -0.9, KNEE1: 0.5, DROP: 0.14}],
		[0.55, {BPITCH: -1.52, DROP: 0.14, LEAN: -0.1, HEADX: 0.15, RX: -2.3, RZ: -1.0, LX: -1.8, LZ: 1.1, HIP0: -0.45, KNEE0: 0.6, HIP1: -0.15}],
		[0.9, {BPITCH: -1.54, DROP: 0.11, HEADY: 0.6, RX: -0.6, RZ: -1.25, LX: -0.3, LZ: 1.2, HIP0: -0.1, HIP1: 0.05}]],
	# twisted round by the cut and down on his side
	"spin": [
		[0.18, {TWIST: 0.9, LEAN: -0.2, HEADY: 0.7, RX: -1.6, RZ: -1.0, LZ: 0.5, HIP1: -0.4}],
		[0.55, {TWIST: 0.6, BROLL: 0.7, DROP: -0.15, KNEE0: 0.9, KNEE1: 0.5, RX: -1.8, LX: -0.6}],
		[0.95, {TWIST: 0.25, BROLL: 1.52, BPITCH: 0.15, DROP: 0.13, HIP0: -0.7, KNEE0: 1.0, HIP1: 0.1, RX: -2.2, LX: -0.4, LZ: 0.3}]],
	# split from above: folds straight down over himself
	"cleave": [
		[0.12, {LEAN: 0.7, HEADX: 0.8, DROP: -0.2, KNEE0: 0.7, KNEE1: 0.7, RX: -0.2, LX: -0.2}],
		[0.42, {DROP: -0.55, HIP0: -0.5, KNEE0: 2.0, HIP1: -0.9, KNEE1: 2.0, LEAN: 1.0, HEADX: 0.7, RX: -0.5, LX: -0.3}],
		[0.85, {BPITCH: 1.5, DROP: 0.14, HIP0: -0.1, KNEE0: 0.8, HIP1: -0.5, KNEE1: 1.1, LEAN: 0.15, HEADY: -0.8, RX: -1.9, RZ: -0.6, LX: -0.4, LZ: 0.7}]],
}

# Other ways to throw the same blow, so no two neighbours fight alike. Looks only:
# the time to contact is the one in MOVES.
const VARIANTS := {
	"slash_r": [[      # rising backhand from the hip
		[0.62, {RX: -0.35, RZ: -0.8, WP: 0.9, WY: -1.1, TWIST: -0.65, DROP: -0.1, HIP1: -0.2, KNEE1: 0.4}],
		[1.0, {RX: -1.4, RY: 0.25, WP: -0.1, TWIST: 0.15, LEAN: 0.25, HIP1: -0.6, KNEE1: 0.55, HIP0: 0.35}],
		[1.35, {RX: -2.3, RY: 0.7, WP: -1.3, WY: 1.0, TWIST: 0.65, LEAN: 0.0}]]],
	"slash_l": [[      # down across from the shoulder
		[0.62, {RX: -2.6, RY: 1.0, WP: -1.9, WY: 1.5, TWIST: 0.6, LEAN: -0.1}],
		[1.0, {RX: -1.35, RY: 0.15, WP: 0.2, TWIST: -0.1, LEAN: 0.35, HIP1: -0.55, KNEE1: 0.55, DROP: -0.06}],
		[1.35, {RX: -0.5, RY: -0.7, WP: 0.9, WY: -1.1, TWIST: -0.65, LEAN: 0.4}]]],
	"thrust": [[       # stooping under the guard
		[0.65, {RX: 0.5, RZ: -0.2, TWIST: -0.5, LEAN: 0.15, DROP: -0.14, KNEE0: 0.6, KNEE1: 0.6}],
		[1.0, {RX: -1.0, RY: 0.2, TWIST: 0.3, LEAN: 0.65, HIP1: -0.9, KNEE1: 0.95, HIP0: 0.55, DROP: -0.22}],
		[1.25, {RX: -1.0, RY: 0.2, TWIST: 0.3, LEAN: 0.65, HIP1: -0.9, KNEE1: 0.95, HIP0: 0.55, DROP: -0.22}]],
	[                  # overhand, down over the rim
		[0.65, {RX: -2.5, RZ: -0.55, WP: 0.2, TWIST: -0.5, LEAN: -0.15}],
		[1.0, {RX: -1.95, RY: 0.2, WP: 0.4, TWIST: 0.4, LEAN: 0.35, HIP1: -0.6, KNEE1: 0.6, HIP0: 0.45}],
		[1.25, {RX: -1.9, RY: 0.2, WP: 0.4, TWIST: 0.4, LEAN: 0.35, HIP1: -0.6, KNEE1: 0.6, HIP0: 0.45}]]],
	"overhead": [[     # off the right shoulder
		[0.65, {RX: -2.9, RZ: -0.8, WP: -2.3, WY: -0.8, TWIST: -0.6, LEAN: -0.2, HIP0: 0.3}],
		[1.0, {RX: -1.45, RY: 0.2, WP: 0.1, TWIST: 0.2, LEAN: 0.45, HIP1: -0.65, KNEE1: 0.7, HIP0: 0.4, DROP: -0.1}],
		[1.3, {RX: -0.55, RY: 0.5, WP: 0.9, WY: 0.6, TWIST: 0.55, LEAN: 0.55, HIP1: -0.6, KNEE1: 0.7, DROP: -0.1}]]],
}
# a man on the ground is finished from above
const FINISH := [
	[0.65, {RX: -2.95, RZ: -0.2, WP: 1.35, LEAN: -0.15, DROP: 0.03}],
	[1.0, {RX: -1.05, RY: 0.2, WP: 1.3, LEAN: 0.75, DROP: -0.28, HIP1: -0.95, KNEE1: 1.25, HIP0: 0.2, KNEE0: 1.0, HEADX: 0.3}],
	[1.35, {RX: -1.0, RY: 0.2, WP: 1.3, LEAN: 0.7, DROP: -0.28, HIP1: -0.95, KNEE1: 1.25, HIP0: 0.2, KNEE0: 1.0, HEADX: 0.3}]]

# Spear thrusts keep the shaft straight and level beside or over the shield — never swung like a club.
const SPEAR_THRUST := [
	[      # level thrust beside the shield
		[0.62, {RX: 0.45, RZ: -0.18, WP: -0.02, WY: -0.04, TWIST: -0.45, LEAN: -0.06, EXT: -0.22, HIP1: -0.28}],
		[1.0, {RX: -1.35, RY: 0.10, RZ: -0.14, WP: 0.0, WY: 0.02, TWIST: 0.22, LEAN: 0.30, EXT: 0.12, HIP1: -0.62, KNEE1: 0.62, HIP0: 0.42, DROP: -0.06}],
		[1.28, {RX: -1.30, RY: 0.10, RZ: -0.14, WP: 0.0, WY: 0.02, TWIST: 0.22, LEAN: 0.28, EXT: 0.08, HIP1: -0.60, KNEE1: 0.60, HIP0: 0.40, DROP: -0.06}]],
	[      # high thrust over the shield rim
		[0.62, {RX: -1.55, RZ: -0.26, WP: -0.08, WY: -0.03, TWIST: -0.40, LEAN: -0.04, EXT: -0.26, HIP1: -0.24}],
		[1.0, {RX: -1.52, RY: 0.10, RZ: -0.16, WP: 0.08, WY: 0.02, TWIST: 0.24, LEAN: 0.26, EXT: 0.12, HIP1: -0.58, KNEE1: 0.58, HIP0: 0.40, DROP: -0.04}],
		[1.28, {RX: -1.48, RY: 0.10, RZ: -0.16, WP: 0.08, WY: 0.02, TWIST: 0.22, LEAN: 0.24, EXT: 0.08, HIP1: -0.55, KNEE1: 0.55, HIP0: 0.38, DROP: -0.04}]],
	[      # low thrust past the shield edge
		[0.62, {RX: 0.38, RZ: -0.16, WP: 0.04, WY: -0.04, TWIST: -0.42, LEAN: 0.10, EXT: -0.24, DROP: -0.10, KNEE0: 0.50, KNEE1: 0.50}],
		[1.0, {RX: -1.05, RY: 0.10, RZ: -0.14, WP: 0.04, WY: 0.02, TWIST: 0.22, LEAN: 0.42, EXT: 0.10, HIP1: -0.72, KNEE1: 0.78, HIP0: 0.48, DROP: -0.16}],
		[1.28, {RX: -1.02, RY: 0.10, RZ: -0.14, WP: 0.04, WY: 0.02, TWIST: 0.20, LEAN: 0.40, EXT: 0.06, HIP1: -0.70, KNEE1: 0.75, HIP0: 0.45, DROP: -0.16}]],
]
const SPEAR_FINISH := [
	[0.62, {RX: -1.55, RZ: -0.22, WP: 0.55, LEAN: 0.05, EXT: -0.25, DROP: 0.0}],
	[1.0, {RX: -1.05, RY: 0.12, RZ: -0.14, WP: 0.75, LEAN: 0.58, EXT: 0.10, DROP: -0.20, HIP1: -0.82, KNEE1: 1.05, HIP0: 0.25, KNEE0: 0.85, HEADX: 0.25}],
	[1.32, {RX: -1.0, RY: 0.12, RZ: -0.14, WP: 0.72, LEAN: 0.54, EXT: 0.05, DROP: -0.20, HIP1: -0.80, KNEE1: 1.02, HIP0: 0.24, KNEE0: 0.82, HEADX: 0.25}]]

# how much of him there is to get moving and to stop again
const MASS := {"knight": 1.6, "halberd": 1.3, "axe": 1.25, "berserker": 1.2, "sergeant": 1.25, "heavy_spear": 1.15, "spearman": 1.15, "ballista": 1.3, "netman": 0.9, "shield": 1.15, "lancer": 1.4, "horse": 1.15, "crossbow": 0.95, "archer": 0.85, "javelin": 0.85, "levy": 0.8, "drummer": 0.9}
# how hard each kind of blow shakes the man it lands on
const PUNCH := {"chop": 1.6, "sweep": 1.5, "overhead": 1.3, "bash": 1.3, "charge": 2.0, "trample": 1.8, "arrow": 0.7}
const HELMED := ["knight", "halberd", "pike", "shield", "horse", "standard", "crossbow", "heavy_spear", "spearman"]

static var eye := Vector3.ZERO    # where he is being watched from

var hidden := false     # standing still among trees
var depth := 0.0        # how far behind the middle of his company he belongs
var form_until := 0.0
var watch := Vector3.ZERO   # the way he was told to face while he holds; none: towards whoever is nearest
var marching := false       # on his way with his company to where it was sent
var step := Vector3.INF     # the gap before him that he is to fill
var told_ground := Vector3.INF    # the ground his general told him to hold: he fights there and does not follow anyone off it

# He stands on this ground now. One place writes the order, the file, the walk that was still running, and the ground he keeps.
func hold_here() -> void:
	order = "hold"
	lane = position
	form_until = 0.0
	slide = Vector3.ZERO
	told_ground = position
	watch = Vector3(0.0, 0.0, 1.0 if team == 0 else -1.0)

var driven := Vector3.ZERO  # how fast he is being pushed off his ground, and which way (FightSoldier._press)
var yielding := false      # pushed back with every enemy before him: he keeps behind his shield
var driven_at := -99.0      # when he was last pushed
var post := Vector3.INF      # the place in the line he was last sent to and reached, though he may have been jostled out of it since
var missed := false         # he has left the line and somebody has been told to fill it
var feign_until := 0.0  # until then his flight is a trick
var charge_of := ""     # the friends he was told to guard
var heard := 0          # number of the newest order that reached him
# where the battle has him; between ticks he is drawn on the way there
var at := Vector3.ZERO
var old_at := Vector3.ZERO
var facing := 0.0
var old_facing := 0.0
var late := 0.0         # seconds since the last tick, for drawing
var ridden := []        # the men this charge has already gone over
var group := "main"
var wing := "centre"      # where he is in the line, as his own general sees it
var vel := Vector3.ZERO     # how he is moving; nobody starts or stops dead
var lane := Vector3.ZERO    # the place whose sideways offset is his file, until the enemy is close
var slide := Vector3.ZERO   # way round the friend in front of him; ZERO is none
var every := 8              # ticks between one look about him and the next
var was_at := Vector3.ZERO  # where he stood last tick, to lead a shot
var order := ""
var goal := Vector3.ZERO    # where a "move" order sends him
var kills := 0
var hunt_wing := ""      # and in which part of their line, as his own general sees it
var hunt := ""          # the kind of enemy he was told to go for
var wide := 0.0        # how wide his company was told to stand; 0 when nobody said
var prey := ""          # or the very company of theirs he was shown
var runs := 0        # how often he has run for his life
var safe := false         # out of the fight under the accord: a prisoner, or in a tent nobody may touch
var cooldown := 0.0
var swing := 9.0        # seconds since the last blow of his began
var flinch := 9.0
var moving: float:         # 1 is a walk; the dust and footsteps read this
	get: return _gait
var attackers := 0
var allies := 0
var run_up := 0.0       # seconds of gallop behind a charge
var fx: Fx

var move_hit := 0.5     # its seconds to contact
var knock := Vector3.ZERO
var hit_dir := Vector3.BACK   # which way the last blow drove him, in his own frame
var hit_size := 0.0

var death := ""
var dead_t := 0.0
var crawl := 0.0        # seconds he still drags himself along after falling
var stumble := 0.0      # seconds he still reels about before falling
var side := 1.0
var spin := 0.0
var settled := false

var _now := PackedFloat32Array()
var _speed := PackedFloat32Array()   # how fast each joint is moving
var _was := Vector3.INF
var _turn := 0.0
var _swung := false
var _charging := false
var _landed := false
var _smear := 0.0
var _dropped := false
var _rider: Node3D
var _from := PackedFloat32Array()   # how he stood when the blow that killed him came
var _shield_at := Vector3.ZERO
var _shield_rot := Vector3.ZERO
var _grip := 0.0         # how firmly the left hand holds the shaft
# all below is looks only
var hit_how := ""          # what last landed on him, and how high (combat says)
var hit_y := 1.1
var _blows := 0
var _wait := 0.0           # time owed to a man too far off to pose every frame
var _jar := Vector3.ZERO   # pitch, twist, roll still shaking from a blow
var _jarv := Vector3.ZERO
var _give := Vector3.ZERO  # how far the blow has carried his body off his feet's spot
var _givev := Vector3.ZERO
var _sag := Vector2.ZERO   # knees buckling: how much, how fast
var _shove := 0.0          # his shield or guard knocked back
var _shove_tilt := Vector3.ZERO   # shield rotational kick from a blocked blow
var _stepped := 0.0
var _met := false
var _air := 0.0            # thrown off his feet
var _air_v := 0.0
var _fall_yaw := 0.0
var _fall_pace := 1.0
var _sprawl: Array[float] = []
var _lift := 0.0           # resting on whoever is under him
var _lift_to := 0.0
var _tilt := 0.0
var _tilt_to := 0.0
var _tilt_on := Vector3.RIGHT
var _pulling_up := false

func alive() -> bool:
	return state != "dead" and state != "gone"

func feigning() -> bool:
	return feign_until > 0.0

# Nothing here is left to luck. A man who stops four blows in five stops exactly
# that many: each chance adds up until it comes due, and then it happens.
const GOLD := 0.6180339887
# Where his chances begin: his place in his own army, moved on by the seed. Both sides have the same, and every battle others.
# It must never be his place in the whole roll: then one side has the luckier men in every battle ever fought.
var fate_at := 0
var _owing := {}
var _turns := 0
func due(what: String, chance: float) -> bool:
	var sum: float = _owing.get(what, fposmod(fate_at * GOLD, 1.0)) + chance
	_owing[what] = sum - 1.0 if sum >= 1.0 else sum
	return sum >= 1.0

# somewhere from a to b, a different place each time, evenly spread
func vary(a: float, b: float) -> float:
	_turns += 1
	return lerpf(a, b, fposmod(fate_at * 0.7548776662 + _turns * GOLD, 1.0))

func build(t: int, what: String, nth := 0) -> void:
	team = t
	kind = what
	k = KINDS[what]
	hp = k.hp
	_at_arm = k.reach
	_at_range = k.get("range", 0.0)
	_endless = not k.has("shots")
	like = k.get("like", what)
	shots = k.get("shots", 0)
	# every company has its brave and its timid in the same measure, on both sides
	var q := clampf(fposmod(0.5 + nth * GOLD, 1.0), 0.02, 0.98)
	nerve = clampf(0.55 + k.get("nerve", 0.0) + log(q / (1.0 - q)) * 0.1, 0.05, 1.0)
	lot = fposmod(nth * GOLD, 1.0)
	dress(t, like, what)
	if shield_node:
		_shield_at = shield_node.position
		_shield_rot = shield_node.rotation
	_clock = randf() * 10.0
	_quirk = fposmod(_clock * 7.13, 1.0)
	mass = MASS.get(kind, 1.0)
	walk = randf() * TAU
	_now = _stance()
	_speed.resize(SIZE)

func face(point: Vector3, delta: float, rate := 8.0) -> void:
	var d := point - position
	if watch != Vector3.ZERO and state in ["duel", "strike", "wait", "hold"] and form in ["wall", "hedge", "roof"]:
		rate = minf(rate, 1.0)      # shoulder to shoulder there is no room to spin round
	if d.length_squared() > 0.0001 and delta > 0.0:
		var off := wrapf(rotation.y - atan2(d.x, d.z), -PI, PI)
		var pull := rate * 1.6
		var c := (_turn + pull * off) * delta
		var fade := exp(-pull * delta)
		_turn = clampf((_turn - pull * c) * fade, -9.0, 9.0)
		rotation.y += (off + c) * fade - off

# is this place before him, where his arms are?
func fronts(point: Vector3) -> bool:
	var d := point - position
	d.y = 0.0
	return d.length_squared() < 0.0001 or basis.z.normalized().dot(d.normalized()) > 0.4

# ---------------------------------------------------------------- what combat asks for
func begin(what: String, seconds: float) -> void:
	move = what
	move_hit = seconds
	swing = 0.0
	blocked = false
	expect_block = false
	_swung = false
	_met = false
	_blows += 1
	guard = ""

func raise_guard(how: String, seconds: float) -> void:
	guard = how
	guard_t = 0.0
	guard_hit = seconds
	move = ""

# a blow landed on him: reel away from it
func jolt(away: Vector3, push: float, size: float) -> void:
	knock += away * push * 7.0
	hit_dir = global_basis.orthonormalized().inverse() * away
	hit_size = clampf(size, 0.25, 1.0)
	flinch = 0.0
	_react()

# the body gives way where it was struck: a spring that the pose rides on
func _react() -> void:
	var k := hit_size * float(PUNCH.get(hit_how, 1.0)) / mass
	var d := hit_dir
	match hit_how:
		"thrust", "pike":
			# folds sharply over the point
			_jarv += Vector3(11.0 if d.z < 0.3 else -11.0, d.x * 6.5, 0) * k
			_sag.y += 2.2 * k
		"slash_r":
			_jarv += Vector3(d.z * 5.0, 10.5, 6.0) * k
		"slash_l":
			_jarv += Vector3(d.z * 5.0, -10.5, -6.0) * k
		"overhead", "chop":
			_jarv += Vector3(9.5, d.x * 4.5, d.x * -3.5) * k
			_sag.y += 4.5 * k
		_:
			_jarv += Vector3(d.z * 9.5, d.x * 7.5, d.x * -6.5) * k
			_sag.y += 1.2 * k
	_givev += Vector3(d.x, 0, d.z) * 2.2 * k
	if hit_size > 0.6 or _hurt == "":
		_hurt = "head" if hit_y > 1.4 else ("leg" if randf() < 0.3 else ("gut" if hit_how in ["thrust", "pike", "arrow"] else "arm"))

# something of his (shield, parrying steel) has just stopped a blow
func recoil(away: Vector3, force: float) -> void:
	var d := global_basis.orthonormalized().inverse() * away
	_shove = minf(1.4, _shove + force)
	_shove_tilt = Vector3(clampf(-0.28 * force, -0.45, 0.0), clampf(d.x * 0.42 * force, -0.45, 0.45), clampf(-d.x * 0.18 * force, -0.25, 0.25))
	_sag.y += 2.6 * force / mass       # his knees take it
	if fx:
		if shield_node:
			var face := _shield_face(away)
			var normal := _shield_normal(-away)
			fx.splinters(face, normal, 5 if force < 1.0 else 9)
			fx.burst(face, normal, 3, Color(1.0, 0.85, 0.45), 2.8, 0.017)
			fx.sound("knock", face)
		elif weapon:
			var parry_at := weapon.global_position + weapon.global_basis.z.normalized() * 0.35
			fx.burst(parry_at, -away, 5, Color(1.0, 0.88, 0.5), 3.2, 0.018)
		if force > 0.9:
			fx.kick(position + away * -0.3)
	_jarv += Vector3(d.z * 5.2, d.x * 4.2, 0) * force / mass
	_givev += Vector3(d.x, 0, d.z) * 1.9 * force / mass

# outward normal of the shield's front face, ensured to point toward `toward`
func _shield_normal(toward: Vector3) -> Vector3:
	if shield_node == null:
		return toward.normalized() if toward.length_squared() > 0.0001 else basis.z.normalized()
	var n := shield_node.global_basis.z.normalized()
	if n.dot(toward) < 0.0:
		n = -n
	return n

# world point on the front face of this man's shield (matches arms.py board ridges)
func _shield_face(from_away: Vector3) -> Vector3:
	var n := _shield_normal(-from_away)
	var thick := 0.06 if "s_pavise" in wears else 0.025
	return shield_node.global_position + n * thick

func knock_down(seconds: float) -> void:
	state = "down"
	timer = seconds
	down_len = seconds
	down_t = 0.0
	strike = -1.0
	move = ""
	guard = ""
	_face_down = hit_dir.z > 0.3
	if hit_how in ["charge", "trample"] and not mounted:
		_air_v = 3.4 / mass

var fell := Vector3.INF      # where he stood when he died; the body may crawl on from there, and that is only for the eye

func die(how: String, away: Vector3) -> void:
	state = "dead"
	fell = position
	strike = -1.0
	move = ""
	guard = ""
	dead_t = 0.0
	_from = _now.duplicate()
	side = -1.0 if randf() < 0.5 else 1.0
	spin = randf_range(-0.9, 0.9)
	death = how
	if how == "crawl":
		death = "knees" if randf() < 0.4 else "crumple"
		crawl = randf_range(3.0, 7.0)
	elif how == "stumble":
		death = "knees"
		stumble = randf_range(0.9, 2.2)
	# struck in the back he goes forward, not backward
	if death == "back" and (global_basis.orthonormalized().inverse() * away).z > 0.3:
		death = "cleave"
	_fall_pace = randf_range(0.88, 1.15) / pow(mass, 0.35)
	_sprawl.clear()
	for i in 6:
		_sprawl.append(randf_range(-1.0, 1.0))
	_shove = 0.0
	_aim_w = 0.0
	if mounted:
		_unhorse()
		return
	# he goes the way the blow sent him
	var local := global_basis.orthonormalized().inverse() * away
	_fall_yaw = rotation.y
	if away.length_squared() > 0.1:
		if death == "back":
			_fall_yaw = atan2(-away.x, -away.z)
		elif local.z > 0.3:
			_fall_yaw = atan2(away.x, away.z)
	if hit_how == "slash_r":
		side = 1.0
	elif hit_how == "slash_l":
		side = -1.0
	elif absf(local.x) > 0.25:
		side = -signf(local.x)
	if hit_how in ["charge", "trample"]:
		_air_v = randf_range(3.0, 4.6) / mass
		knock += away * randf_range(2.5, 5.0)
	elif hit_how in ["sweep", "chop", "bash"] and hit_size >= 1.0 and randf() < 0.5:
		_air_v = randf_range(1.2, 2.4) / mass
		knock += away * randf_range(0.8, 2.0)
	if fx:
		_shed()

# what comes off him as he goes down
func _shed() -> void:
	if shield_node and randf() < 0.4:
		_let_go(shield_node, "s_", 4)
		fx.toss(shield_node, knock * 0.3 + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 2.5), randf_range(-1.5, 1.5)), 0.08, Vector3(-PI / 2, 0, 0))
	if kind in HELMED and hit_y > 1.2 and hit_how != "arrow" and randf() < 0.55 and kind not in LooksMen.KINDS:
		# what is on his head flies, if it can; the dice are thrown either way
		var hat := joint(head, Vector3.ZERO)
		for p: String in wears:
			if p in Wardrobe.STEEL_HATS:
				_let_go(hat, p, 1, "head")
				flesh.lose(6)
		fx.toss(hat, knock * 0.5 + Vector3(randf_range(-2.0, 2.0), randf_range(2.0, 4.0), randf_range(-2.0, 2.0)), 0.1, Vector3(randf_range(2.2, 3.6), 0, randf_range(-0.8, 0.8)))

# the horse goes one way and the man goes over its head
func _unhorse() -> void:
	_rider = joint(rig, Vector3(0, seat, 0))
	var parts: Array = [torso, legs[0], legs[1]]
	for n: Node3D in parts:
		n.reparent(_rider)
	knock += global_basis.z.normalized() * (1.5 + _gait * 2.0)

# ---------------------------------------------------------------- poses

func _attack_pose(p: PackedFloat32Array) -> void:
	var m: Dictionary = MOVES[move]
	var t := minf((swing + late) / move_hit, m.end)
	if not _swung and t > 0.72 and move not in ["shoot", "feint", "throw"]:
		_swung = true
		if fx:
			fx.sound("swing", position + Vector3(0, 1.3, 0))
	var stopped := blocked and t > 1.0
	if blocked and t >= 1.0 and not _met:
		_met = true
		if target:
			var away := target.position - position
			away.y = 0.0
			target.recoil(away.normalized(), (1.2 if like in ["halberd", "knight"] or move == "bash" else 0.7) * mass / target.mass)
	var real := t
	if stopped:
		# stopped dead on the guard, then thrown back off it
		t = 1.0 - minf(0.3, (t - 1.0) * 1.1)
	var base := p.duplicate()
	var keys: Array = m.keys
	var low := target != null and target.state == "down" and move not in ["shoot", "throw", "feint", "trample", "mslash", "bash"]
	var other := fposmod(_quirk * 5.0 + _blows * GOLD, 1.0)
	if low:
		keys = SPEAR_FINISH if kind in SPEARS or like == "pike" else FINISH
	elif kind in SPEARS and move == "thrust":
		keys = SPEAR_THRUST[int(other * SPEAR_THRUST.size()) % SPEAR_THRUST.size()]
	elif VARIANTS.has(move) and like != "pike" and like != "halberd":
		var ways: Array = VARIANTS[move]
		var pick := int(other * (ways.size() + 1))
		if pick > 0:
			keys = ways[pick - 1]
	_keyed(p, keys, t, m.end)
	_bend(p, t, m.end)
	if stopped:
		var back := clampf((swing / move_hit - 1.25) / 0.5, 0.0, 1.0)
		for n in SIZE:
			p[n] = lerpf(p[n], base[n], back)
		p[LEAN] -= 0.18 * (1.0 - back)
		if move in ["thrust", "pike"]:
			# shaft driven back through the hand on impact with shield or guard
			p[EXT] -= 0.22 * (1.0 - back)
	_aim(p, t)
	_seek(p, real, low, other)
	if _stepped > 0.1:
		# the foot goes with him
		p[HIP1] -= _stepped * 0.55
		p[KNEE1] += _stepped * 0.45
		p[HIP0] += _stepped * 0.35

# the weapon, or the shield in a bash, goes to the spot; the body makes up the distance
func _strike_home() -> void:
	var w := _aim_w
	stand()          # the hand is found through it
	var flat := _aim_at - position
	flat.y = 0.0
	var ahead := flat.normalized()
	var inv := basis.inverse()
	if move == "bash":
		if shield_node:
			var short := Vector3(_aim_at.x - shield_node.global_position.x, 0, _aim_at.z - shield_node.global_position.z).dot(ahead)
			_stepped = clampf(short, -0.2, 0.75) * w
			body.position += inv * (ahead * _stepped)
		return
	if _dropped:
		return
	if tip <= 0.0:
		return
	var hand := weapon.get_parent() as Node3D
	var xf := hand.global_transform
	# Anchor on the palm itself so rotating the shaft never drags its origin off target.
	var palm_local := Sinew.grip(Sinew.fist(weapon.basis.z, -1.0), -1.0)
	var palm_w := xf * palm_local
	var size := rig.basis.x.length()
	var want_dist := palm_w.distance_to(_aim_at) - _aim_deep
	var ext := _now[EXT]
	var short := 0.0
	if tip > 1.3:
		var min_ext := -(tip - 0.55) if like == "halberd" else -(tip - 0.48)
		var max_ext := 0.55 if like == "halberd" else 0.70
		var want_ext := clampf(want_dist / size - tip, min_ext, max_ext)
		ext = lerpf(_now[EXT], want_ext, w)
		short = want_dist - (want_ext + tip) * size
	else:
		short = want_dist - (ext + tip) * size
	if not mounted:
		_stepped = clampf(short, -0.4, 0.85) * w
		body.position += inv * (ahead * _stepped)
		palm_w += ahead * _stepped
	var to_target := _aim_at - palm_w
	if to_target.length_squared() < 0.0025:
		return
	var dir := (xf.basis.orthonormalized().inverse() * to_target.normalized()).normalized()
	if dir.length_squared() < 0.5:
		return
	var up := Vector3.RIGHT if absf(dir.y) > 0.95 else Vector3.UP
	var aim := weapon.basis.orthonormalized().slerp(Basis.looking_at(-dir, up), w)
	weapon.basis = aim
	weapon.position = Sinew.grip(Sinew.fist(aim.z, -1.0), -1.0) + aim.z * ext

# how fast the ground passes under him, and which way: pushes and shoves count
func _ground(delta: float) -> void:
	var real := (position - _was) / delta if _was != Vector3.INF else Vector3.ZERO
	_was = position
	if not alive() or state == "down":
		real = Vector3.ZERO
	real.y = 0.0
	var w := 1.0 - exp(-10.0 * delta)
	var was := _ahead
	_ahead = lerpf(_ahead, real.dot(basis.z.normalized()), w)
	_accel = lerpf(_accel, clampf((_ahead - was) / delta, -8.0, 8.0), 1.0 - exp(-5.0 * delta))
	_aside = lerpf(_aside, real.dot(basis.x.normalized()), w)
	var v := sqrt(_ahead * _ahead + _aside * _aside)
	_gait = v / (2.2 if mounted else 1.5)
	var turning := angle_difference(_yaw_was, rotation.y) / delta if _yaw_was != INF and alive() and state != "down" else 0.0
	_yaw_was = rotation.y
	_yawing = lerpf(_yawing, clampf(turning, -9.0, 9.0), w)
	if mounted:
		walk += _gait * delta * 3.2 * (1.0 if _ahead > -0.1 else -1.0)
	elif v > 0.033:
		# one full cycle covers exactly the ground his feet bear him over
		walk += v * delta * TAU / _cycle() * (1.0 if _ahead > -0.1 else -1.0)
	elif absf(_yawing) > 0.7:
		# turning on the spot, he steps round
		walk += minf(absf(_yawing), 5.0) * delta * 2.4

# the part of his body that the battle depends on, once a tick
func carry(delta: float) -> void:
	swing += delta
	if move != "" and swing / move_hit >= MOVES[move].end:
		move = ""
	if alive() and knock.length_squared() > 0.01:
		var next := position + knock * delta
		if not Land.rough or not Land.shut(next.x, next.z, mounted, team):
			position = next
		knock *= exp(-7.0 * delta)

# only how he looks
func pose(delta: float) -> void:
	if settled or delta <= 0.0:
		return
	# a man far off is posed less often and in less detail
	var far := position.distance_squared_to(eye)
	_near = far < 900.0
	if far > 529.0:
		_wait += delta
		if (Engine.get_process_frames() + get_index()) % ((3 if far > 2025.0 else 2) + (1 if mounted else 0)) != 0:
			stand()              # he still has to travel every frame
			return
		delta = _wait
	_wait = 0.0
	_aim_w = 0.0
	_pose(delta)
	if steed:
		steed.follow(self)
	if flesh:
		flesh.follow(self)
	stand()

# ---------------------------------------------------------------- what Sinew asks
func on_his_feet() -> bool:
	return not mounted and _air <= 0.0 and state != "dead" and state != "down"

# how high the ground is where he stands: the field, or whoever lies on it
func footing() -> float:
	return _lift / scale.y

## a prisoner's weapon is taken from him, and given back when he goes home
func show_arms(on: bool) -> void:
	weapon.visible = on
	if flesh:
		if on:
			flesh.keep(5)
		else:
			flesh.lose(5)

func both_hands() -> bool:
	return _grip > 0.5

func _pose(delta: float) -> void:
	flinch += delta
	_clock += delta
	if not alive() and knock.length_squared() > 0.01:
		position += knock * delta
		knock *= exp(-7.0 * delta)
	_ground(delta)
	if gear:
		gear.tick(self, delta)
	if state == "dead":
		_die_on(delta)
		return
	var p := _stance()
	_no_stride()
	var free := move == "" and guard == "" and state not in ["down", "yield"] and not mounted
	_strides = move_toward(_strides, 1.0 if free else 0.0, delta * 7.0)
	_walking(p)
	_mood(p)
	if state == "flee":
		_flail(p)
	elif state == "cheer":
		var pump := sin(_clock * 6.0 + nerve * 9.0)
		p[RX] = -2.75 + pump * 0.25
		p[RZ] = -0.25
		p[WP] = -1.5 + pump * 0.2
		p[HEADX] -= 0.2
		p[DROP] += maxf(0.0, pump) * 0.05
	elif state == "yield" and not mounted:
		# on his knees, empty hands up
		p[DROP] = -0.45
		p[HIP0] = 0.0
		p[HIP1] = 0.0
		p[KNEE0] = 1.55
		p[KNEE1] = 1.55
		p[LEAN] = 0.12
		p[HEADX] = 0.45
		p[RX] = -2.5
		p[LX] = -2.5
		p[RB] = 1.3
		p[LB] = 1.3
	var rate := 9.0
	if state == "yield":
		rate = 2.5 + nerve * 3.0
	if _near and not mounted and (state == "duel" or state == "wait") and move == "" and guard == "":
		_footwork(p)
	if move != "":
		_attack_pose(p)
		rate = 28.0
		if not mounted:
			hip_twist = _now[TWIST] * 0.35
	if guard != "":
		_guard_pose(p, delta)
		rate = 24.0
	if state == "down":
		_down_pose(p, delta)
		_pullup_reach(p)
		_pulling_up = false
		rate = 18.0
	elif not mounted and move == "" and guard == "":
		_pulling_up = _care_pose(p)
	else:
		_pulling_up = false
	if move == "":
		_stepped = 0.0
	if mounted:
		_charge_sound()
	_apply(p, delta, rate)
	if gear:
		gear.after(self)

func _charge_sound() -> void:
	if run_up > 0.8 and not _charging:
		_charging = true
		if fx:
			fx.sound("charge", position)
	elif run_up <= 0.0:
		_charging = false

# ---------------------------------------------------------------- dying
func _die_on(delta: float) -> void:
	_no_stride()
	var p := _from.duplicate()
	if stumble > 0.0:
		# hit, not yet fallen: reels about clutching at it
		stumble -= delta
		walk += delta * 5.0
		p = _stance()
		var s := sin(walk)
		p[HIP0] = -s * 0.45
		p[HIP1] = s * 0.45
		p[KNEE0] = 0.3 + maxf(0.0, cos(walk + 0.5)) * 0.8
		p[KNEE1] = 0.3 + maxf(0.0, -cos(walk + 0.5)) * 0.8
		p[LEAN] = 0.5 + s * 0.15
		p[TWIST] = sin(_clock * 3.1) * 0.35
		p[HEADX] = 0.45
		p[LX] = -0.8
		p[LY] = -0.9
		p[RX] = -0.1
		p[RZ] = -0.45
		p[WP] = 1.2
		p[DROP] = -0.12
		rotation.y += sin(_clock * 2.3) * delta * 1.2
		position -= global_basis.z.normalized() * delta * 0.5
		_drip(delta)
		_apply(p, delta, 9.0)
		return
	dead_t += delta * _fall_pace
	if not mounted:
		rotation.y = lerp_angle(rotation.y, _fall_yaw, 1.0 - exp(-14.0 * delta))
	var keys: Array = DEATHS[death]
	var last: float = keys[keys.size() - 1][0]
	_keyed(p, keys, minf(dead_t, last), last)
	p[BROLL] *= side
	p[BPITCH] += side * spin * 0.05
	p[LUNGE] = 0.0
	p[EXT] = 0.0
	if dead_t < 0.8:
		_fall_yaw += spin * delta
	# no two lie the same way
	var loose := smoothstep(0.1, 0.9, dead_t)
	p[RZ] += _sprawl[0] * 0.5 * loose
	p[LZ] += _sprawl[1] * 0.5 * loose
	p[HIP0] += _sprawl[2] * 0.3 * loose
	p[HIP1] += _sprawl[3] * 0.3 * loose
	p[KNEE0] += maxf(0.0, _sprawl[4]) * 0.8 * loose
	p[HEADY] += _sprawl[5] * 0.7 * loose
	p[TWIST] += _sprawl[0] * 0.25 * loose
	if not _landed and dead_t > last * 0.8 and _air <= 0.05:
		_landed = true
		_splash()
	if crawl > 0.0 and dead_t > last:
		# not dead yet: drags himself off, slower and slower
		crawl -= delta
		var go := clampf(crawl / 3.0, 0.0, 1.0)
		var pull := sin(_clock * 3.0)
		p[BPITCH] = 1.54
		p[BROLL] = pull * 0.12
		p[DROP] = 0.14
		p[HEADX] = -0.5 * go
		p[HEADY] = 0.0
		p[LEAN] = -0.18 * go
		p[RB] = 0.7 + pull * 0.6
		p[LB] = 0.7 - pull * 0.6
		p[RX] = -2.4 - pull * 0.55
		p[RZ] = -0.3
		p[LX] = -2.4 + pull * 0.55
		p[LZ] = 0.3
		p[HIP0] = -maxf(0.0, pull) * 0.6
		p[KNEE0] = maxf(0.0, pull) * 1.2
		p[HIP1] = -maxf(0.0, -pull) * 0.6
		p[KNEE1] = maxf(0.0, -pull) * 1.2
		position += global_basis.z.normalized() * delta * 0.35 * go * (0.3 + absf(pull))
		_drip(delta)
	if mounted:
		_horse_down(p, delta)
		if dead_t > last + 1.5:
			settled = true
		return
	_apply(p, delta, 16.0)
	if dead_t > last + 0.8 and crawl <= 0.0 and knock.length_squared() < 0.02 and _air <= 0.0 and absf(_lift - _lift_to) < 0.02:
		settled = true

func _drip(delta: float) -> void:
	_smear -= delta
	if _smear <= 0.0 and fx:
		_smear = 0.35
		fx.stain(position + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), randf_range(0.18, 0.35))

# he hits the ground
func _splash() -> void:
	if fx == null or torso == null:
		return
	var at := torso.global_position
	fx.stain(at, randf_range(0.55, 1.0))
	fx.burst(Vector3(at.x, World.ground(at.x, at.z) + 0.15, at.z), Vector3.UP, 6, Color(0.5, 0.02, 0.02), 2.0, 0.025)
	fx.thud(at, mass)
	_givev.y += 1.0
	if not mounted:
		_come_to_rest(at)

# on top of whoever got there first, propped by what is under head and feet
func _come_to_rest(chest: Vector3) -> void:
	var along := head.global_position - body.global_position
	if absf(along.y) > 0.9:
		return        # still on his knees
	along.y = 0.0
	along = along.normalized()
	var hips := body.global_position + along * 0.9
	var top := fx.pile_at(hips + along * 0.55)
	var mid := fx.pile_at(hips)
	var foot := fx.pile_at(hips - along * 0.55)
	_lift_to = minf(maxf(mid, (top + foot) * 0.5), 0.9)
	_tilt_to = clampf(atan((top - foot) / 1.1), -0.5, 0.5)
	_tilt_on = (basis.inverse() * along).cross(Vector3.UP).normalized()
	if mid > 0.3:
		# too high to stay: he slides off the side
		var off := along.cross(Vector3.UP)
		if fx.pile_at(hips + off * 0.6) > fx.pile_at(hips - off * 0.6):
			off = -off
		knock += off * 1.4
		_lift_to *= 0.7
	for at: Vector3 in [hips - along * 0.5, hips, hips + along * 0.45]:
		fx.heap(at, _lift_to + 0.2)

func _horse_down(p: PackedFloat32Array, delta: float) -> void:
	var w := 1.0 - exp(-12.0 * delta)
	# front legs fold first, then it rolls onto its side
	var buckle := smoothstep(0.0, 0.35, dead_t)
	var roll := smoothstep(0.25, 0.95, dead_t)
	roll *= roll
	body.rotation.x = lerp_angle(body.rotation.x, 0.4 * buckle * (1.0 - roll), w)
	body.rotation.z = lerp_angle(body.rotation.z, side * 1.5 * roll, w)
	body.position = body.position.lerp(Vector3(0, -0.28 * buckle * (1.0 - roll) + 0.3 * roll, 0), w)
	var kick := maxf(0.0, 1.0 - dead_t / 2.2)
	for i in 4:
		var front := i % 2 == 1
		var fold := (-1.3 if front else 0.0) * buckle * (1.0 - roll) + (-0.5 if front else 0.4) * roll
		hooves[i].rotation.x = lerp_angle(hooves[i].rotation.x, fold + sin(_clock * 11.0 + i * 2.1) * 0.6 * kick * roll, w)
		var tuck := (1.9 if front else -0.9) * buckle * (1.0 - roll) + (0.8 if front else -0.6) * roll
		hocks[i].rotation.x = lerp_angle(hocks[i].rotation.x, tuck, w)
	if _rider == null:
		return
	# over the horse's head, in an arc, and lands on his face or his back
	var t := clampf(dead_t / 0.75, 0.0, 1.0)
	var flip := 1.55 if spin > -0.3 else -1.55
	_rider.position = Vector3(side * -0.5 * t, lerpf(seat, 0.16, t) + sin(t * PI) * 0.75, t * 1.1)
	_rider.rotation = Vector3(flip * smoothstep(0.0, 1.0, t), spin * t, side * 0.25 * t)
	for i in 2:
		legs[i].position = legs[i].position.lerp(Vector3(0.11 * (i * 2 - 1), 0, 0), w)
		legs[i].rotation = legs[i].rotation.lerp(Vector3(-0.35 * i, 0, (i * 2 - 1) * 0.12), w)
		knees[i].rotation.x = lerp_angle(knees[i].rotation.x, 0.4 + 0.5 * i, w)
	torso.position = torso.position.lerp(Vector3.ZERO, w)
	torso.rotation = torso.rotation.lerp(Vector3.ZERO, w)
	head.rotation = head.rotation.lerp(Vector3(0.2, side * 0.6, 0), w)
	arm_r.rotation = arm_r.rotation.lerp(Vector3(-2.4 + 1.6 * t, 0, -0.9), w)
	arm_l.rotation = arm_l.rotation.lerp(Vector3(-2.1 + 1.4 * t, 0, 0.9), w)
	if t >= 1.0 and not _landed:
		_landed = true
		_splash()

func drop_weapon() -> Node3D:
	if _dropped or not armed:
		return null
	_dropped = true
	_let_go(weapon, "w_", 5)
	return weapon

# what leaves him stops being part of his one mesh and becomes a thing by itself on its own joint
func _let_go(from: Node3D, starts: String, part: int, joint_name := "") -> void:
	if flesh == null:
		return
	for p: String in wears:
		if p.begins_with(starts):
			var thing := MeshInstance3D.new()
			thing.mesh = Men.loose(p, joint_name)
			from.add_child(thing)
			thing.set_instance_shader_parameter("state", Vector4(flesh.state.x, 0, flesh.state.z, 0))
	flesh.lose(part)

# ---------------------------------------------------------------- onto the joints
# how a damped spring moves in one step: [x from x, x from v, v from x, v from v]
static func _spring(w: float, z: float, delta: float) -> Vector4:
	var wd := w * sqrt(1.0 - z * z)
	var e := exp(-z * w * delta)
	var c := cos(wd * delta) * e
	var s := sin(wd * delta) * e / wd
	return Vector4(c + z * w * s, s, -w * w * s, c - z * w * s)

func _apply(p: PackedFloat32Array, delta: float, rate: float) -> void:
	var w := 1.0 - exp(-rate * delta)
	# joints have momentum: a heavy man is slow to start and swings on past the mark
	var z := 0.92 if state == "dead" else clampf(1.12 - mass * 0.34, 0.55, 0.85)
	var sp := _spring(rate * 1.7 / sqrt(mass), z, delta)
	for n in SIZE:
		var off := _now[n] - p[n]
		var v := _speed[n]
		_speed[n] = sp.z * off + sp.w * v
		_now[n] = p[n] + sp.x * off + sp.y * v
	var q := _now
	torso.rotation = Vector3(q[LEAN], q[TWIST], 0)
	torso.position.y = seat + sin(_clock * 2.0 + nerve * 7.0) * 0.008
	head.rotation = Vector3(q[HEADX] - q[LEAN] * 0.6, q[HEADY] - q[TWIST] * 0.6, 0)
	# the pose says where the hand goes; the shoulder makes up for the elbow
	arm_r.basis = Basis.from_euler(Vector3(q[RX], q[RY], q[RZ])) * Basis(Vector3.RIGHT, _swivel(q[RB]))
	arm_l.basis = Basis.from_euler(Vector3(q[LX], q[LY], q[LZ])) * Basis(Vector3.RIGHT, _swivel(q[LB]))
	elbow_r.rotation = Vector3(-q[RB], 0, 0)
	elbow_l.rotation = Vector3(-q[LB], 0, 0)
	if not _dropped:
		# the weapon is aimed from the chest, whatever the arm is doing
		var chain := arm_r.basis * elbow_r.basis
		var n: Node = weapon.get_parent()
		if n != elbow_r:
			chain = Basis.IDENTITY
			while n != torso and n is Node3D:
				chain = (n as Node3D).basis * chain
				n = n.get_parent()
		var aim := chain.orthonormalized().inverse() * Basis.from_euler(Vector3(q[WP], q[WY], 0))
		if state == "dead" and stumble <= 0.0:
			# the wrist goes slack: the weapon falls in line with the arm
			aim = weapon.basis.orthonormalized().slerp(Basis.from_euler(Vector3(PI / 2, 0, 0)), w * 0.5)
		weapon.basis = aim
		weapon.position = Sinew.grip(Sinew.fist(aim.z, -1.0), -1.0) + aim.z * q[EXT]
	if shield_node and alive():
		# the shield stays square to the front, and only tips to cover the head
		var held := arm_l.basis * elbow_l.basis
		var m: Node = shield_node.get_parent()
		if m != elbow_l:
			held = Basis.IDENTITY
			while m != torso and m is Node3D:
				held = (m as Node3D).basis * held
				m = m.get_parent()
		var undo := held.orthonormalized().inverse()
		var kick := Basis.from_euler(_shove_tilt)
		var guard_b := undo * Basis.from_euler(Vector3(minf(0.0, q[LX] + 1.25), 0, 0)) * kick
		var guard_p := Vector3(_shield_at.x, _shield_at.y, 0) + undo * Vector3(0, 0, _shield_at.z - _shove * 0.18)
		if state == "down":
			# keep the shield strapped naturally along the forearm instead of flipping flat over his chest
			var down_w := smoothstep(0.0, 0.22, down_t) * (1.0 - smoothstep(maxf(down_len - 0.55, 0.9), down_len, down_t))
			shield_node.basis = guard_b.orthonormalized().slerp(Basis.from_euler(_shield_rot), down_w)
			shield_node.position = guard_p.lerp(_shield_at, down_w)
		else:
			shield_node.basis = guard_b
			shield_node.position = guard_p
	if mounted:
		var gallop := clampf(_gait, 0.0, 2.0) * 0.45
		var rear := clampf(-q[BPITCH] / 0.5, 0.0, 1.0)
		for i in 4:
			var h := sin(walk * 2.0 + [0.0, 2.6, 0.5, 3.1][i]) * gallop
			if i % 2 == 1:
				h -= rear * (1.0 + sin(_clock * 14.0 + i) * 0.4)
			hooves[i].rotation.x = lerp_angle(hooves[i].rotation.x, h, w)
			# each leg folds as it comes forward: fore knees back, hind hocks the other way
			var lift := maxf(0.0, -cos(walk * 2.0 + [0.0, 2.6, 0.5, 3.1][i])) * gallop * 1.5
			var fold := lift + rear * 1.5 if i % 2 == 1 else -lift * 0.7 - rear * 0.4
			hocks[i].rotation.x = lerp_angle(hocks[i].rotation.x, fold, w)
		for i in 2:
			# long in the stirrup, as men rode who meant to stay on
			legs[i].rotation = Vector3(-0.77, (i * 2 - 1) * 0.647, 0)
			knees[i].rotation = Vector3(0.554, 0, 0)
	else:
		var step := _stride_on * _strides * (1.0 - _braking) if alive() else 0.0
		for i in 2:
			legs[i].rotation = Vector3(lerpf(q[HIP0 + i * 2], hip_at[i], step), 0, out_at[i] * step)
			knees[i].rotation = Vector3(lerpf(q[KNEE0 + i * 2], knee_at[i], step), 0, 0)
			heel[i] *= step
			toe_down[i] *= step
		hop *= step
	var turn := Basis.from_euler(Vector3(q[BPITCH], 0, q[BROLL]))
	# a horse rears about its hind feet
	var pivot := Vector3(0, 0, -0.55) if mounted else Vector3.ZERO
	body.basis = turn
	body.position = Vector3(sway if alive() else 0.0, q[DROP], q[LUNGE]) + pivot - turn * pivot
	_ride_the_blow(delta)
	if _aim_w > 0.0:
		_strike_home()
	if (like == "pike" or like == "halberd") and far_enough():
		_hold_shaft(delta)

func far_enough() -> bool:
	return position.distance_squared_to(eye) < 2500.0

# everything laid over the pose: the shake of a blow, flight, the heap he lies on
func _ride_the_blow(delta: float) -> void:
	_shove = maxf(0.0, _shove - delta * 3.0)
	_shove_tilt = _shove_tilt.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	if _air_v != 0.0 or _air > 0.0:
		_air += _air_v * delta
		_air_v -= 11.0 * delta
		if _air <= 0.0:
			_air = 0.0
			_air_v = 0.0
		body.position.y += _air
	if _lift_to > 0.0 or _tilt_to != 0.0:
		var ease := 1.0 - exp(-7.0 * delta)
		_lift = lerpf(_lift, _lift_to, ease)
		_tilt = lerpf(_tilt, _tilt_to, ease)
		body.position.y += _lift / scale.y
		if _tilt_on.length_squared() > 0.5:
			body.basis = Basis(_tilt_on, _tilt) * body.basis
	elif alive() and not mounted and fx and _near and state != "down" and (_lift > 0.01 or _gait > 0.05):
		# picking a way over the fallen
		_lift = lerpf(_lift, fx.pile_at(position) * 0.6, 1.0 - exp(-8.0 * delta))
		body.position.y += _lift
	if _jar.length_squared() + _jarv.length_squared() + _give.length_squared() + _givev.length_squared() + _sag.length_squared() < 0.0004:
		return
	var m := _spring(13.0 / sqrt(mass), 0.38, delta)
	var j := _jar
	_jar = (j * m.x + _jarv * m.y).limit_length(1.1)
	_jarv = j * m.z + _jarv * m.w
	var g := _give
	_give = (g * m.x + _givev * m.y).limit_length(0.4)
	_givev = g * m.z + _givev * m.w
	var k := _sag
	_sag = Vector2(clampf(k.x * m.x + k.y * m.y, -0.15, 0.55), k.x * m.z + k.y * m.w)
	torso.rotation += _jar
	# the head lags behind and whips after
	head.rotation += Vector3(_jar.x * 0.5 + _jarv.x * 0.035, _jar.y * 0.4, _jar.z * 0.7 + _jarv.z * 0.03)
	if state != "dead":
		arm_r.rotation.z -= absf(_jar.y) * 0.5 + maxf(0.0, -_jar.x) * 0.6
		arm_l.rotation.z += absf(_jar.y) * 0.5 + maxf(0.0, -_jar.x) * 0.6
	body.position += _give
	if not mounted and state != "dead":
		var bend := maxf(_sag.x, 0.0)
		body.position.y -= bend * 0.35
		for i in 2:
			legs[i].rotation.x -= bend * 0.9
			knees[i].rotation.x += bend * 1.8

static func _swivel(bend: float) -> float:
	return atan2(FORE * sin(bend), UPPER + FORE * cos(bend))

# the left hand really is on the shaft: work the shoulder and elbow back from it
func _hold_shaft(delta: float) -> void:
	var want := 0.0 if _dropped or _pulling_up or state in ["dead", "flee", "cheer", "down", "yield"] else 1.0
	_grip = move_toward(_grip, want, delta * 6.0)
	if _grip <= 0.0 or _dropped:
		return
	var held := arm_r.transform * elbow_r.transform * weapon.transform
	var along := held.basis.z.normalized()
	var at := arm_l.position
	var to := Vector3.ZERO
	for g: float in [0.75, 0.6, 0.45, 0.3, 0.15]:
		to = held.origin + along * g - at
		if to.length() < UPPER + FORE - 0.03:
			break
	var far := clampf(to.length(), 0.12, UPPER + FORE - 0.01)
	var bend := PI - acos(clampf((UPPER * UPPER + FORE * FORE - far * far) / (2.0 * UPPER * FORE), -1.0, 1.0))
	var y := -to.normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	var hold := Basis(x, y, x.cross(y)) * Basis(Vector3.RIGHT, _swivel(bend))
	arm_l.basis = arm_l.basis.orthonormalized().slerp(hold.orthonormalized(), _grip)
	elbow_l.rotation.x = lerpf(elbow_l.rotation.x, -bend, _grip)
