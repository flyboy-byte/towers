class_name Luck
extends Object
# The dice the battle rolls. Only things that can change who wins may use these;
# looks, blood, sound and the camera use Godot's own, so watching changes nothing.

static var _dice := RandomNumberGenerator.new()

static func start(from: int) -> void:
	_dice.seed = hash(from)

static func roll() -> float:
	return _dice.randf()

static func between(a: float, b: float) -> float:
	return _dice.randf_range(a, b)

static func bell(middle: float, spread: float) -> float:
	return _dice.randfn(middle, spread)

static func mark() -> int:
	return _dice.state
