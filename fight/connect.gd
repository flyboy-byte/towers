class_name Connect
extends CanvasLayer
# Shown once a match is set up with "An AI I connect" in it: what to paste into that AI, and whether its plan is in.
# It comes after the match is made because a new match clears the plans of the one before.

signal done

static var shown_for := ""      # a rematch between the same seats does not ask again

var game                        # fight.gd
var _state := {}                # team -> Label

static func wanted(war: War) -> bool:
	return Lobby.leads.has(3) and shown_for != _key(war)

static func _key(war: War) -> String:
	return "%s %s" % [str(Lobby.leads), str(war.links)]

# what any other program needs: the address, the header, and what to tell the model
static func anywhere(command: String, team: int) -> String:
	var url := RegEx.create_from_string("http\\S+/mcp").search(command)
	var key := RegEx.create_from_string("Bearer ([^\"\\s]+)").search(command)
	if url == null or key == null:
		return command
	return "\n".join(["MCP server (Streamable HTTP): " + url.get_string(), "Header: Authorization: " + key.get_string(), "",
		"Tell the model: You are the %s general in Towers, a medieval battle. Use only the towers tools. Call briefing, then submit_plan once, then loop on wait_for_news and give orders only when it matters, until phase is over." % War.SIDE[team]])

func _ready() -> void:
	layer = 13
	shown_for = _key(game.war)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = Look.theme()
	add_child(root)
	var veil := ColorRect.new()
	veil.color = Color(Look.col("ground"), 0.55)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(veil)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(middle)
	var page := Look.spread(false)
	page.root.custom_minimum_size = Vector2(560, 0)
	middle.add_child(page.root)
	var box: VBoxContainer = page.right
	box.add_child(Look.label("Send for your general", "title", "title"))
	box.add_child(_line("Its key from the last round still works: tell it to call briefing again." if Rivalry.round_no > 1 else "Paste one of these into the AI. Any MCP client works, on this computer or a local model."))
	for team in 2:
		if Lobby.leads[team] != 3:
			continue
		box.add_child(Look.divider())
		box.add_child(Look.label("The red host" if team == 0 else "The blue company", "head", "red" if team == 0 else "blue"))
		var command: String = game.war.links[team]
		_copy(box, "Copy for Claude Code", command)
		_copy(box, "Copy for any other AI", anywhere(command, team))
		_state[team] = Look.label("", "small", "soft")
		box.add_child(_state[team])
	box.add_child(Look.divider())
	var mine: bool = Lobby.leads.has(1)
	box.add_child(Look.choice("Place my army" if mine else "Back to the field", "It can join while you place" if mine else "The battle begins when its plan is in", done.emit, "lead"))

func _line(words: String) -> Label:
	var l := Look.label(words, "small", "soft")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _copy(to: VBoxContainer, words: String, what: String) -> void:
	var b: Button = Look.button(words, func() -> void: pass)
	b.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(what)
		b.text = "Copied")
	to.add_child(b)

func _process(_delta: float) -> void:
	for team: int in _state:
		_state[team].text = "Its plan is in." if game.led[team] or game.war.plan_locked[team] else ("It has joined and is planning." if game.war.joined[team] else "Waiting for it to join.")
