# One soldier: an adult-proportioned low-poly figure posed by code, and the mind
# that drives it.
class_name Unit
extends Figure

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

# A pose is one flat row of numbers. Everything on screen is eased toward such a
# row, so no change of mind, blow or death can snap a man from one shape to another.
# R*/L* right and left arm, WP/WY where the weapon points (pitch, + is down; yaw,
# + is his left), HIP/KNEE per leg (0 is the right), B* the whole body, EXT how far
# the shaft has slid through the hands, RB/LB how bent each elbow is.
const UPPER := 0.254      # shoulder to elbow
const FORE := Sinew.GRIP   # elbow to the middle of the fist
enum { RX, RY, RZ, LX, LY, LZ, WP, WY, LEAN, TWIST, HEADX, HEADY, HIP0, KNEE0, HIP1, KNEE1, BPITCH, BROLL, DROP, LUNGE, EXT, RB, LB, SIZE }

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

# Shafts held in one hand beside a shield: gripped a third of the way up, point first, the butt behind the elbow.
const SPEARS := ["spearman", "heavy_spear", "netman"]
const CHOKE := {"spearman": -0.62, "heavy_spear": -0.75, "netman": -0.5}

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
static var now := 0.0             # the battle's clock, for men who move together

var team := 0
var kind := "sword"
var like := "sword"     # whose body and moves he has
var shots := 0
var hidden := false     # standing still among trees
var duck := false       # told to hold, and arrows are coming
var form := ""
var depth := 0.0        # how far behind the middle of his company he belongs
var form_until := 0.0
var watch := Vector3.ZERO   # the way he was told to face while he holds; none: towards whoever is nearest
var step := Vector3.INF     # the gap before him that he is to fill
var missed := false         # he has left the line and somebody has been told to fill it
var feign_until := 0.0  # until then his flight is a trick
var charge_of := ""     # the friends he was told to guard
var number := 0         # his place in the roll of both armies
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
var lane := 0.0             # the file he marches in until the enemy is close
var slide := Vector3.ZERO   # way round the friend in front of him; ZERO is none
var every := 8              # ticks between one look about him and the next
var was_at := Vector3.ZERO  # where he stood last tick, to lead a shot
var order := ""
var goal := Vector3.ZERO    # where a "move" order sends him
var kills := 0
var hunt_wing := ""      # and in which part of their line, as his own general sees it
var hunt := ""          # the kind of enemy he was told to go for
var k: Dictionary
var _at_arm := 1.5         # reach, range and whether he ever runs out, out of k: asked all the time
var _at_range := 0.0
var _endless := true
var hp := 100.0
var nerve := 0.5
var runs := 0        # how often he has run for his life
var morale := 0.75
var stamina := 1.0
var state := "hold"
var safe := false         # out of the fight under the accord: a prisoner, or in a tent nobody may touch
var timer := 0.0
var cooldown := 0.0
var strike := -1.0
var swing := 9.0        # seconds since the last blow of his began
var flinch := 9.0
var walk := 0.0
var moving: float:         # 1 is a walk; the dust and footsteps read this
	get: return _gait
var target: Unit = null
var attackers := 0
var allies := 0
var foes := 0
var run_up := 0.0       # seconds of gallop behind a charge
var fx: Fx

var move := ""          # the blow he is in the middle of
var move_hit := 0.5     # its seconds to contact
var expect_block := false
var blocked := false
var guard := ""         # "high", "front", "left" or "right"
var guard_t := 0.0
var guard_hit := 0.0
var knock := Vector3.ZERO
var hit_dir := Vector3.BACK   # which way the last blow drove him, in his own frame
var hit_size := 0.0
var down_t := 0.0
var down_len := 2.0

var death := ""
var dead_t := 0.0
var crawl := 0.0        # seconds he still drags himself along after falling
var stumble := 0.0      # seconds he still reels about before falling
var side := 1.0
var spin := 0.0
var settled := false

var _now := PackedFloat32Array()
var _speed := PackedFloat32Array()   # how fast each joint is moving
var _gait := 0.0
var _was := Vector3.INF
var _ahead := 0.0          # ground speed forward and to his left, m/s
var _aside := 0.0
var _turn := 0.0
# the stride, worked out afresh each frame and laid over the pose without the joints' lag. Looks only.
var hip_at := [0.0, 0.0]     # thigh and knee of each leg while he steps
var knee_at := [0.0, 0.0]
var out_at := [0.0, 0.0]     # and how far the leg is out to the side
var heel := [0.0, 0.0]       # how far the heel is off the ground, m
var toe_down := [0.0, 0.0]   # tip of the foot: + is toes down
var hop := 0.0               # off the ground between two running steps
var hip_twist := 0.0         # his hips turn against his shoulders
var sway := 0.0              # weight over the foot that bears him
var _strides := 0.0          # how much of his legs the stride has
var _stride_on := 0.0
var _braking := 0.0          # pulling up: the braced pose takes the legs back
var _yaw_was := INF
var _yawing := 0.0           # how fast he is turning, rad/s
const THIGH := 0.431
const SHIN := 0.438
const REACH_LEG := 0.868
const PACE := 0.82           # ground a walking foot covers while it bears him, m
const BOUND := 0.86          # and a running one
const NONE := {}
var _clock := 0.0
var _swung := false
var _charging := false
var _landed := false
var _smear := 0.0
var _dropped := false
var _rider: Node3D
var _from := PackedFloat32Array()   # how he stood when the blow that killed him came
var _shield_at := Vector3.ZERO
var _grip := 0.0         # how firmly the left hand holds the shaft
# all below is looks only
var hit_how := ""          # what last landed on him, and how high (combat says)
var hit_y := 1.1
var mass := 1.0
var _quirk := 0.0          # his own habits
var _blows := 0
var _near := true
var _wait := 0.0           # time owed to a man too far off to pose every frame
var _jar := Vector3.ZERO   # pitch, twist, roll still shaking from a blow
var _jarv := Vector3.ZERO
var _give := Vector3.ZERO  # how far the blow has carried his body off his feet's spot
var _givev := Vector3.ZERO
var _sag := Vector2.ZERO   # knees buckling: how much, how fast
var _shove := 0.0          # his shield or guard knocked back
var _shove_tilt := Vector3.ZERO   # shield rotational kick from a blocked blow
var _hurt := ""            # where the worst of it is
var _aim_w := 0.0          # how surely the weapon is on its mark
var _aim_at := Vector3.ZERO
var _aim_deep := 0.0
var _stepped := 0.0
var _met := false
var _accel := 0.0
var _face_down := false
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

# he has something to shoot or throw
func shoots() -> bool:
	return _at_range > 0.0 and (shots > 0 or _endless)

# down behind his shield, or behind a friend's
func ducks() -> bool:
	return duck and state in ["hold", "wait"]

