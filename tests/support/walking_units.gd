extends UnitLayer
## The reference of `test_rows_gone_same.gd` (row 274): a `UnitLayer` that walks every row at each
## change of the rows, as it did before `RowDrops`. Not a suite.


func _cut_rows(_snap: MatchSnapshot) -> bool:
	return false
