# ada-go — design draft 0.6

Status: draft 0.6 (28 Nov 2026, Europe/Berlin). Robert's answers are folded in; item 1 (skeleton) landed as **v0.1** (§10), item 2 (shell page and wasm build) as **v0.2** (§11), item 3 (publish) on the v0.2 page, item 4 (legal play, chess layout folded in) as **v0.3** (§12), items 5 and 6 (run-time board size, positional superko) together as **v0.4** (§13), items 7 and 8 (scoring and game files, MCTS in a Web Worker) together as **v0.5** (§14), and the v0.6 plan items 1–4 (Fast test mode, earlier expansion and progressive widening, heavier playouts, move fitness) together as **v0.6** (§15). Repo: `RobertBoettcherSF/ada-go`, **public** (GitHub Pages + githack, from item 3). Built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess) (v0.10 at the time of writing), following the `ada-bot-brain` rules.

## 1. Goals

1. A browser **Go (baduk / weiqi)** app and engine in **Plain Ada** (SPARK-ready, web-safe subset) compiled to WebAssembly; JavaScript only draws, forwards input and writes files.
2. Two players, Black and White. Each has an **Auto** toggle (both on by default, so the default is engine vs engine). Auto off means a human plays that side by clicking.
3. Standard rules: Black moves first; **Chinese (area) scoring**, komi a setting; two consecutive passes end the game; suicide is illegal unless the play captures.
4. Default **10 minutes per player, sudden death**, flag fall a loss.
5. The board starts at **9×9**, but the goal is the standard **19×19 soon** (item 5, right after legal play). Board size is a single constant (§4), so switching is trivial.
6. When a game ends (or on pause) **Black and White each write a `poncelet-report` v1 file**; Robert uploads them for review. F9 / Report writes one for the current position.

## 2. Robert's answers (Go on item 1, 28 Nov 2026, 17:17 Berlin)

| # | Question | Answer |
| --- | --- | --- |
| 1 | Board size | **9×9 for v0.1; 19×19 right after legal play** (13×13 comes free with the constant). Keep size a single constant/generic. |
| 2 | Scoring and komi | **Chinese / area scoring**, komi a setting, **6.5** on 9×9 (half-point, no jigo). 7.5 is the usual 19×19 Chinese value, taken as the 19×19 default when that size is enabled (open to change). Japanese/territory scoring only if he asks. |
| 3 | Ko | **Simple ko first, positional superko soon after.** |
| 4 | Time | **10 minutes each, sudden death**, no increment. |
| 5 | Auto resign | Root win rate **≤ 10 % for 5 own moves in a row**. Caveat: the chess analogue sometimes resigned a drawable game. A human Resign button (in-game confirm) stays. |
| 6 | Repo / licence | Public **`RobertBoettcherSF/ada-go`**, **MIT**, Pages from `main` `/docs`, commit-pinned githack link. |

Assumed, not objected to: Black first, no handicap in v0.1, suicide illegal unless it captures, no `ada-bot-brain` push, no toolchain download.

## 3. ada-bot-brain rules that apply

Read from `ada-bot-brain` `main` at `6dabaaf` (27 Nov 2026), as for ada-chess.

| Rule | Source | What it means here |
| --- | --- | --- |
| Item → plan → Go, one item at a time, built fully | `INSTRUCTIONS.md`; D-010 | §9 lists items; each gets its own numbered plan and a Go |
| Plain Ada core with contracts, SPARK-ready | D-001, D-014 | Rules, search, scoring and clocks in Ada; JS only draws |
| Web-safe subset in the engine core | D-001; `PRACTICES.md` | `docs/WEB_SAFE.md`, ticked |
| Integer-only host ABI | D-004 | `Go.API`, `ce_*` exports, 32-bit integers |
| AdaWebPack 24, `-gnatp`; native `-gnata` smoke calls every unit | D-006, D-016, D-027 | `build.sh` (item 2) never downloads |
| Warning-free on GNAT 12.3 and 14; tests fail on warnings | D-003, D-012, D-015 | `-gnat2022 -gnata -gnatwa`, tests add `-gnatwe` |
| Static GNAT runtime for native runners | D-002 | `ldd obj/tests/smoke \| grep libgnat` prints nothing |
| Single-file HTML, stamp `vX.Y bYYYYMMDD-HHMM <sha>` (Berlin), `version.txt` | D-005 | item 2 |
| Web-app defaults: en-GB + de/es/fr, sounds + Sound off, reduced motion, visible stamp, Debug button, F9 report | D-025 | item 2 on |
| F9: `poncelet-report` v1 + free `custom` | D-007, D-017, D-026 | §7 |
| Games practices: one command entry point, log actions, Auto uses the public API only, events are data, core never imports UI, in-game confirms, key and code | `PRACTICES-games.md` | all items |
| Wasm maths pitfalls | `PRACTICES.md` | integers only in the wasm core |
| Bug fix = failing test first; smoke on our side only | `INSTRUCTIONS.md` | Robert tests locally |
| Two commits per deploy, curl-verify, commit-pinned githack link | `PRACTICES.md`; D-024 | items 3 on |
| Disclose AI use; English identifiers | `INSTRUCTIONS.md` | README |

