extends RefCounted
## The relief of the P687b suites (ADR 0055 section 9): on a 32 x 32 map, plateau A (cols 2-17,
## rows 1-6; `derive` makes its rim CLIFF, lifted like HIGH) with a straight ramp 8 wide and 2 long
## below it (cols 6-13, rows 7-8, climbing north: lift 32 at y 7000, 16 at 8000, 0 at 9000), and
## plateau B (cols 20-27, rows 12-19).

const COLS: int = 32
const ROWS: int = 32


static func levels() -> PackedByteArray:
	var made: PackedByteArray = PackedByteArray()
	made.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var level: int = MapRelief.LOW
			if col >= 2 and col <= 17 and row >= 1 and row <= 6:
				level = MapRelief.HIGH
			if col >= 6 and col <= 13 and row >= 7 and row <= 8:
				level = MapRelief.RAMP
			if col >= 20 and col <= 27 and row >= 12 and row <= 19:
				level = MapRelief.HIGH
			made[row * COLS + col] = level
	return MapRelief.derive(made, COLS, ROWS)


static func field() -> ReliefField:
	return ReliefField.make(levels(), COLS, ROWS)
