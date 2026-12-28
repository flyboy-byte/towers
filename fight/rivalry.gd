class_name Rivalry extends RefCounted
# Three rounds between the same two generals: the battle just fought, the same plans from the other side,
# then new plans from both. It starts from the end screen of a battle already fought, and is never forced.
# The war room (arena/series.py) keeps the plans and the recap; this keeps the score the watcher sees.

static var round_no := 0            # 0: no rivalry; else the round being fought or just fought
static var dice := -1               # the first round's seed, thrown again in the second
static var names: Array[String] = ["", ""]      # as the two were called in round one
static var wins: Array[int] = [0, 0]            # by general, not by colour
static var waited := 0.0
static var told := false           # the war room keeps this rivalry too
static var won_by: Array[int] = []  # round by round: which general, or -1

static func clear() -> void:
	round_no = 0
	dice = -1
	wins = [0, 0]
	waited = 0.0
	told = false
	won_by = []

# which of the two generals leads this side in this round
static func who(team: int) -> int:
	return 1 - team if round_no == 2 else team

static func score_battle(won: int) -> void:
	if round_no > 1:
		won_by.append(who(won) if won in [0, 1] else -1)
		if won in [0, 1]:
			wins[who(won)] += 1

static func begin(team_names: Array, won: int, seed_used: int) -> void:
	clear()
	round_no = 1
	dice = seed_used
	names = [str(team_names[0]), str(team_names[1])]
	won_by = [won if won in [0, 1] else -1]
	if won in [0, 1]:
		wins[won] += 1

static func score() -> String:
	var line := "%s %d – %d %s" % [names[0], wins[0], wins[1], names[1]]
	# the second round tests the plans, not the generals, so say which was which
	var each := []
	for i in won_by.size():
		each.append("%s: %s" % [["First plans", "Same plans, sides swapped", "New plans"][i], names[won_by[i]] if won_by[i] >= 0 else "drawn"])
	line += "\n" + " · ".join(each)
	if round_no < 3:
		return "Rivalry, round %d of 3:  %s" % [round_no, line]
	if wins[0] == wins[1]:
		return "The rivalry ends level:  %s" % line
	return "%s wins the rivalry:  %s" % [names[0 if wins[0] > wins[1] else 1], line]

static func button() -> String:
	return ["Make it a three-battle rivalry", "Round 2: same plans, other side", "Round 3: both plan again", ""][round_no]