func reach() -> float:
	return _at_range if shoots() else _at_arm

func feigning() -> bool:
	return feign_until > 0.0

# Nothing here is left to luck. A man who stops four blows in five stops exactly
# that many: each chance adds up until it comes due, and then it happens.
const GOLD := 0.6180339887
var _owing := {}
var _turns := 0
func due(what: String, chance: float) -> bool:
	var sum: float = _owing.get(what, fposmod(number * GOLD, 1.0)) + chance
	_owing[what] = sum - 1.0 if sum >= 1.0 else sum
	return sum >= 1.0

# somewhere from a to b, a different place each time, evenly spread
func vary(a: float, b: float) -> float:
	_turns += 1
	return lerpf(a, b, fposmod(number * 0.7548776662 + _turns * GOLD, 1.0))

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

func die(how: String, away: Vector3) -> void:
	state = "dead"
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
func _stance() -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(SIZE)
	p[RX] = -0.25
	p[RZ] = -0.12
	p[LX] = -0.2
	p[LZ] = 0.12
	p[WP] = -0.4
	p[LEAN] = 0.05
	p[RB] = 0.5
	p[LB] = 0.45
	var fighting := state in ["duel", "strike", "wait", "laststand", "waver"]
	match like:
		"pike":
			p[RX] = -0.35
			p[RB] = 1.0
			p[WP] = -1.45
			if fighting or state == "brace":
				p[RX] = -0.5
				p[WP] = -0.02 if fighting else 0.12
				p[LX] = -1.15
				p[LY] = -0.35
				p[TWIST] = -0.2
		"halberd":
			p[RX] = -0.6
			p[RB] = 0.9
			p[LX] = -0.9
			p[LY] = -0.5
			p[WP] = -0.95 if not fighting else -0.45
		"archer":
			p[WP] = 0.1
		_:
			if fighting:
				p[RX] = -0.6
				p[RB] = 1.25
				p[WP] = -1.05
				p[TWIST] = -0.15
			if kind in SPEARS:
				p[EXT] = CHOKE[kind]
				var close_foe := target != null and target.alive() and position.distance_squared_to(target.position) < 81.0
				if fighting or state == "brace" or foes > 0 or close_foe:
					p[RX] = -0.34
					p[RZ] = -0.18
					p[RB] = 1.15
					p[WP] = -0.04
					p[WY] = (fposmod(_quirk * 9.7, 1.0) - 0.5) * 0.08
					p[TWIST] = -0.22
				else:      # carried sloped forward at the shoulder
					p[RX] = -0.4
					p[RB] = 1.1
					p[WP] = -1.12
	if shield_node and state not in ["flee", "cheer", "yield"]:
		p[LX] = -0.75 if not fighting else -1.05
		p[LY] = -0.2
		p[LB] = 0.95
	if fighting and not mounted:
		# feet apart, weight low
		p[HIP1] = -0.3
		p[KNEE1] = 0.35
		p[HIP0] = 0.2
		p[KNEE0] = 0.25
		p[DROP] = -0.04
		p[LEAN] = 0.14
		# some stand wide and low, some upright, some with the other foot forward
		var wide := fposmod(_quirk * 7.3, 1.0)
		p[HIP1] -= wide * 0.22
		p[HIP0] += wide * 0.18
		p[KNEE1] += wide * 0.3
		p[DROP] -= wide * 0.05
		p[WP] += (fposmod(_quirk * 13.7, 1.0) - 0.5) * (0.4 if kind not in SPEARS else 0.16)
		p[TWIST] += (fposmod(_quirk * 3.9, 1.0) - 0.5) * 0.3
		if wide < 0.2 and not shield_node:
			p[HIP0] = -0.3
			p[HIP1] = 0.22
	if state == "laststand" and not mounted:
		# unmistakable defiant silhouette from wide camera: planted wide, weapon raised high
		p[HIP1] = -0.52
		p[KNEE1] = 0.58
		p[HIP0] = 0.44
		p[KNEE0] = 0.42
		p[DROP] = -0.12
		p[LEAN] = 0.20 + sin(_clock * 6.5 + _quirk * TAU) * 0.025
		p[TWIST] = -0.28 + sin(_clock * 3.2 + _quirk * TAU) * 0.05
		p[HEADX] = -0.22
		if like == "pike":
			p[RX] = -0.65
			p[WP] = -0.12
			p[RB] = 0.9
		elif like == "halberd":
			p[RX] = -2.15
			p[RZ] = -0.32
			p[RB] = 0.55
			p[WP] = -0.95
			p[LX] = -1.65
			p[LY] = -0.45
		else:
			p[RX] = -2.35
			p[RZ] = -0.55
			p[RB] = 0.45
			p[WP] = -1.35 if kind not in SPEARS else 0.1      # overhand, point at them
		if shield_node:
			p[LX] = -1.32
			p[LY] = -0.30
			p[LB] = 0.68
	elif not mounted and form != "" and state not in ["flee", "cheer", "yield", "down"]:
		_formation_pose(p)
	if ducks():
		_duck_pose(p)
	elif not mounted and state in ["march", "form", "hold", "wait"]:
		_brace_pose(p)
		if _near and state in ["form", "wait"]:
			_press_pose(p)
	return p

# Looks only. Behind a man who is fighting, he sets his shoulder to the back in front.
func _press_pose(p: PackedFloat32Array) -> void:
	var game := get_parent()
	if game == null or not "grid" in game or game.grid == null:
		return
	var ahead := basis.z.normalized()
	for i in game.grid.near(position, 1.5, team):
		var o: Unit = game.men[i]
		if o == self or not o.alive() or o.state not in ["duel", "strike"]:
			continue
		var to := o.position - position
		to.y = 0.0
		if to.dot(ahead) > 0.4 and absf(to.x * ahead.z - to.z * ahead.x) < 0.7:
			p[LEAN] = 0.3 + sin(_clock * 3.0 + _quirk * TAU) * 0.04      # the heave of the press
			p[DROP] = -0.09
			p[HIP1] = -0.55
			p[KNEE1] = 0.55
			p[HIP0] = 0.4
			p[KNEE0] = 0.3
			p[HEADX] = 0.1
			if shield_node:
				p[LX] = -1.35
				p[LB] = 0.6
			return

