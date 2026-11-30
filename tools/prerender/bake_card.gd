extends SceneTree
## Writes the item card of one pre-rendered building (`BakeCard`, ADR 0053 section 5), run by
## `scripts/prerender.sh --card`: `--sheet RES --out DIR` writes DIR/item_<id>.png and prints one
## `bake_card-source: RES` line per frame it is made of, for the manifest. Exit 0 done, 1 the
## sheet is not a pre-rendered sheet or a frame is missing.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sheet_path: String = ""
	var out: String = ""
	for i: int in args.size() - 1:
		if args[i] == "--sheet":
			sheet_path = args[i + 1]
		elif args[i] == "--out":
			out = args[i + 1]
	var sheet: IsoSheetDef = load(sheet_path) as IsoSheetDef if sheet_path != "" else null
	if sheet == null or not sheet.png or out == "":
		printerr("bake_card: --sheet must name a pre-rendered sheet (png = true), and --out a dir")
		quit(1)
		return
	for source: String in BakeCard.sources(sheet):
		if not FileAccess.file_exists(source):
			printerr("bake_card: %s is missing; publish the building's frames first" % source)
			quit(1)
			return
	var path: String = out.path_join(sheet.icon.get_file())
	if BakeCard.card(sheet).save_png(path) != OK:
		printerr("bake_card: FAILED to save %s" % path)
		quit(1)
		return
	for source: String in BakeCard.sources(sheet):
		print("bake_card-source: ", source)
	print("bake_card: wrote ", path)
	quit(0)
