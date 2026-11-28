# ada-go

A **Go (baduk / weiqi)** engine in Plain Ada (SPARK-ready, web-safe subset), built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess): an integer-only core that will be compiled to WebAssembly, with a one-file browser page that only draws and forwards input.

- Design: [docs/DESIGN.md](docs/DESIGN.md) (rules, scoring, search, files, items)
- Web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)
- Play it: <https://robertboettchersf.github.io/ada-go/>
- Status: **v0.5, items 7 and 8 (scoring and game files, MCTS)**. The Ada core plays legal Go on 9×9, 13×13 or 19×19 (default 19×19) with simple ko plus positional superko, scores two passes by area with komi (e.g. `B+12.5`), and writes a Black and a White game file at the end and on Pause. Auto sides are played by an **MCTS/UCT** search (integer only, fixed node pool) running in a Web Worker: random playouts that never fill their own eyes, the most visited move is played. The **Think** box sets playouts per move (default 1000, or `?playouts=N`); the 10-minute clock caps it; Debug caps it at 8 playouts for fast self-play. The engine box shows playouts, win rate and the top candidates. Not yet: dead-stone marking (stones are scored as they stand), time use beyond a simple budget and resignation (item 9), self-play tooling (item 10).

Rules chosen with Robert: Black first, Chinese (area) scoring with komi (6.5 on 9×9, 7.5 on 13×13 and 19×19), simple ko plus positional superko, suicide illegal unless it captures, 10 minutes each sudden death. The board size is chosen at run time (`Max_Board_Size` 19 in `src/go-types.ads`).

## Build and test

Native smoke test (GNAT 12.3 or 14 and gprbuild on the PATH; contracts on, warnings are errors):

```
./test.sh
```

On a machine that keeps GNAT 12.3 under `~/toolchains` (as the bot's box does), pass its config:

```
./test.sh --config=$HOME/toolchains/gnat-12.3/gnat12.cgpr
```

The native core alone builds with `gprbuild -P go.gpr`.

The smoke runs at 9×9, 13×13 and 19×19 and prints the named suites (geometry, board, rules ×3 sizes, superko, Robert's v0.3 game, probe, game, size, auto with 24 seeded games per size, api, scoring with a seki and an even/komi control, Robert's v0.4 game scored, search, and 20 seeded games of MCTS against random). Expected last line: `smoke: 342 ok` (about 15 s).

WebAssembly page (needs AdaWebPack 24 at `~/toolchains/adawebpack-24`, or set `ADAWEBPACK`, plus `wasm-ld`; the script never downloads anything):

```
./build.sh
```

This writes `docs/index.html` (one self-contained file) and `docs/version.txt` with the same stamp `vMAJOR.MINOR bYYYYMMDD-HHMM <commit>` (Berlin time; a trailing `+` means tracked sources differ from the commit). Wasm: 1 MiB stack, 16 MiB initial memory, and the build fails if the module imports anything but the runtime's last-chance handler.

Browser smoke (bot-side; Python Playwright with Chromium; run after `./build.sh`; loads the page from `file://` and from a local server, checks the wasm, the stamp, the board, the chess-style layout, legal play with real clicks (capture, ko and suicide refusals, two passes, replay, resign, flag fall), the size switch and bigger board, Robert's v0.3 game to its superko refusal, the MCTS worker and its thinking line, the two game files on Pause and at the end, Robert's v0.4 game scored, a timed Debug 19×19 engine game, an Auto game to its end and the report with SGF, and saves screenshots to `../shots/`):

```
python3 tools/smoke_web.py
```

Expected last line: `web smoke: 252 checks, 0 failed`.

## Layout

- `src/` — Ada core (web-safe subset): `Go`, `Go.Types`, `Go.Board`, `Go.Rules` (liberties, captures, ko, suicide, pass, Analyze/Probe), `Go.Random` (SplitMix64), `Go.Score` (area scoring), `Go.Game` (move list, positional superko set, clocks, Auto, the engine hooks, replay, end of play and score), `Go.Search` (MCTS/UCT with its playout board), `Go.API` (the `ce_*` integer host interface).
- `tests/` — native smoke test, its project file, and Robert's v0.3 and v0.4 games as fixtures (`robert_game.ads`, `robert_game_v4.ads`, `games/`).
- `web/template.html` — the JavaScript host: draws, forwards input, runs the search worker (a second instance of the same wasm), writes the game files and the report. All game facts come from the `ce_*` calls.
- `tools/` — `embed.py` (inlines the wasm), `smoke_web.py` (browser smoke).
- `build.sh` — wasm build to `docs/index.html` + `docs/version.txt`.
- `docs/` — design notes, the web-safe checklist, and the published page `index.html` with `version.txt` (GitHub Pages).

Press **F9** (or the **Report** button) for a `poncelet-report` v1 JSON file to send back with bug reports; it carries the game as SGF. At the end of every game and on Pause the page also writes `ada-go-b-…json` and `ada-go-w-…json`, one compact file per side.

## Credits

Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step. The design follows the ideas and working method of ada-chess and the `ada-bot-brain` rules. MIT licensed (see `LICENSE`).
