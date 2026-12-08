extends MenuLevel
## A level of nine rows, more than the smallest phone holds: the proof that a level pages (NS10).


func level_title() -> String:
	return "MANY"


func make_items() -> Array[MenuRowButton]:
	var rows: Array[MenuRowButton] = []
	for index: int in range(9):
		rows.append(MenuRowButton.make("ROW %d" % index, &"nowhere"))
	return rows
