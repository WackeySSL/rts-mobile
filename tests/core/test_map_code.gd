extends GdUnitTestSuite
## The map code (ADR 0055 section 12, plan P695a): a spec printed as `K48-...` text and read back,
## for every landscape type and size and seeds from 0 to 2^31 - 1, and the refusals: a bad check
## symbol, an unknown type letter or size, a seed above 2^31 - 1, a wrong length, a stray symbol.

const TYPES: Array[StringName] = [&"kestrel_flats", &"map_2", &"map_3"]
const SEEDS: Array[int] = [0, 1, 31, 32, 1023, 123456789, 1073741823, 1073741824, 2147483647]
const SIZES: Array[int] = [48, 56, 64]


func _spec(type: StringName, size: int, map_seed: int, version: int = MapGen.VERSION) -> MapSpec:
	return MapSpec.make(version, map_seed, type, size)


func test_every_type_size_and_seed_round_trips() -> void:
	for type: StringName in TYPES:
		for size: int in SIZES:
			for map_seed: int in SEEDS:
				var code: String = MapCode.encode(_spec(type, size, map_seed))
				var back: MapSpec = MapCode.decode(code)
				assert_object(back).override_failure_message(code).is_not_null()
				(
					assert_array([back.type, back.size, back.map_seed, back.version, back.players])
					. is_equal([type, size, map_seed, MapGen.VERSION, 2])
				)


func test_the_code_has_the_documented_shape() -> void:
	var code: String = MapCode.encode(_spec(&"map_3", 56, 2147483647))
	assert_str(code).has_length(14)
	assert_str(code).starts_with("C56-")
	assert_array(code.split("-")).has_size(3)
	# 2^31 - 1 is 1 in the top place and 31 (Z) below it; the version, then the check symbol.
	assert_str(code.substr(4, 4)).is_equal("1ZZZ")
	assert_str(code.split("-")[2].substr(0, 3)).is_equal("ZZZ")
	assert_str(MapCode.encode(_spec(&"kestrel_flats", 48, 0))).starts_with("K48-0000-000")
	assert_str(MapCode.encode(_spec(&"map_2", 64, 0))).starts_with("H64-")


func test_a_code_reads_in_lower_case_without_hyphens_and_with_look_alikes() -> void:
	var spec: MapSpec = _spec(&"map_2", 48, 123456789)
	var code: String = MapCode.encode(spec)
	for text: String in [code.to_lower(), code.replace("-", ""), code.replace("-", " ")]:
		assert_object(MapCode.decode(text)).is_not_null()
	var zeros: String = MapCode.encode(_spec(&"kestrel_flats", 48, 0))
	assert_int(MapCode.decode(zeros.replace("0", "O")).map_seed).is_equal(0)
	var ones: String = MapCode.encode(_spec(&"kestrel_flats", 48, 1))
	assert_int(MapCode.decode(ones.replace("1", "l")).map_seed).is_equal(1)


func test_another_generator_version_parses_and_the_generator_refuses_it() -> void:
	var other: MapSpec = MapCode.decode(MapCode.encode(_spec(&"map_2", 56, 77, MapGen.VERSION + 1)))
	assert_object(other).is_not_null()
	assert_int(other.version).is_equal(MapGen.VERSION + 1)
	var problems: PackedStringArray = GeneratedMatch.problems(other)
	assert_array(problems).contains([MapGen.REFUSE_VERSION])
	assert_array(GeneratedMatch.problems(_spec(&"map_2", 56, 77))).is_empty()


func test_what_cannot_be_written_gives_an_empty_code() -> void:
	assert_str(MapCode.encode(null)).is_empty()
	assert_str(MapCode.encode(_spec(&"nowhere", 56, 1))).is_empty()
	assert_str(MapCode.encode(_spec(&"map_2", 50, 1))).is_empty()
	assert_str(MapCode.encode(_spec(&"map_2", 56, -1))).is_empty()
	assert_str(MapCode.encode(_spec(&"map_2", 56, 2147483648))).is_empty()
	assert_str(MapCode.encode(_spec(&"map_2", 56, 1, 32))).is_empty()
	assert_str(MapCode.encode(_spec(&"map_2", 56, 1, -1))).is_empty()


func test_a_bad_check_symbol_is_refused() -> void:
	var code: String = MapCode.encode(_spec(&"map_3", 64, 424242))
	var last: String = code[code.length() - 1]
	for symbol: String in MapCode.ALPHABET:
		var text: String = code.left(code.length() - 1) + symbol
		assert_bool(MapCode.decode(text) == null).is_equal(symbol != last)


func test_any_one_wrong_symbol_is_caught() -> void:
	var code: String = MapCode.encode(_spec(&"map_3", 64, 424242))
	var at: int = 0
	for index: int in code.length():
		if code[index] == "-":
			continue
		for symbol: String in MapCode.ALPHABET:
			if symbol == code[index]:
				continue
			var text: String = code.left(index) + symbol + code.substr(index + 1)
			assert_object(MapCode.decode(text)).override_failure_message(text).is_null()
			at += 1
	assert_int(at).is_greater(300)


func test_malformed_text_is_refused() -> void:
	var good: String = MapCode.encode(_spec(&"map_2", 56, 99))
	for text: String in [
		"",
		"-",
		good + "0",
		good.left(good.length() - 1),
		good.left(5) + "U" + good.substr(6),
		"X" + good.substr(1),
		good.left(1) + "5X" + good.substr(3),
		good.left(1) + "+6" + good.substr(3),
		good.left(1) + "-6" + good.substr(3),
		"not a code",
	]:
		assert_object(MapCode.decode(text)).override_failure_message(text).is_null()


func test_an_unknown_type_letter_and_an_unknown_size_are_refused_even_with_a_good_check() -> void:
	# Valid check symbols, so only the letter and the size are wrong.
	var letter: String = "Q56" + "0000001" + MapCode.ALPHABET[MapGen.VERSION]
	letter += MapCode.ALPHABET[MapCode._check(letter)]
	assert_object(MapCode.decode(letter)).is_null()
	var size: String = "K50" + "0000001" + MapCode.ALPHABET[MapGen.VERSION]
	size += MapCode.ALPHABET[MapCode._check(size)]
	assert_object(MapCode.decode(size)).is_null()
	var fine: String = "K48" + "0000001" + MapCode.ALPHABET[MapGen.VERSION]
	fine += MapCode.ALPHABET[MapCode._check(fine)]
	assert_object(MapCode.decode(fine)).is_not_null()


func test_a_seed_above_the_cap_is_refused_even_with_a_good_check() -> void:
	# 2^31 is "2000000" in base 32 on 7 symbols.
	var over: String = "K48" + "2000000" + MapCode.ALPHABET[MapGen.VERSION]
	over += MapCode.ALPHABET[MapCode._check(over)]
	assert_object(MapCode.decode(over)).is_null()
	var top: String = "K48" + "1ZZZZZZ" + MapCode.ALPHABET[MapGen.VERSION]
	top += MapCode.ALPHABET[MapCode._check(top)]
	assert_int(MapCode.decode(top).map_seed).is_equal(2147483647)
