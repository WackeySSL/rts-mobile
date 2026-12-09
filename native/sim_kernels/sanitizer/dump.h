// The reader of the dump files that tests/sim/native/sanitizer/dump_states.gd writes (the format is described
// there): a header with the World.STATE_FORMAT number and the tick, then named records, each a scalar, an int32
// array or a byte array. Plain C++17, no Godot header. MIT.
// Part of the CI-only sanitizer harness (ADR 0013 section 10), which compiles core/ under AddressSanitizer and UBSan.
#pragma once

#include <cstdint>
#include <map>
#include <string>
#include <vector>

// The World.STATE_FORMAT numbers whose dump layout this harness reads. read() refuses every other number: a new
// layout adds its number here, with its reader, and never edits what an old number means. 2 (P65, ADR 0016, plan
// exception 10): fog.visible left the state hash; the dump holds the same records as 1 (the kernels still read the
// counts), so 1 stays known. 3 (P70, ADR 0017 section 7, plan exception 10): Phase 3's state joined the hash; the
// dump holds the same records as 1 and 2 (no kernel reads the new state), so both stay known. 4 (P109, ADR 0023
// section 10, plan exception 10): the strike columns joined the hash; the dump holds the same records as 1 to 3 (no
// kernel reads them), so all stay known. 5 (P128, ADR 0026 section 10, plan exception 10): the row column build_left
// joined the hash; the dump holds the same records as 1 to 4 (no kernel reads it), so all stay known. 6 (P232, ADR 0036
// section 3, plan exception 23): the air and tech state joined the hash and move_cost gained the open AIR plane, so the
// dump's world.move_cost holds four planes and flow.classes is 4; type_layer_bit and weapon_targets are in the checked
// table. P238 (ADR 0036 section 5): TARGETING reads them, so the dump of format 6 on also holds the records
// world.type_layer_bit and weapon_targets; a dump without them (any older format) is read with ground masks, so all
// numbers stay known. 7 (P262, ADR 0036 sections 3 and 8, plan exception 24): the carriers' state joined the hash (the
// row column carry_mode, the passenger table and its section); the dump holds the same records as 6 (no kernel reads
// them), so all numbers stay known. P286 (ADR 0037 sections 8, 11 and 15, plan exception 25) re-pinned on 7 without a new
// number: the row column stance, the mine table and its records joined the hash, which the dump does not hold either (no
// kernel reads them before P298), so a 7 dump keeps its records and the harness reads it as before. P298 (hold position)
// adds the record world.stance (an int32 array of one entry per row) to the TARGETING records of format 7, where the harness
// requires it (formats 1 to 6 have no such column and are read with every stance 0).
// P681 (ADR 0055 section 15, plan exception 27): format 8 adds the hashed array world.height (the cliff and ramp levels) and
// two terrains; no kernel reads them before P682, so a 8 dump holds the same records as 7.
// P791 (ADR 0060 section 2, plan exceptions 10 and 32): format 9 adds the hashed row columns exit_left and exit_dir;
// no kernel reads them before P793, so a 9 dump holds the same records as 8.
// P701 (ADR 0056 section 9, plan exceptions 10 and 29): format 10 adds the hash section mission, which no kernel
// reads, so a 10 dump holds the same records as 9.
// P852 (ADR 0063 section 12, plan exceptions 10 and 34): format 11 adds the hashed row column deploy_cell and the type tables
// type_deploys_to, type_deploy_ticks and type_owned_max; no kernel reads them, so a 11 dump holds the same records as 10.
// Row 125 (neutral line-check stagger): format 13 adds the hashed row column stagger and the player array spawned; TARGETING reads
// stagger (the engage line-check turn), so a 13 dump also holds the record world.stagger, which the harness requires from 13 on
// (older dumps key the turn on the id and are read with stagger = unit_id).
inline constexpr uint32_t KNOWN_FORMATS[] = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 };

class Dump {
public:
	// Reads a whole file. Throws std::runtime_error for a missing or short file, a bad magic, a format number
	// that is not in KNOWN_FORMATS or a record that runs past the end of the file.
	static Dump read(const std::string &path);
	// The same for bytes already in memory; `path` only names them in the error text.
	static Dump parse(const std::vector<uint8_t> &bytes, const std::string &path);

	uint32_t format = 0;
	uint32_t tick = 0;

	// A record by name. Each throws std::runtime_error when the dump has no such record of that kind.
	int64_t scalar(const std::string &name) const;
	std::vector<int32_t> ints(const std::string &name) const;
	// Whether the dump holds an int32 array of that name (the layer tables of P238 are in dumps of format 6 on; an older
	// dump has none, and the loader gives it ground masks).
	bool has_ints(const std::string &name) const;
	std::vector<uint8_t> bytes(const std::string &name) const;

private:
	struct Record {
		char kind = 0; // 'S', 'I' or 'B'
		uint64_t count = 0;
		std::vector<uint8_t> payload;
	};
	std::map<std::string, Record> records_;

	const Record &find(const std::string &name, char kind) const;
};
