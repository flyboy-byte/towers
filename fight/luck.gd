class_name Luck
extends Object
# The only chance in a battle: the hand's breadth by which men stand out of line at
# the start. Blows are never rolled for (see Unit.due). Looks, blood, sound and the
# camera use Godot's own dice, so watching changes nothing.

static var _dice := RandomNumberGenerator.new()

static func start(from: int) -> void:
	_dice.seed = hash(from)

static func between(a: float, b: float) -> float:
	return _dice.randf_range(a, b)