# Looks only. Long points come down as the enemy nears; men with a horse bearing down on them set their feet.
func _brace_pose(p: PackedFloat32Array) -> void:
	# coming up to a manned wall: shields go up
	var game := get_parent()
	if Siege.on and team == Siege.ATK and shield_node and state in ["march", "form"] and game != null and "siege" in game and game.siege != null:
		var out: float = position.z - World._keep_wall_z
		if out > 1.0 and out < 34.0:
			p[LX] = -2.55
			p[LY] = -0.3
			p[LB] = 0.45
			p[HEADX] = 0.3
			p[LEAN] += 0.12
			return
	if target == null or not target.alive():
		return
	var far := position.distance_to(target.position)
	if target.mounted and target.run_up > 0.2 and far < 14.0:
		p[DROP] = -0.14
		p[HIP1] = -0.62
		p[KNEE1] = 0.7
		p[HIP0] = 0.3
		p[KNEE0] = 0.45
		p[LEAN] = 0.26
		if shield_node:
			p[LX] = -1.3
			p[LY] = -0.4
			p[LB] = 0.75
		if like == "pike" or kind in SPEARS:
			p[RX] = -0.6
			p[WP] = 0.1
			p[RB] = 1.0
	elif (like == "pike" or kind in SPEARS) and far < 9.0:
		var down := clampf((9.0 - far) / 5.0, 0.0, 1.0)
		p[RX] = lerpf(p[RX], -0.55, down)
		p[WP] = lerpf(p[WP], -0.02, down)
		p[LEAN] += 0.1 * down

# low, head down, and whatever shield there is up in front of it
func _duck_pose(p: PackedFloat32Array) -> void:
	p[LEAN] = 0.24
	p[HEADX] = 0.32
	if shield_node:
		p[DROP] = -0.2
		p[HIP1] = -0.95
		p[KNEE1] = 1.0
		p[HIP0] = 0.05
		p[KNEE0] = 0.85
		p[LX] = -1.5
		p[LY] = -0.42
		p[LB] = 0.75
	else:
		p[DROP] = -0.43
		p[HIP1] = -1.42
		p[KNEE1] = 1.48
		p[HIP0] = 0.1
		p[KNEE0] = 1.55

# read-only visual rank inside tight formations (0 = front row, 1 = second, 2+ = rear)
func _form_rank() -> int:
	var game := get_parent()
	if game == null:
		return 0
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if grid_var == null or not (men_var is Array):
		return 0
	var fwd := basis.z.normalized()
	var ahead_n := 0
	for i in grid_var.near(position, 3.2, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.form == form:
			var to := o.position - position
			to.y = 0.0
			var along := to.dot(fwd)
			var side_d := absf(to.x * fwd.z - to.z * fwd.x)
			if along > 0.45 and side_d < 0.72:
				ahead_n += 1
	return ahead_n

# distinct silhouettes for wall, roof, hedge and ring
func _formation_pose(p: PackedFloat32Array) -> void:
	match form:
		"wall":
			p[HIP1] = -0.28
			p[KNEE1] = 0.30
			p[HIP0] = 0.18
			p[KNEE0] = 0.24
			p[DROP] = -0.04
			p[LEAN] = 0.16
			p[HEADX] = 0.14
			if shield_node:
				p[LX] = -1.20
				p[LY] = -0.22 if kind in SPEARS else -0.44
				p[LB] = 0.80
				p[RX] = -0.58 if kind in SPEARS else -0.78
				p[RZ] = -0.18 if kind in SPEARS else -0.06
				p[RB] = 1.12
				p[WP] = -0.04 if kind in SPEARS else -0.18
			elif like == "pike":
				p[RX] = -0.60
				p[WP] = -0.06
				p[RB] = 0.95
		"roof":
			var rk := _form_rank()
			p[DROP] = -0.06
			p[HIP1] = -0.28
			p[KNEE1] = 0.34
			p[HIP0] = 0.20
			p[KNEE0] = 0.26
			p[LEAN] = 0.14 if rk == 0 else 0.08
			p[HEADX] = 0.26
			# tucked weapons stay under the canopy
			p[RX] = -0.32
			p[RZ] = -0.14
			p[RB] = 1.15
			p[WP] = -0.08 if kind in SPEARS else 0.55
			if shield_node:
				if rk == 0:
					# front wall of shields locked tightly upright
					p[LX] = -1.24
					p[LY] = -0.34
					p[LZ] = 0.02
					p[LB] = 0.72
				else:
					# rear ranks hoist shields slightly angled forward like overlapping shingles
					p[LX] = -2.68
					p[LY] = -0.26
					p[LZ] = 0.06
					p[LB] = 0.26
		"hedge":
			var rk := _form_rank()
			if rk == 0:
				# front rank crouches braced, feet planted, shield pushed LEFT so spear clears rim
				p[DROP] = -0.10
				p[HIP1] = -0.58
				p[KNEE1] = 0.66
				p[HIP0] = 0.22
				p[KNEE0] = 0.42
				p[LEAN] = 0.22
				p[HEADX] = -0.06
				if shield_node:
					p[LX] = -1.04
					p[LY] = 0.16
					p[LZ] = 0.34
					p[LB] = 0.90
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.62
					p[RY] = -0.06
					p[RZ] = -0.34
					p[RB] = 1.05
					p[WP] = 0.12
					p[WY] = 0.0
			elif rk == 1:
				# second rank levels horizontally over front shoulders
				p[DROP] = -0.05
				p[HIP1] = -0.34
				p[KNEE1] = 0.38
				p[HIP0] = 0.22
				p[KNEE0] = 0.28
				p[LEAN] = 0.16
				if shield_node:
					p[LX] = -1.02
					p[LY] = 0.12
					p[LZ] = 0.26
					p[LB] = 0.90
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.96
					p[RZ] = -0.26
					p[RB] = 0.88
					p[WP] = -0.04
					p[WY] = 0.0
			else:
				# rear ranks angle points forward-upward (bristling schiltron, never vertical poles)
				p[DROP] = -0.03
				p[HIP1] = -0.26
				p[KNEE1] = 0.30
				p[HIP0] = 0.18
				p[KNEE0] = 0.22
				p[LEAN] = 0.12
				if shield_node:
					p[LX] = -1.02
					p[LY] = 0.10
					p[LZ] = 0.22
					p[LB] = 0.88
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.82
					p[RZ] = -0.22
					p[RB] = 0.82
					p[WP] = -0.58 if rk == 2 else -0.82
					p[WY] = 0.0
		"ring":
			var rk := _form_rank()
			p[DROP] = -0.04
			p[HIP1] = -0.28
			p[KNEE1] = 0.30
			p[HIP0] = 0.18
			p[KNEE0] = 0.24
			p[LEAN] = 0.16
			if shield_node:
				p[LX] = -1.10
				p[LY] = 0.02 if kind == "spearman" else -0.40
				p[LZ] = 0.16 if kind == "spearman" else 0.0
				p[LB] = 0.84
			if like == "pike" or kind in SPEARS:
				p[RX] = -0.78
				p[RZ] = -0.26
				p[RB] = 0.92
				p[WP] = 0.04 if rk == 0 else -0.38

# how much of the cycle each foot is on the ground: most of it at a walk, little of it at a run
func _duty(run: float) -> float:
	return lerpf(0.62, 0.36, run)

# ground covered in one whole cycle, so that a bearing foot stays where it was put
func _cycle() -> float:
	var run := clampf((_gait - 1.0) / 0.45, 0.0, 1.0)
	var bear := lerpf(PACE, BOUND, run) * clampf(0.45 + 0.55 * _gait, 0.5, 1.0)
	return bear / _duty(run) * scale.y * (0.95 + _quirk * 0.1)

# thigh and knee that put the ankle so far ahead of the hip and so far under it
func _leg_to(i: int, ahead: float, under: float) -> void:
	var far := clampf(Vector2(ahead, under).length(), 0.3, REACH_LEG)
	var fold := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - far * far) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var lift := acos(clampf((THIGH * THIGH + far * far - SHIN * SHIN) / (2.0 * THIGH * far), -1.0, 1.0))
	hip_at[i] = -(atan2(ahead, under) + lift)
	knee_at[i] = fold

