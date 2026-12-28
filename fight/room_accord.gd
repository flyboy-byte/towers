class_name RoomAccord
extends RefCounted
# The accord as the war room keeps it (arena/accord.py, line for line): which rules of war
# each side has offered, sworn or broken. fight/accord.gd is what they mean on the field.

const SIDES := ["red", "blue"]
const TERMS := ["tent", "quarter", "exchange"]
const KINDS := ["offer_terms", "accept_terms", "refuse_terms", "break_terms", "accept_exchange", "refuse_exchange"]
const EXCHANGE_KINDS := ["accept_exchange", "refuse_exchange"]
const MOST_SAID := 12

var offers := {"red": null, "blue": null}
var agreed := []
var broken := {}
var said := []
var computer := []
var wary := []
var count := {"red": 0, "blue": 0}
var exchange = null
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
	if exchange != null and str(exchange.get("status", "")) == "open":
		for s in sides:
			if exchange.votes.get(s) == null:
				exchange.votes[s] = "accept"
		_resolve_exchange()

func set_exchange(offer: Variant) -> void:
	if offer == null:
		exchange = null
		return
	if typeof(offer) != TYPE_DICTIONARY:
		return
	var raw_id = offer.get("id")
	if typeof(raw_id) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(raw_id)):
		return
	var oid := int(raw_id)
	if exchange == null or int(exchange.get("id", -1)) != oid:
		var names_in = offer.get("names") if typeof(offer.get("names")) == TYPE_DICTIONARY else {}
		var clean_names := {}
		for s in SIDES:
			var arr = names_in.get(s, [])
			clean_names[s] = arr.slice(0, 3) if typeof(arr) == TYPE_ARRAY else []
		exchange = {
			"id": oid,
			"status": "open" if str(offer.get("status", "")) == "open" else str(offer.get("status", "lapsed")),
			"red_gets": int(offer.get("red_gets", 0)),
			"blue_gets": int(offer.get("blue_gets", 0)),
			"names": clean_names,
			"summary": str(offer.get("summary", "")).left(240),
			"effect": str(offer.get("effect", "")).left(200),
			"votes": {"red": null, "blue": null},
		}
		if exchange.status == "open":
			for s in computer:
				exchange.votes[s] = "accept"
			_resolve_exchange()
	elif str(offer.get("status", "")) == "lapsed" and str(exchange.get("status", "")) == "open":
		exchange.status = "lapsed"

func _resolve_exchange() -> void:
	if exchange == null or str(exchange.get("status", "")) != "open":
		return
	if exchange.votes.values().any(func(v: Variant) -> bool: return v == "refuse"):
		exchange.status = "refused"
	elif SIDES.all(func(s: String) -> bool: return exchange.votes.get(s) == "accept"):
		exchange.status = "accepted"

# "" when it was said; otherwise why not
func speak(side: String, kind: String, words: String, terms: Variant = null, battle := false) -> String:
	var foe: String = SIDES[1 - SIDES.find(side)]
	if kind in EXCHANGE_KINDS:
		if not battle:
			return "there is no exchange offer outside battle"
		if broken.has("exchange"):
			return "exchange has been broken"
		if exchange == null or str(exchange.get("status", "")) != "open":
			return "there is no open exchange offer"
		if exchange.votes.get(side) != null:
			return "you have already answered this exchange offer"
		exchange.votes[side] = "accept" if kind == "accept_exchange" else "refuse"
		_say(side, kind, ["exchange"], words)
		_resolve_exchange()
		return ""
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
	return {"offers": offers, "agreed": agreed, "broken": broken, "said": said, "exchange": exchange}

func view(side: String) -> Dictionary:
	var foe: String = SIDES[1 - SIDES.find(side)]
	var who := {side: "you", foe: "enemy"}
	var by := {}
	for t in broken:
		by[t] = who[broken[t]]
	var out := {"sworn": agreed, "broken_by": by, "enemy_offers": offers[foe] if offers[foe] != null else [], "you_offered": offers[side] if offers[side] != null else []}
	if exchange != null and str(exchange.get("status", "")) == "open":
		out["exchange_offer"] = {
			"id": exchange.id,
			"you_get": exchange[side + "_gets"],
			"they_get": exchange[foe + "_gets"],
			"names_returning_to_you": exchange.names.get(side, []),
			"names_returning_to_them": exchange.names.get(foe, []),
			"summary": exchange.summary,
			"effect": exchange.effect,
			"your_vote": exchange.votes.get(side),
			"enemy_vote": exchange.votes.get(foe),
		}
	return out