Standing rules from the chess work: new eval terms, priors or weights only with Robert's explicit OK (modest defaults, appended, never reordered); Debug games are bug hunting, not strength evidence; Europe/Berlin stamps; no pink; no Slack/email drafts unless asked; do not touch `ada-bot-brain` without a Go.

## 4. Board size (run time since v0.4)

*Since v0.4 the size is chosen at run time (9, 13 or 19; default 19). `Position` holds a `Max_Board_Size` (19) array plus the live `Size`; see §13. The text below records the v0.1–v0.3 compile-time design.*

`Go.Types.Board_Size` (currently `9`) is the only place the size is written. `Point_Count`, the `Point`/`Coord` subtypes, the `Grid` array, the neighbour geometry, the star points and the host ABI all follow it. The native smoke passes unchanged for 7, 8, 9, 13 and 19 (checked by editing that one line).

This is a **compile-time** switch. A page that lets the player pick 9/13/19 at run time is item 5: `Position` keeps the array at `Max_Board_Size` (19) and carries the live size; the rules already take the size from one place. Point numbering is `Row * size + Col`, Col 0 = A, Row 0 = the bottom line.

Star points: none on even or tiny boards, five on 7–11 (corners on the 3rd line, centre), nine on 13 and up (corners on the 4th line, centre, four edge midpoints). 19×19 gets the usual nine on the 4th, 10th and 16th lines.

## 5. Board look (for item 2)

Robert sent a reference image of the look he wants: a standard **19×19** board, **tan wood** background about **`#D2AA6E`**, **thin black grid lines**, **nine star points**, no board artwork copied from anywhere. For item 2 we draw it ourselves (canvas or SVG, no image asset):

- background `#D2AA6E` (adjust only after he compares it with his image), thin black 1 px lines (slightly heavier outer frame is fine), star points as small filled black dots, coordinates (letters A–T without I, numbers from the bottom) in a quiet colour outside the grid;
- stones: black and white discs with a subtle edge; a last-move mark; last-capture marks later;
- page chrome stays in the plain grey Win95-ish style used for ada-chess; **no pink**.

The image file itself (`ddf21e5a…b2d11.gif`) never reached the box, so the colour above comes from Robert's description and has not been sampled from the picture (item 2 uses `#D2AA6E` as agreed). It is not committed. If he re-sends it, the colour can be sampled and, if harmless, a copy kept under `ref/` (gitignored) for comparison only.

## 6. Repo layout (mirrors ada-chess)

```
go.gpr               native build of the core (static binder, -gnat2022 -gnata -gnatwa)
test.sh              native smoke (contracts on, warnings are errors)
build.sh             wasm build -> docs/index.html + docs/version.txt   (item 2)
src/                 Ada core (web-safe): go, go-types, go-board, go-api
tests/               smoke.adb, tests.gpr
tools/               embed.py, smoke_web.py, h2h_wasm.js ...            (later items)
web/template.html    JS host: draws, input, wall time, file download     (item 2)
docs/                DESIGN.md, WEB_SAFE.md; later index.html, version.txt, .nojekyll
```

## 7. Search, rules and files (design, to be built in later items)

**Rules** (item 4): place a stone, liberties (shared too), capture, suicide illegal unless it captures, **simple ko** (immediate recapture illegal; a pass or a play elsewhere lifts it), pass, two passes end the game. **Positional superko** soon after (item 6). A named, counted **rules suite** replaces perft: capture of a short and a large group, ko, suicide vs capturing "suicide", liberties incl. shared, pass, scoring of finished positions (incl. a seki or dead group control), komi sign and half-point. Bug fix = failing test first.

**Scoring** (item 7): area (stones + empty points that touch only one colour) plus komi for White; every terminal is a win or loss (no jigo with a half-point komi) scored from the root, never from the last mover — the chess draw-sign lesson (v0.9) applied from the first version.