# Where each foot is: set down in front, left where it is while he passes over it,
# rolled off the toe and swung through. The knees follow from that.
func _stride(limp: float) -> void:
	var run := clampf((_gait - 1.0) / 0.45, 0.0, 1.0)
	var go := smoothstep(0.03, 0.22, _gait)
	var spin_step := smoothstep(0.7, 2.2, absf(_yawing)) * (1.0 - go)
	_stride_on = maxf(go, spin_step)
	if _stride_on <= 0.0:
		return
	var duty := _duty(run)
	var bear := _cycle() * duty / scale.y * go
	var v := maxf(sqrt(_ahead * _ahead + _aside * _aside), 0.001)
	var way := -1.0 if _ahead < -0.1 else 1.0
	var fore := _ahead / v * way
	var across := _aside / v * way
	var ahead := [0.0, 0.0]
	var up := [0.0, 0.0]
	var reach := [1.0, 1.0]        # the lowest the hips must be for this foot
	for i in 2:
		var c := fposmod(walk / TAU - 0.25 + 0.5 * i, 1.0)
		var z := 0.0
		if c < duty:
			var t := c / duty
			z = bear * (0.5 - t)
			# the heel comes down first and leaves first
			var off := smoothstep(0.62, 1.0, t)
			heel[i] = off * lerpf(0.09, 0.12, run) * go
			toe_down[i] = (off * 0.75 - (1.0 - smoothstep(0.0, 0.22, t)) * 0.28 * (1.0 - run)) * go
			up[i] = heel[i]
			reach[i] = up[i] + sqrt(maxf(REACH_LEG * REACH_LEG - pow(z * fore, 2.0), 0.09))
		else:
			var t := (c - duty) / (1.0 - duty)
			var e := t * t * (3.0 - 2.0 * t)
			z = bear * (e - 0.5)
			var high := lerpf(0.11, 0.38, run) * (limp if i == 1 else 1.0) * (1.0 - spin_step * 0.4)
			up[i] = sin(PI * pow(t, lerpf(0.9, 0.7, run))) * high * maxf(go, spin_step) + 0.09 * (1.0 - smoothstep(0.0, 0.3, t)) * go
			heel[i] = 0.0
			toe_down[i] = lerpf(0.75, -0.28 * (1.0 - run), smoothstep(0.0, 0.85, t)) * go
		ahead[i] = z
	# a running man sinks into each step; a walking one is highest passing over his foot
	var hips := minf(REACH_LEG - lerpf(0.012, 0.075, run) * go, minf(reach[0], reach[1]))
	for i in 2:
		_leg_to(i, ahead[i] * fore, hips - up[i])
		out_at[i] = atan2(ahead[i] * across, hips)
	var c0 := fposmod(walk / TAU - 0.25, 1.0)
	# off the ground between the steps of a run
	var half := fposmod(c0, 0.5)
	hop = sin(PI * clampf((half - duty) / maxf(0.5 - duty, 0.01), 0.0, 1.0)) * 0.07 * run * go
	var bearing := sin(TAU * (c0 - duty * 0.5 + 0.25))
	sway = -bearing * 0.028 * go * (1.0 - run)
	hip_twist = cos(TAU * c0) * (0.11 + 0.07 * run) * go * fore

func _walking(p: PackedFloat32Array) -> void:
	var limp := 1.0 - 0.5 * clampf(1.0 - hp / (k.hp * 0.5), 0.0, 1.0)
	var run := clampf(_gait - 1.0, 0.0, 1.0) * (1.0 if _ahead > 0.0 else 0.0)
	var on := smoothstep(0.03, 0.3, _gait)
	var v := maxf(_gait * (2.2 if mounted else 1.5), 0.01)
	var fore := _ahead / v
	var s := sin(walk)
	var swing_of := _span() * on
	p[LEAN] += run * 0.25 + on * 0.04
	# weight: pitches into a start, rocks back off a stop
	if mounted:
		p[BPITCH] -= clampf(_accel * 0.012, -0.12, 0.12)
	else:
		p[LEAN] += clampf(_accel * 0.07 * mass, -0.34, 0.38)
		# pulling up: front foot planted out, knees taking it
		var stop := clampf((-_accel - 1.0) * 0.25, 0.0, 1.0)
		if stop > 0.0:
			p[HIP1] -= 0.5 * stop
			p[KNEE1] += 0.3 * stop
			p[KNEE0] += 0.55 * stop
			p[DROP] -= 0.1 * stop
			_braking = stop
		# no two men carry themselves alike on the march: a roll of the shoulders, a heavier step
		p[BROLL] += sin(walk + _quirk * TAU) * swing_of * (0.03 + fposmod(_quirk * 5.7, 1.0) * 0.07)
		p[LEAN] += sin(walk * 2.0 + _quirk * 9.0) * swing_of * 0.05
		p[HEADY] += sin(walk * 0.31 + _quirk * 17.0) * 0.18 * on
		# badly hurt: stooped, and every so often he nearly goes down
		var bad := clampf(1.0 - hp / (k.hp * 0.45), 0.0, 1.0)
		if bad > 0.0:
			var trip := pow(maxf(0.0, sin(_clock * 1.7 + _quirk * TAU)), 12.0) * on
			p[LEAN] += bad * 0.25 + trip * 0.4
			p[HEADX] += bad * 0.3
			p[DROP] -= bad * 0.05 + trip * 0.16
		# and leans in to a turn
		p[BROLL] -= clampf(_yawing * v * 0.022, -0.13, 0.13)
		_stride(limp)
	p[RB] += run * 0.6
	p[LB] += run * 0.6
	p[TWIST] -= s * swing_of * fore * (0.2 + run * 0.1)
	# a free arm swings against the leg; one with a weapon or a shield hardly does
	if like in ["sword", "horse", "knight", "archer"] and state in ["march", "flee", "hold", "form"] and not mounted:
		p[RX] += s * swing_of * fore * (0.55 + run * 0.5)
		p[RB] += maxf(0.0, -s) * swing_of * (0.5 + run)
	if not shield_node and like not in ["pike", "halberd"] and not mounted:
		p[LX] -= s * swing_of * fore * (0.6 + run * 0.5)
		p[LB] += maxf(0.0, s) * swing_of * (0.5 + run)
	# standing, he shifts his weight from one leg to the other
	if not mounted and on < 1.0 and state in ["hold", "wait", "form"] and foes == 0:
		var rest := (1.0 - on) * (1.0 - _strides)
		var lean_on := sin(_clock * (0.33 + _quirk * 0.2) + _quirk * TAU)
		lean_on = lean_on * lean_on * lean_on
		sway = lean_on * 0.032 * rest
		p[KNEE0] += maxf(0.0, lean_on) * 0.16 * rest
		p[HIP0] -= maxf(0.0, lean_on) * 0.07 * rest
		p[KNEE1] += maxf(0.0, -lean_on) * 0.16 * rest
		p[HIP1] -= maxf(0.0, -lean_on) * 0.07 * rest
		p[HEADY] += sin(_clock * (0.21 + _quirk * 0.1) + _quirk * 11.0) * 0.28 * rest

