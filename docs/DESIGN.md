# ada-go — design draft 0.2

Status: draft 0.2 (28 Nov 2026, Europe/Berlin). Robert's answers are folded in; item 1 (skeleton) landed as **v0.1** (§10) and item 2 (shell page and wasm build) as **v0.2** (§11). Repo: `RobertBoettcherSF/ada-go`, **public** (GitHub Pages + githack, from item 3). Built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess) (v0.10 at the time of writing), following the `ada-bot-brain` rules.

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

## 4. Board size: one constant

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

**UI habits** from chess: visible stamp, Auto toggles, Report (F9), Seed field next to NEW (`?seed=` sets the first game), Debug toggle, language flags, clocks. Not copied: the Fritz layout, chess pieces, piece-square tables, alpha-beta, perft counts, chess term weights.

## 8. Toolchain

GNAT 12.3 with `gnat12.cgpr` and gprbuild for native; AdaWebPack 24 at `~/toolchains/adawebpack-24` and `wasm-ld` for the page (item 2). Scripts never download a toolchain. On a box that keeps GNAT 12.3 under `~/toolchains`, pass `--config=$HOME/toolchains/gnat-12.3/gnat12.cgpr` to `./test.sh`.

## 9. Items

1. **Skeleton** (this one, **v0.1**): repo, MIT, README, DESIGN, WEB_SAFE, `Go.Types`, `Go.Board`, `Go.API`, native smoke.
2. **Single-file HTML shell and wasm build** (**v0.2**, landed, §11): board from §5 drawn from the `ce_*` API, clocks, Auto toggles, NEW, Seed, Report/Debug, flags, stamp, `build.sh`.
3. **Publish**: Pages from `main` `/docs`, two commits, curl checks, pinned githack link.
4. **Legal play** (with its rules suite): place, capture, suicide, simple ko, pass, SGF list, play/pause, seeded random Auto, clicks, clocks, flag fall, replay.
5. **19×19** (right after legal play): board size chosen at run time (9, 13, 19; `?size=`), `Position` at `Max_Board_Size`, 19×19 star points and komi default, rules suite run at all three sizes.
6. **Positional superko**, plus its tests.
7. **Game end, scoring, files, F9, Debug**: two passes, area scoring + komi, `poncelet-report` + SGF, `Take_End` and a two-file smoke.
8. **MCTS/UCT v1** in a Web Worker.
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
