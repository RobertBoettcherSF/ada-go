# Web-safe Ada subset: checklist for the engine core

Template from `ada-bot-brain` (`PRACTICES.md`, "Web-safe Ada subset"), ticked for `ada-go` at **v0.1**. The core is everything in `src/`. Native test programs (`tests/`) are not bound by this list.

- [x] No tasking
- [x] No heap, allocators, or unbounded containers (`rg 'new |access' src` finds nothing; the smoke test allocates its one big record on the test side)
- [x] No exception handlers (none written; a last-chance handler is the runtime's contract at link time, item 2)
- [x] No `Text_IO` or other OS/file units
- [x] Fixed-size arrays and records only (`Go.Board.Grid` is `array (Point)`, sized by the one constant `Board_Size`)
- [x] No access types, and no `Unchecked_Conversion`
- [x] Contracts and ranged subtypes on quantities (`Point`, `Coord`, `Board_Dim`; `Pre`/`Post` on `Clear`, `Set_Cell`, `Set_To_Move`, `Neighbour*`, `Star_*`)
- [x] Functions have no side effects; world state is passed in. The one exception is allowed by the chess design: `Go.API` owns the single game state record behind the integer ABI, and nothing else holds globals
- [x] No floats yet; no `Math.random`, no wall clock in rules (the host feeds elapsed ms in item 4; the RNG will be a seeded splitmix64 with its state passed in, as in ada-chess)
- [x] English identifiers

Also from the brain's wasm maths notes: no `Elementary_Functions`, no `Float'Floor`; integer visit counts and millipoint win rates for MCTS (item 8).

Checked by: `rg -n -i 'access|text_io|exception|task|new |float|unchecked' src` (only comments match), a warning-free build with `-gnat2022 -gnata -gnatwa` (tests add `-gnatwe`) on GNAT 12.3 and GNAT 14.2.