# nothing of the last stride left over
func _no_stride() -> void:
	_stride_on = 0.0
	_braking = 0.0
	hop = 0.0
	hip_twist = 0.0
	sway = 0.0
	for i in 2:
		heel[i] = 0.0
		toe_down[i] = 0.0
		out_at[i] = 0.0

func _mood(p: PackedFloat32Array) -> void:
	# spent: bent, guard sagging, heaving for breath
	var tired := clampf((0.6 - stamina) / 0.6, 0.0, 1.0)
	p[LEAN] += tired * 0.3 + sin(_clock * (2.2 + tired * 4.0)) * (0.012 + tired * 0.05)
	p[HEADX] += tired * 0.25
	p[RX] += tired * 0.25
	p[RB] -= tired * 0.4
	if shield_node:
		p[LX] += tired * 0.5
		p[LB] -= tired * 0.35
	if like != "pike":
		p[WP] += tired * (0.15 if kind in SPEARS else 0.65)
	var wound := clampf(1.0 - hp / (k.hp * 0.6), 0.0, 1.0)
	p[LEAN] += wound * 0.18
	if wound > 0.2 and state != "strike":
		match _hurt:
			"leg":
				# drops onto the bad leg every other step and hurries off it
				var dip := maxf(0.0, sin(walk)) * clampf(_gait * 2.0, 0.0, 1.0)
				p[DROP] -= (0.03 + dip * 0.11) * wound
				p[BROLL] += (0.06 + dip * 0.2) * wound
				p[KNEE1] += 0.35 * wound
			"head":
				p[HEADX] += 0.45 * wound
				p[HEADY] += sin(_clock * 1.9) * 0.35 * wound
				p[BROLL] += sin(_clock * 1.3) * 0.07 * wound
			_:
				if not shield_node and like != "pike" and like != "halberd":
					# holds it
					p[LX] = -0.75
					p[LY] = -0.85 if _hurt == "gut" else -1.3
					p[LB] = 1.5
				p[LEAN] += 0.2 * wound if _hurt == "gut" else 0.0
				p[TWIST] += 0.0 if _hurt == "gut" else 0.3 * wound
	# afraid: leaning away, shoulders up, looking round for a way out
	var fear := clampf((0.6 - morale) / 0.4, 0.0, 1.0)
	if state == "waver" and not mounted:
		# unmistakable cowering/hesitant posture from battle camera
		var tremor := sin(_clock * 14.0 + _quirk * TAU) * 0.045
		p[DROP] -= 0.14
		p[HIP0] = 0.34
		p[KNEE0] = 0.56
		p[HIP1] = -0.52
		p[KNEE1] = 0.44
		p[LEAN] = -0.26 + sin(_clock * 3.2 + _quirk * TAU) * 0.04
		p[TWIST] += sin(_clock * 2.8 + nerve * 20.0) * 0.14 + tremor
		p[BROLL] += tremor * 0.8
		p[HEADX] = 0.32
		p[HEADY] = sin(_clock * 3.6 + _quirk * TAU) * 0.72
		p[RX] = -0.28 + tremor * 2.0
		p[RZ] = -0.32
		p[RB] = 1.48
		p[WP] = -0.06 if kind in SPEARS else 0.42
		p[WY] = 0.14 if kind in SPEARS else 0.58
		if shield_node:
			p[LX] = -1.32
			p[LY] = -0.42
			p[LB] = 1.05
		else:
			p[LX] = -1.82
			p[LY] = -0.58
			p[LB] = 1.56
	elif state != "flee" and state != "cheer" and state != "laststand":
		p[LEAN] -= fear * 0.16
		p[HEADX] += fear * 0.15
		var glance := sin(_clock * 1.7 + nerve * 31.0)
		if fear > 0.4 and glance > 0.55:
			p[HEADY] += signf(sin(_clock * 0.43 + nerve * 9.0)) * 1.1

# between blows nobody stands still: weight from foot to foot, the point circling,
# a twitch that might have been a blow, and two shields leaning on each other
func _footwork(p: PackedFloat32Array) -> void:
	var t := _clock * (1.8 + _quirk) + _quirk * TAU
	p[DROP] += sin(t * 1.7) * 0.022
	p[TWIST] += sin(t * 0.6) * 0.1
	p[KNEE0] += maxf(0.0, sin(t * 1.1)) * 0.2
	p[KNEE1] += maxf(0.0, -sin(t * 1.1)) * 0.2
	if like != "pike" and kind not in SPEARS:
		p[WP] += sin(t * 1.3) * 0.14
		p[WY] += cos(t * 1.3) * 0.18
	elif kind in SPEARS:
		# steady bristling point wall, small breathing drift only
		p[WP] += sin(t * 1.2) * 0.035
		p[WY] += cos(t * 0.9) * 0.035
	if sin(t * 0.43) > 0.9:
		var jab := sin(t * 5.0)
		p[RX] -= maxf(0.0, jab) * 0.45
		p[HIP1] -= maxf(0.0, jab) * 0.3
		p[LEAN] += jab * 0.1
	var e := target
	if shield_node == null or e == null or e.shield_node == null or e.state != "duel" or e.move != "":
		return
	var gap := Vector2(e.position.x - position.x, e.position.z - position.z).length()
	if gap > 1.7 or sin(now * 1.3 + (number + e.number) * 2.4) < 0.55:
		return
	var heave := sin(now * 7.0 + _quirk * TAU) * 0.06
	p[LX] = -1.5
	p[LY] = -0.45
	p[LB] = 0.85
	p[LEAN] = 0.4 + heave
	p[TWIST] = -0.25
	p[HIP1] = -0.75
	p[KNEE1] = 0.8
	p[HIP0] = 0.55
	p[KNEE0] = 0.35
	p[DROP] = -0.1
	p[LUNGE] += clampf((gap - 0.75) * 0.5, 0.0, 0.45) + heave

