# Web-safe Ada subset: checklist for the engine core

Template from `ada-bot-brain` (`PRACTICES.md`, "Web-safe Ada subset"), ticked for `ada-go` at **v0.6**. The core is everything in `src/`. Native test programs (`tests/`) are not bound by this list.

- [x] No tasking
- [x] No heap, allocators, or unbounded containers (`rg 'new |access' src` finds nothing; the smoke test allocates its one big record on the test side)
- [x] No exception handlers (none written; a last-chance handler is the runtime's contract at link time, item 2)
- [x] No `Text_IO` or other OS/file units
- [x] Fixed-size arrays and records only (`Go.Board.Grid` is `array (Point)` at `Max_Board_Size` 19 with the live size in the record; the flood fill and `Rules.Analysis` use fixed arrays and an explicit stack, no recursion; the move list is a fixed array of 4000 plies; the superko set is a fixed open-addressing array of 8192 `Unsigned_64` hashes; the MCTS tree is a fixed pool of 262 144 nodes with at most 96 children each, and the playout board keeps a fixed list of empty points, a short atari-point list, and stamp-marked flood arrays)
- [x] No access types, and no `Unchecked_Conversion`
- [x] Contracts and ranged subtypes on quantities (`Point`, `Coord`, `Board_Dim`; `Pre`/`Post` on `Clear`, `Set_Cell`, `Set_To_Move`, `Neighbour*`, `Star_*`, `Rules.Play` (a refusal leaves the position unchanged), `Rules.Pass`, and the `Go.Game` operations)
- [x] Functions have no side effects; world state is passed in. The one exception is allowed by the chess design: `Go.API` owns the single game state record and the single search tree behind the integer ABI, and nothing else holds globals except `Go.Fitness`'s weight table, which `ce_init` / `Reset_Weights` fills because the wasm has no elaboration (the search's flood work space is passed to procedures, not hidden in functions; `Score_Move` is a procedure for the same reason)
- [x] No floats (the Zobrist keys and hashes are `Interfaces.Unsigned_64`, computed, no table to elaborate); no `Math.random`, no wall clock in rules: the host feeds elapsed ms through `ce_tick`, and Auto's choices come from a seeded SplitMix64 (`Go.Random`) whose state lives in the game record
- [x] English identifiers

Also from the brain's wasm maths notes: no `Elementary_Functions`, no `Float'Floor`; integer visit counts and millipoint win rates for MCTS (v0.5: UCT uses a fixed-point ln and an integer square root; v0.6 adds a signed integer fitness prior and bonus, no floats).

Checked by: `rg -n -i 'access|text_io|exception|task|new |float|unchecked' src` (only comments match), a warning-free build with `-gnat2022 -gnata -gnatwa` (tests add `-gnatwe`) on GNAT 12.3 and GNAT 14.2.
