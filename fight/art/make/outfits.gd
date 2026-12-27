extends SceneTree
# lists every set of clothes the game can put on a man, for art/make to fit
func _initialize() -> void:
	Men.data = Men.read(Men.ART + "men.bin")
	for one in OS.get_cmdline_user_args().slice(1):      # pieces that are only now being made
		if not Men.data.pieces.has(one):
			Men.data.pieces[one] = {}
	var out := []
	for kind: String in Wardrobe.HATS:
		for look in Wardrobe.LOOKS:
			var p := Men.clothes(Wardrobe.pieces(kind, look, ""))
			if p not in out:
				out.append(p)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print(out.size(), " outfits")
	quit()