func _flail(p: PackedFloat32Array) -> void:
	# unmistakable panicked sprint silhouette from battle camera, arms clear of body
	var ph := walk if _gait > 0.2 else _clock * 10.0 + _quirk * TAU
	var s := sin(ph)
	p[LEAN] = 0.42
	p[DROP] = -0.05 + absf(cos(ph)) * 0.06
	p[RX] = 0.18 + s * 0.68
	p[RY] = 0.0
	p[RZ] = -0.68
	p[RB] = 1.15
	p[WP] = -0.35 if kind == "levy" else 0.85
	p[WY] = -0.35
	if shield_node:
		p[LX] = -0.38 - s * 0.35
		p[LY] = 0.32
		p[LZ] = 0.48
		p[LB] = 0.88
	else:
		p[LX] = -1.95 - s * 0.62
		p[LY] = 0.18
		p[LZ] = 0.62
		p[LB] = 1.25
	p[HEADX] = -0.14
	p[HEADY] = sin(_clock * 2.8 + nerve * 8.0) * 1.15
	if _gait < 0.2:
		p[HIP0] = -s * 0.55
		p[HIP1] = s * 0.55
		p[KNEE0] = 0.35 + maxf(0.0, cos(ph)) * 0.85
		p[KNEE1] = 0.35 + maxf(0.0, -cos(ph)) * 0.85

# Move the pose row p along the keys of a blow or a death, as one curve through
# them. It rests at the windup and wherever a joint turns back, nowhere else.
func _keyed(p: PackedFloat32Array, keys: Array, t: float, end: float) -> void:
	var last := keys.size() - 1
	var i := 0
	while i <= last and t > keys[i][0]:
		i += 1
	var blow: bool = last > 0 and keys[1][0] == 1.0
	var t1: float = keys[i - 1][0] if i > 0 else 0.0
	var t2: float = keys[i][0] if i <= last else end
	var gap := maxf(t2 - t1, 0.001)
	var x := clampf((t - t1) / gap, 0.0, 1.0)
	var x2 := x * x
	var x3 := x2 * x
	var from: Dictionary = keys[i - 1][1] if i > 0 else NONE
	var to: Dictionary = keys[i][1] if i <= last else NONE
	for n in SIZE:
		if not (from.has(n) or to.has(n)):
			continue
		var a: float = from.get(n, p[n])
		var b: float = to.get(n, p[n])
		var slope := (b - a) / gap
		var m1 := 0.0
		var m2 := 0.0
		if i > 0 and not (blow and i == 1):
			var t0: float = keys[i - 2][0] if i > 1 else 0.0
			m1 = _through((a - (keys[i - 2][1].get(n, p[n]) if i > 1 else p[n])) / maxf(t1 - t0, 0.001), slope)
		if i <= last and not (blow and i == 0):
			var t3: float = keys[i + 1][0] if i < last else end
			m2 = _through(slope, ((keys[i + 1][1].get(n, p[n]) if i < last else p[n]) - b) / maxf(t3 - t2, 0.001))
		p[n] = (2.0 * x3 - 3.0 * x2 + 1.0) * a + (x3 - 2.0 * x2 + x) * gap * m1 + (3.0 * x2 - 2.0 * x3) * b + (x3 - x2) * gap * m2

static func _through(before: float, after: float) -> float:
	return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0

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

# choose the exact spot the steel is meant for: his shield, his guard, or him
func _seek(p: PackedFloat32Array, t: float, low: bool, other: float) -> void:
	var v := target
	if v == null or not _near or move in ["shoot", "feint", "throw", "trample"] or position.distance_squared_to(v.position) > 30.0:
		return
	var stab := move == "thrust" or move == "pike"
	var skewered := stab and not blocked and t > 1.0 and v.state == "dead"
	var hold := 1.55 if skewered else (1.22 if stab else 1.05)
	if blocked:
		hold = 1.12 if stab else 1.08
	var w := smoothstep(0.6, 0.97, t) * (1.0 - smoothstep(hold, hold + 0.22, t))
	if w <= 0.001:
		return
	_aim_w = w
	var back := position - v.position
	back.y = 0.0
	back = back.normalized()
	if expect_block and v.state != "down":
		_aim_deep = -0.02
		if v.shield_node:
			var n := v._shield_normal(back)
			var thick := 0.06 if "s_pavise" in v.wears else 0.025
			_aim_at = v.shield_node.global_position + n * thick + Vector3(0, 0.12 if move in ["overhead", "chop", "mslash"] else 0.04, 0)
		else:
			_aim_at = v.weapon.global_position + v.weapon.global_basis.z.normalized() * 0.3
	else:
		_aim_deep = 0.18 if stab else 0.12
		var x := 0.0
		var y := 0.3
		match move:
			"slash_r":
				x = 0.14
				y = 0.42
			"slash_l":
				x = -0.14
				y = 0.42
			"overhead", "chop", "mslash":
				x = 0.14 * (other - 0.5)
				y = 0.64
			"thrust", "pike":
				x = 0.18 * (other - 0.5)
				y = 0.14 if other < 0.45 else 0.38
		_aim_at = v.torso.to_global(Vector3(x, 0.25 if low else y, 0.0))
	if stab and t > hold - 0.05:
		# wrench it back out, leaning away from whatever holds it
		var out := smoothstep(hold - 0.05, hold + 0.2, t)
		_aim_deep = lerpf(_aim_deep, -0.3, out)
		if skewered:
			p[LEAN] -= 0.45 * out
			p[HIP1] -= 0.3 * out
			p[KNEE0] += 0.5 * out
			p[RB] += 0.7 * out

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
		var min_ext := -1.25 if like == "halberd" else -(tip - 0.48)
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

# elbows fold in the windup and drive straight into the blow
func _bend(p: PackedFloat32Array, t: float, end: float) -> void:
	if move == "shoot":
		var out := smoothstep(0.0, 0.3, t)
		p[LB] = lerpf(p[LB], 0.06, out * (1.0 - smoothstep(1.1, end, t)))
		p[RB] = lerpf(p[RB], 0.35 + 1.85 * smoothstep(0.35, 0.95, t), out * (1.0 - smoothstep(1.0, end, t)))
		return
	var fold := 1.7 if move != "trample" else 0.9
	var arm := LB if move == "bash" else RB
	var b := lerpf(p[arm], fold, smoothstep(0.0, 0.6, t))
	b = lerpf(b, 0.12, pow(clampf((t - 0.65) / 0.35, 0.0, 1.0), 1.5))
	p[arm] = lerpf(b, p[arm], smoothstep(1.25, end, t))

