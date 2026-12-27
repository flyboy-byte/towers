class_name RoomAccord
extends RefCounted
# The accord as the war room keeps it (arena/accord.py, line for line): which rules of war
# each side has offered, sworn or broken. fight/accord.gd is what they mean on the field.

const SIDES := ["red", "blue"]
const TERMS := ["tent", "quarter", "exchange"]
const MOST_SAID := 12

var offers := {"red": null, "blue": null}
var agreed := []
var broken := {}
var said := []
var computer := []
var wary := []
var count := {"red": 0, "blue": 0}
var n := 0

func _say(side: String, kind: String, terms: Array, words: String) -> void:
	n += 1
	said = (said + [{"n": n, "side": side, "kind": kind, "terms": terms, "words": words}]).slice(-12)

func _agree(terms: Array) -> void:
	agreed = TERMS.filter(func(t: String) -> bool: return t in terms or t in agreed)
	for side in SIDES:
		var mine: Array = offers[side] if offers[side] != null else []
		var left := mine.filter(func(t: String) -> bool: return t not in agreed)
		offers[side] = left if not left.is_empty() else null

func computers(sides: Array) -> void:
	for side in computer:
		if side not in sides:
			offers[side] = null
	var fresh := SIDES.filter(func(s: String) -> bool: return s in sides and s not in computer)
	computer = sides.duplicate()
	for side: String in fresh:
		var foe: String = SIDES[1 - SIDES.find(side)]
		var left := TERMS.filter(func(t: String) -> bool: return t not in agreed and (side not in wary or t == "tent"))
		if left.is_empty():
			continue
		offers[side] = left
		_say(side, "offer_terms", left, "Spare the hurt and the yielding, and we will do the same.")
		if offers[foe] != null or foe in sides:
			var from: Array = offers[foe] if offers[foe] != null else left
			var take := from.filter(func(t: String) -> bool: return t in left)
			_agree(take)
			_say(foe if foe in sides else side, "accept_terms", take, "Agreed. On our honour.")

# "" when it was said; otherwise why not
func speak(side: String, kind: String, words: String, terms: Variant = null, battle := false) -> String:
	var foe: String = SIDES[1 - SIDES.find(side)]
	if terms != null and (typeof(terms) != TYPE_ARRAY or terms.any(func(t: Variant) -> bool: return typeof(t) != TYPE_STRING or t not in TERMS)):
		return "terms is a list from %s" % str(TERMS)
	if count[side] >= MOST_SAID:
		return "you have said enough about terms"
	if kind == "offer_terms":
		var asked: Array = terms if terms != null else TERMS
		var want := TERMS.filter(func(t: String) -> bool: return t in asked and t not in agreed)
		if want.is_empty():
			return "those terms are already sworn"
		offers[side] = want
		_say(side, kind, want, words)
		var standing: Array = offers[foe] if offers[foe] != null else []
		var both := want.filter(func(t: String) -> bool: return t in standing)
		if foe in computer:
			both = want.filter(func(t: String) -> bool: return foe not in wary or t == "tent")
			if both.is_empty():
				offers[side] = null
				_say(foe, "refuse_terms", want, "You have broken your word before.")
		if not both.is_empty():
			_agree(both)
			_say(foe, "accept_terms", both, "Agreed. On our honour.")
	elif kind == "accept_terms":
		var offered: Array = offers[foe] if offers[foe] != null else []
		var take := offered.filter(func(t: String) -> bool: return terms == null or t in terms)
		if take.is_empty():
			return "the enemy has offered no such terms"
		offers[foe] = null
		_agree(take)
		_say(side, kind, take, words)
	elif kind == "refuse_terms":
		if offers[foe] == null:
			return "the enemy has offered no terms"
		var refused: Array = offers[foe]
		offers[foe] = null
		_say(side, kind, refused, words)
	elif kind == "break_terms":
		if not battle:
			return "nothing can be broken before the battle"
		var broke := agreed.filter(func(t: String) -> bool: return not broken.has(t) and (terms == null or t in terms))
		if broke.is_empty():
			return "there is no sworn term like that to break"
		for t in broke:
			broken[t] = side
		_say(side, kind, broke, words)
	else:
		return "kind must be from offer_terms, accept_terms, refuse_terms, break_terms"
	count[side] += 1
	return ""

func state() -> Dictionary:
	return {"offers": offers, "agreed": agreed, "broken": broken, "said": said}

func view(side: String) -> Dictionary:
	var foe: String = SIDES[1 - SIDES.find(side)]
	var who := {side: "you", foe: "enemy"}
	var by := {}
	for t in broken:
		by[t] = who[broken[t]]
	return {"sworn": agreed, "broken_by": by, "enemy_offers": offers[foe] if offers[foe] != null else [], "you_offered": offers[side] if offers[side] != null else []}
