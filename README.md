# ada-go

A **Go (baduk / weiqi)** engine in Plain Ada (SPARK-ready, web-safe subset), built the same way as [ada-chess](https://github.com/RobertBoettcherSF/ada-chess): an integer-only core that will be compiled to WebAssembly, with a one-file browser page that only draws and forwards input.

- Design: [docs/DESIGN.md](docs/DESIGN.md) (rules, scoring, search, files, items)
- Web-safe checklist: [docs/WEB_SAFE.md](docs/WEB_SAFE.md)
- Play it: <https://robertboettchersf.github.io/ada-go/>
- Status: **v0.4, items 5 and 6 (board size, positional superko)**. The Ada core plays legal Go on 9×9, 13×13 or 19×19 (chosen on the page, default 19×19; komi 6.5 up to 12, 7.5 from 13): liberties, captures, suicide refused unless it captures, simple ko plus **positional superko** (Zobrist hash), passes (two end play), 10-minute sudden-death clocks with flag fall, resignation, replay, and a seeded random Auto that passes when only its own eyes are left, so random games end by two passes. Debug runs Auto at full speed (a 19×19 game in well under a second). The page uses the ada-chess v0.10 layout with a bigger board. Not yet: area scoring and the side files after two passes (item 7), search (item 8).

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

The smoke runs at 9×9, 13×13 and 19×19 and prints the named suites (geometry, board, rules ×3 sizes, superko, Robert's v0.3 game, probe, game, size, auto with 24 seeded games per size, api). Expected last line: `smoke: 275 ok`.

WebAssembly page (needs AdaWebPack 24 at `~/toolchains/adawebpack-24`, or set `ADAWEBPACK`, plus `wasm-ld`; the script never downloads anything):

```
./build.sh
```

This writes `docs/index.html` (one self-contained file) and `docs/version.txt` with the same stamp `vMAJOR.MINOR bYYYYMMDD-HHMM <commit>` (Berlin time; a trailing `+` means tracked sources differ from the commit). Wasm: 1 MiB stack, 16 MiB initial memory, and the build fails if the module imports anything but the runtime's last-chance handler.

Browser smoke (bot-side; Python Playwright with Chromium; run after `./build.sh`; loads the page from `file://` and from a local server, checks the wasm, the stamp, the board, the chess-style layout, legal play with real clicks (capture, ko and suicide refusals, two passes, replay, resign, flag fall), the size switch and bigger board, Robert's v0.3 game to its superko refusal, a timed Debug 19×19 game, an Auto game to its end and the report with SGF, and saves screenshots to `../shots/`):

```
python3 tools/smoke_web.py
```

Expected last line: `web smoke: 217 checks, 0 failed`.

## Layout

- `src/` — Ada core (web-safe subset): `Go`, `Go.Types`, `Go.Board`, `Go.Rules` (liberties, captures, ko, suicide, pass, Analyze/Probe), `Go.Random` (SplitMix64), `Go.Game` (move list, positional superko set, clocks, Auto, replay, end of play), `Go.API` (the `ce_*` integer host interface).
- `tests/` — native smoke test, its project file, and Robert's v0.3 game as a fixture (`robert_game.ads`, `games/`).
- `web/template.html` — the JavaScript host: draws, forwards input, writes the report file. All game facts come from the `ce_*` calls.
- `tools/` — `embed.py` (inlines the wasm), `smoke_web.py` (browser smoke).
- `build.sh` — wasm build to `docs/index.html` + `docs/version.txt`.
- `docs/` — design notes, the web-safe checklist, and the published page `index.html` with `version.txt` (GitHub Pages).

Press **F9** (or the **Report** button) for a `poncelet-report` v1 JSON file to send back with bug reports; it carries the game as SGF.

## Credits

Written by an AI coding assistant (Grok Bot) working with Robert Boettcher, who sets the design and tests every step. The design follows the ideas and working method of ada-chess and the `ada-bot-brain` rules. MIT licensed (see `LICENSE`).