# make the weapon arrive where the man is: step in if short, slide the shaft if long
func _aim(p: PackedFloat32Array, t: float) -> void:
	if target == null or move in ["shoot", "feint", "trample", "throw"]:
		return
	var len: float = (tip + float(CHOKE.get(kind, 0.0))) if tip > 0.0 else float({"pike": 2.8, "halberd": 1.7, "knight": 1.0, "horse": 1.0}.get(like, 1.55 if kind in SPEARS else 0.75))
	var lean := 0.4
	var reach := 0.5 * sin(lean) + 0.62 * 0.95 + len * 0.95
	if move == "bash":
		reach = 0.7
	reach *= rig.basis.z.length()
	var want := Vector2(target.position.x - position.x, target.position.z - position.z).length() - reach
	want -= 0.45 if expect_block else 0.12
	var w := clampf(1.0 - absf(t - 1.0) / 0.65, 0.0, 1.0)
	if mounted:
		p[LEAN] += clampf(want, 0.0, 0.8) * 0.4 * w
		return
	if tip > 1.3 or like == "pike" or like == "halberd" or kind in SPEARS:
		var spear := kind in SPEARS
		p[EXT] += clampf(want, -1.1 if spear else -1.4, 0.35 if spear else 0.0) * w
		p[LUNGE] += clampf(want, 0.0, 0.45 if spear else 0.7) * w
	else:
		p[LUNGE] += clampf(want, -0.3, 0.75) * w

func _guard_pose(p: PackedFloat32Array, delta: float) -> void:
	guard_t += delta
	var out := guard_hit + 0.3
	if guard_t > out + 0.2:
		guard = ""
		return
	var w := smoothstep(0.0, guard_hit * 0.75, guard_t) * (1.0 - smoothstep(out, out + 0.2, guard_t))
	var g := p.duplicate()
	if shield_node:
		g[LB] = 0.75
		g[LX] = -2.15 if guard == "high" else -1.3
		g[LY] = {"left": 0.15, "right": -0.85, "high": -0.2, "front": -0.4}[guard]
		g[RX] = -0.38 if kind in SPEARS else -0.4
		g[WP] = -1.2 if kind not in SPEARS else -0.06
		g[HEADX] += 0.2
	elif like == "pike" or like == "halberd":
		# the shaft across the line of the blow
		g[RX] = -2.2 if guard == "high" else -1.2
		g[RB] = 0.8
		g[LX] = g[RX]
		g[RY] = 0.45
		g[LY] = -0.55
		g[WY] = 1.45
		g[WP] = -0.15
	else:
		g[RB] = 1.0
		match guard:
			"high":
				g[RX] = -2.35
				g[RY] = 0.35
				g[WP] = -0.25
				g[WY] = 1.35
			"left":
				g[RX] = -1.2
				g[RY] = 0.85
				g[WP] = -1.35
				g[WY] = 0.5
				g[TWIST] = 0.35
			"right":
				g[RX] = -1.1
				g[RY] = -0.6
				g[WP] = -1.35
				g[WY] = -0.4
				g[TWIST] = -0.35
			_:
				g[RX] = -1.05
				g[RY] = 0.7
				g[WP] = -0.75
				g[WY] = 0.7
	g[KNEE0] += 0.2
	g[KNEE1] += 0.2
	g[DROP] -= 0.07
	var shock := maxf(0.0, 1.0 - absf(guard_t - guard_hit - 0.08) / 0.14)
	g[LEAN] -= shock * 0.25
	for n in SIZE:
		p[n] = lerpf(p[n], g[n], w)

func _down_pose(p: PackedFloat32Array, delta: float) -> void:
	down_t += delta
	var up := maxf(down_len - 1.1, 0.7)
	var keys := [
		[0.45, {BPITCH: -1.45, DROP: 0.12, LEAN: -0.1, RX: -1.6, RZ: -0.9, LX: -1.2, LZ: 0.8, HIP0: -0.4, KNEE0: 0.7, HIP1: -0.15}],
		[up, {BPITCH: -1.45, DROP: 0.12, LEAN: 0.2, HEADX: 0.5, RX: -0.9, RZ: -0.7, LX: -1.3, LZ: 0.4, HIP0: -0.55, KNEE0: 1.05, HIP1: -0.25, KNEE1: 0.45}],
		# up onto one knee first
		[up + 0.55, {DROP: -0.4, LEAN: 0.55, HEADX: -0.2, HIP1: -1.5, KNEE1: 1.5, HIP0: 0.1, KNEE0: 1.5, RX: -0.3}]]
	if _face_down:
		keys = [
			[0.4, {BPITCH: 1.45, DROP: 0.13, LEAN: -0.15, HEADX: -0.4, RX: -2.5, RZ: -0.5, LX: -2.3, LZ: 0.6, KNEE0: 0.5, HIP1: -0.3}],
			[up, {BPITCH: 1.45, DROP: 0.13, LEAN: -0.35, HEADX: -0.5, RX: -2.0, LX: -2.0, KNEE0: 0.9, KNEE1: 0.4}],
			[up + 0.55, {BPITCH: 0.3, DROP: -0.4, LEAN: 0.5, HIP1: -1.3, KNEE1: 1.5, KNEE0: 1.5, RX: -1.0, LX: -1.1}]]
	_keyed(p, keys, down_t, up + 1.1)
	if down_t > 0.5 and down_t < up:
		# winded, legs stirring
		var stir := sin(down_t * 5.0 + _quirk * TAU)
		p[HIP0] += stir * 0.25
		p[KNEE1] += maxf(0.0, -stir) * 0.6
		p[HEADY] += stir * 0.4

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

func _span() -> float:
	return 0.5 * sqrt(clampf(_gait, 0.02, 1.9))

# the part of his body that the battle depends on, once a tick
func carry(delta: float) -> void:
	swing += delta
	if move != "" and swing / move_hit >= MOVES[move].end:
		move = ""
	if alive() and knock.length_squared() > 0.01:
		position += knock * delta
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