**Search** (item 8): **MCTS with UCT**, not alpha-beta. Fixed pool of nodes (static array, recycled each think; no heap in the core), lightly guided playouts (legal moves, prefer captures and atari, no filling one's own last eye), most-visited child, integer visits and millipoint win rates. Runs in a **Web Worker** with planned time and a hard stop; `?playouts=N` gives a reproducible budget. No pattern priors or trained policy without his OK. wasm memory may need to grow past 16 MiB for the pool (a plan item then).

**Time, resign, Debug** (item 9): 10-minute sudden death; a single think capped at 5 % of the remaining clock with a 10 s reserve; hard stop from the slowest recent slice; Auto resigns at root win rate ≤ 10 % for 5 own moves; **Debug** (off by default) thinks a fixed 100 ms or a tiny playout cap and is never evidence of strength.

**Files**: `poncelet-report` v1 envelope (`schema`, `stamp`, `reason` = `end`/`pause`/`f9`, `seeds.master`, `test_key` = `ada-go/w|b/s<seed>/p<plies>`, `replay`, `state_hash`, `events`, `errors`, `environment`), the game as **SGF**, and `custom`: side, result, why (`resign`, `two_passes`, `time`), seed, board size, komi, rule set, `debug`, `mode`, think rows (SGF move, think ms, visits, win rate, top candidates, playouts). Name `ada-go-w|b-vX.Y-s<seed>-p<plies>.json`. Both files are written once by a `Take_End` hand-over (second one 0.4 s later, blob URLs live 5 minutes) with a smoke test as soon as files exist.

**UI habits** from chess: visible stamp, Auto toggles, Report (F9), Seed field next to NEW (`?seed=` sets the first game), Debug toggle, language flags, clocks. Since item 4 (Robert, 17:44): the page uses the ada-chess v0.10 layout itself (clocks top right, scoresheet, engine box, nav under the board, command bar). Not copied: chess pieces, piece-square tables, alpha-beta, perft counts, chess term weights.

## 8. Toolchain

GNAT 12.3 with `gnat12.cgpr` and gprbuild for native; AdaWebPack 24 at `~/toolchains/adawebpack-24` and `wasm-ld` for the page (item 2). Scripts never download a toolchain. On a box that keeps GNAT 12.3 under `~/toolchains`, pass `--config=$HOME/toolchains/gnat-12.3/gnat12.cgpr` to `./test.sh`.

## 9. Items

1. **Skeleton** (this one, **v0.1**): repo, MIT, README, DESIGN, WEB_SAFE, `Go.Types`, `Go.Board`, `Go.API`, native smoke.
2. **Single-file HTML shell and wasm build** (**v0.2**, landed, §11): board from §5 drawn from the `ce_*` API, clocks, Auto toggles, NEW, Seed, Report/Debug, flags, stamp, `build.sh`.
3. **Publish** (landed on v0.2): Pages from `main` `/docs`, two commits, curl checks, pinned githack link.
4. **Legal play** (with its rules suite; **v0.3**, landed, §12): place, capture, suicide, simple ko, pass, SGF list, play/pause, seeded random Auto, clicks, clocks, flag fall, replay, and the ada-chess layout.
5. **19×19** (**v0.4**, landed, §13): board size chosen at run time (9, 13, 19; `?size=`), `Position` at `Max_Board_Size`, 19×19 star points and komi default, rules suite run at all three sizes.
6. **Positional superko**, plus its tests (**v0.4**, landed, §13).
7. **Game end, scoring, files, F9, Debug** (**v0.5**, landed, §14): two passes, area scoring + komi, `poncelet-report` + SGF, `Take_End` and a two-file smoke.
8. **MCTS/UCT v1** in a Web Worker (**v0.5**, landed, §14).
9. **Time use and resign**.
10. **Self-play, head-to-head (`h2h_wasm.js`), scoring/conversion set** with a seki or even control; web smoke.
11. **Later, only with a new Go**: stronger playouts or priors, Settings, evolution if wanted, polish (sounds, phone/320 px layout), SPARK Silver after a freeze.

## 10. Item 1 as landed (v0.1, 28 Nov 2026)

- `src/go.ads` (version 0.1), `src/go-types.ads` (`Board_Size`, `Point`, `Coord`, `Color`, `Cell`), `src/go-board.ads/.adb` (`Position`, `Is_Valid`, `Clear`, `Set_Cell`, `Set_To_Move`, `Neighbour_Count`/`Neighbour`, `Star_Count`/`Star_Point`), `src/go-api.ads/.adb` (`ce_version`, `ce_init`, `ce_new_game`, `ce_seed`, `ce_board_size`, `ce_stone_at`, `ce_side_to_move`, `ce_stones`, `ce_star_count`, `ce_star_point`; −1 on bad input, never raises).
- `tests/smoke.adb`: 45 checks at 9×9 (types, point maths, invariant, counters, neighbour geometry, star points, ABI). Warning-free with `-gnatwa -gnatwe` on GNAT 12.3 and 14.2; static runtime; passes with `Board_Size` 13 and 19 (45 checks), 7 (44) and 8 (42).
- Not in v0.1 by design: placing/capturing (item 4), the page and wasm (item 2), publishing (item 3), the RNG and clocks.

## 11. Item 2 as landed (v0.2, 28 Nov 2026)

- **Core additions** (small, so the page has nothing to invent): `Go.Types.No_Point`, `Default_Time_Ms` (600 000), `Default_Komi_X10` (65 up to 12×12, 75 from 13×13); `Position.Last_Move` and `Set_Last_Move`; ABI `ce_komi_x10`, `ce_clock` (the full 10 minutes, the clocks do not run yet), `ce_last_move`, `ce_set_stone` and `ce_set_last_move` (raw position loading for tests and later SGF replay, no rules; they return 0 on bad arguments). Version 0.2; native smoke 62 checks.
- **`build.sh`**: AdaWebPack 24 (`llvm-gcc --target=wasm32 -O2 -gnat2022 -gnatwa -gnatwe -gnatp`), `wasm-ld` with no binder, integer-only exports, 1 MiB stack, 16 MiB initial memory; fails if the module imports anything but `__gnat_put_exception`; never downloads. The stamp `vMAJOR.MINOR bYYYYMMDD-HHMM <sha>` (Berlin) goes into `docs/index.html` and `docs/version.txt`. The wasm is about 1.5 KB at 9×9.
- **`web/template.html`**: one file, no assets. The board is an SVG built from `ce_board_size`, `ce_star_point`, `ce_stone_at`, `ce_last_move`: `#D2AA6E` wood, 1 px black lines (no heavier lines than the frame), black dots for the star points, coordinates on all four sides (A–T without I, rows from the bottom), stones with a soft radial shade, and a last-move ring (white on black, black on white, a small square on an empty point). It works at 9, 13 and 19 (checked at 19×19 on a temporary build). Chrome is the grey Win95 style of ada-chess, no pink; two clocks (Black left, White right) with a side-to-move marker; a moves panel and an engine panel that say plainly that play and search come later; **NEW**, a **Seed** field (`?seed=` sets the first game; a valid number typed there is used by the next NEW, otherwise a random seed); **Auto Black / Auto White** and **Debug** checkboxes (remembered, no effect until play and search exist); **Report** and **F9** write a `poncelet-report` v1 file (`ada-go-f9-v0.2-s<seed>-p0.json`, blob URL valid 5 minutes) with state, events and environment; en-GB / de / es / fr flags; reduced motion honoured; the stamp is shown in the footer; a stale-page banner reads `version.txt` from raw.githubusercontent.com (skipped on `file://`).
- **Not in v0.2 by design**: clicks and legal play (item 4), sounds and the Sound off toggle (polish), the real Zobrist `state_hash` (item 4; the report says its placeholder hash is a JS FNV-1a of the board string), publishing (item 3).
- **Tests**: `tools/smoke_web.py` (Playwright, headless Chromium) runs 91 checks over `file://` and a local server: wasm loaded, stamp format and equality with `version.txt`, 9×9 board with 9+9 lines and 5 star points on C3 G3 C7 G7 E5, coordinates, board colour, clocks, language switching, NEW and seeds, stones and last-move drawing (loaded through the ABI), report and F9 downloads, no pink, no horizontal overflow at 1100 and 390 px, no console errors.

## 12. Item 4 as landed (v0.3, 28 Nov 2026)

- **Rules in Ada** (`Go.Rules`): `Group_Size` and `Liberties` by a flood fill over fixed arrays with an explicit stack (no heap, no recursion); a liberty shared by several stones counts once. `Play` captures every neighbouring enemy group left without liberties, refuses an occupied point, the ko point and suicide (a move that leaves its own group without liberties and captures nothing), and leaves the position unchanged on a refusal (a `Post` contract). **Simple ko**: a lone stone that took exactly one stone and has that point as its only liberty bars the immediate retake; any other move or a pass lifts the bar. `Pass` counts consecutive passes. `Position` gained `Ko`, `Passes` and `Prisoners`.
- **Game in Ada** (`Go.Game`): move list (cap `4 × points`, 324 at 9×9) with think ms, Auto flag, candidate count and captures per ply; clocks fed by host milliseconds (`ce_tick`, clamped to 0..60 000 per call), 10 minutes sudden death, **flag fall loses**; play/pause; a human click while paused starts the clocks; replay by a viewed ply (rebuilt by replaying the list); two passes end play (no winner yet: scoring is item 7); resignation (the human side, or the side to move when both are human); `Take_End` hands the end over once. **Seeded random Auto** per side (`Go.Random`, SplitMix64 with its state in the game): a uniformly chosen legal point that does not fill one of its own simple eyes, else a pass; 500 ms per move, 100 ms with Debug. The same seed replays the same game (checked natively and in the browser).
- **Random games and the cap**: about 15 % of random 9×9 games cycle (long capture loops that only positional superko stops), so they end at the ply cap with status "move cap reached (no result)". Superko is item 6; the cap stays as the safety net.
- **ABI** (integer only): `ce_play`, `ce_pass`, `ce_answer` (why a click was refused: occupied, ko, suicide, Auto's side, game over, viewing), `ce_is_legal`, `ce_liberties`, `ce_ko_point`, `ce_passes`, `ce_captures`, `ce_set_auto`/`ce_auto`, `ce_set_debug`/`ce_debug`, `ce_toggle_run`/`ce_running`, `ce_tick`, `ce_status`, `ce_winner`, `ce_take_end`, `ce_resign_side`/`ce_resign`, `ce_plies`, `ce_max_plies`, `ce_view_ply`, `ce_nav`, `ce_nav_to`, `ce_ply_move` (−1 = pass), `ce_ply_auto`, `ce_ply_ms`, `ce_ply_choices`, `ce_ply_captured`. Item 2's raw `ce_set_stone` / `ce_set_last_move` are gone: the board changes only through the rules. The wasm is about 7.5 KB.
- **Page** (ada-chess v0.10 layout): clocks top right (`0:10:00`, Black green, White yellow, side-to-move squares); scoresheet "Black – White", "Limit: 10 min" and the date, blocks of 25 rows `# | Black | White` with GTP coordinates (no I) and `pass`, the current move highlighted, a result row under the last move; engine box with the name row `ada-go 0.3`, a Score box (— until search exists), the last move ("random, 1 of N" or "human") and a thinking panel ("No search yet …") with the move time; replay `|◀ ◀ ▶/❚❚ ▶ ▶|` plus **Pass** and **Resign** (Pass in the place of chess's Claim draw; Resign asks first) under the board; status line (result or side to move, paused, refusal notes such as the ko or suicide reason, then seed, prisoners, ko point, passes, size, rules, komi, ply); bottom bar **EXIT** (asks first), **NEW**, **Seed**, **BOARD** (turns the board 180°), **Auto White**, **Auto Black**, **Debug**, **Report**, **Sound on/off**, four flags; the stamp line under the page. Clicks place stones (nearest intersection), a ghost stone shows legal points for a human side, the ko point has a small blue square. Keys: arrows/Home/End replay, Space play/pause, F9 report, Escape closes dialogs. Results use SGF notation (`B+R`, `W+T`, …).
- **Report** (F9 or Report → "What did you expect?" → Download): still `poncelet-report` v1; `replay.moves` is the SGF move string (`;B[ee];W[..]`), `replay.sgf` the full FF[4] record (SZ, KM, RU[Chinese], TM, PB/PW, DT, RE when known), `custom.moves` one row per ply (GTP, SGF, Auto, ms, choices, captures), plus status, result, clocks, ko, passes, prisoners. Name `ada-go-f9-v0.3-s<seed>-p<plies>.json`. The two side files at the game end stay with item 7.
- **Tests**: native smoke 141 checks with the named rules suite (`rules/liberties` 8, `rules/capture` 12, `rules/suicide` 7, `rules/ko` 9, `rules/pass` 3, `rules/game` 30, including 20 seeded Auto games), 0 warnings on GNAT 12.3 and 14.2, also 141 ok at 13×13 and 19×19. Browser smoke 207 checks over `file://` and a local server: layout, real clicks for capture, ko refusal and retake, suicide refusal, occupied refusal, replay, two passes, resign, flag fall, BOARD, Sound, EXIT, languages, an Auto game to its end, the report with SGF, the same seed giving the same game in both runs, no pink, no overflow at 1100 and 390 px, no console errors.

## 13. Items 5 and 6 as landed (v0.4, 28 Nov 2026)

Robert's v0.3 feedback (18:13 Berlin OK): his 216-ply game cycled (capture/recapture plus passes, never two in a row) and never ended; boards should be bigger; Debug should play as fast as possible. His report also asked "Pause should write Files for black & white?": the two side files stay with item 7.

- **Run-time size**: `Go.Types` has `Max_Board_Size = 19`, `Board_Dim 2..19`, `Point 0..360`; `Point_Count`, `On_Board`, `To_Point`, `Col_Of`, `Row_Of`, `Neighbour*`, `Star_*` all take the size. `Position.Size` is the live size; `Clear (P, Size)` starts a board. Komi follows the size (`Default_Komi_X10`: 6.5 up to 12, 7.5 from 13). The page has a **Size** box (9×9 / 13×13 / 19×19, default 19×19, also `?size=` and remembered in `localStorage`); `ce_set_size` starts a new game with the same seed.
- **Positional superko**: 64-bit Zobrist hash kept incrementally in `Position.Hash` (keys from the SplitMix64 finaliser, no table to initialise; `Is_Valid` checks the hash against a full recompute). `Go.Game` keeps every board seen in this game in a fixed open-addressing set of 8192 slots (no heap); a stone move whose resulting board is already in the set is refused with answer `SUPERKO` (code 7). Passes add no board. Simple ko stays for the ko marker and its message. Check is by hash only: a 64-bit collision in a game of at most a few thousand boards is negligible (about 1 in 10^12) and is documented here as accepted.
- **Fast analysis**: `Rules.Analyze` labels groups, liberties and stone keys once per position (O(N)); `Rules.Probe` then gives the verdict and resulting hash for any point in constant time. Auto uses it, so a 19×19 move costs one scan.
- **Auto pass rule**: Auto picks uniformly among legal, superko-free points that are not its own simple eyes; when none is left it passes. Random games therefore end by two passes. The v0.3 cap of `4 × points` is gone; a safety cap of 4000 plies remains (status "move cap reached") and no test game gets near it.
- **Debug = full speed**: with Debug on, Auto has no delay; the page runs Auto in `requestAnimationFrame` batches (`ce_auto_steps`, 12 ms budget per frame) and redraws once per frame. A whole random 19×19 game takes about 0.07 s, usually within one frame, so the board jumps straight to the final position (use replay to step through).
- **Bigger board**: the board takes `min(1000px, 100vh − 250px, 100vw − 420px)` (−222 px when the bar fits one line, from 1300 px wide): 550 px at 1100×800, 870 px at 1920×1080 (v0.3: 540 px fixed). The chess layout (clocks, scoresheet, engine box on the right, bar below) is unchanged; coordinates scale with the board.
- **ABI** additions: `ce_set_size`, `ce_auto_steps`, `ce_hash_hi`/`ce_hash_lo` (viewed board). `ce_board_size`, komi and star points are live. The report's `state_hash` is the Zobrist hash (`ada-zobrist-64`), `ada_abi_version` 3, `custom.ko_rule` "simple ko + positional superko", `custom.size`, `custom.debug_frames`. The wasm is about 10 KB.
- **Robert's v0.3 game**: replayed through the v0.4 core, plies 1–101 are legal and **ply 102 (W F4, SGF `ff`) is refused by superko**: it would repeat the board after ply 97. In the v0.3 core 83 of his stone moves repeated an earlier board. The game is a fixture (`tests/robert_game.ads`, `tests/games/v0.3-robert-216.txt`) in both smokes.
- **Tests**: native smoke 275 checks, 0 warnings on GNAT 12.3 and 14.2: geometry for every size 2..19, the rules suite at 9, 13 and 19, superko basics, Robert's game, Probe against Play, sizes, and 24 seeded Auto games per size, all ending by two passes with no repeated board (9×9 95–171 plies, 13×13 181–283, 19×19 403–540). Browser smoke 217 checks over `file://` and a local server: default 19×19, the size switch and komi, board size at 1100×800 and 1920×1080 with no scrolling, Robert's game by real clicks to the ply-102 superko refusal, normal Auto pacing, a Debug 19×19 game timed, the report (SZ, KM, Zobrist hash), plus the v0.3 checks.

## 14. Items 7 and 8 as landed (v0.5, 28 Nov 2026)

Robert's OK at 18:37 Berlin. His v0.4 report asked: "When game finishes should write files for black & white" (and earlier: "Pause should write Files for black & white?"). Both are done here.

- **Area scoring** (`Go.Score`): a side's area is its stones plus the empty regions that touch only its stones; regions touching both colours (dame, seki liberties) count for nobody. Score = (Black − White) × 10 − komi (tenths). Two passes end the game with `G.Score`; > 0 Black wins, < 0 White, 0 jigo (impossible with half-point komi). The page shows "Both passed: Black wins by 12.5 · B+12.5", the SGF gets `RE[B+12.5]`, the status line shows the area of the viewed board.
- **Dead stones (limit)**: the board is scored as it stands; there is no dead-stone marking. That is exact for games the engine or the random Auto played out, because they pass only when every remaining move would fill one of their own eyes, so dead groups are captured by then. In a human game, stones left on the board count as alive, and a human who passes early gives away whatever is still open. The search's root rule (below) passes only when the board as it stands already wins. Seki is scored correctly as it stands (shared liberties are neutral; tested).
- **Game files** (as ada-chess v0.9/v0.10): at every game end (two passes, flag, resignation, move cap: `Take_End` hands it over exactly once, polled by the loop) and on **Pause**, the page writes `ada-go-b-v0.5-s<seed>-p<plies>.json` and then, 0.4 s later, `ada-go-w-…`. Each is a compact `poncelet-report` v1: the full SGF move list, `custom.side/res/why/auto/left/debug/mode/size/komi_x10/score_x10/area/tot_ms`, and `th` with one row per own move: `ply, think_ms, choices, gtp[, playouts, win_permille, top5 'gtp playouts win|…']`. Blob URLs live 5 minutes. The F9 report carries both as `custom.side_files`.
- **MCTS / UCT v1** (`Go.Search`): a fixed pool of 262 144 nodes (no heap) in one tree record owned by `Go.API`. Select by UCT (exploration 0.7; integer win rate in 0.1 %, fixed-point ln, integer square root), expand a leaf at 1 + points/64 visits, one random playout, back up wins (2 per win, 1 per draw). The move is the most visited root child. No floats anywhere in the wasm.
- **Playouts**: their own small board with a list of empty points and stamp-marked floods that stop at the liberty count they need. A uniformly random legal point that does not fill one of the mover's own eyes, else a pass; two passes or 3 × points plies end it; scored by area as it stands (an empty point counts for a side when all its neighbours are that side's stones) plus komi. **Eye rule (decision)**: the playouts use the usual true-eye test with diagonals (false eyes may be filled). With the random Auto's simpler rule (never fill a point surrounded by own stones) 14 % of 9×9 and 60 % of 19×19 playouts cycled to the cap; with the diagonal test all of them end by two passes and run 2–10× faster. The random Auto (no search) keeps its v0.4 rule.
- **Ko in the search (decision)**: the root's moves are checked with positional superko against the game's history, so the move played is always legal. Inside the tree and the playouts only simple ko is checked (cheap; the playout cap catches rare long cycles).
- **Terminals and the root rule**: a two-pass node in the tree is scored at once as a win or loss for the root side. At the root, when the opponent has just passed and the board as it stands already wins for the side to move, it passes and ends the game (no search). With no non-eye legal move left it passes too.
- **Web Worker**: the page starts a second instance of the same wasm in a Worker; for each engine move it sends the game's moves (the worker replays only the new ones), the playout target and the time budget from Ada, gets progress every 100 ms (thinking line) and the result, and Ada checks and plays the move (`ce_engine_play`). `?engine=page` (or a page where workers fail) runs the same search on the page in slices.
- **Think amount**: the **Think** box in the engine panel (250, 1000, 4000, 16 000, 64 000 playouts per move; default 1000; remembered) or `?playouts=N` (1 … 1 000 000). The clock caps it: 5 % of the time left, never planning into the last 10 s, a 50 ms floor (`Think_Budget_Ms`). **Debug** caps the search at 8 playouts with no time limit and redraws at most once per animation frame.
- **Thinking line**: "1000 playouts · win 62.3 % · 6562 nodes · 48 ms" and the top five candidates with playouts and win rate; while searching, the same live. The Score box shows the latest estimate as Black's or White's winning chance.
- **Seeds**: the search seed is seed × 31 + ply, so a fixed-playout game (Debug, or a playout target that the clock does not cut) replays exactly from its seed (checked: seed 777 gives the same 19×19 Debug game over `file://` and http).
- **ABI** additions: `ce_set_external`, `ce_set_playouts`, `ce_playouts`, `ce_think_pending`, `ce_think_playouts`, `ce_think_budget_ms`, `ce_engine_play`, `ce_search_begin/run/best/win/nodes/cands/cand_move/cand_visits/cand_win`, `ce_score_x10`, `ce_area`, `ce_ply_visits`, `ce_ply_win`. Report `ada_abi_version` 4. The wasm is about 18 KB.
- **Robert's v0.4 game** (542 plies, two passes, result "?" in v0.4): replayed through v0.5 it scores **B+115.5** (area Black 242, White 119, komi 7.5). It is a fixture (`tests/robert_game_v4.ads`, `tests/games/v0.4-robert-542.txt`) in both smokes.
- **Tests**: native smoke 342 checks, 0 warnings on GNAT 12.3 and 14.2, adding `rules/score` (empty board, even/komi control 36–36 with komi 0 / 6.5 / 7.5, a territory win, a seki with neutral shared liberties, a played-out two-pass result), `rules/robert-v0.4`, `search` (visit sums, candidates, determinism, superko at the root on Robert's v0.3 position, the root pass rule, a 3×3 search, playouts ending at every size, the engine hooks in `Go.Game`, the time budget) and **MCTS against random**: 20 seeded 9×9 games with 300 playouts per move, alternating colours: 20 won, by 21 points on average. Browser smoke 252 checks over `file://` and http, adding the worker, the thinking line and Think setting, the two Pause files and the two end files (names, 0.4 s gap, content), a timed Debug 19×19 engine game, Robert's v0.4 game scored on the page, the scored two-pass result by clicks, and `?engine=page`.

## 15. v0.6 as landed (28 Nov 2026, Europe/Berlin)

Robert's GO (28 Nov 2026, evening, Europe/Berlin): all nine fitness terms at the starting weights in `PLAN-v0.6-fitness.md`; a separate Fast / Fit-greedy mode; items 1–4 of the v0.6 plan together.

### Search modes (the Debug / Fast decision)

Debug's 8-playout cap is what Robert uses for quick self-play (~3.5 s for a 19×19 game) and what the browser smoke times. It cannot show strength, but retiring it would break that workflow. So Debug is **unchanged**: 8 playouts, unpaced, no clock cap; if Debug and Fast are both on, **Debug wins**.

The "fast but meaningful" test mode is a separate **Fast** checkbox and `?fast=1`: 250 playouts, unpaced, no clock cap, no 500 ms Auto delay. A 19×19 game is meant to take about 15–20 s and already show whether capture, self-atari and first-line sense are working. Fast is not a silent change of Debug.

`?engine=fit` is a third path: fitness-greedy, 0 playouts, the legal non-eye root child with the highest Fit is played. Precedence: **Fit greedy > Debug 8 > Fast 250 > Normal Think + clock**.

### Search changes

- `Expand_At` is 1 (was `1 + points/64`, so 6 on 19×19). A leaf grows children on its first visit.
- Progressive widening: only the first `Wide = min(Count, 4 + Visits/16)` children, already sorted by Fit descending, are eligible for selection.
- At most `Max_Branch` (96) children are stored, the best by Fit, so a long search cannot overflow the 262 144-node pool by expanding every legal point.
- Among unvisited children in the Wide window, the highest Fit is tried first. Then integer UCT plus `Bonus = Fit * 8 / (Visits + 1)`. Value is a signed Integer (Fit may be negative). **No virtual visits**: `Best_Move` remains the most *real* visits, then Wins2, then the earlier node.
- `Best_Fit_Move` is available for `?engine=fit`.

### Heavier playouts

The playout board keeps `Last_Move`, `Stone_Count`, and an incremental list of at most 8 atari points (rebuilt once per search and at the start of each playout). A playout ply first takes the best-Fit legal atari capture or escape in that list; otherwise it samples up to K=8 legal non-eye points and picks by integer roulette (`Weight = max(1, Fit − MinFit + 1)`), skipping self-atari when another legal point exists. If only self-atari remains, it passes. Eyes (with the diagonal rule) are still never filled.

### Go.Fitness (all nine terms, starting weights)

| Term | Weight | Meaning |
| --- | --- | --- |
| Capture | 8 | `+8 × size` (size capped at 32) |
| Escape | 8 | `+8 × size` saved from atari, cancelled if the group stays in atari |
| Self_Atari | 12 | `−12 × size` when `libs_after ≤ 1` and there is no capture |
| Eye_Fill | 30 | `−30` when every orthogonal neighbour is our stone |
| Libs_After | 2 | `+2 × min(4, libs)` when `libs_after ≥ 2` |
| Line | 40 | Opening only (`Stone_Count < 2 × Size`): L1 −40, L2 −16, L3 +12, L4 +16, L5+ +8; a zero Line weight turns all of this off |
| Connect | 4 | `+4 × (own adjacent groups − 1)` |
| Cut | 5 | `+5` if the point is a liberty of two or more enemy groups |
| Influence | 1 | `+1 × (own − enemy)` stones in Chebyshev radius 2 |
| Last | 4 | Manhattan to the last move: ≤2 → +4, 3–4 → +2 |

Pass scores 0. `Score_Move` is a procedure (it uses `Scratch` for floods). Weights live in the package and are reset by `ce_init` (the wasm has no elaboration).

### ABI 5

Added: `ce_search_cand_fit`, `ce_fit_of`, `ce_best_fit`, `ce_set_fast`, `ce_fast`, `ce_set_fit_greedy`, `ce_fit_greedy`. The thinking line and the side-file top-5 are `gtp playouts win_permille fit`. Report `ada_abi_version` 5, `search: mcts-uct-fit-v1`. `Think_Playouts` is a `Natural` (0 = greedy).