# read-only visual poses for care.gd states: resting/binding wounds, limping with helper, helping a friend, pulling a downed man up
func _care_pose(p: PackedFloat32Array) -> bool:
	var game := get_parent()
	if game == null:
		return false
	var care_var: Variant = game.get("care")
	if care_var != null:
		var rest: Dictionary = care_var.get("rest")
		if rest.has(self):
			var r: Dictionary = rest[self]
			if bool(r.get("there", false)):
				# kneeling on one knee, binding wounds, weapon planted low
				var bind := sin(_clock * 3.4 + _quirk * TAU)
				p[DROP] = -0.43
				p[HIP1] = -1.42
				p[KNEE1] = 1.48
				p[HIP0] = 0.10
				p[KNEE0] = 1.55
				p[LEAN] = 0.42 + bind * 0.04
				p[HEADX] = 0.50
				p[HEADY] = bind * 0.10
				p[RX] = -0.42
				p[RZ] = -0.34
				p[RB] = 0.95
				p[WP] = 1.18
				if shield_node:
					# swing shield to side so knee clears it and bandage shows
					p[LX] = -1.16
					p[LY] = 0.25
					p[LZ] = 0.36
					p[LB] = 0.90
				else:
					p[LX] = -0.82 + bind * 0.12
					p[LY] = -0.92
					p[LZ] = 0.05
					p[LB] = 1.62 + cos(_clock * 3.4 + _quirk * TAU) * 0.14
				return false
			# hurt man leaving the line: deep hunched limp, clutching wound
			var limp_dip := maxf(0.0, sin(walk)) * clampf(_gait * 2.0, 0.0, 1.0)
			p[DROP] = -0.10 - limp_dip * 0.09
			p[LEAN] = 0.40
			p[BROLL] = 0.12 + limp_dip * 0.08
			p[HEADX] = 0.36
			p[KNEE1] = maxf(p[KNEE1], 0.32)
			p[RX] = -0.05
			p[RZ] = -0.22
			p[RB] = 0.95
			p[WP] = 0.92
			if shield_node:
				p[LX] = -0.48
				p[LY] = 0.22
				p[LZ] = 0.18
				p[LB] = 0.62
			else:
				p[LX] = -0.78
				p[LY] = -0.95
				p[LB] = 1.68
			return false
		var helps: Dictionary = care_var.get("helps")
		if helps.has(self):
			var v: Unit = helps[self]
			if is_instance_valid(v):
				var local_to := basis.orthonormalized().inverse() * (v.position - position)
				var on_right := local_to.x < 0.0
				p[LEAN] = 0.20
				p[BROLL] = -0.14 if on_right else 0.14
				p[HEADY] = -0.45 if on_right else 0.45
				p[HEADX] = 0.16
				if on_right:
					p[RX] = -1.18
					p[RY] = -0.58
					p[RZ] = -0.28
					p[RB] = 0.72
					p[WP] = 0.55
				else:
					p[LX] = -1.18
					p[LY] = 0.58
					p[LZ] = 0.28
					p[LB] = 0.72
				return false
	# surgeon kneeling to tend hurt men; carpenter kneeling to hammer damaged field works
	if not _near or state not in ["wait", "hold", "march", "form"]:
		return false
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if foes == 0 and state in ["wait", "hold", "form"]:
		if kind == "surgeon" and care_var != null and grid_var != null and men_var is Array:
			var rest_d: Dictionary = care_var.get("rest")
			var lull_var: Variant = game.get("lull")
			var calm: bool = lull_var != null and bool(lull_var.get("calm"))
			var reach_s := 7.0 if calm else 4.5
			for i in grid_var.near(position, reach_s, team):
				var v: Unit = men_var[i]
				if v != self and v.alive() and v.foes == 0 and v.hp < v.k.hp * 0.85 and (calm or (rest_d.has(v) and bool(rest_d[v].get("there", false)))) and v.position.distance_squared_to(position) <= reach_s * reach_s:
					var work := sin(_clock * 4.2 + _quirk * TAU)
					p[DROP] = -0.43
					p[HIP1] = -1.42
					p[KNEE1] = 1.48
					p[HIP0] = 0.10
					p[KNEE0] = 1.55
					p[LEAN] = 0.44 + work * 0.04
					p[HEADX] = 0.48
					p[HEADY] = work * 0.10
					p[LX] = -1.12 + work * 0.14
					p[LY] = -0.32
					p[LB] = 1.12 + cos(_clock * 4.2 + _quirk * TAU) * 0.14
					p[RX] = -1.04 - work * 0.10
					p[RY] = 0.25
					p[RB] = 1.16
					p[WP] = 0.55
					return false
		if kind == "carpenter":
			for wk: Dictionary in Works.pieces:
				if wk.team == team and wk.tough > 0.0 and wk.hp < wk.tough and Vector2(wk.x - position.x, wk.z - position.z).length() < wk.half + 3.2:
					var strike := pow(maxf(0.0, sin(_clock * 5.2 + _quirk * TAU)), 0.65)
					p[DROP] = -0.43
					p[HIP1] = -1.42
					p[KNEE1] = 1.48
					p[HIP0] = 0.10
					p[KNEE0] = 1.55
					p[LEAN] = 0.40 + (1.0 - strike) * 0.08
					p[HEADX] = 0.46
					p[LX] = -1.18
					p[LY] = -0.24
					p[LB] = 0.92
					p[RX] = -0.85 - strike * 1.15
					p[RZ] = -0.10
					p[RB] = 0.65 + strike * 0.55
					p[WP] = 0.22 - strike * 1.05
					return false
	# helper stooping to pull a downed ally to his feet
	if grid_var == null or not (men_var is Array):
		return false
	for i in grid_var.near(position, 1.9, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.state == "down" and o.timer > 0.25:
			p[DROP] = -0.10
			p[HIP1] = -0.42
			p[KNEE1] = 0.56
			p[HIP0] = 0.20
			p[KNEE0] = 0.44
			p[LEAN] = 0.58
			p[HEADX] = 0.36
			if shield_node:
				# weapon arm reaches down to help him up
				p[RX] = -1.42
				p[RY] = 0.12
				p[RB] = 0.25
				p[WP] = 0.85
			else:
				p[LX] = -1.42
				p[LY] = -0.18
				p[LZ] = 0.18
				p[LB] = 0.25
				p[RX] = -0.35
				p[RZ] = -0.36
				p[WP] = -1.65 if like in ["halberd", "pike"] else -0.65
			return true
	return false

# downed man reaches up when an ally stands close pulling him to his feet
func _pullup_reach(p: PackedFloat32Array) -> void:
	if not _near or timer <= 0.25:
		return
	var game := get_parent()
	if game == null:
		return
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if grid_var == null or not (men_var is Array):
		return
	for i in grid_var.near(position, 1.9, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.state in ["wait", "hold", "march", "form"]:
			p[LX] = -2.25
			p[LY] = -0.15
			p[LZ] = 0.30
			p[LB] = 0.28
			p[HEADX] = -0.35
			return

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
		shield_node.basis = undo * Basis.from_euler(Vector3(minf(0.0, q[LX] + 1.25), 0, 0)) * kick
		shield_node.position = Vector3(_shield_at.x, _shield_at.y, 0) + undo * Vector3(0, 0, _shield_at.z - _shove * 0.18)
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
